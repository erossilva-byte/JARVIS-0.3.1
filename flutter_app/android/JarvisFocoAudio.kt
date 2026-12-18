package com.jarvis.nova

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build

/**
 * Dono único do foco de áudio do JARVIS.
 *
 * Antes deste arquivo o app não pedia foco em lugar nenhum: a voz do aparelho
 * falava, o MP3 da voz externa tocava e o Spotify continuava no mesmo volume.
 * O resultado era o que o operador relatou — a voz do celular atropelando a
 * voz externa e a música sem abaixar.
 *
 * Aqui o pedido é `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`: a música do aparelho
 * abaixa sozinha enquanto o JARVIS fala e volta ao volume normal quando a
 * última tag é liberada. Tags nomeadas impedem que uma fala solte o foco da
 * outra (a fala do TTS e o MP3 externo têm tags diferentes, e as duas são
 * contadas).
 *
 * Não mexe em volume de stream, não silencia outros apps e não exige
 * permissão. Tudo aqui é best-effort: se o sistema negar o foco, o áudio toca
 * assim mesmo — o pior caso é o de antes.
 */
object JarvisFocoAudio {

    private val trava = Any()
    private val ativas = LinkedHashSet<String>()

    private var pedido: AudioFocusRequest? = null
    private var comFoco = false

    /** Quantas vezes o foco foi perdido por outro app (diagnóstico). */
    @Volatile
    private var perdas = 0

    /**
     * Aviso para quem está falando: outra coisa tomou o foco do som.
     *
     * É registrado por `JarvisVoz`; fica nulo quando ninguém está falando.
     */
    @Volatile
    private var aoPerderFoco: (() -> Unit)? = null

    /** Quem fala registra aqui o que fazer quando o foco é tomado. */
    fun definirAvisoDePerda(aviso: (() -> Unit)?) {
        aoPerderFoco = aviso
    }

    private val ouvinte = AudioManager.OnAudioFocusChangeListener { mudanca ->
        if (mudanca == AudioManager.AUDIOFOCUS_LOSS ||
            mudanca == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT
        ) {
            perdas++
            // Outro app tomou o foco: o pedido antigo não vale mais. Sem
            // isto, o próximo `pedir` devolveria "já tenho foco" e nunca
            // pediria de novo.
            synchronized(trava) {
                comFoco = false
                pedido = null
            }
            aoPerderFoco?.invoke()
        }
    }

    private fun gerenciador(contexto: Context): AudioManager? =
        contexto.applicationContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager

    /**
     * Pede o foco para a tag [tag]. Repetir a mesma tag não pede de novo.
     *
     * Devolve `true` quando o pedido foi aceito; `false` quando o sistema
     * negou (o áudio continua, só não abaixa a música).
     */
    fun pedir(contexto: Context?, tag: String): Boolean {
        val app = contexto?.applicationContext ?: return false
        if (tag.isBlank()) return false
        synchronized(trava) {
            val jaTinha = ativas.isNotEmpty()
            ativas.add(tag)
            if (jaTinha && comFoco) return true
            val am = gerenciador(app) ?: return false
            val aceito = try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val atributos = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                    val novo = AudioFocusRequest.Builder(
                        AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
                    )
                        .setAudioAttributes(atributos)
                        .setAcceptsDelayedFocusGain(false)
                        .setWillPauseWhenDucked(false)
                        .setOnAudioFocusChangeListener(ouvinte)
                        .build()
                    pedido = novo
                    am.requestAudioFocus(novo) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
                } else {
                    @Suppress("DEPRECATION")
                    am.requestAudioFocus(
                        ouvinte,
                        AudioManager.STREAM_MUSIC,
                        AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
                    ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
                }
            } catch (_: Exception) {
                false
            }
            comFoco = aceito
            return aceito
        }
    }

    /** Solta a tag; o foco só é abandonado quando não sobra nenhuma. */
    fun soltar(contexto: Context?, tag: String) {
        val app = contexto?.applicationContext ?: return
        synchronized(trava) {
            ativas.remove(tag)
            if (ativas.isNotEmpty() || !comFoco) return
            abandonar(app)
        }
    }

    /** Solta todas as tags — usado no gesto de parar e ao encerrar o serviço. */
    fun soltarTudo(contexto: Context?) {
        val app = contexto?.applicationContext ?: return
        synchronized(trava) {
            ativas.clear()
            if (!comFoco) return
            abandonar(app)
        }
    }

    private fun abandonar(app: Context) {
        val am = gerenciador(app)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                pedido?.let { am?.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                am?.abandonAudioFocus(ouvinte)
            }
        } catch (_: Exception) {
            // Sem foco para abandonar: nada a fazer.
        }
        pedido = null
        comFoco = false
    }

    /** Estado para a tela e para o diagnóstico de áudio. */
    fun estado(): Map<String, Any> = synchronized(trava) {
        mapOf(
            "comFoco" to comFoco,
            "tags" to ativas.toList(),
            "perdas" to perdas,
        )
    }
}
