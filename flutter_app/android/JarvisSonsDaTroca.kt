package com.jarvis.nova

import android.content.Context
import android.media.MediaPlayer
import java.io.File

/**
 * Sons do takeover entre personas — Fase 5.4 do roteiro.
 *
 * Os arquivos ficam em `assets/sons/` e vão dentro do APK como assets do
 * Flutter. Cada um é copiado para o cache e tocado pelo MediaPlayer, um depois
 * do outro. Nome fora da lista fechada nunca é aberto.
 */
object JarvisSonsDaTroca {
    private val PERMITIDOS = setOf(
        "sfx_mode_switch.wav",
        "sfx_jarvis_takeover.wav",
        "sfx_jarvis_retake.wav",
    )

    private var atual: MediaPlayer? = null
    private var fila: List<String> = emptyList()
    private var indice = 0

    /** `true` quando o arquivo está na lista fechada. */
    fun seguro(arquivo: String): Boolean = arquivo in PERMITIDOS

    /**
     * Toca os [arquivos] em ordem, um depois do outro.
     *
     * Devolve quantos arquivos válidos entraram na fila; zero quando nenhum.
     */
    @Synchronized
    fun tocar(context: Context, arquivos: List<String>): Int {
        parar()
        val validos = arquivos.filter { seguro(it) }
        if (validos.isEmpty()) return 0
        fila = validos
        indice = 0
        tocarProximo(context.applicationContext)
        return validos.size
    }

    /** Para o som em andamento e esvazia a fila. */
    @Synchronized
    fun parar() {
        fila = emptyList()
        indice = 0
        try {
            atual?.stop()
        } catch (_: Exception) {
        }
        try {
            atual?.release()
        } catch (_: Exception) {
        }
        atual = null
    }

    private fun tocarProximo(app: Context) {
        if (indice >= fila.size) return
        val arquivo = fila[indice++]
        try {
            // Assets do Flutter vão no APK; a cópia no cache deixa o MediaPlayer abrir.
            val bytes = app.assets.open("flutter_assets/assets/sons/$arquivo")
                .use { it.readBytes() }
            val temp = File(app.cacheDir, arquivo)
            temp.writeBytes(bytes)
            val player = MediaPlayer()
            atual = player
            player.setDataSource(temp.absolutePath)
            player.setOnCompletionListener {
                try {
                    it.release()
                } catch (_: Exception) {
                }
                if (atual === it) atual = null
                tocarProximo(app)
            }
            player.setOnErrorListener { p, _, _ ->
                try {
                    p.release()
                } catch (_: Exception) {
                }
                if (atual === p) atual = null
                tocarProximo(app)
                true
            }
            player.prepare()
            player.start()
        } catch (_: Exception) {
            tocarProximo(app)
        }
    }
}
