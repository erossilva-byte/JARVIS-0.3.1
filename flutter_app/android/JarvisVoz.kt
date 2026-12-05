package com.jarvis.nova

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import android.provider.Settings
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
    private val principal = Handler(Looper.getMainLooper())
    /** MP3 da voz externa em reprodução; nulo quando a voz local é a que fala. */
    private var mp3: MediaPlayer? = null

    /**
     * Foco de áudio e ducking.
     *
     * Quem fala tem a palavra: o app pede foco transitório (que manda os outros
     * players abaixarem) e, porque app de música que ignora o foco existe, a
     * música do usuário ainda é abaixada na mão e devolvida ao volume original
     * quando a fala acaba. Sem isso o JARVIS falava por cima da música.
     */
    private val audio =
        appContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private var comFoco = false
    private var volumeDoUsuario = -1
    private var focoPedido: AudioFocusRequest? = null
    private var falasAbertas = 0

    /** Persona da última fala: escolhe o timbre local (o ULTRON é mais grave). */
    private var personaAtual = ""

    /** Quem espera o fim do MP3 atual (a fala em fluxo espera para não cortar). */
    private var audioPendente: (() -> Unit)? = null

    /** Rede de segurança: MP3 travado não segura a fala para sempre. */
    private var limiteAudio: Runnable? = null
    /** Quem avisar quando a fala terminar (o microfone volta depois disso). */
    private val aoTerminar = ConcurrentHashMap<String, () -> Unit>()

    init {
        tts = TextToSpeech(appContext, this)
    }

    override fun onInit(status: Int) {
        if (status != TextToSpeech.SUCCESS) {
            erro = "A síntese de voz do Android não iniciou."
            pendente = null
            return
        }
        val motor = tts ?: return
        val ptBr = Locale("pt", "BR")
        val disponivel = motor.isLanguageAvailable(ptBr)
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

            /**
             * Fala cortada (resposta nova, parar, MP3 assumindo) também libera a
             * espera: sem isto o serviço ficava aguardando um fim que não vinha
             * e o volume da música continuava abaixado.
             */
            override fun onStop(utteranceId: String?, interrupted: Boolean) {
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
        val retorno = aoTerminar.remove(utteranceId)
        deixarAudio()
        if (retorno != null) principal.post { retorno() }
    }

    /** Volume da música enquanto o JARVIS fala: baixo o bastante para entender. */
    private val nivelDuck = 0.3f

    /** Pede o foco de áudio e abaixa a música antes de falar. */
    private fun assumirAudio() {
        val gerenciador = audio
        if (gerenciador != null) {
            if (!comFoco) comFoco = pedirFoco(gerenciador)
            try {
                val maximo = gerenciador.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                val atual = gerenciador.getStreamVolume(AudioManager.STREAM_MUSIC)
                if (volumeDoUsuario < 0 && atual > 0) {
                    volumeDoUsuario = atual
                    val alvo = maxOf(1, (maximo * nivelDuck).toInt())
                    if (atual > alvo) {
                        gerenciador.setStreamVolume(AudioManager.STREAM_MUSIC, alvo, 0)
                    }
                }
            } catch (_: Exception) {
                // Volume protegido pelo aparelho: o foco sozinho já vale.
            }
        }
        falasAbertas++
    }

    /** Devolve a música e o foco quando a última fala terminou. */
    private fun deixarAudio() {
        if (falasAbertas > 0) falasAbertas--
        if (falasAbertas > 0) return
        val gerenciador = audio
        if (gerenciador != null) {
            try {
                if (volumeDoUsuario >= 0) {
                    gerenciador.setStreamVolume(
                        AudioManager.STREAM_MUSIC, volumeDoUsuario, 0
                    )
                }
            } catch (_: Exception) {
                // Volume protegido: nada a devolver.
            }
            try {
                val pedido = focoPedido
                if (pedido != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    gerenciador.abandonAudioFocusRequest(pedido)
                } else {
                    @Suppress("DEPRECATION")
                    gerenciador.abandonAudioFocus(null)
                }
            } catch (_: Exception) {
                // Já abandonado.
            }
        }
        focoPedido = null
        comFoco = false
        volumeDoUsuario = -1
    }

    /** Foco transitório: os outros players abaixam, e perdê-lo cala o JARVIS. */
    private fun pedirFoco(gerenciador: AudioManager): Boolean = try {
        val ouvinte = { mudanca: Int ->
            if (mudanca == AudioManager.AUDIOFOCUS_LOSS ||
                mudanca == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT
            ) {
                // Chamada ou outro app tomou o áudio: cala em vez de falar por cima.
                parar()
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val pedido = AudioFocusRequest
                .Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANT)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
                .setOnAudioFocusChangeListener { mudanca -> ouvinte(mudanca) }
                .build()
            focoPedido = pedido
            gerenciador.requestAudioFocus(pedido) ==
                AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            gerenciador.requestAudioFocus(
                { mudanca -> ouvinte(mudanca) },
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK,
            ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
    } catch (_: Exception) {
        false
    }

    /**
     * Fala uma frase do fluxo sem cortar a anterior: entra no fim da fila do
     * sintetizador. É o caminho da voz do aparelho quando a resposta é falada
     * por partes.
     */
    fun falarEmFila(texto: String, persona: String = ""): Boolean {
        val limpo = texto.trim()
        if (limpo.isEmpty()) return false
        val alvo = personaDe(persona)
        personaAtual = alvo
        if (!pronto) {
            pendente = limpo
            return erro.isEmpty()
        }
        val motor = tts ?: return false
        aplicarTimbre(motor, alvo)
        val volume = if (JarvisSensores.modoNoturno(appContext)) {
            JarvisSensores.VOLUME_NOTURNO
        } else {
            1f
        }
        val parametros = android.os.Bundle().apply {
            putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, volume)
        }
        // Antes de falar: para o MP3 da voz externa (nada de duas vozes ao
        // mesmo tempo) e assume o áudio.
        pararAudio()
        assumirAudio()
        val falou = motor.speak(
            limpo,
            TextToSpeech.QUEUE_ADD,
            parametros,
            "jarvis-" + UUID.randomUUID().toString()
        ) == TextToSpeech.SUCCESS
        if (!falou) deixarAudio()
        return falou
    }

    /**
     * Fala o texto e, opcionalmente, avisa quando o áudio termina de sair.
     * `aoTerminar` roda na thread principal e também é chamado quando a síntese
     * falha, para o serviço nunca ficar parado esperando.
     */
    fun falar(
        texto: String,
        persona: String = "",
        aoTerminar: (() -> Unit)? = null,
    ): Boolean {
        val limpo = texto.trim()
        if (limpo.isEmpty()) {
            aoTerminar?.invoke()
            return false
        }
        val alvo = personaDe(persona)
        personaAtual = alvo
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
        // Persona primeiro: o ULTRON fala mais grave mesmo sem internet.
        aplicarTimbre(motor, alvo)
        val id = "jarvis-" + UUID.randomUUID().toString()
        if (aoTerminar != null) this.aoTerminar[id] = aoTerminar
        // Modo noturno: a mesma resposta sai mais baixa, sem silenciar de vez.
        val volume = if (JarvisSensores.modoNoturno(appContext)) {
            JarvisSensores.VOLUME_NOTURNO
        } else {
            1f
        }
        val parametros = android.os.Bundle().apply {
            putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, volume)
        }
        // Mesma troca de turno do fluxo: o MP3 anterior cala antes de o
        // aparelho falar, e o áudio é assumido até o fim desta fala.
        pararAudio()
        assumirAudio()
        val falou =
            motor.speak(limpo, TextToSpeech.QUEUE_FLUSH, parametros, id) == TextToSpeech.SUCCESS
        if (!falou) {
            this.aoTerminar.remove(id)?.invoke()
            deixarAudio()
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

    private fun aplicarTimbre(motor: TextToSpeech): Boolean =
        aplicarTimbre(motor, personaAtual)

    /**
     * Aplica o timbre da persona: o ULTRON tem o dele, o JARVIS usa o perfil
     * escolhido na tela. Chamado antes de cada fala, então a troca de persona
     * vale na resposta seguinte, sem reiniciar o app.
     */
    private fun aplicarTimbre(motor: TextToSpeech, persona: String): Boolean {
        val perfil = JarvisTimbre.perfilDaPersona(appContext, persona)
        return try {
            motor.setPitch(perfil.pitch)
            motor.setSpeechRate(perfil.velocidade)
            true
        } catch (_: Exception) {
            false
        }
    }

    /** Persona pedida na fala; sem argumento, usa a gravada no aparelho. */
    private fun personaDe(argumento: String): String =
        argumento.trim().ifEmpty { JarvisTimbre.personaAtiva(appContext) }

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
            // E a voz do aparelho cala: a frase nova é esta, não a anterior.
            try {
                tts?.stop()
            } catch (_: Exception) {
            }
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
            // Só assume depois de o arquivo estar pronto para tocar.
            assumirAudio()
            mp3 = player
            player.start()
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
        val tinhaMp3 = mp3 != null
        try {
            mp3?.release()
        } catch (_: Exception) {
        }
        mp3 = null
        // Devolve música e foco só quando este MP3 realmente tinha assumido.
        if (tinhaMp3) deixarAudio()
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

    fun parar() {
        pendente = null
        aoTerminar.clear()
        pararAudio()
        try {
            tts?.stop()
        } catch (_: Exception) {
        }
        // Parar é o fim de tudo: devolve a música na hora, sem esperar
        // callback de uma fala que o Android pode nem avisar que morreu.
        falasAbertas = 0
        deixarAudio()
    }

    /** A voz pt-BR do motor está instalada? Sem ela não há fala offline. */
    fun ptBrDisponivel(): Boolean {
        val motor = tts ?: return false
        return try {
            motor.isLanguageAvailable(Locale("pt", "BR")) >= TextToSpeech.LANG_AVAILABLE
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Abre a tela do sistema onde a voz do idioma é baixada ou escolhida.
     *
     * O app não baixa nada: o pacote de voz é do Android e a pessoa decide na
     * tela dele. Tenta as telas conhecidas até uma abrir.
     */
    fun abrirAjustesVoz(): Boolean {
        val telas = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            listOf(
                Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
                Intent("com.android.settings.TTS_SETTINGS"),
                Intent(Settings.ACTION_SETTINGS),
            )
        } else {
            listOf(
                Intent("com.android.settings.TTS_SETTINGS"),
                Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
            )
        }
        for (intent in telas) {
            try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                appContext.startActivity(intent)
                return true
            } catch (_: Exception) {
                // Tenta a próxima tela até uma abrir.
            }
        }
        return false
    }

    fun status(): Map<String, Any> = mapOf(
        "available" to (tts != null),
        "ready" to pronto,
        "engine" to (tts?.defaultEngine ?: ""),
        "voice" to vozEscolhida,
        "error" to erro,
        "timbre" to JarvisTimbre.id(appContext),
    )

    fun shutdown() {
        pendente = null
        aoTerminar.clear()
        pararAudio()
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (_: Exception) {
        }
        falasAbertas = 0
        deixarAudio()
        tts = null
        pronto = false
    }
}
