package com.jarvis.nova

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Notificação nativa do briefing (Fase 5).
 *
 * O resumo é coletado no Flutter quando o app abre ou retoma. Depois de
 * coletar, o Dart chama `notificar` por aqui: o Android mostra o resumo na
 * barra e o toque abre o app. É uma notificação de aviso, não de envio: nada
 * é respondido nem apagado por ela.
 *
 * Sem a permissão de notificações (Android 13+) o Android recusa e a resposta
 * devolve `ok = false` com o motivo; o cartão na tela inicial continua
 * mostrando o mesmo resumo.
 */
object JarvisBriefing {
    const val CANAL = "com.jarvis.nova/briefing"
    const val CANAL_AVISOS = "jarvis_briefing_avisos"
    const val ID_AVISO = 59001

    fun notificar(contexto: Context, titulo: String, texto: String): Map<String, Any> {
        if (texto.isBlank()) {
            return mapOf(
                "ok" to false,
                "mensagem" to "Briefing vazio: não há o que notificar.",
            )
        }
        return try {
            val gerenciador =
                contexto.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 26 &&
                gerenciador.getNotificationChannel(CANAL_AVISOS) == null
            ) {
                val canal = NotificationChannel(
                    CANAL_AVISOS,
                    "Resumo do dia",
                    NotificationManager.IMPORTANCE_DEFAULT,
                )
                canal.description = "Aviso do resumo do dia do JARVIS Nova"
                gerenciador.createNotificationChannel(canal)
            }
            val abrir = Intent(contexto, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val pendente = PendingIntent.getActivity(
                contexto,
                ID_AVISO,
                abrir,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0),
            )
            val construtor = if (Build.VERSION.SDK_INT >= 26) {
                Notification.Builder(contexto, CANAL_AVISOS)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(contexto)
            }
            construtor
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle(titulo.ifBlank { "Resumo do dia" })
                .setContentText(texto)
                .setStyle(Notification.BigTextStyle().bigText(texto))
                .setContentIntent(pendente)
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_EVENT)
            if (Build.VERSION.SDK_INT < 26) {
                @Suppress("DEPRECATION")
                construtor.setPriority(Notification.PRIORITY_DEFAULT)
            }
            gerenciador.notify(ID_AVISO, construtor.build())
            mapOf("ok" to true, "mensagem" to "Notificação do briefing enviada.")
        } catch (e: Exception) {
            mapOf(
                "ok" to false,
                "mensagem" to "Não consegui mostrar a notificação: " +
                    (e.message ?: e.javaClass.simpleName),
            )
        }
    }

    fun cancelar(contexto: Context) {
        try {
            val gerenciador =
                contexto.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            gerenciador.cancel(ID_AVISO)
        } catch (_: Exception) {
            // Sem canal de notificação não há aviso para apagar.
        }
    }
}
