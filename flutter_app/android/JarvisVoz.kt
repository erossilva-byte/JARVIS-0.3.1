package com.jarvis.nova

import android.content.Context
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import java.util.Locale
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

/**
 * Voz de resposta do JARVIS usando o mecanismo de síntese já instalado no
 * aparelho. O texto nunca sai do dispositivo; só o áudio sintetizado é tocado.
 *
 * O timbre é ajustado para grave e pausado, uma aproximação do JARVIS dublado
 * em português do Brasil. A voz exata depende do mecanismo instalado no Android.
 */
class JarvisVoz(context: Context) : TextToSpeech.OnInitListener {
    private val appContext = context.applicationContext
    private var tts: TextToSpeech? = null
    private var pronto = false
    private var pendente: String? = null
    private var erro = ""
    private var vozEscolhida = ""
    /** Motor escolhido nas Ajustes; vazio é o padrão do aparelho. */
    private var motorPreferido = ""
    /** Pacote pedido ao TextToSpeech agora (preferido ou evitando o Google). */
    private var motorEscolhido = ""
    private var motorEmUso = ""
    private var temPortugues = false
    private var avisoMotor = ""
    private var tentandoPadrao = false
    private val principal = Handler(Looper.getMainLooper())
    /** MP3 da voz externa em reprodução; nulo quando a voz local é a que fala. */
    private var mp3: MediaPlayer? = null

    /** Quem espera o fim do MP3 atual (a fala em fluxo espera para não cortar). */
    private var audioPendente: (() -> Unit)? = null

    /** Rede de segurança: MP3 travado não segura a fala para sempre. */
    private var limiteAudio: Runnable? = null
    /** Quem avisar quando a fala terminar (o microfone volta depois disso). */
    private val aoTerminar = ConcurrentHashMap<String, () -> Unit>()

    /**
     * Frases na fila do sintetizador. O foco de áudio só é solto quando a
     * última termina — antes disso a música do aparelho precisa continuar
     * abaixada.
     */
    private val falasAtivas = java.util.Collections.synchronizedSet(mutableSetOf<String>())

    private companion object {
        /** Tag do foco enquanto a voz do aparelho fala. */
        const val TAG_FALA = "fala"

        /** Tag do foco enquanto o MP3 da voz externa toca. */
        const val TAG_AUDIO = "audio_externo"
    }

    init {
        motorPreferido = JarvisMotorDeVoz.preferido(appContext)
        motorEscolhido = JarvisMotorDeVoz.escolher(appContext)
        // Outra coisa tomou o foco de áudio: a fala para em vez de falar por
        // cima (ligação, outro assistente, player que não abaixa).
        JarvisFocoAudio.definirAvisoDePerda { pausarPorPerdaDeFoco() }
        // O TextToSpeech nasce só quando a voz do aparelho for usada: com a
        // voz externa no comando, o motor local fica desligado (reserva).
    }

    /** Cria o TextToSpeech na primeira necessidade; a voz local é reserva. */
    private fun garantirMotor(): Boolean {
        if (tts != null) return true
        tts = TextToSpeech(appContext, this, motorEscolhido.ifBlank { null })
        return true
    }

    override fun onInit(status: Int) {
        if (status != TextToSpeech.SUCCESS) {
            // O motor preferido não iniciou: volta ao padrão do aparelho e
            // registra o aviso, em vez de ficar mudo ou fingir que trocou.
            if (motorEscolhido.isNotBlank() && !tentandoPadrao) {
                tentandoPadrao = true
                avisoMotor = if (motorPreferido.isNotBlank()) {
                    "O motor preferido não iniciou; usei o padrão do aparelho."
                } else {
                    "O motor escolhido não iniciou; usei o padrão do aparelho."
                }
                motorEscolhido = ""
                try {
                    tts?.shutdown()
                } catch (_: Exception) {
                }
                tts = TextToSpeech(appContext, this)
                return
            }
            erro = "A síntese de voz do Android não iniciou."
            pendente = null
            return
        }
        val motor = tts ?: return
        motorEmUso = motorEscolhido.ifBlank {
            try {
                motor.defaultEngine ?: ""
            } catch (_: Exception) {
                ""
            }
        }
        val ptBr = Locale("pt", "BR")
        val disponivel = motor.isLanguageAvailable(ptBr)
        temPortugues = disponivel >= TextToSpeech.LANG_AVAILABLE
        if (disponivel >= TextToSpeech.LANG_AVAILABLE) {
            motor.language = ptBr
        } else {
            motor.language = Locale.getDefault()
        }
        // O timbre escolhido na tela (grave, natural ou ágil) vale já na abertura.
        aplicarTimbre(motor)
        escolherVoz(motor)?.let { voz ->
            motor.voice = voz
            vozEscolhida = voz.name
        }
        // O microfone só volta a ouvir a palavra de ativação depois que a resposta
        // termina; sem isso o próprio JARVIS se escutava e se ativava de novo.
        motor.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) = Unit

            override fun onDone(utteranceId: String?) {
                concluir(utteranceId)
            }

            @Deprecated("Assinatura antiga exigida pelo Android")
            override fun onError(utteranceId: String?) {
                concluir(utteranceId)
            }
        })
        pronto = true
        pendente?.let {
            pendente = null
            falar(it)
        }
    }

    /** Prefere uma voz masculina local em pt-BR; se não houver, usa a melhor disponível. */
    private fun escolherVoz(motor: TextToSpeech): Voice? {
        val vozes = try {
            motor.voices
        } catch (_: Exception) {
            null
        } ?: return null
        val brasileiras = vozes.filter {
            it.locale.language.equals("pt", ignoreCase = true) &&
                (it.locale.country.equals("BR", ignoreCase = true) || it.locale.country.isEmpty())
        }
        if (brasileiras.isEmpty()) return null
        return brasileiras.firstOrNull {
            it.name.contains("male", ignoreCase = true) &&
                !it.name.contains("female", ignoreCase = true)
        } ?: brasileiras.firstOrNull {
            !it.name.contains("female", ignoreCase = true) && !it.isNetworkConnectionRequired
        } ?: brasileiras.firstOrNull {
            !it.name.contains("female", ignoreCase = true)
        } ?: brasileiras.first()
    }

    private fun concluir(utteranceId: String?) {
        if (utteranceId == null) {
            falasAtivas.clear()
            JarvisFocoAudio.soltar(appContext, TAG_FALA)
            return
        }
        falasAtivas.remove(utteranceId)
        val retorno = aoTerminar.remove(utteranceId)
        // A última frase da fila solta o foco: a música volta ao volume normal.
        if (falasAtivas.isEmpty()) JarvisFocoAudio.soltar(appContext, TAG_FALA)
        if (retorno != null) principal.post { retorno() }
    }

    /**
     * Fala uma frase do fluxo sem cortar a anterior: entra no fim da fila do
     * sintetizador. É o caminho da voz do aparelho quando a resposta é falada
     * por partes.
     */
    fun falarEmFila(texto: String): Boolean {
        val limpo = texto.trim()
        if (limpo.isEmpty()) return false
        garantirMotor()
        if (!pronto) {
            pendente = limpo
            return erro.isEmpty()
        }
        val motor = tts ?: return false
        val volume = if (JarvisSensores.modoNoturno(appContext)) {
            JarvisSensores.VOLUME_NOTURNO
        } else {
            1f
        }
        val parametros = android.os.Bundle().apply {
            putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, volume)
        }
        val id = "jarvis-" + UUID.randomUUID().toString()
        // O foco é pedido antes de falar: a música abaixa e o MP3 da voz
        // externa (se houvesse um tocando) não sai junto com esta frase.
        JarvisFocoAudio.pedir(appContext, TAG_FALA)
        falasAtivas.add(id)
        val falou = motor.speak(
            limpo,
            TextToSpeech.QUEUE_ADD,
            parametros,
            id
        ) == TextToSpeech.SUCCESS
        if (!falou) {
            falasAtivas.remove(id)
            if (falasAtivas.isEmpty()) JarvisFocoAudio.soltar(appContext, TAG_FALA)
        }
        return falou
    }

    /**
     * Fala o texto e, opcionalmente, avisa quando o áudio termina de sair.
     * `aoTerminar` roda na thread principal e também é chamado quando a síntese
     * falha, para o serviço nunca ficar parado esperando.
     */
    fun falar(texto: String, aoTerminar: (() -> Unit)? = null): Boolean {
        val limpo = texto.trim()
        if (limpo.isEmpty()) {
            aoTerminar?.invoke()
            return false
        }
        garantirMotor()
        if (!pronto) {
            pendente = limpo
            if (erro.isNotEmpty()) aoTerminar?.invoke()
            return erro.isEmpty()
        }
        val motor = tts ?: run {
            aoTerminar?.invoke()
            return false
        }
        motor.stop()
        val id = "jarvis-" + UUID.randomUUID().toString()
        if (aoTerminar != null) this.aoTerminar[id] = aoTerminar
        // QUEUE_FLUSH descarta o que estava na fila sem avisar: as frases
        // anteriores não vão chamar onDone, então a lista é refeita aqui para
        // o foco não ficar preso à toa.
        falasAtivas.clear()
        falasAtivas.add(id)
        // A voz externa tem a vez quando está ligada; se o aparelho assumiu,
        // o MP3 que sobrou de uma tentativa não pode falar por cima.
        pararAudio()
        JarvisFocoAudio.pedir(appContext, TAG_FALA)
        // Modo noturno: a mesma resposta sai mais baixa, sem silenciar de vez.
        val volume = if (JarvisSensores.modoNoturno(appContext)) {
            JarvisSensores.VOLUME_NOTURNO
        } else {
            1f
        }
        val parametros = android.os.Bundle().apply {
            putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, volume)
        }
        val falou =
            motor.speak(limpo, TextToSpeech.QUEUE_FLUSH, parametros, id) == TextToSpeech.SUCCESS
        if (!falou) {
            this.aoTerminar.remove(id)?.invoke()
            falasAtivas.remove(id)
            if (falasAtivas.isEmpty()) JarvisFocoAudio.soltar(appContext, TAG_FALA)
        }
        return falou
    }

    /**
     * Aplica o perfil de timbre gravado no aparelho ao motor de síntese.
     *
     * Devolve `false` quando a síntese ainda não ficou pronta; a próxima fala
     * usa o perfil porque ele é lido de novo na abertura.
     */
    fun aplicarTimbre(): Boolean {
        val motor = tts ?: return false
        return aplicarTimbre(motor)
    }

    private fun aplicarTimbre(motor: TextToSpeech): Boolean {
        val perfil = JarvisTimbre.perfil(JarvisTimbre.id(appContext))
        return try {
            motor.setPitch(perfil.pitch)
            motor.setSpeechRate(perfil.velocidade)
            true
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Toca um MP3 já baixado pelo serviço de voz externa.
     *
     * A voz externa gera um arquivo temporário; aqui ele é apenas reproduzido,
     * no mesmo volume da voz local (o modo noturno vale para os dois). Falha
     * fechada: devolve `false` e não deixa o aparelho mudo — quem chamou decide
     * voltar para a voz do aparelho.
     */
    fun falarAudio(caminho: String, aoTerminar: (() -> Unit)? = null): Boolean {
        val arquivo = java.io.File(caminho)
        if (!arquivo.isFile || arquivo.length() <= 0L) return false
        return try {
            // Um MP3 por vez: parar o anterior também avisa quem o esperava.
            pararAudio()
            // A voz externa é a única que fala neste turno: a síntese do
            // aparelho é calada explicitamente, senão o timbre baixado do
            // celular fala por cima do MP3.
            try {
                tts?.stop()
            } catch (_: Exception) {
            }
            falasAtivas.clear()
            JarvisFocoAudio.soltar(appContext, TAG_FALA)
            JarvisFocoAudio.pedir(appContext, TAG_AUDIO)
            val player = MediaPlayer()
            player.setDataSource(arquivo.absolutePath)
            val volume = if (JarvisSensores.modoNoturno(appContext)) {
                JarvisSensores.VOLUME_NOTURNO
            } else {
                1f
            }
            player.setVolume(volume, volume)
            audioPendente = aoTerminar
            player.setOnCompletionListener { encerrarAudio() }
            player.setOnErrorListener { _, _, _ ->
                encerrarAudio()
                true
            }
            player.prepare()
            player.start()
            mp3 = player
            val duracao = try {
                player.duration.toLong()
            } catch (_: Exception) {
                0L
            }
            cancelarLimiteAudio()
            val limite = Runnable { pararAudio() }
            limiteAudio = limite
            principal.postDelayed(limite, (if (duracao > 0L) duracao else 60_000L) + 5_000L)
            true
        } catch (_: Exception) {
            encerrarAudio()
            false
        }
    }

    private fun encerrarAudio() {
        cancelarLimiteAudio()
        try {
            mp3?.release()
        } catch (_: Exception) {
        }
        mp3 = null
        JarvisFocoAudio.soltar(appContext, TAG_AUDIO)
        // Quem esperava o fim recebe agora: a fala em fluxo não fica travada.
        val pendente = audioPendente
        audioPendente = null
        pendente?.invoke()
    }

    private fun cancelarLimiteAudio() {
        limiteAudio?.let(principal::removeCallbacks)
        limiteAudio = null
    }

    fun pararAudio() {
        try {
            mp3?.stop()
        } catch (_: Exception) {
        }
        encerrarAudio()
    }

    /**
     * Perda de foco de áudio (`AUDIOFOCUS_LOSS` ou `..._LOSS_TRANSIENT`).
     *
     * Para o TTS e o MP3 da voz externa na hora, solta o foco e avisa quem
     * esperava o fim para o serviço não ficar parado. A próxima fala pede o
     * foco de novo normalmente.
     */
    fun pausarPorPerdaDeFoco() {
        pendente = null
        val retornos = aoTerminar.values.toList()
        aoTerminar.clear()
        falasAtivas.clear()
        pararAudio()
        try {
            tts?.stop()
        } catch (_: Exception) {
        }
        JarvisFocoAudio.soltarTudo(appContext)
        retornos.forEach { principal.post { it() } }
    }

    fun parar() {
        pendente = null
        aoTerminar.clear()
        falasAtivas.clear()
        pararAudio()
        try {
            tts?.stop()
        } catch (_: Exception) {
        }
        // Gesto de parar: ninguém mais está falando, então o foco sai inteiro
        // e a música volta ao volume normal.
        JarvisFocoAudio.soltarTudo(appContext)
    }

    /**
     * Troca o motor de síntese e reinicia o TextToSpeech com ele.
     *
     * Se o motor não iniciar, `onInit` volta ao padrão e preenche o aviso.
     */
    fun definirMotor(pacote: String): Boolean {
        val limpo = JarvisMotorDeVoz.definir(appContext, pacote)
        motorPreferido = limpo
        reabrirMotor(JarvisMotorDeVoz.escolher(appContext))
        return true
    }

    /**
     * Reavalia o motor quando a persona muda.
     *
     * No ULTRON, o Google é trocado por outro motor instalado; ao voltar ao
     * JARVIS, o preferido volta. Só reinicia se o pacote pedido mudou.
     */
    fun aplicarPersona(): Boolean {
        val pedido = JarvisMotorDeVoz.escolher(appContext)
        if (pedido == motorEscolhido) return false
        reabrirMotor(pedido)
        return true
    }

    private fun reabrirMotor(pacote: String) {
        motorEscolhido = pacote
        tentandoPadrao = false
        avisoMotor = ""
        erro = ""
        pronto = false
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (_: Exception) {
        }
        tts = TextToSpeech(appContext, this, pacote.ifBlank { null })
    }

    /**
     * Desliga o motor de síntese até precisar dele.
     *
     * Com a voz externa no comando, o aparelho não precisa manter o
     * TextToSpeech iniciado; ele volta em [garantirMotor] quando a voz local
     * for realmente usada. A preferência e o motor escolhido continuam.
     */
    fun liberarMotor(): Boolean {
        if (tts == null) return false
        shutdown()
        motorEmUso = ""
        temPortugues = false
        vozEscolhida = ""
        return true
    }

    fun status(): Map<String, Any> = run {
        // A tela de timbre precisa do motor; abrir o status conta como uso.
        garantirMotor()
        mapOf(
        "available" to (tts != null),
        "ready" to pronto,
        "engine" to motorEmUso,
        "voice" to vozEscolhida,
        "error" to erro,
        "timbre" to JarvisTimbre.id(appContext),
        "foco" to JarvisFocoAudio.estado(),
        "motorPreferido" to motorPreferido,
        "motorEscolhido" to motorEscolhido,
        "modoUltron" to JarvisMotorDeVoz.ehUltron(appContext),
        "motorEmUso" to motorEmUso,
        "motorGoogle" to JarvisMotorDeVoz.ehGoogle(motorEmUso),
        "temPortugues" to temPortugues,
        "avisoMotor" to avisoMotor,
        "motores" to JarvisMotorDeVoz.instalados(appContext, motorEmUso, temPortugues),
        )
    }

    fun shutdown() {
        pendente = null
        aoTerminar.clear()
        falasAtivas.clear()
        pararAudio()
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (_: Exception) {
        }
        tts = null
        pronto = false
        JarvisFocoAudio.definirAvisoDePerda(null)
        JarvisFocoAudio.soltarTudo(appContext)
    }
}
