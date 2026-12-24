package com.jarvis.nova

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Ponte da resposta por IA com a parte Flutter do app.
 *
 * O detector de palavra roda no serviço em primeiro plano, mas quem tem as
 * chaves dos provedores e as regras de personalidade é o Flutter. Quando a
 * frase ouvida não é um comando do aparelho (por exemplo "que horas são" ou
 * "me fale sobre culinária"), o serviço pergunta aqui em vez de responder
 * "não tenho essa função em segundo plano".
 *
 * Até o ajuste 088 a ponte só existia enquanto o app estava aberto: com o app
 * encerrado o Android derrubava o motor do Flutter e toda pergunta livre
 * terminava em "abra o JARVIS". Agora, se ninguém estiver atendendo, a ponte
 * sobe um **motor só do serviço** (sem tela, entrada `mainFundo`) para usar o
 * mesmo `ProviderService`, as mesmas chaves e a mesma personalidade. Esse motor
 * é desligado depois de três minutos ocioso e no fim do serviço.
 *
 * Quando nem isso funciona, a promessa continua a mesma: devolver `null` e um
 * motivo curto — nunca uma resposta inventada.
 */
object JarvisPonteIa {
    const val CANAL = "com.jarvis.nova/fundo_ia"

    /** Mesmo canal de voz do app: no motor sem tela ele toca o MP3 do Fish Audio. */
    private const val CANAL_VOZ = "com.jarvis.nova/voz"

    /** Preferência pública do interruptor da voz externa (o prefixo é do plugin). */
    private const val PREF_VOZ_EXTERNA = "flutter.jarvis.voz.externa.ativa"

    /** Entrada Dart do motor sem tela (ver `main.dart`). */
    private const val BIBLIOTECA_FUNDO = "package:jarvis_nova/main.dart"
    private const val ENTRADA_FUNDO = "mainFundo"

    /**
     * Tempo máximo de silêncio antes de desistir e avisar. Não é o tempo total
     * da resposta: enquanto o Dart manda sinal de vida ("progresso"), o prazo
     * recomeça. Cobre uma consulta lenta de lista de modelos e a resposta.
     */
    private const val ESPERA_MS = 90_000L

    /** Tempo para o motor sem tela terminar de subir e registrar o canal. */
    private const val ESPERA_MOTOR_MS = 12_000L
    private const val PASSO_MOTOR_MS = 300L

    /** Motor sem tela parado depois deste tempo sem perguntas. */
    private const val OCIOSIDADE_MS = 180_000L

    private const val MOTIVO_TEMPO = "tempo"
    private const val MOTIVO_INDISPONIVEL = "indisponivel"
    private const val MOTIVO_VAZIO = "vazio"
    private const val MOTIVO_SEM_TRANSCRICAO =
        "A transcrição na nuvem (Groq) não respondeu. Nada foi enviado a outro motor."

    @Volatile private var canal: MethodChannel? = null

    /** Motor sem tela criado por esta ponte (o do app é de outro dono). */
    @Volatile private var motorProprio: FlutterEngine? = null

    /** Voz do serviço de palavra de ativação, usada para tocar o MP3 de fundo. */
    @Volatile private var vozServico: JarvisVoz? = null

    private val principal = Handler(Looper.getMainLooper())
    private val desligarOcioso = Runnable { encerrarMotor() }

    /** Prazo que o Dart renova com o sinal de vida enquanto a resposta chega. */
    private var cobranca: Runnable? = null

    fun registrar(engine: FlutterEngine) {
        if (motorProprio != null) encerrarMotor()
        canal = abrirCanal(engine)
    }

    fun disponivel(): Boolean = canal != null

    /** O serviço entrega a voz local para o motor sem tela tocar o áudio. */
    fun usarVoz(voz: JarvisVoz?) {
        vozServico = voz
    }

    /** A voz externa está ligada na preferência pública (a chave fica no cofre). */
    fun vozExternaLigada(contexto: Context): Boolean =
        try {
            contexto.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getBoolean(PREF_VOZ_EXTERNA, false)
        } catch (_: Exception) {
            false
        }

    /**
     * Sobe o motor sem tela adiantado quando a voz externa está ligada.
     *
     * Chamado na detecção da palavra: quando a resposta fica pronta o motor já
     * está de pé, e o Fish Audio consegue falar sem abrir o app.
     */
    fun preparar(contexto: Context) {
        if (canal != null || !vozExternaLigada(contexto)) return
        val app = contexto.applicationContext
        principal.post { subirMotor(app) }
    }

    /**
     * Fala pelo Fish Audio com o motor do serviço (mesma chave segura do app).
     *
     * [retorno] recebe `false` quando não há motor, a voz está desligada ou o
     * MP3 não tocou; quem chamou volta para a voz do aparelho.
     */
    fun falarFundo(texto: String, retorno: (Boolean) -> Unit) {
        val ativo = canal
        val limpo = texto.trim()
        if (ativo == null || limpo.isEmpty()) {
            retorno(false)
            return
        }
        try {
            ativo.invokeMethod(
                "falarResposta",
                mapOf("texto" to limpo),
                object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        principal.post { retorno(result == true) }
                    }

                    override fun error(codigo: String, mensagem: String?, detalhe: Any?) {
                        principal.post { retorno(false) }
                    }

                    override fun notImplemented() {
                        principal.post { retorno(false) }
                    }
                }
            )
        } catch (_: Exception) {
            retorno(false)
        }
    }

    /** Canal do motor com as duas direções: perguntar e receber "progresso". */
    private fun abrirCanal(engine: FlutterEngine): MethodChannel {
        val novo = MethodChannel(engine.dartExecutor.binaryMessenger, CANAL)
        novo.setMethodCallHandler { chamada, resultado ->
            when (chamada.method) {
                "progresso" -> {
                    renovarCobranca()
                    resultado.success(true)
                }
                else -> resultado.notImplemented()
            }
        }
        return novo
    }

    /**
     * Envia a pergunta ao Flutter. [retorno] é chamado uma única vez, na thread
     * principal, com a resposta já limpa (ou `null`) e um motivo curto quando
     * falhou: `sem_provedor`, `tempo`, `indisponivel` ou `vazio`.
     *
     * [contexto] é usado só para subir o motor sem tela quando o app não está
     * aberto; com o app aberto nada é criado.
     */
    fun perguntar(
        contexto: Context,
        texto: String,
        retorno: (String?, String?) -> Unit,
    ) {
        val pedido = texto.trim()
        if (pedido.isEmpty()) {
            retorno(null, MOTIVO_VAZIO)
            return
        }
        val app = contexto.applicationContext
        val respondido = AtomicBoolean(false)
        val entregar: (String?, String?) -> Unit = { resposta, motivo ->
            if (respondido.compareAndSet(false, true)) {
                cancelarCobranca()
                if (resposta.isNullOrBlank()) marcarOcioso()
                principal.post {
                    retorno(resposta?.trim()?.takeIf { it.isNotEmpty() }, motivo)
                }
            }
        }
        armarCobranca(entregar)
        principal.post {
            if (canal == null) subirMotor(app)
            esperarCanal(pedido, tentativas = restantesDoMotor(), entregar = entregar)
        }
    }

    /**
     * Pede ao Flutter a transcrição explícita na nuvem (Groq) do PCM capturado.
     *
     * A chave e o aceite do aviso ficam no cofre do Flutter; aqui só trafega o
     * áudio. [retorno] recebe o texto ou uma mensagem de erro explícita, na
     * thread principal. Nunca cai para outro motor.
     */
    fun transcreverNuvem(
        contexto: Context,
        pcm: ByteArray,
        taxa: Int,
        retorno: (String?, String?) -> Unit,
    ) {
        val app = contexto.applicationContext
        val respondido = AtomicBoolean(false)
        val entregar: (String?, String?) -> Unit = { texto, erro ->
            if (respondido.compareAndSet(false, true)) {
                principal.post {
                    retorno(
                        texto?.trim()?.takeIf { it.isNotEmpty() },
                        erro?.trim()?.takeIf { it.isNotEmpty() },
                    )
                }
            }
        }
        principal.post {
            if (canal == null) subirMotor(app)
            esperarCanalNuvem(app, pcm, taxa, restantesDoMotor(), entregar)
        }
    }

    private fun esperarCanalNuvem(
        contexto: Context,
        pcm: ByteArray,
        taxa: Int,
        tentativas: Int,
        entregar: (String?, String?) -> Unit,
    ) {
        val ativo = canal
        if (ativo == null) {
            if (tentativas <= 0) {
                entregar(null, MOTIVO_SEM_TRANSCRICAO)
                return
            }
            principal.postDelayed({
                esperarCanalNuvem(contexto, pcm, taxa, tentativas - 1, entregar)
            }, PASSO_MOTOR_MS)
            return
        }
        try {
            ativo.invokeMethod(
                "transcreverNuvem",
                mapOf("pcm" to pcm, "taxa" to taxa),
                object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        val mapa = result as? Map<*, *>
                        val ok = mapa?.get("ok") == true
                        val texto = mapa?.get("texto")?.toString().orEmpty()
                        val erro = mapa?.get("erro")?.toString().orEmpty()
                        if (ok && texto.isNotBlank()) {
                            entregar(texto, null)
                        } else {
                            entregar(null, erro.ifEmpty { MOTIVO_SEM_TRANSCRICAO })
                        }
                    }

                    override fun error(codigo: String, mensagem: String?, detalhe: Any?) {
                        entregar(null, mensagem ?: MOTIVO_SEM_TRANSCRICAO)
                    }

                    override fun notImplemented() {
                        if (tentativas > 0) {
                            principal.postDelayed({
                                esperarCanalNuvem(contexto, pcm, taxa, tentativas - 1, entregar)
                            }, PASSO_MOTOR_MS)
                        } else {
                            entregar(null, MOTIVO_SEM_TRANSCRICAO)
                        }
                    }
                }
            )
        } catch (_: Exception) {
            entregar(null, MOTIVO_SEM_TRANSCRICAO)
        }
    }

    /** Desliga o motor sem tela (fim do serviço ou fim da inatividade). */
    fun encerrar() {
        principal.removeCallbacks(desligarOcioso)
        cancelarCobranca()
        encerrarMotor()
    }

    /** Começa a contar o silêncio máximo de uma pergunta. */
    private fun armarCobranca(entregar: (String?, String?) -> Unit) {
        cancelarCobranca()
        val prazo = Runnable { entregar(null, MOTIVO_TEMPO) }
        cobranca = prazo
        principal.postDelayed(prazo, ESPERA_MS)
    }

    /**
     * Reinicia o prazo: o Dart avisa a cada passo que a resposta ainda está a
     * caminho. Assim uma resposta lenta não vira "demorou demais".
     */
    private fun renovarCobranca() {
        val prazo = cobranca ?: return
        principal.removeCallbacks(prazo)
        principal.postDelayed(prazo, ESPERA_MS)
    }

    private fun cancelarCobranca() {
        cobranca?.let(principal::removeCallbacks)
        cobranca = null
    }

    private fun restantesDoMotor(): Int =
        (ESPERA_MOTOR_MS / PASSO_MOTOR_MS).toInt()

    private fun marcarOcioso() {
        if (motorProprio == null) return
        principal.removeCallbacks(desligarOcioso)
        principal.postDelayed(desligarOcioso, OCIOSIDADE_MS)
    }

    @Synchronized
    private fun encerrarMotor() {
        val motor = motorProprio ?: return
        motorProprio = null
        canal = null
        try {
            motor.destroy()
        } catch (_: Exception) {
            // Motor já destruído pelo Android: nada a fazer.
        }
    }

    /** Sobe o motor sem tela uma única vez; devolve se há motor para tentar. */
    @Synchronized
    private fun subirMotor(contexto: Context): Boolean {
        if (motorProprio != null || canal != null) return true
        return try {
            val motor = FlutterEngine(contexto)
            motor.dartExecutor.executeDartEntrypoint(
                DartEntrypoint(BIBLIOTECA_FUNDO, ENTRADA_FUNDO)
            )
            motorProprio = motor
            // O motor sem tela também precisa tocar o MP3 do Fish Audio: a voz
            // do serviço é quem conhece o volume e o modo noturno.
            MethodChannel(motor.dartExecutor.binaryMessenger, CANAL_VOZ)
                .setMethodCallHandler { chamada, resultado ->
                    when (chamada.method) {
                        "falarEmFila" -> {
                            val texto = chamada.argument<String>("texto").orEmpty()
                            resultado.success(vozServico?.falarEmFila(texto) == true)
                        }
                        "falarAudio" -> {
                            val caminho = chamada.argument<String>("caminho").orEmpty()
                            resultado.success(vozServico?.falarAudio(caminho) == true)
                        }
                        "falarAudioAguardar" -> {
                            val caminho = chamada.argument<String>("caminho").orEmpty()
                            val tocou =
                                vozServico?.falarAudio(caminho) { resultado.success(true) } == true
                            if (!tocou) resultado.success(false)
                        }
                        "pararAudio" -> {
                            vozServico?.pararAudio()
                            resultado.success(true)
                        }
                        else -> resultado.notImplemented()
                    }
                }
            canal = abrirCanal(motor)
            true
        } catch (_: Throwable) {
            motorProprio = null
            canal = null
            false
        }
    }

    /**
     * Espera o canal do motor sem tela existir e o Dart registrar o
     * atendimento. Cada tentativa gasta um passo curto; desistir devolve
     * `indisponivel` em vez de segurar o usuário até o prazo total.
     */
    private fun esperarCanal(
        pedido: String,
        tentativas: Int,
        entregar: (String?, String?) -> Unit,
    ) {
        val ativo = canal
        if (ativo == null) {
            if (tentativas <= 0) {
                entregar(null, MOTIVO_INDISPONIVEL)
                return
            }
            principal.postDelayed({
                esperarCanal(pedido, tentativas - 1, entregar)
            }, PASSO_MOTOR_MS)
            return
        }
        enviar(ativo, pedido, tentativas, entregar)
    }

    private fun enviar(
        ativo: MethodChannel,
        pedido: String,
        tentativas: Int,
        entregar: (String?, String?) -> Unit,
    ) {
        try {
            ativo.invokeMethod(
                "responderPergunta",
                mapOf("texto" to pedido),
                object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        val texto = result as? String
                        entregar(texto, if (texto.isNullOrBlank()) MOTIVO_VAZIO else null)
                    }

                    override fun error(codigo: String, mensagem: String?, detalhe: Any?) {
                        entregar(null, codigo)
                    }

                    override fun notImplemented() {
                        // Dart ainda não registrou o atendimento: nova tentativa.
                        if (tentativas > 0) {
                            principal.postDelayed({
                                esperarCanal(pedido, tentativas - 1, entregar)
                            }, PASSO_MOTOR_MS)
                        } else {
                            entregar(null, MOTIVO_INDISPONIVEL)
                        }
                    }
                }
            )
        } catch (_: Exception) {
            entregar(null, MOTIVO_INDISPONIVEL)
        }
    }
}
