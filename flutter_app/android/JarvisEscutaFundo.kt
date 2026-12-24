package com.jarvis.nova

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.os.Build

/**
 * Escuta o comando curto depois da palavra de ativação, sem abrir a tela.
 *
 * Fase 2, bloco 2E: quem transcreve é o motor escolhido nas preferências
 * (`flutter.jarvis.escuta.motor`), sem troca silenciosa:
 * - `android_offline` (padrão): reconhecedor **offline** do Android
 *   (`createOnDeviceSpeechRecognizer`), como antes;
 * - `local`: captura PCM 16 kHz e transcreve com o `JarvisAsrLocal` (Whisper
 *   quantizado no APK, com SHA-256 conferido);
 * - `nuvem`: captura PCM 16 kHz e envia à Groq pela ponte do Flutter, só com
 *   aviso aceito e chave configurada; falha é erro explícito, sem fallback.
 *
 * O áudio não sai do aparelho nos caminhos offline e local.
 *
 * A mesma captura atende **pergunta livre**, não só comando curto: por isso o limite é maior
 * (20 s), o silêncio de fim de fala tem folga e o vocabulário de domínio entra como pista no
 * Android 13+. Quem decide se a frase é comando ou pergunta é o serviço, não o reconhecedor.
 */
class JarvisEscutaFundo(private val context: Context) {

    interface Listener {
        fun onStatus(mensagem: String)
        fun onTexto(texto: String)
        fun onErro(mensagem: String)

        /**
         * Erro que vale uma nova escuta (silêncio, “não entendi”, microfone
         * ocupado). Por padrão vira [onErro]; o serviço sobrescreve para repetir
         * uma vez antes de desistir.
         */
        fun onErroRepetivel(codigo: Int, mensagem: String) {
            onErro(mensagem)
        }
    }

    companion object {
        /**
         * Limite para a fala inteira (comando **ou** pergunta); depois disso o microfone é
         * liberado. Pergunta costuma ser mais longa que comando: 12 s cortavam no meio da
         * frase e o parcial era o que sobrava.
         */
        const val LIMITE_MS = 20_000L

        /**
         * Vocabulário que o reconhecedor do aparelho usa como pista (Android 13+).
         *
         * São os termos que mais voltavam trocados: domínio elétrico, programação, mídia do
         * palco e os comandos do dia a dia. A pista não muda o pacote offline nem manda
         * áudio para a nuvem; só ajuda o modelo local a escolher entre palavras parecidas.
         */
        val VIES_DE_DOMINIO = listOf(
            "Jarvis", "CADeSIMU", "disjuntor", "contator", "ladder", "CLP",
            "motor", "trifásico", "resistor", "circuito", "código", "função",
            "Python", "Dart", "Kotlin", "teste", "notícia", "vídeo", "imagem",
            "microfone", "volume", "lanterna",
        )

        /** Blocos de 100 ms guardados antes da fala para não cortar o começo. */
        const val PRE_ROLL_BLOCOS = 20
        /** Silêncio seguido que encerra a captura do comando local. */
        const val SILENCIO_FIM_MS = 1200

        /** Erros em que insistir resolve: silêncio, “não entendi” e microfone ocupado. */
        fun valeRepetir(codigo: Int): Boolean = when (codigo) {
            SpeechRecognizer.ERROR_NO_MATCH,
            SpeechRecognizer.ERROR_SPEECH_TIMEOUT,
            SpeechRecognizer.ERROR_SERVER_DISCONNECTED,
            SpeechRecognizer.ERROR_AUDIO,
            SpeechRecognizer.ERROR_RECOGNIZER_BUSY,
            SpeechRecognizer.ERROR_CLIENT -> true
            else -> false
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var limite: Runnable? = null
    private var ativo = false
    private var entregou = false
    // O reconhecedor offline costuma entregar boa parte da frase antes de falhar;
    // usar o parcial evita perder o comando por causa do fim do áudio.
    private var melhorParcial = ""

    val ouvindo: Boolean get() = ativo

    private var gravadorLocal: AudioRecord? = null
    private var threadLocal: Thread? = null
    @Volatile private var canceladoLocal = false

    private fun motorEscolhido(): String = KwsForegroundService.motorEscutaDe(context)

    /** Reconhecimento do motor escolhido disponível neste aparelho? */
    fun disponivel(): Boolean = when (motorEscolhido()) {
        KwsForegroundService.MOTOR_LOCAL -> JarvisAsrLocal(context).disponivel()
        KwsForegroundService.MOTOR_NUVEM -> JarvisAsrNuvem.disponivel(context)
        else -> try {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                SpeechRecognizer.isOnDeviceRecognitionAvailable(context)
        } catch (_: Exception) {
            false
        }
    }

    /** Motivo explícito quando o motor escolhido não pode rodar agora. */
    fun motivoIndisponivel(): String = when (motorEscolhido()) {
        KwsForegroundService.MOTOR_LOCAL -> JarvisAsrLocal(context).motivoIndisponivel()
        KwsForegroundService.MOTOR_NUVEM -> JarvisAsrNuvem.motivoIndisponivel(context)
        else -> "Este aparelho não oferece reconhecimento de fala offline em português. " +
            "Abra o app para falar comigo por escrito."
    }

    /**
     * Devolve `false` quando o reconhecedor não pôde ser criado. Nesse caso nenhum
     * callback é chamado e o serviço segue livre para rearmar.
     */
    fun ouvir(listener: Listener): Boolean {
        cancelar()
        val motor = motorEscolhido()
        if (motor == KwsForegroundService.MOTOR_LOCAL) return ouvirPorCaptura(listener)
        if (motor == KwsForegroundService.MOTOR_NUVEM) return ouvirPorCaptura(listener)
        ativo = true
        entregou = false
        melhorParcial = ""
        val reconhecedor = try {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
        } catch (_: Exception) {
            ativo = false
            return false
        }
        recognizer = reconhecedor
        reconhecedor.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                listener.onStatus("Ouvindo: pergunte ou dê um comando…")
            }

            override fun onBeginningOfSpeech() = Unit
            override fun onRmsChanged(rmsdB: Float) = Unit
            override fun onBufferReceived(buffer: ByteArray?) = Unit

            override fun onEndOfSpeech() {
                listener.onStatus("Processando sua fala no aparelho…")
            }

            override fun onError(error: Int) {
                if (entregou) return
                entregou = true
                val parcial = melhorParcial.trim()
                encerrar()
                if (parcial.length >= 3) {
                    listener.onTexto(parcial)
                    return
                }
                if (valeRepetir(error)) {
                    listener.onErroRepetivel(error, mensagemErro(error))
                } else {
                    listener.onErro(mensagemErro(error))
                }
            }

            override fun onResults(results: Bundle?) {
                if (entregou) return
                entregou = true
                val texto = melhorTranscricao(results)
                encerrar()
                if (texto.isEmpty()) {
                    listener.onErro("O reconhecimento não identificou palavras. Tente novamente.")
                } else {
                    listener.onTexto(texto)
                }
            }

            override fun onPartialResults(partialResults: Bundle?) {
                val parcial = partialResults
                    ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    ?.firstOrNull()
                if (!parcial.isNullOrBlank()) {
                    if (parcial.length > melhorParcial.length) melhorParcial = parcial
                    listener.onStatus("Reconhecendo: $parcial")
                }
            }

            override fun onEvent(eventType: Int, params: Bundle?) = Unit
        })
        return try {
            val pedido = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "pt-BR")
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "pt-BR")
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
                putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, context.packageName)
                // Folga entre falar e concluir: pergunta tem pausa no meio ("qual é… a").
                // Com 1,5 s o Android encerrava na pausa e devolvia só o começo.
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 2600L)
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 2000L)
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS, 1200L)
                aplicarViesDeDominio(this)
            }
            reconhecedor.startListening(pedido)
            agendarLimite(listener)
            true
        } catch (erro: Exception) {
            encerrar()
            listener.onErro(
                "Falha ao abrir o microfone: ${erro.message ?: erro.javaClass.simpleName}"
            )
            false
        }
    }

    /**
     * Escolhe a melhor alternativa que o Android devolveu.
     *
     * O primeiro item nem sempre é o mais fiel: com `EXTRA_MAX_RESULTS` o Android devolve até
     * três hipóteses e as notas de confiança. Nota negativa quer dizer "não informada", e aí
     * vale a hipótese mais completa.
     */
    private fun melhorTranscricao(results: Bundle?): String {
        val lista = results
            ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
            ?.map { it.trim() }
            ?.filter { it.isNotEmpty() }
            .orEmpty()
        if (lista.isEmpty()) return ""
        val notas = results?.getFloatArray(SpeechRecognizer.CONFIDENCE_SCORES)
        if (notas == null || notas.size != lista.size) {
            return lista.maxByOrNull { it.length }.orEmpty()
        }
        var melhor = ""
        var melhorNota = -1f
        for (i in lista.indices) {
            val nota = if (notas[i] < 0f) lista[i].length / 1000f else notas[i]
            if (nota > melhorNota) {
                melhorNota = nota
                melhor = lista[i]
            }
        }
        return melhor
    }

    /** Vocabulário de domínio como pista, só onde o Android aceita (13+). */
    private fun aplicarViesDeDominio(pedido: Intent) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        try {
            pedido.putStringArrayListExtra(
                RecognizerIntent.EXTRA_BIASING_STRINGS,
                ArrayList(VIES_DE_DOMINIO)
            )
        } catch (_: Exception) {
            // Sem a pista o reconhecimento continua; não vale derrubar a escuta.
        }
    }

    private fun agendarLimite(listener: Listener) {
        cancelarLimite()
        val parar = Runnable {
            limite = null
            if (entregou) return@Runnable
            entregou = true
            encerrar()
            listener.onErro("Nenhuma fala foi ouvida em 20 segundos.")
        }
        limite = parar
        handler.postDelayed(parar, LIMITE_MS)
    }

    private fun cancelarLimite() {
        limite?.let(handler::removeCallbacks)
        limite = null
    }

    /**
     * Comando curto pelo motor que captura PCM 16 bits mono a 16 kHz:
     * corta no silêncio (1,2 s depois da fala, com pré-roll de 2 s) e entrega
     * ao `JarvisAsrLocal` (no aparelho) ou ao `JarvisAsrNuvem` (Groq). Sem
     * troca silenciosa: falha do motor escolhido vira erro explícito.
     */
    private fun ouvirPorCaptura(listener: Listener): Boolean {
        val motor = motorEscolhido()
        val asr: JarvisAsrLocal? = if (motor == KwsForegroundService.MOTOR_LOCAL) {
            val local = JarvisAsrLocal(context)
            if (!local.disponivel()) {
                listener.onErro(local.motivoIndisponivel())
                return false
            }
            local
        } else if (motor == KwsForegroundService.MOTOR_NUVEM) {
            if (!JarvisAsrNuvem.disponivel(context)) {
                listener.onErro(JarvisAsrNuvem.motivoIndisponivel(context))
                return false
            }
            null
        } else {
            listener.onErro("O motor escolhido não usa captura direta de áudio.")
            return false
        }
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            listener.onErro("Permissão de microfone insuficiente.")
            return false
        }
        ativo = true
        entregou = false
        canceladoLocal = false
        val trabalho = Thread {
            val taxa = JarvisAsrLocal.TAXA
            val porta = PortaoDeEnergia(taxa)
            val bloco = ShortArray(1600)
            val preRoll = ArrayDeque<ShortArray>()
            val gravado = ArrayList<Short>(taxa * 6)
            var falou = false
            var totalMs = 0
            var silencioFimMs = 0
            val tamanhoBuffer = maxOf(
                AudioRecord.getMinBufferSize(
                    taxa, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT
                ),
                bloco.size * 2 * 4
            )
            val gravador = try {
                AudioRecord(
                    MediaRecorder.AudioSource.VOICE_RECOGNITION,
                    taxa,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    tamanhoBuffer
                )
            } catch (_: Exception) {
                null
            }
            if (gravador == null || gravador.state != AudioRecord.STATE_INITIALIZED) {
                try { gravador?.release() } catch (_: Exception) { }
                entregarLocal(listener, erro = "Não consegui abrir o microfone para ouvir o comando.")
                return@Thread
            }
            gravadorLocal = gravador
            handler.post {
                if (!canceladoLocal) listener.onStatus("Ouvindo: pergunte ou dê um comando…")
            }
            try {
                gravador.startRecording()
                while (!canceladoLocal && totalMs < LIMITE_MS) {
                    val lidos = gravador.read(bloco, 0, bloco.size)
                    if (lidos < 0) break
                    if (lidos == 0) continue
                    val trecho = if (lidos == bloco.size) bloco.copyOf() else bloco.copyOf(lidos)
                    totalMs += trecho.size * 1000 / taxa
                    if (!falou) {
                        val temFala = porta.temFala(trecho)
                        if (temFala) {
                            falou = true
                            for (anterior in preRoll) for (amostra in anterior) gravado.add(amostra)
                            preRoll.clear()
                            for (amostra in trecho) gravado.add(amostra)
                        } else {
                            preRoll.addLast(trecho)
                            while (preRoll.size > PRE_ROLL_BLOCOS) preRoll.removeFirst()
                        }
                    } else {
                        for (amostra in trecho) gravado.add(amostra)
                        if (porta.temFala(trecho)) {
                            silencioFimMs = 0
                        } else {
                            silencioFimMs = porta.silencioMs
                            if (silencioFimMs >= SILENCIO_FIM_MS) break
                        }
                    }
                }
            } catch (_: Exception) {
                // Captura interrompida: cai na entrega abaixo, com erro explícito.
            } finally {
                try { gravador.stop() } catch (_: Exception) { }
                try { gravador.release() } catch (_: Exception) { }
                if (gravadorLocal === gravador) gravadorLocal = null
            }
            if (canceladoLocal) return@Thread
            if (!falou || gravado.size < taxa / 2) {
                entregarLocal(
                    listener,
                    codigo = SpeechRecognizer.ERROR_SPEECH_TIMEOUT,
                    erro = "Nenhuma fala foi detectada após a ativação."
                )
                return@Thread
            }
            handler.post {
                if (!canceladoLocal) {
                    listener.onStatus(
                        if (motor == KwsForegroundService.MOTOR_NUVEM) {
                            "Enviando sua fala para transcrição na nuvem (Groq)…"
                        } else {
                            "Processando sua fala no aparelho…"
                        }
                    )
                }
            }
            val pcm = ShortArray(gravado.size) { gravado[it] }
            var texto = ""
            var erroNuvem = ""
            if (motor == KwsForegroundService.MOTOR_NUVEM) {
                val resultado = JarvisAsrNuvem(context).transcrever(pcm, taxa)
                if (resultado.ok) texto = resultado.texto.trim() else erroNuvem = resultado.erro
            } else {
                texto = try {
                    asr?.transcrever(pcm, taxa)?.trim().orEmpty()
                } catch (_: Throwable) {
                    ""
                }
            }
            if (erroNuvem.isNotEmpty()) {
                entregarLocal(listener, erro = erroNuvem)
            } else if (texto.isEmpty()) {
                entregarLocal(
                    listener,
                    codigo = SpeechRecognizer.ERROR_NO_MATCH,
                    erro = "Não consegui entender sua fala. Chame o JARVIS e fale de novo."
                )
            } else {
                entregarLocal(listener, texto = texto)
            }
        }
        trabalho.name = "jarvis-asr-local"
        threadLocal = trabalho
        try {
            trabalho.start()
        } catch (_: Exception) {
            ativo = false
            threadLocal = null
            listener.onErro("Não consegui iniciar a transcrição local.")
            return false
        }
        return true
    }

    private fun entregarLocal(listener: Listener, texto: String = "", codigo: Int = 0, erro: String = "") {
        if (canceladoLocal || entregou) return
        entregou = true
        ativo = false
        cancelarLimite()
        handler.post {
            if (canceladoLocal) return@post
            if (texto.isNotEmpty()) {
                listener.onTexto(texto)
            } else if (codigo != 0) {
                listener.onErroRepetivel(codigo, erro)
            } else {
                listener.onErro(erro.ifEmpty { "Não consegui entender sua fala." })
            }
        }
    }

    /** Libera o microfone sem chamar callback. */
    fun cancelar() {
        entregou = true
        canceladoLocal = true
        try { gravadorLocal?.stop() } catch (_: Exception) { }
        threadLocal?.interrupt()
        threadLocal = null
        encerrar()
    }

    private fun encerrar() {
        ativo = false
        cancelarLimite()
        try {
            recognizer?.cancel()
        } catch (_: Exception) {
        }
        try {
            recognizer?.destroy()
        } catch (_: Exception) {
        }
        recognizer = null
    }

    private fun mensagemErro(codigo: Int): String = when (codigo) {
        SpeechRecognizer.ERROR_AUDIO -> "Falha na captura de áudio. Verifique o microfone."
        SpeechRecognizer.ERROR_CLIENT -> "O reconhecedor offline encerrou a captura."
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Permissão de microfone insuficiente."
        SpeechRecognizer.ERROR_NETWORK, SpeechRecognizer.ERROR_NETWORK_TIMEOUT ->
            "O mecanismo offline não concluiu a transcrição; nada foi enviado para a nuvem."
        SpeechRecognizer.ERROR_NO_MATCH ->
            "Não consegui entender sua fala. Chame o JARVIS e fale de novo."
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "O reconhecedor de fala já está ocupado."
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "Nenhuma fala foi detectada após a ativação."
        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED, SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE ->
            "O Android não tem o pacote offline de português neste aparelho; nada foi enviado " +
                "para a nuvem. Instale em Configurações → Google → Voz → Reconhecimento de " +
                "fala offline ou use o app aberto."
        else -> "Erro no reconhecimento offline (código $codigo)."
    }
}
