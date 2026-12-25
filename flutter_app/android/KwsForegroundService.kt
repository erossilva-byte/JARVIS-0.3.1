package com.jarvis.nova

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioManager
import android.media.ToneGenerator
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

/** Motor de escuta que o serviço pode armar: KWS ou híbrido (Fase 2, 2D). */
internal interface MotorDeEscuta {
    fun isRunning(): Boolean
    fun pararEAguardar(esperaMs: Long): Boolean
    fun start()
    fun stop()
}

private class MotorKws(private val kws: JarvisKwsEngine) : MotorDeEscuta {
    override fun isRunning(): Boolean = kws.isRunning
    override fun pararEAguardar(esperaMs: Long): Boolean = kws.pararEAguardar(esperaMs)
    override fun start() = kws.start()
    override fun stop() = kws.stop()
}

/** Fase 2 (2D): resultado do locutor/identificação calculado no detector híbrido. */
private class PonteHibrida {
    @Volatile var resultadoLocutor: ResultadoLocutor = ResultadoLocutor.DESLIGADO
    @Volatile var identificacao: Map<String, Any> = emptyMap()
}

/**
 * Serviço foreground dedicado ao KWS Flutter. A captura só começa após permissão
 * explícita e após o Android aceitar o serviço do tipo microphone.
 */
class KwsForegroundService : Service() {
    companion object {
        const val ENGINE = "sherpa-onnx-kws-gigaspeech-en"
        const val ACTION_START = "com.jarvis.nova.KWS_START"
        const val ACTION_REARM = "com.jarvis.nova.KWS_REARM"
        const val ACTION_PAUSE = "com.jarvis.nova.KWS_PAUSE"
        const val ACTION_REINICIAR = "com.jarvis.nova.KWS_REINICIAR"
        const val ACTION_CALAR = "com.jarvis.nova.KWS_CALAR"
        const val EXTRA_TEST_SECONDS = "test_seconds"
        // Depois de abrir a tela, o comando assume o microfone e o guarda pelo
        // estado de comando ativo; assim o detector volta rápido. Antes eram 35 s
        // de surdez se a tela não devolvesse o microfone.
        private const val REARM_DELAY_MS = 8_000L
        /** Tentativas de religar o detector sozinho depois de uma falha do motor. */
        private const val MAX_TENTATIVAS_FALHA = 3
        /** Intervalo do vigia que religa o detector se ele morrer em silêncio. */
        private const val VIGIA_MS = 20_000L
        /** Janela em que o vigia não interfere: a ativação acabou de acontecer. */
        private const val JANELA_POS_DETECCAO_MS = 20_000L

        /** Tempo para confirmar um toque de tela antes de descartar o pedido. */
        private const val PRAZO_CONFIRMACAO_MS = 20_000L

        // Frases de ativação escolhidas na tela do Flutter. As linhas já chegam
        // tokenizadas e ficam nas preferências do app; o serviço lê o mesmo
        // arquivo direto, como já faz com o consentimento de acessibilidade,
        // porque com o app fechado não há Flutter para consultar.
        private const val PREFS_FLUTTER = "FlutterSharedPreferences"
        private const val CHAVE_HOTWORD_LINHAS = "flutter.jarvis.hotword.linhas"
        // Fase 6: conjunto próprio do ULTRON e a persona em vigor. O detector
        // arma UM conjunto por vez; a troca regrava e pede rearme.
        private const val CHAVE_HOTWORD_LINHAS_ULTRON =
            "flutter.jarvis.hotword.linhas.ultron"
        private const val CHAVE_PERSONA = "flutter.jarvis.persona.modo"
        // Fase 2 (2D): escuta híbrida do ULTRON ("desligado" por padrão).
        private const val CHAVE_ESCUTA_HIBRIDA = "flutter.jarvis.escuta.hibrida"
        // Fase 2 (2E): motor de transcrição do comando escolhido no Flutter.
        private const val CHAVE_MOTOR_ESCUTA = "flutter.jarvis.escuta.motor"
        const val MOTOR_ANDROID_OFFLINE = "android_offline"
        const val MOTOR_LOCAL = "local"
        const val MOTOR_NUVEM = "nuvem"
        /** Fase 2 (2E): o caminho da nuvem (Groq) existe, mas exige aviso aceito. */
        const val MOTIVO_NUVEM_NAO_ACEITO =
            "Aviso de envio do áudio à nuvem não aceito. Abra o app, aceite o aviso em " +
                "Transcrição do comando e tente de novo. Nada saiu do aparelho."
        // Ajuste da sensibilidade efetiva do ULTRON. No JarvisKwsEngine,
        // sensibilidade maior = limiar de ativação menor (mais permissivo).
        // Negativo deixa o detector mais exigente, não mais permissivo.
        private const val LIMIAR_EXTRA_ULTRON = -10
        // Fase 2 (2A): boosting do ULTRON — soma 0,4 à pontuação das palavras,
        // sem mexer no limiar (contrato da Fase 1). Teto 2,5 como no Dart.
        const val BOOSTING_EXTRA_ULTRON = 0.4f
        private const val PONTUACAO_MAXIMA = 2.5f

        // Sensibilidade da palavra de ativação, guardada no aparelho.
        private const val PREFS_ATIVACAO = "jarvis_kws"
        private const val CHAVE_SENSIBILIDADE = "sensibilidade"
        const val SENSIBILIDADE_PADRAO = 75
        const val SENSIBILIDADE_MINIMA = 0
        const val SENSIBILIDADE_MAXIMA = 100
        /** Folga depois de soltar o microfone, antes de abrir o reconhecedor. */
        private const val ESPERA_MICROFONE_MS = 180L
        /** Quando o AudioRecord não fechou no prazo, espera mais antes de tentar. */
        private const val ESPERA_MICROFONE_LONGO_MS = 600L
        /** Prazo para o AudioRecord do detector fechar de verdade. */
        private const val LIBERAR_MICROFONE_MS = 1_500L
        private const val NOTIFICATION_ID_AUTORIZAR = 14703
        private const val CHANNEL_ID = "jarvis_kws_local"
        private const val CHANNEL_ATIVO = "jarvis_ativo_aviso"
        private const val NOTIFICATION_ID = 14701
        private const val NOTIFICATION_ID_ATIVO = 14702

        @Volatile private var running = false
        @Volatile private var listening = false
        @Volatile private var error = ""
        @Volatile private var comandoAtivo = false
        /** Detector que está com o microfone agora (inclusive enquanto encerra). */
        @Volatile private var motorAtual: MotorDeEscuta? = null
        /** Fase 2 (2A/2F): reciclagens do motor e quando ocorreu a última. */
        @Volatile private var reciclagens = 0
        @Volatile private var ultimaReciclagem = 0L
        @Volatile private var inicioMotor = 0L
        /** Fase 2 (2B): último resultado do locutor e recusas no disparo. */
        @Volatile private var ultimoLocutorValor = "desligado"
        @Volatile private var recusasLocutorValor = 0
        /** Fase 2 (2C): quem falou no último disparo aceito (vazio = sem nome). */
        @Volatile private var ultimoLocutorPessoaValor = ""
        /** Fase 2 (2C): margem da identificação entre pessoas; 0 sem nome. */
        @Volatile private var ultimoLocutorMargemValor = 0.0
        /** Fase 2 (2D): caminho armado ("kws" ou "hibrido") e último candidato. */
        @Volatile private var caminhoAtivoValor = "kws"
        @Volatile private var ultimoCandidatoValor = ""
        @Volatile private var ultimoCandidatoGrafiaValor = ""
        @Volatile private var ultimaDecisaoMsValor = 0L
        @Volatile private var avisoHibridoValor = ""
        /** Fase 3: último resultado do DetectorHibrido no caminho híbrido. */
        @Volatile private var ultimoResultadoDetectorValor = "acordar"

        /** Tom da confirmação; o desenho vem de `core/confirmacao_ativacao.dart`. */
        private var tomDeConfirmacao: ToneGenerator? = null

        @JvmStatic fun isServiceRunning() = running
        @JvmStatic fun isListening() = listening
        @JvmStatic fun lastError() = error
        @JvmStatic fun clearError() { error = "" }
        /** Verdadeiro enquanto o reconhecedor do comando está com o microfone. */
        @JvmStatic fun isCommandActive() = comandoAtivo
        @JvmStatic fun marcarComandoAtivo(ativo: Boolean) { comandoAtivo = ativo }
        @JvmStatic fun clearState() {
            running = false
            listening = false
            error = ""
            comandoAtivo = false
            reciclagens = 0
            ultimaReciclagem = 0L
            inicioMotor = 0L
            ultimoLocutorValor = "desligado"
            recusasLocutorValor = 0
            ultimoLocutorPessoaValor = ""
            ultimoLocutorMargemValor = 0.0
            caminhoAtivoValor = "kws"
            ultimoCandidatoValor = ""
            ultimoCandidatoGrafiaValor = ""
            ultimaDecisaoMsValor = 0L
            avisoHibridoValor = ""
            ultimoResultadoDetectorValor = "acordar"
        }

        /** Fase 2 (2A/2F): quantas reciclagens limpas do detector já ocorreram. */
        @JvmStatic fun reciclagens() = reciclagens
        /** Tempo de uso (ms) em que ocorreu a última reciclagem; 0 = nenhuma. */
        @JvmStatic fun ultimaReciclagem() = ultimaReciclagem
        /** Há quanto tempo (ms) o motor atual está de pé; 0 = sem motor. */
        @JvmStatic fun vidaDoMotorMs(): Long {
            val inicio = inicioMotor
            if (inicio <= 0L) return 0L
            return SystemClock.uptimeMillis() - inicio
        }

        /** Fase 2 (2B): último resultado do locutor no disparo. */
        @JvmStatic fun ultimoResultadoLocutor() = ultimoLocutorValor
        /** Fase 2 (2B): disparos rejeitados pelo locutor desde o início. */
        @JvmStatic fun recusasLocutor() = recusasLocutorValor
        /** Fase 2 (2C): pessoa identificada no último disparo (vazio = desconhecida). */
        @JvmStatic fun ultimoLocutorPessoa() = ultimoLocutorPessoaValor
        /** Fase 2 (2C): margem da identificação no último disparo. */
        @JvmStatic fun ultimoLocutorMargem() = ultimoLocutorMargemValor
        /** Fase 2 (2D): caminho de escuta armado agora ("kws" ou "hibrido"). */
        @JvmStatic fun caminhoAtivo() = caminhoAtivoValor
        /** Fase 2 (2D): última grafia candidata aceita pelo detector híbrido. */
        @JvmStatic fun ultimoCandidatoHibrido() = ultimoCandidatoValor
        /** Fase 2 (2D): tempo de decisão do último candidato híbrido (ms). */
        @JvmStatic fun ultimaDecisaoMs() = ultimaDecisaoMsValor
        /** Fase 2 (2D): aviso de ausência/falha do caminho híbrido. */
        @JvmStatic fun avisoHibrido() = avisoHibridoValor
        /** Fase 3: último resultado do DetectorHibrido (acordar/ignorar/confirmar com ASR). */
        @JvmStatic fun ultimoResultadoDetector() = ultimoResultadoDetectorValor

        /** Fase 2 (2E): motor de transcrição do comando. Padrão: Android offline. */
        @JvmStatic fun motorEscutaDe(context: Context): String {
            val valor = context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
                .getString(CHAVE_MOTOR_ESCUTA, MOTOR_ANDROID_OFFLINE) ?: MOTOR_ANDROID_OFFLINE
            return if (valor == MOTOR_LOCAL || valor == MOTOR_NUVEM) valor else MOTOR_ANDROID_OFFLINE
        }

        /** Pacote offline pt-BR do Android disponível neste aparelho? */
        @JvmStatic fun offlineDisponivel(context: Context): Boolean = try {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                android.speech.SpeechRecognizer.isOnDeviceRecognitionAvailable(context)
        } catch (_: Exception) {
            false
        }

        /** Motivo explícito quando o pacote offline do Android não existe. */
        @JvmStatic fun offlineMotivo(context: Context): String =
            if (offlineDisponivel(context)) "" else "pacote offline pt-BR ausente"

        /** Modelo local (Whisper no APK) disponível e com SHA-256 conferido. */
        @JvmStatic fun localDisponivel(context: Context): Boolean =
            JarvisAsrLocal(context).disponivel()

        /** Motivo explícito quando o modelo local falta ou está corrompido. */
        @JvmStatic fun localMotivo(context: Context): String =
            if (localDisponivel(context)) "" else JarvisAsrLocal(context).motivoIndisponivel()

        /** Aviso de envio do áudio à nuvem aceito no app? */
        @JvmStatic fun nuvemAceita(context: Context): Boolean = try {
            context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
                .getString("flutter.jarvis.escuta.nuvem.aceita", "") == "aceito"
        } catch (_: Exception) {
            false
        }

        /** Caminho explícito da nuvem (Groq) disponível: exige o aviso aceito. */
        @JvmStatic fun nuvemDisponivel(context: Context): Boolean =
            nuvemAceita(context)

        /** Motivo explícito quando a nuvem não pode rodar. */
        @JvmStatic fun nuvemMotivo(context: Context): String =
            if (nuvemAceita(context)) "" else MOTIVO_NUVEM_NAO_ACEITO

        /** Modo da escuta híbrida: "desligado" (padrão), "ultron" ou "sempre". */
        @JvmStatic fun escutaHibridaDe(context: Context): String {
            val valor = context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
                .getString(CHAVE_ESCUTA_HIBRIDA, "desligado") ?: "desligado"
            return if (valor == "ultron" || valor == "sempre") valor else "desligado"
        }

        /** O caminho híbrido vale para o modo em vigor? Padrão: não. */
        @JvmStatic fun usaEscutaHibrida(context: Context): Boolean {
            val modo = escutaHibridaDe(context)
            if (modo == "sempre") return true
            return modo == "ultron" && modoAtual(context) == "ultron"
        }

        /** Sensibilidade da palavra de ativação guardada no aparelho (0–100). */
        @JvmStatic fun sensibilidadeDe(context: Context): Int {
            val valor = context.getSharedPreferences(PREFS_ATIVACAO, Context.MODE_PRIVATE)
                .getInt(CHAVE_SENSIBILIDADE, SENSIBILIDADE_PADRAO)
            return valor.coerceIn(SENSIBILIDADE_MINIMA, SENSIBILIDADE_MAXIMA)
        }

        /**
         * Linhas tokenizadas das frases escolhidas na tela.
         * Vazio significa “usar o conjunto empacotado no APK”.
         */
        @JvmStatic fun linhasHotwordDe(context: Context): String =
            context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
                .getString(CHAVE_HOTWORD_LINHAS, "") ?: ""

        /** Modo em vigor: "ultron" ou "jarvis". */
        @JvmStatic fun modoAtual(context: Context): String =
            context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
                .getString(CHAVE_PERSONA, "jarvis") ?: "jarvis"

        /** Linhas do conjunto do ULTRON; vazio quando ainda não foram gravadas. */
        @JvmStatic fun linhasUltronDe(context: Context): String =
            context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
                .getString(CHAVE_HOTWORD_LINHAS_ULTRON, "") ?: ""

        /**
         * Linhas armadas agora. Um conjunto por vez: no ULTRON, o dele; sem
         * conjunto próprio gravado, o do JARVIS (melhor ouvir do que ficar
         * surdo — o relatório diz que o conjunto falta).
         */
        @JvmStatic fun linhasDoModo(context: Context): String {
            if (modoAtual(context) != "ultron") return linhasJarvisArmadas(context)
            val doUltron = linhasUltronDe(context).ifBlank {
                linhasEmpacotadas(context, "keywords_ultron.txt")
            }
            return if (doUltron.isNotBlank()) doUltron else linhasJarvisArmadas(context)
        }

        /**
         * Conjunto do JARVIS: o gravado na tela ou, sem gravação, o arquivo
         * empacotado no APK (`assets/hotwords/keywords_jarvis.txt`).
         */
        @JvmStatic fun linhasJarvisArmadas(context: Context): String {
            val gravadas = linhasHotwordDe(context)
            if (gravadas.isNotBlank()) return gravadas
            return linhasEmpacotadas(context, "keywords_jarvis.txt")
        }

        /**
         * Lê um arquivo empacotado, sem comentários e sem linha vazia.
         *
         * O Flutter põe os assets em `flutter_assets`. Falha de leitura devolve
         * vazio; com o modo mandando linhas e nenhuma gravável, o motor recusa
         * iniciar em vez de cair em silêncio no `keywords.txt` de fábrica.
         */
        @JvmStatic fun linhasEmpacotadas(context: Context, nome: String): String {
            return try {
                context.assets.open("flutter_assets/assets/hotwords/$nome")
                    .bufferedReader().use { leitor ->
                        leitor.readLines()
                            .map { it.trim().replace(Regex("\\s+"), " ") }
                            .filter { it.isNotEmpty() && !it.startsWith("#") }
                            .distinct()
                            .take(16)
                            .joinToString("\n")
                    }
            } catch (_: Exception) {
                ""
            }
        }

        /** Normaliza palavra ouvida ou linha tokenizada: sem acento, maiúsculas, só letras. */
        private fun normalizarHotword(texto: String): String {
            val semAcento = java.text.Normalizer.normalize(texto.trim(), java.text.Normalizer.Form.NFD)
                .replace(Regex("\\p{M}+"), "")
            return semAcento.uppercase().replace("▁", "").filter { it in 'A'..'Z' }
        }

        /** Diferença de edição até 1 (troca, falta ou sobra de uma letra). */
        private fun distanciaAteUm(a: String, b: String): Boolean {
            if (kotlin.math.abs(a.length - b.length) > 1) return false
            if (a.length == b.length) {
                var diferencas = 0
                for (i in a.indices) {
                    if (a[i] != b[i] && ++diferencas > 1) return false
                }
                return diferencas == 1
            }
            val curto = if (a.length < b.length) a else b
            val longo = if (a.length < b.length) b else a
            var i = 0
            var j = 0
            var pulou = false
            while (i < curto.length && j < longo.length) {
                if (curto[i] == longo[j]) { i++; j++; continue }
                if (pulou) return false
                pulou = true
                j++
            }
            return true
        }

        /**
         * A palavra ouvida pertence ao conjunto armado? (guarda cruzada)
         *
         * Aceita a linha exata e, para alvos com 5 letras ou mais, distância de
         * edição até 1 ("UTRON" ≈ "ULTRON"), sem aproximar personas.
         */
        @JvmStatic fun aceitaNoModo(context: Context, keyword: String): Boolean {
            val chave = normalizarHotword(keyword)
            if (chave.isEmpty()) return false
            return linhasDoModo(context).split("\n").any { linha ->
                val alvo = normalizarHotword(linha)
                alvo.isNotEmpty() &&
                    (alvo == chave || (alvo.length >= 5 && distanciaAteUm(chave, alvo)))
            }
        }

        /**
         * O modo é ULTRON, mas não há conjunto próprio do ULTRON gravado nem
         * empacotado: o detector está ouvindo o conjunto do JARVIS.
         */
        @JvmStatic fun estaUsandoConjuntoDoJarvis(context: Context): Boolean {
            if (modoAtual(context) != "ultron") return false
            val doUltron = linhasUltronDe(context).ifBlank {
                linhasEmpacotadas(context, "keywords_ultron.txt")
            }
            return doUltron.isBlank()
        }

        /**
         * Sensibilidade efetiva do modo em vigor. O ULTRON exige mais confiança:
         * "Ultron" é palavra curta e confunde com "elétron", "altron". O ajuste
         * é negativo (sensibilidade menor = limiar de ativação maior).
         */
        @JvmStatic fun sensibilidadeDoModo(context: Context): Int {
            val base = sensibilidadeDe(context)
            val extra = if (modoAtual(context) == "ultron") LIMIAR_EXTRA_ULTRON else 0
            return (base + extra).coerceIn(SENSIBILIDADE_MINIMA, SENSIBILIDADE_MAXIMA)
        }

        /**
         * Pontuação das palavras do modo em vigor (Fase 2, 2A): base da
         * sensibilidade + boosting do ULTRON, com teto. O limiar não muda.
         */
        @JvmStatic fun pontuacaoDoModo(context: Context): Float {
            val base = JarvisKwsEngine.pontuacaoPalavra(sensibilidadeDoModo(context))
            val extra = if (modoAtual(context) == "ultron") BOOSTING_EXTRA_ULTRON else 0f
            return (base + extra).coerceAtMost(PONTUACAO_MAXIMA)
        }

        /** Quantas frases o detector aceita agora (para o diagnóstico). */
        @JvmStatic fun quantasHotwordsDe(context: Context): Int =
            linhasDoModo(context).split("\n").count { it.trim().isNotEmpty() }

        /** A tela mudou as frases: reinicia o detector para valer já. */
        @JvmStatic fun aplicarHotword(context: Context) {
            if (!running) return
            val intent = Intent(context, KwsForegroundService::class.java).apply {
                action = ACTION_REINICIAR
            }
            try {
                ContextCompat.startForegroundService(context, intent)
            } catch (_: Exception) {
                // Se o Android recusar, o próximo start já usa as frases novas.
            }
        }

        /**
         * Guarda a sensibilidade e reinicia o detector para valer já.
         * Devolve o valor realmente gravado (já limitado a 0–100).
         */
        @JvmStatic fun definirSensibilidade(context: Context, valor: Int): Int {
            val seguro = valor.coerceIn(SENSIBILIDADE_MINIMA, SENSIBILIDADE_MAXIMA)
            context.getSharedPreferences(PREFS_ATIVACAO, Context.MODE_PRIVATE)
                .edit().putInt(CHAVE_SENSIBILIDADE, seguro).apply()
            if (running) {
                val intent = Intent(context, KwsForegroundService::class.java).apply {
                    action = ACTION_REINICIAR
                }
                try {
                    ContextCompat.startForegroundService(context, intent)
                } catch (_: Exception) {
                    // Se o Android recusar, o próximo start já usa o valor novo.
                }
            }
            return seguro
        }

        /**
         * Encerra o detector e **espera** o AudioRecord fechar de verdade.
         *
         * Antes bastava pedir a pausa por Intent: o pedido era assíncrono e o
         * reconhecedor abria o microfone enquanto o detector ainda gravava. Dois
         * AudioRecord ao mesmo tempo devolvem silêncio, e o Android responde
         * "não entendi"/ERROR_AUDIO mesmo com a fala clara. Agora quem vai ouvir o
         * comando espera a confirmação de que o microfone ficou livre.
         *
         * Pode ser chamado de qualquer thread e mais de uma vez: o encerramento é
         * idempotente e a espera é limitada por [esperaMs].
         *
         * @return true quando o microfone ficou livre dentro do prazo.
         */
        @JvmStatic fun liberarMicrofone(esperaMs: Long = LIBERAR_MICROFONE_MS): Boolean {
            listening = false
            val motor = motorAtual ?: return true
            return motor.pararEAguardar(esperaMs)
        }

        /** Pede ao serviço que solte o microfone antes de ouvir o comando. */
        @JvmStatic fun pausarMotor(context: Context) {
            val intent = Intent(context, KwsForegroundService::class.java).apply {
                action = ACTION_PAUSE
            }
            try {
                ContextCompat.startForegroundService(context, intent)
            } catch (_: Exception) {
                // Se o Android recusar, o reconhecedor ainda tenta abrir o microfone.
            }
        }

        /** Volta a ouvir a palavra de ativação depois que o comando terminou. */
        @JvmStatic fun rearm(context: Context) {
            if (!running) return
            val intent = Intent(context, KwsForegroundService::class.java).apply {
                action = ACTION_REARM
            }
            try {
                ContextCompat.startForegroundService(context, intent)
            } catch (_: Exception) {
                // Se o Android recusar o serviço, a próxima abertura do app rearma.
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var motor: MotorDeEscuta? = null
    /** Fase 2 (2D): híbrido falhou nesta sessão; rearma direto no KWS. */
    @Volatile private var hibridoEmFalha = false
    private var testStop: Runnable? = null
    private var rearmeForcado: Runnable? = null
    private var voz: JarvisVoz? = null
    private var escuta: JarvisEscutaFundo? = null
    private var comandoEmAndamento = false
    private var tentativasFundo = 0

    /** Toque aguardando “confirmar”; nulo quando não há nada pendente. */
    private var telaPendente: JarvisTelaVoz.Pedido.Tocar? = null
    private var pedidoTelaPendente = ""
    private var falhasMotor = 0
    private var ultimaDeteccao = 0L
    private var vigia: Runnable? = null
    private var reciclagemAgendada: Runnable? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        voz = JarvisVoz(applicationContext)
        // A mesma voz toca o MP3 do Fish Audio quando o motor sem tela responde.
        JarvisPonteIa.usarVoz(voz)
        val notification = buildNotification("Preparando detector acústico local…")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        running = true
        iniciarVigia()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Sensibilidade nova na tela: solta o motor atual e religa com o limiar novo.
        if (intent?.action == ACTION_REINICIAR) {
            cancelarRearme()
            hibridoEmFalha = false
            val motor = this.motor
            this.motor = null
            Thread {
                motor?.pararEAguardar(LIBERAR_MICROFONE_MS)
                handler.post {
                    if (running && !comandoAtivo && !comandoEmAndamento) iniciarMotor(0)
                }
            }.start()
            return START_STICKY
        }
        if (intent?.action == ACTION_REARM) {
            cancelarRearme()
            if (motor?.isRunning() != true) iniciarMotor(0)
            return START_STICKY
        }
        // Comando por voz a caminho: solta o microfone e fica quieto até o rearme.
        if (intent?.action == ACTION_PAUSE) {
            cancelarRearme()
            cancelarReciclagem()
            testStop?.let(handler::removeCallbacks)
            testStop = null
            motor = null
            listening = false
            // Encerra fora da thread principal: a tela não pode ficar travada
            // esperando o AudioRecord fechar.
            Thread { liberarMicrofone(LIBERAR_MICROFONE_MS) }.start()
            updateNotification("Microfone liberado para o seu comando")
            return START_STICKY
        }
        // Celular virado para baixo: para a fala e devolve o microfone ao detector.
        if (intent?.action == ACTION_CALAR) {
            cancelarRearme()
            comandoEmAndamento = false
            tentativasFundo = 0
            escuta?.cancelar()
            escuta = null
            voz?.parar()
            updateNotification("Calado pelo gesto do aparelho")
            scheduleRearme(700L)
            return START_STICKY
        }
        if (intent?.action != ACTION_START) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        val testSeconds = intent.getIntExtra(EXTRA_TEST_SECONDS, 0).coerceIn(0, 60)
        cancelarRearme()

        // Um pedido "Ativar" recebido durante o teste deve transformar a sessão
        // temporária em escuta contínua, não ser ignorado e deixar o timer desligá-la.
        if (motor?.isRunning() == true) {
            testStop?.let(handler::removeCallbacks)
            testStop = null
            if (testSeconds > 0) scheduleTestStop(testSeconds)
            else updateNotification("Ouvindo palavra de ativação localmente")
            return START_STICKY
        }

        iniciarMotor(testSeconds)
        return START_STICKY
    }

    private fun iniciarMotor(testSeconds: Int) {
        // O comando tem prioridade: religar o detector agora roubaria o microfone.
        if (comandoAtivo || comandoEmAndamento) {
            scheduleRearme(1_200)
            return
        }
        testStop?.let(handler::removeCallbacks)
        testStop = null
        error = ""
        listening = false
        motor?.pararEAguardar(LIBERAR_MICROFONE_MS)
        motor = null
        val hibridoPedido = usaEscutaHibrida(applicationContext) && !hibridoEmFalha
        if (hibridoPedido) {
            val ponte = PonteHibrida()
            val detector = JarvisDetectorHibrido(
                applicationContext,
                object : JarvisDetectorHibrido.Listener {
                    override fun onCandidato(texto: String, grafia: String) {
                        ultimoCandidatoValor = grafia
                        ultimoCandidatoGrafiaValor = grafia
                        ultimaDecisaoMsValor = JarvisDetectorHibrido.ultimaDecisaoMs
                        handler.post { tratarCandidatoHibrido(grafia, ponte) }
                    }

                    override fun onRejeitado(motivo: String) {
                        handler.post {
                            listening = false
                            motor = null
                            recusasLocutorValor++
                            JarvisLocutor.ultimoResultado = ponte.resultadoLocutor
                            ultimoLocutorValor = ponte.resultadoLocutor.name.lowercase()
                            updateNotification(
                                "Disparo rejeitado pelo locutor (" +
                                    ponte.resultadoLocutor.name.lowercase() +
                                    "); ouvindo de novo"
                            )
                            MainActivity.emitEvent(
                                mapOf(
                                    "type" to "locutor_rejeitado",
                                    "message" to ponte.resultadoLocutor.name.lowercase(),
                                )
                            )
                            scheduleRearme(400L)
                        }
                    }

                    override fun onEstado(estado: String) {
                        handler.post {
                            listening = estado.startsWith("KWS local ativo") ||
                                estado.startsWith("Híbrido do ULTRON ativo")
                            if (listening) falhasMotor = 0
                            val texto = if (listening) {
                                "Escuta híbrida do ULTRON ativa (portão + ASR local)"
                            } else {
                                estado
                            }
                            updateNotification(texto)
                        }
                    }

                    override fun onErro(mensagem: String) {
                        handler.post { falharHibrido(mensagem) }
                    }

                    override fun onReciclar(motivo: String) {
                        handler.post {
                            listening = false
                            motor = null
                            iniciarReciclagem("híbrido: $motivo")
                        }
                    }
                },
                locutor = { pcm, taxa ->
                    val loc = JarvisLocutor(applicationContext)
                    val ligado = JarvisLocutor.ligadoDe(applicationContext) && loc.temPerfil()
                    val resultado = if (ligado) loc.verificar(pcm, taxa) else ResultadoLocutor.DESLIGADO
                    ponte.resultadoLocutor = resultado
                    val aceita = !ligado || resultado == ResultadoLocutor.COMPATIVEL
                    if (aceita && ligado) {
                        ponte.identificacao = loc.identificarPessoaNoDisparo(pcm, taxa)
                    }
                    aceita
                },
            )
            if (detector.disponivel()) {
                caminhoAtivoValor = "hibrido"
                avisoHibridoValor = ""
                motor = detector
                motorAtual = detector
                inicioMotor = SystemClock.uptimeMillis()
                agendarReciclagem()
                detector.start()
                if (testSeconds > 0) scheduleTestStop(testSeconds)
                return
            }
            // Sem modelo/falha: cai para o KWS com aviso, nunca fica surdo.
            avisoHibridoValor = detector.motivoIndisponivel().ifEmpty {
                "Escuta híbrida indisponível neste aparelho; usando o KWS."
            }
            caminhoAtivoValor = "kws"
            updateNotification("Escuta híbrida indisponível: $avisoHibridoValor · usando o KWS")
        } else {
            caminhoAtivoValor = "kws"
            if (!usaEscutaHibrida(applicationContext)) avisoHibridoValor = ""
        }
        val sensibilidade = sensibilidadeDoModo(applicationContext)
        // Fase 7: a entrada de áudio escolhida na tela vale para a próxima captura.
        JarvisKwsEngine.preferirEntrada(JarvisEntradaAudio.preferencia(applicationContext))
        motor = MotorKws(JarvisKwsEngine(
            applicationContext,
            object : JarvisKwsEngine.Listener {
                override fun onDetected(keyword: String) {
                    // Conjunto trocado e o motor ainda com o antigo: o disparo
                    // cruzado não acorda o assistente errado.
                    if (!aceitaNoModo(applicationContext, keyword)) return
                    // Fase 2 (2B): com o locutor ligado e perfil cadastrado,
                    // verifica o trecho (pré-roll + detecção) ANTES do tom e do
                    // acordar. Diferente/inconclusivo não toca tom nem acorda.
                    val locutorLigado =
                        JarvisLocutor.ligadoDe(applicationContext) &&
                            JarvisLocutor(applicationContext).temPerfil()
                    val trechoLocutor = if (locutorLigado) {
                        JarvisKwsEngine.trechoParaLocutor()
                    } else {
                        null
                    }
                    // A inferência do locutor roda fora da thread principal.
                    val resultadoLocutor =
                        if (locutorLigado && trechoLocutor != null) {
                            JarvisLocutor(applicationContext)
                                .verificar(trechoLocutor, JarvisKwsEngine.SAMPLE_RATE)
                        } else {
                            ResultadoLocutor.DESLIGADO
                        }
                    // Fase 2 (2C): identifica quem falou entre os perfis de
                    // pessoas, também fora da thread principal. Só com o
                    // locutor ligado, disparo compatível e "identificar
                    // pessoas" ligado no aparelho.
                    val identificacaoPessoa =
                        if (locutorLigado &&
                            resultadoLocutor == ResultadoLocutor.COMPATIVEL &&
                            trechoLocutor != null
                        ) {
                            JarvisLocutor(applicationContext)
                                .identificarPessoaNoDisparo(
                                    trechoLocutor,
                                    JarvisKwsEngine.SAMPLE_RATE,
                                )
                        } else {
                            emptyMap<String, Any>()
                        }
                    handler.post {
                        if (locutorLigado) {
                            JarvisLocutor.ultimoResultado = resultadoLocutor
                            ultimoLocutorValor = resultadoLocutor.name.lowercase()
                            if (resultadoLocutor != ResultadoLocutor.COMPATIVEL) {
                                recusasLocutorValor++
                                listening = false
                                motor = null
                                updateNotification(
                                    "Disparo rejeitado pelo locutor (" +
                                        resultadoLocutor.name.lowercase() +
                                        "); ouvindo de novo"
                                )
                                MainActivity.emitEvent(
                                    mapOf(
                                        "type" to "locutor_rejeitado",
                                        "message" to resultadoLocutor.name.lowercase(),
                                    )
                                )
                                scheduleRearme(400L)
                                return@post
                            }
                        }
                        // Fase 2 (2C): guarda quem falou só quando o disparo
                        // passou pelo locutor e a identificação foi informada.
                        if (locutorLigado &&
                            identificacaoPessoa["informado"] == true
                        ) {
                            ultimoLocutorPessoaValor =
                                "${identificacaoPessoa["pessoa"] ?: ""}".trim()
                            ultimoLocutorMargemValor =
                                (identificacaoPessoa["margem"] as? Number)
                                    ?.toDouble() ?: 0.0
                        } else {
                            ultimoLocutorPessoaValor = ""
                            ultimoLocutorMargemValor = 0.0
                        }
                        // Fase 6: confirmação distinta por conjunto — dois bipes no
                        // JARVIS, um alerta curto no ULTRON.
                        tocarConfirmacao()
                        listening = false
                        // Disparo aceito zera a contagem de falhas do motor.
                        falhasMotor = 0
                        ultimaDeteccao = SystemClock.uptimeMillis()
                        // Solta o AudioRecord fora da thread principal e só abre o
                        // ouvinte depois de confirmar que o microfone está livre.
                        val motor = this@KwsForegroundService.motor
                        this@KwsForegroundService.motor = null
                        Thread {
                            val livre = motor?.pararEAguardar(LIBERAR_MICROFONE_MS) ?: true
                            val espera =
                                if (livre) ESPERA_MICROFONE_MS else ESPERA_MICROFONE_LONGO_MS
                            handler.postDelayed({
                                MainActivity.emitWake(keyword)
                                // Segundo plano de verdade: o comando é ouvido e
                                // executado aqui, sem abrir a tela. Com a tela aberta a
                                // rota é sempre a conversa, mesmo sem a autorização de
                                // "Exibir sobre outros apps" — era isso que fazia o
                                // JARVIS responder "estou em segundo plano" ao ser
                                // chamado pelo app.
                                if (!MainActivity.estaVisivel() &&
                                    (JarvisFundo.modoSemTela(applicationContext) ||
                                        !JarvisFundo.podeAbrirApps(applicationContext))
                                ) {
                                    iniciarComandoEmSegundoPlano(keyword)
                                    return@postDelayed
                                }
                                updateNotification("Palavra detectada · ouvindo sua fala")
                                // Reabre o app em primeiro plano para o reconhecimento
                                // do comando. O serviço segue vivo e volta a ouvir.
                                val launch = packageManager.getLaunchIntentForPackage(packageName)
                                launch?.addFlags(
                                    Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                                )
                                launch?.putExtra("jarvis_wake_keyword", keyword)
                                if (launch != null) startActivity(launch)
                                // Se o reconhecedor não devolver resultado, o detector
                                // não fica desligado para sempre.
                                scheduleRearme(REARM_DELAY_MS)
                            }, espera)
                        }.start()
                    }
                }

                override fun onError(message: String) {
                    handler.post {
                        listening = false
                        error = message
                        motor = null
                        falhasMotor++
                        // Uma falha passageira do motor não pode deixar o JARVIS
                        // surdo até o app ser aberto de novo: tenta religar sozinho.
                        if (falhasMotor <= MAX_TENTATIVAS_FALHA &&
                            !comandoAtivo && !comandoEmAndamento
                        ) {
                            updateNotification(
                                "Detector caiu: $message · religando " +
                                    "($falhasMotor/$MAX_TENTATIVAS_FALHA)"
                            )
                            scheduleRearme(atrasoFalha(falhasMotor))
                            return@post
                        }
                        updateNotification("Detector parado: falha")
                        stopSelf()
                    }
                }

                override fun onState(state: String) {
                    handler.post {
                        listening = state.startsWith("KWS local ativo")
                        // Motor de pé: a contagem de falhas recomeça.
                        if (listening) falhasMotor = 0
                        val texto = when {
                            !listening -> state
                            estaUsandoConjuntoDoJarvis(applicationContext) ->
                                "Modo ULTRON sem conjunto próprio: ouvindo o conjunto do JARVIS"
                            else -> "Ouvindo palavra de ativação localmente"
                        }
                        updateNotification(texto)
                    }
                }

                /** Fase 2 (2A): reciclagem limpa pedida pelo laço do motor. */
                override fun onRecycle(motivo: String) {
                    handler.post {
                        listening = false
                        motor = null
                        iniciarReciclagem(motivo)
                    }
                }
            },
            sensibilidade,
            "",
            linhasDoModo(applicationContext),
            pontuacaoDoModo(applicationContext)
        ))
        motorAtual = motor
        inicioMotor = SystemClock.uptimeMillis()
        agendarReciclagem()
        motor?.start()
        if (testSeconds > 0) scheduleTestStop(testSeconds)
    }

    /**
     * Fase 2 (2A): reciclagem preventiva do detector a cada 10 min.
     *
     * Reinicia o motor sem contar como falha. Nunca tira o microfone de um
     * comando em andamento: nesse caso o pedido é reagendado.
     */
    private fun agendarReciclagem(atrasoMs: Long = JarvisKwsEngine.VIDA_MAX_MS) {
        reciclagemAgendada?.let(handler::removeCallbacks)
        val tarefa = Runnable {
            reciclagemAgendada = null
            if (!running) return@Runnable
            if (comandoAtivo || comandoEmAndamento) {
                agendarReciclagem(15_000L)
                return@Runnable
            }
            if (motor?.isRunning() != true) {
                agendarReciclagem(15_000L)
                return@Runnable
            }
            reciclarMotor("tempo")
        }
        reciclagemAgendada = tarefa
        handler.postDelayed(tarefa, atrasoMs)
    }

    private fun cancelarReciclagem() {
        reciclagemAgendada?.let(handler::removeCallbacks)
        reciclagemAgendada = null
    }

    /** Reciclagem pedida pelo laço do motor (vida máxima ou falhas seguidas). */
    private fun iniciarReciclagem(motivo: String) {
        if (!running) return
        if (comandoAtivo || comandoEmAndamento) {
            agendarReciclagem(2_000L)
            return
        }
        reciclarMotor(motivo)
    }

    /** Fecha o motor atual e religa um novo, contando a reciclagem limpa. */
    private fun reciclarMotor(motivo: String) {
        if (!running) return
        if (comandoAtivo || comandoEmAndamento) {
            agendarReciclagem(2_000L)
            return
        }
        val motor = this.motor
        this.motor = null
        listening = false
        reciclagens++
        ultimaReciclagem = SystemClock.uptimeMillis()
        updateNotification("Reciclando detector acústico local… ($motivo)")
        Thread {
            motor?.pararEAguardar(LIBERAR_MICROFONE_MS)
            handler.post {
                if (running && !comandoAtivo && !comandoEmAndamento) iniciarMotor(0)
            }
        }.start()
    }

    /**
     * Falha do caminho híbrido (2D): avisa, cai para o KWS e nunca fica surdo.
     */
    private fun falharHibrido(mensagem: String) {
        listening = false
        motor = null
        error = mensagem
        avisoHibridoValor = mensagem
        caminhoAtivoValor = "kws"
        hibridoEmFalha = true
        updateNotification("Escuta híbrida falhou: $mensagem · religando com o KWS")
        falhasMotor++
        if (falhasMotor <= MAX_TENTATIVAS_FALHA && !comandoAtivo && !comandoEmAndamento) {
            scheduleRearme(atrasoFalha(falhasMotor))
            return
        }
        updateNotification("Detector parado: falha")
        stopSelf()
    }

    /**
     * Candidato vindo do detector híbrido (2D): o detector já passou pelo
     * portão, pelo ASR, pelas grafias e pelo locutor. Aqui segue o mesmo
     * fluxo de confirmação e acordar do KWS, sem tocar em áudio da rede.
     */
    private fun tratarCandidatoHibrido(keyword: String, ponte: PonteHibrida) {
        if (!running) return
        // Fase 3: combinação KWS + ASR (DetectorHibrido) decide se acorda.
        val decisao = DetectorHibrido.combinar(1.0, keyword)
        ultimoResultadoDetectorValor = DetectorHibrido.resumo(decisao)
        if (decisao != ResultadoDetector.ACORDAR) {
            listening = false
            motor = null
            updateNotification("Candidato híbrido ignorado pelo detector")
            scheduleRearme(400L)
            return
        }
        val locutorLigado = ponte.resultadoLocutor != ResultadoLocutor.DESLIGADO
        if (locutorLigado) {
            JarvisLocutor.ultimoResultado = ponte.resultadoLocutor
            ultimoLocutorValor = ponte.resultadoLocutor.name.lowercase()
            if (ponte.resultadoLocutor != ResultadoLocutor.COMPATIVEL) {
                recusasLocutorValor++
                listening = false
                motor = null
                updateNotification(
                    "Disparo rejeitado pelo locutor (" +
                        ponte.resultadoLocutor.name.lowercase() +
                        "); ouvindo de novo"
                )
                MainActivity.emitEvent(
                    mapOf(
                        "type" to "locutor_rejeitado",
                        "message" to ponte.resultadoLocutor.name.lowercase(),
                    )
                )
                scheduleRearme(400L)
                return
            }
        }
        if (locutorLigado && ponte.identificacao["informado"] == true) {
            ultimoLocutorPessoaValor = "${ponte.identificacao["pessoa"] ?: ""}".trim()
            ultimoLocutorMargemValor =
                (ponte.identificacao["margem"] as? Number)?.toDouble() ?: 0.0
        } else {
            ultimoLocutorPessoaValor = ""
            ultimoLocutorMargemValor = 0.0
        }
        tocarConfirmacao()
        listening = false
        falhasMotor = 0
        ultimaDeteccao = SystemClock.uptimeMillis()
        val motorDisparo = motor
        motor = null
        Thread {
            val livre = motorDisparo?.pararEAguardar(LIBERAR_MICROFONE_MS) ?: true
            val espera = if (livre) ESPERA_MICROFONE_MS else ESPERA_MICROFONE_LONGO_MS
            handler.postDelayed({
                MainActivity.emitWake(keyword)
                if (!MainActivity.estaVisivel() &&
                    (JarvisFundo.modoSemTela(applicationContext) ||
                        !JarvisFundo.podeAbrirApps(applicationContext))
                ) {
                    iniciarComandoEmSegundoPlano(keyword)
                    return@postDelayed
                }
                updateNotification("Palavra detectada · ouvindo sua fala")
                val launch = packageManager.getLaunchIntentForPackage(packageName)
                launch?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                launch?.putExtra("jarvis_wake_keyword", keyword)
                if (launch != null) startActivity(launch)
                scheduleRearme(REARM_DELAY_MS)
            }, espera)
        }.start()
    }

    /**
     * Toca a confirmação do modo em vigor.
     *
     * O ToneGenerator não aceita frequência livre: o serviço usa dois bipes
     * (`TONE_PROP_BEEP`) no JARVIS e um alerta curto
     * (`TONE_CDMA_ABBR_ALERT`) no ULTRON. O desenho é o mesmo de
     * `core/confirmacao_ativacao.dart`; se falhar, a escuta continua — som é
     * aviso, não pré-requisito.
     */
    private fun tocarConfirmacao() {
        try {
            val tom = tomDeConfirmacao ?: ToneGenerator(AudioManager.STREAM_MUSIC, 80)
                .also { tomDeConfirmacao = it }
            if (modoAtual(applicationContext) == "ultron") {
                tom.startTone(ToneGenerator.TONE_CDMA_ABBR_ALERT, 110)
            } else {
                tom.startTone(ToneGenerator.TONE_PROP_BEEP, 70)
                handler.postDelayed({
                    try {
                        tom.startTone(ToneGenerator.TONE_PROP_BEEP, 70)
                    } catch (_: Exception) {
                        // Sem tom: a escuta segue.
                    }
                }, 150L)
            }
        } catch (_: Exception) {
            // Aparelho sem ToneGenerator: a confirmação fica muda, a escuta não.
        }
    }

    /**
     * Palavra ouvida com o app fechado: mostra que está ativo, escuta a fala,
     * executa o que é permitido e responde falando. Pergunta livre vai para o
     * provedor de IA já configurado; o áudio continua no aparelho até aqui.
     */
    private fun iniciarComandoEmSegundoPlano(palavra: String) {
        if (comandoEmAndamento) {
            scheduleRearme(1_500)
            return
        }
        comandoEmAndamento = true
        tentativasFundo = 0
        // Com a voz externa ligada, o motor sobe enquanto você fala: a resposta
        // já sai pelo Fish Audio, sem depender de o app estar aberto.
        JarvisPonteIa.preparar(applicationContext)
        ouvirComandoFundo()
    }

    /**
     * Abre o reconhecedor offline para o comando com o app fechado. Na primeira
     * falha que vale repetir (silêncio, “não entendi”, microfone ocupado) tenta mais
     * uma vez antes de desistir — o usuário não precisa chamar de novo.
     */
    private fun ouvirComandoFundo() {
        updateNotification(JarvisTextosDoModo.ouvindo(this))
        avisarAtivo(
            JarvisTextosDoModo.tituloAtivo(this),
            JarvisTextosDoModo.pedido(this)
        )
        escuta?.cancelar()
        val escutaComando = JarvisEscutaFundo(applicationContext)
        escuta = escutaComando
        if (!escutaComando.disponivel()) {
            finalizarComando(escutaComando.motivoIndisponivel())
            return
        }
        val iniciou = escutaComando.ouvir(object : JarvisEscutaFundo.Listener {
            override fun onStatus(mensagem: String) {
                updateNotification(mensagem)
                avisarAtivo(JarvisTextosDoModo.tituloAtivo(this@KwsForegroundService), mensagem)
            }

            override fun onTexto(texto: String) {
                // Resposta de um toque pendente vem antes de qualquer outro comando.
                val aguardando = telaPendente
                if (aguardando != null) {
                    telaPendente = null
                    val pedidoOriginal = pedidoTelaPendente.ifEmpty { texto }
                    pedidoTelaPendente = ""
                    when (JarvisTelaVoz.confirmar(texto)) {
                        true -> {
                            escuta?.cancelar()
                            escuta = null
                            executarTela(aguardando, pedidoOriginal)
                        }
                        false -> finalizarComando("Cancelado. Nada foi tocado na tela.")
                        null -> finalizarComando(
                            "Não entendi a confirmação. Nada foi tocado na tela."
                        )
                    }
                    return
                }
                // Apelido de contato: “o apelido do Murilo é Murilin”.
                // Não usa provedor nem abre app; quem grava é a agenda.
                val apelido = JarvisApelidos.interpretar(texto)
                if (apelido != null) {
                    escuta?.cancelar()
                    escuta = null
                    executarApelido(apelido, texto)
                    return
                }
                // Mapa da voz: “quais telas você abre?” é do próprio app.
                if (JarvisMapaVoz.pergunta(texto)) {
                    escuta?.cancelar()
                    escuta = null
                    finalizarComando(JarvisMapaVoz.responder())
                    return
                }
                // Comando de tela tem prioridade sobre a pergunta livre.
                val pedidoTela = JarvisTelaVoz.interpretar(texto)
                if (pedidoTela != null) {
                    escuta?.cancelar()
                    escuta = null
                    atenderPedidoDeTela(pedidoTela, texto)
                    return
                }
                // Palco: “mostra fotos de…”, “me mostra um vídeo sobre…” e
                // “traz as últimas notícias de…” abrem o app já pesquisando.
                val palco = JarvisPalco.interpretar(texto)
                if (palco != null) {
                    escuta?.cancelar()
                    escuta = null
                    abrirPalco(palco, texto)
                    return
                }
                // Tela do próprio JARVIS: “abre o modo visão”, “exibe o modo
                // palco”, “abre a memória”. Vem antes de abrir app para o
                // Android não procurar um aplicativo chamado “visão”.
                val telaJarvis = JarvisAbrirTela.interpretar(texto)
                if (telaJarvis != null) {
                    escuta?.cancelar()
                    escuta = null
                    abrirTelaJarvis(telaJarvis, texto)
                    return
                }
                // App de terceiro já na ação: “abre o WhatsApp na conversa da
                // Ana”, “abre o mapa até a Rua X”, “abre o YouTube e pesquisa
                // gatos”. Vem antes da pergunta livre para não gastar IA.
                val appComAcao = JarvisAbrirApp.interpretar(texto)
                if (appComAcao != null) {
                    escuta?.cancelar()
                    escuta = null
                    abrirAppComAcao(appComAcao, texto)
                    return
                }
                val comando = JarvisFundo.interpretar(texto)
                // Pergunta livre (“que horas são”, “quem descobriu o Brasil”):
                // hora e data são respondidas no aparelho; o resto vai para o
                // provedor de IA já configurado, pela ponte com o Flutter.
                if (comando.tipo == JarvisFundo.Tipo.DESCONHECIDO) {
                    // Mensagem e ligação também valem com o app fechado: têm
                    // caminho próprio antes de gastar provedor de IA.
                    val mensagem = JarvisMensagens.interpretar(texto)
                    if (mensagem != null) {
                        escuta?.cancelar()
                        escuta = null
                        executarMensagem(mensagem, texto)
                        return
                    }
                    escuta?.cancelar()
                    escuta = null
                    responderPerguntaLivre(texto)
                    return
                }
                val resultado = JarvisFundo.executar(applicationContext, comando)
                // O histórico guarda o que foi ouvido, a ação e o resultado real.
                JarvisFundo.registrar(
                    applicationContext,
                    comando,
                    resultado,
                    origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                    pedido = texto,
                )
                finalizarComando(resultado.mensagem)
            }

            override fun onErro(mensagem: String) {
                finalizarComando(mensagem)
            }

            override fun onErroRepetivel(codigo: Int, mensagem: String) {
                if (tentativasFundo < 1 && comandoEmAndamento) {
                    tentativasFundo++
                    // Sem falar junto: a resposta do alto-falante seria ouvida pelo
                    // próprio microfone e viraria comando.
                    updateNotification(JarvisTextosDoModo.naoEntendi(this@KwsForegroundService))
                    avisarAtivo(
                        JarvisTextosDoModo.tituloAtivo(this@KwsForegroundService),
                        JarvisTextosDoModo.naoEntendi(this@KwsForegroundService)
                    )
                    handler.postDelayed({
                        if (comandoEmAndamento) ouvirComandoFundo()
                    }, 900L)
                } else {
                    finalizarComando(mensagem)
                }
            }
        })
        if (!iniciou && comandoEmAndamento) {
            finalizarComando("Não consegui abrir o microfone para ouvir o comando.")
        }
    }

    /**
     * Comando de tela ouvido com o app fechado. Leitura e rolagem executam na
     * hora; toque só depois de uma confirmação falada.
     */
    private fun atenderPedidoDeTela(pedido: JarvisTelaVoz.Pedido, texto: String) {
        if (!JarvisTelaVoz.consentido(applicationContext)) {
            val recusa = "A automação de tela está desligada neste app. Abra o JARVIS, " +
                "ligue “Ler a tela e tocar por mim” e autorize o serviço em Configurações " +
                "de Acessibilidade."
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = "comando de tela sem consentimento",
                ok = false,
                mensagem = recusa,
            )
            finalizarComando(recusa)
            return
        }
        if (pedido is JarvisTelaVoz.Pedido.Tocar) {
            perguntarConfirmacaoTela(pedido, texto)
            return
        }
        executarTela(pedido, texto)
    }

    /**
     * Pergunta antes do toque e escuta a resposta. Sem “confirmar” dentro do
     * prazo, o toque é descartado — o microfone não fica esperando para sempre.
     */
    private fun perguntarConfirmacaoTela(
        pedido: JarvisTelaVoz.Pedido.Tocar,
        texto: String,
    ) {
        telaPendente = pedido
        pedidoTelaPendente = texto
        val pergunta = JarvisTelaVoz.confirmacaoPara(pedido)
        updateNotification("Confirmação: tocar em ${pedido.texto}?")
        avisarAtivo(
            JarvisTextosDoModo.tituloAtivo(this),
            JarvisTextosDoModo.confirmarToque(this)
        )
        // O microfone só abre quando a pergunta termina; ouvir junto faria o
        // próprio JARVIS se ativar com a própria voz.
        val falou = voz?.falar(pergunta) { ouvirConfirmacaoTela() } ?: false
        if (!falou) {
            handler.postDelayed(
                { if (telaPendente != null) ouvirConfirmacaoTela() },
                atrasoResposta(pergunta),
            )
        }
        handler.postDelayed({
            if (telaPendente === pedido) {
                telaPendente = null
                pedidoTelaPendente = ""
                finalizarComando("Ninguém confirmou o toque. Nada foi tocado na tela.")
            }
        }, PRAZO_CONFIRMACAO_MS)
    }

    private fun ouvirConfirmacaoTela() {
        if (telaPendente == null || !comandoEmAndamento) return
        ouvirComandoFundo()
    }

    /** Executa fora da thread principal: percorrer a árvore da tela custa tempo. */
    private fun executarTela(pedido: JarvisTelaVoz.Pedido, texto: String) {
        // Fase 2 (2B): ação de risco já confirmada no fundo exige que o
        // último disparo tenha passado pelo locutor quando há perfil ligado.
        if (!JarvisLocutor(applicationContext).permiteAcaoDeRisco()) {
            val recusa = "Não reconheci sua voz para essa ação."
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = "ação de risco recusada pelo locutor",
                ok = false,
                mensagem = recusa,
            )
            finalizarComando(recusa)
            return
        }
        updateNotification("Executando na tela…")
        avisarAtivo(
            JarvisTextosDoModo.tituloAtivo(this),
            JarvisTextosDoModo.agindoNaTela(this)
        )
        Thread {
            val resposta = JarvisTelaVoz.executar(pedido)
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = resposta.acao,
                ok = resposta.ok,
                mensagem = resposta.mensagem,
            )
            handler.post { finalizarComando(resposta.mensagem) }
        }.start()
    }

    /**
     * Abre o app no modo palco, com o pedido já reconhecido.
     *
     * Abrir atividade a partir do segundo plano depende de “Exibir sobre outros
     * apps”; sem isso o Android bloqueia e o JARVIS diz o que falta, em vez de
     * afirmar que abriu. O histórico registra o pedido e o resultado real.
     */
    private fun abrirPalco(pedido: JarvisPalco.Pedido, texto: String) {
        if (!JarvisFundo.podeAbrirApps(applicationContext)) {
            val aviso = "Para abrir o palco com o app fechado, autorize “Exibir sobre " +
                "outros apps” no Android. O pedido foi entendido; só falta essa autorização."
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = "abrir o palco",
                ok = false,
                mensagem = aviso,
            )
            finalizarComando(aviso)
            return
        }
        updateNotification("Abrindo o palco: ${pedido.consulta}")
        avisarAtivo(
            JarvisTextosDoModo.tituloAtivo(this),
            JarvisTextosDoModo.abrindo(this, "o palco com ${pedido.tipo.rotulo}")
        )
        val abertura = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra(JarvisPalco.EXTRA_TIPO, pedido.tipo.chave)
            putExtra(JarvisPalco.EXTRA_CONSULTA, pedido.consulta)
        }
        val abriu = try {
            if (abertura == null) false else {
                startActivity(abertura)
                true
            }
        } catch (_: Exception) {
            false
        }
        val frase = if (abriu) {
            JarvisPalco.fraseDeAbertura(pedido)
        } else {
            "Não consegui abrir o app para mostrar o palco. Abra o JARVIS e peça de novo."
        }
        JarvisFundo.registrarHistorico(
            applicationContext,
            origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
            pedido = texto,
            acao = "abrir o palco",
            ok = abriu,
            mensagem = frase,
        )
        finalizarComando(frase)
    }

    /**
     * Abre o app já na tela do JARVIS pedida (“abre o modo visão”, “abre a
     * memória”). Mesma exigência do palco: abrir atividade a partir do segundo
     * plano depende de “Exibir sobre outros apps”.
     */
    private fun abrirTelaJarvis(pedido: JarvisAbrirTela.Pedido, texto: String) {
        val acao = "abrir ${pedido.rotulo}"
        if (!JarvisFundo.podeAbrirApps(applicationContext)) {
            val aviso = "Para abrir ${pedido.rotulo} com o app fechado, autorize “Exibir sobre " +
                "outros apps” no Android. O pedido foi entendido; só falta essa autorização."
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = acao,
                ok = false,
                mensagem = aviso,
            )
            finalizarComando(aviso)
            return
        }
        updateNotification("Abrindo ${pedido.rotulo}…")
        avisarAtivo(
            JarvisTextosDoModo.tituloAtivo(this),
            JarvisTextosDoModo.abrindo(this, pedido.rotulo)
        )
        val abertura = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra(JarvisAbrirTela.EXTRA_TELA, pedido.chave)
        }
        val abriu = try {
            if (abertura == null) false else {
                startActivity(abertura)
                true
            }
        } catch (_: Exception) {
            false
        }
        val frase = if (abriu) {
            JarvisAbrirTela.fraseDeAbertura(pedido)
        } else {
            "Não consegui abrir o app para mostrar ${pedido.rotulo}. Abra o JARVIS e peça de novo."
        }
        JarvisFundo.registrarHistorico(
            applicationContext,
            origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
            pedido = texto,
            acao = acao,
            ok = abriu,
            mensagem = frase,
        )
        finalizarComando(frase)
    }

    /**
     * Mensagem e ligação com o app fechado. Roda fora da thread principal
     * porque a busca de contato consulta o Android; o resultado real é dito em
     * voz alta em vez de o JARVIS afirmar que enviou sem ter enviado.
     */
    /** Ensina ou esquece um apelido de contato, anotando no histórico. */
    private fun executarApelido(pedido: JarvisApelidos.Pedido, texto: String) {
        val acao = if (pedido.esquecer) {
            "esquecer o apelido ${pedido.apelido}"
        } else {
            "apelido de ${pedido.nome}: ${pedido.apelido}"
        }
        updateNotification("Guardando o apelido…")
        avisarAtivo(JarvisTextosDoModo.tituloAtivo(this), "Guardando o apelido…")
        Thread {
            val resposta = JarvisApelidos.executar(applicationContext, pedido)
            val mensagem = resposta["mensagem"]?.toString().orEmpty()
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = acao,
                ok = resposta["ok"] == true,
                mensagem = mensagem,
            )
            handler.post { finalizarComando(mensagem) }
        }.start()
    }

    /** Abre o app de terceiro já na ação, com o app do JARVIS fechado. */
    private fun abrirAppComAcao(pedido: JarvisAbrirApp.Pedido, texto: String) {
        val acao = when (pedido.acao) {
            "conversa" -> "abrir ${pedido.app} na conversa com ${pedido.alvo}"
            "escrever" -> "abrir ${pedido.app} para escrever para ${pedido.alvo}"
            "pesquisar" -> "pesquisar \"${pedido.alvo}\" no ${pedido.app}"
            "navegar" -> "traçar rota até ${pedido.alvo}"
            "tocar" -> "tocar \"${pedido.alvo}\" no ${pedido.app}"
            "camera" -> "abrir a câmera"
            else -> "abrir ${pedido.app}"
        }
        if (!JarvisFundo.podeAbrirApps(applicationContext)) {
            val aviso = "Para abrir ${pedido.app} com o app fechado, autorize “Exibir sobre " +
                "outros apps” no Android. O pedido foi entendido; só falta essa autorização."
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = acao,
                ok = false,
                mensagem = aviso,
            )
            finalizarComando(aviso)
            return
        }
        updateNotification("Abrindo: $acao…")
        avisarAtivo(JarvisTextosDoModo.tituloAtivo(this), "Abrindo: $acao…")
        Thread {
            val resultado = JarvisAbrirApp.executar(applicationContext, pedido)
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = acao,
                ok = resultado.ok,
                mensagem = resultado.mensagem,
            )
            handler.post { finalizarComando(resultado.mensagem) }
        }.start()
    }

    private fun executarMensagem(pedido: JarvisMensagens.Pedido, texto: String) {
        val acao = when (pedido.tipo) {
            JarvisMensagens.Tipo.MENSAGEM -> "mensagem para ${pedido.destino} via ${pedido.app}"
            JarvisMensagens.Tipo.LIGACAO -> "ligar para ${pedido.destino}"
        }
        if (!JarvisFundo.podeAbrirApps(applicationContext)) {
            val aviso = "Para mandar mensagem ou ligar com o app fechado, autorize “Exibir sobre " +
                "outros apps” no Android. O pedido foi entendido; só falta essa autorização."
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = acao,
                ok = false,
                mensagem = aviso,
            )
            finalizarComando(aviso)
            return
        }
        updateNotification("Executando: $acao…")
        avisarAtivo(JarvisTextosDoModo.tituloAtivo(this), "Preparando: $acao…")
        Thread {
            val resultado = JarvisMensagens.executar(applicationContext, pedido)
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = acao,
                ok = resultado.ok,
                mensagem = resultado.mensagem,
            )
            handler.post { finalizarComando(resultado.mensagem) }
        }.start()
    }

    /**
     * Responde uma pergunta livre pela ponte de IA. Com o app aberto quem
     * responde é o motor da tela; com o app encerrado a ponte sobe o motor sem
     * tela (`mainFundo`), que usa o mesmo provedor e a mesma personalidade.
     * Só quando nem isso funciona a resposta é honesta — e o motivo muda a
     * frase: falta de provedor não é a mesma coisa que falha de tempo.
     */
    private fun responderPerguntaLivre(texto: String) {
        updateNotification("Consultando o provedor de IA…")
        avisarAtivo(JarvisTextosDoModo.tituloAtivo(this), "Pensando na resposta…")
        JarvisPonteIa.perguntar(applicationContext, texto) { resposta, motivo ->
            if (!comandoEmAndamento) return@perguntar
            val aviso = resposta?.takeIf { it.isNotBlank() }
            val falado = aviso ?: when (motivo) {
                "sem_provedor" -> "Nenhum provedor de IA está configurado. Abra o JARVIS, cadastre a chave do provedor e pergunte de novo."
                "tempo" -> "O provedor de IA demorou demais para responder. Tente de novo em instantes."
                else -> "Não consegui consultar a IA agora. Verifique a conexão e tente de novo em instantes."
                }
            JarvisFundo.registrarHistorico(
                applicationContext,
                origem = JarvisFundo.ORIGEM_SEGUNDO_PLANO,
                pedido = texto,
                acao = "pergunta livre",
                ok = aviso != null,
                mensagem = falado,
            )
            finalizarComando(falado)
        }
    }

    private fun finalizarComando(mensagem: String) {
        comandoEmAndamento = false
        tentativasFundo = 0
        // Confirmação não sobrevive ao fim do comando: nada fica armado.
        telaPendente = null
        pedidoTelaPendente = ""
        escuta?.cancelar()
        escuta = null
        updateNotification("JARVIS: $mensagem")
        avisarAtivo("JARVIS", mensagem)
        // Com a voz externa ligada, o Fish Audio fala primeiro — inclusive com o
        // app fechado. Se ele não puder falar, a voz do aparelho assume.
        if (JarvisPonteIa.vozExternaLigada(applicationContext)) {
            JarvisPonteIa.falarFundo(mensagem) { falou ->
                if (falou) {
                    // O MediaPlayer não avisa o fim: espera proporcional ao texto.
                    handler.postDelayed(
                        { if (!comandoEmAndamento) scheduleRearme(700L) },
                        atrasoResposta(mensagem)
                    )
                } else {
                    falarLocal(mensagem)
                }
            }
        } else {
            falarLocal(mensagem)
        }
    }

    /**
     * Voz do aparelho com o microfone devolvido no fim da fala.
     *
     * O microfone volta só quando a resposta termina: ouvir enquanto o próprio
     * JARVIS fala fazia ele se ativar com a própria voz.
     */
    private fun falarLocal(mensagem: String) {
        val falou = voz?.falar(mensagem) {
            if (!comandoEmAndamento) scheduleRearme(700L)
        } ?: false
        if (!falou) scheduleRearme(atrasoResposta(mensagem))
    }

    /** Sem confirmação da síntese, espera proporcional ao tamanho da resposta. */
    private fun atrasoResposta(mensagem: String): Long =
        (900L + mensagem.length * 90L).coerceIn(1_200L, 8_000L)

    /** Aviso de alta prioridade: aparece sobre outros apps quando o JARVIS é chamado. */
    private fun avisarAtivo(titulo: String, texto: String) {
        val abertura = packageManager.getLaunchIntentForPackage(packageName)
        val destino = abertura?.let {
            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            PendingIntent.getActivity(
                this,
                NOTIFICATION_ID_ATIVO,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
        val construtor = NotificationCompat.Builder(this, CHANNEL_ATIVO)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle(titulo)
            .setContentText(texto)
            .setStyle(NotificationCompat.BigTextStyle().bigText(texto))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(Notification.CATEGORY_STATUS)
            .setAutoCancel(true)
            .setTimeoutAfter(9_000)
            .apply { if (destino != null) setContentIntent(destino) }
        // Sem "Exibir sobre outros apps" o Android bloqueia abrir apps a partir do
        // segundo plano. O botão leva direto ao ajuste, em um toque.
        if (!JarvisFundo.podeAbrirApps(this)) {
            val ajuste = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pendente = PendingIntent.getActivity(
                this,
                NOTIFICATION_ID_AUTORIZAR,
                ajuste,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            construtor.addAction(0, "Autorizar abrir apps", pendente)
        }
        getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION_ID_ATIVO, construtor.build())
    }

    private fun atrasoFalha(tentativa: Int): Long =
        (2_000L * tentativa).coerceAtMost(15_000L)

    /**
     * Vigia: se o motor morrer sem comando em curso, o detector volta sozinho.
     * Sem isso, uma falha silenciosa do JNI deixava o JARVIS surdo até reabrir o app.
     */
    private fun iniciarVigia() {
        pararVigia()
        val tarefa = object : Runnable {
            override fun run() {
                if (!running) return
                val ocupado = comandoAtivo || comandoEmAndamento
                val ativacaoRecente =
                    SystemClock.uptimeMillis() - ultimaDeteccao < JANELA_POS_DETECCAO_MS
                // `engine` é o motor armado agora (KWS ou híbrido do bloco 2D).
                val engine = motor
                if (!ocupado && !ativacaoRecente && rearmeForcado == null &&
                    engine?.isRunning() != true
                ) {
                    falhasMotor = 0
                    iniciarMotor(0)
                }
                handler.postDelayed(this, VIGIA_MS)
            }
        }
        vigia = tarefa
        handler.postDelayed(tarefa, VIGIA_MS)
    }

    private fun pararVigia() {
        vigia?.let(handler::removeCallbacks)
        vigia = null
    }

    private fun scheduleRearme(delayMs: Long) {
        cancelarRearme()
        val rearme = Runnable {
            rearmeForcado = null
            if (motor?.isRunning() != true) iniciarMotor(0)
        }
        rearmeForcado = rearme
        handler.postDelayed(rearme, delayMs)
    }

    private fun cancelarRearme() {
        rearmeForcado?.let(handler::removeCallbacks)
        rearmeForcado = null
    }

    private fun scheduleTestStop(seconds: Int) {
        testStop?.let(handler::removeCallbacks)
        val stopTest = Runnable {
            testStop = null
            motor?.pararEAguardar(LIBERAR_MICROFONE_MS)
            listening = false
            updateNotification("Teste de ativação concluído")
            stopSelf()
        }
        testStop = stopTest
        handler.postDelayed(stopTest, seconds * 1000L)
    }

    override fun onDestroy() {
        try {
            tomDeConfirmacao?.release()
        } catch (_: Exception) {
            // Nada a liberar.
        }
        tomDeConfirmacao = null
        testStop?.let(handler::removeCallbacks)
        testStop = null
        pararVigia()
        cancelarRearme()
        cancelarReciclagem()
        escuta?.cancelar()
        escuta = null
        comandoEmAndamento = false
        tentativasFundo = 0
        comandoAtivo = false
        voz?.shutdown()
        voz = null
        JarvisPonteIa.usarVoz(null)
        motor = null
        // O motor sem tela da ponte de IA não deve sobreviver ao serviço.
        JarvisPonteIa.encerrar()
        // Solta o AudioRecord sem travar a thread principal.
        Thread { liberarMicrofone(LIBERAR_MICROFONE_MS) }.start()
        listening = false
        running = false
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val gerenciador = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Palavra de ativação do J.A.R.V.I.S.",
                NotificationManager.IMPORTANCE_LOW
            ).apply { description = "Estado do detector acústico local sherpa-onnx." }
            gerenciador.createNotificationChannel(channel)
            // Canal separado, de alta prioridade, para o aviso "JARVIS ativo"
            // aparecer na tela por cima do app em uso.
            val ativo = NotificationChannel(
                CHANNEL_ATIVO,
                "JARVIS ativo em segundo plano",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Mostra na tela quando o JARVIS acorda e o que ele executou."
            }
            gerenciador.createNotificationChannel(ativo)
        }
    }

    private fun buildNotification(message: String): Notification =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle(JarvisTextosDoModo.nomeApp(this))
            .setContentText(message)
            .setOngoing(true)
            .setCategory(Notification.CATEGORY_SERVICE)
            .build()

    private fun updateNotification(message: String) {
        getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION_ID, buildNotification(message))
    }
}
