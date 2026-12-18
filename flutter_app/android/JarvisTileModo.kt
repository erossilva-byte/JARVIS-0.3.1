package com.jarvis.nova

import android.app.PendingIntent
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/**
 * Tile de configurações rápidas para trocar de persona — Fase 5.5 do roteiro.
 *
 * O tile mostra quem está no comando (JARVIS ou ULTRON) e, na linha de baixo,
 * para onde o toque leva. O toque não troca a persona por conta própria: ele
 * abre o app com a ação `com.jarvis.nova.ACAO_TILE`, e o Flutter desenha o
 * mesmo takeover da voz, do atalho e da pílula, com a origem “tile de
 * configurações”. Assim a troca tem som, cor e linha, e a memória não é tocada.
 *
 * Os rótulos são os mesmos de `lib/core/tile_modo.dart`.
 */
class JarvisTileModo : TileService() {
    companion object {
        /** Ação que abre o takeover no app; igual a `TileDoModo.acaoAndroid`. */
        const val ACAO_TILE = "com.jarvis.nova.ACAO_TILE"
        const val ROTULO_JARVIS = "JARVIS"
        const val ROTULO_ULTRON = "ULTRON"
        const val DICA_PARA_ULTRON = "Trocar para ULTRON"
        const val DICA_PARA_JARVIS = "Trocar para JARVIS"
    }

    override fun onStartListening() {
        super.onStartListening()
        atualizar()
    }

    override fun onClick() {
        super.onClick()
        atualizar()
        val destino = Intent(this, MainActivity::class.java).apply {
            action = ACAO_TILE
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val pendente = PendingIntent.getActivity(
                    this,
                    0,
                    destino,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                startActivityAndCollapse(pendente)
            } else {
                @Suppress("DEPRECATION")
                startActivityAndCollapse(destino)
            }
        } catch (_: Exception) {
            // Sem permissão para colapsar o painel ou sem atividade: o tile
            // apenas atualiza o rótulo; a troca não acontece pela metade.
        }
    }

    /** Redesenha o tile com a persona lida das preferências do app. */
    private fun atualizar() {
        val tile: Tile = qsTile ?: return
        val ultron = JarvisTextosDoModo.ehUltron(this)
        try {
            tile.label = if (ultron) ROTULO_ULTRON else ROTULO_JARVIS
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                tile.subtitle = if (ultron) DICA_PARA_JARVIS else DICA_PARA_ULTRON
            }
            tile.state = if (ultron) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val icone = Icon.createWithResource(this, R.drawable.ic_tile_modo)
                tile.icon = icone
            }
            tile.updateTile()
        } catch (_: Exception) {
            // Tile indisponível em algum launcher: não é motivo para quebrar.
        }
    }
}
