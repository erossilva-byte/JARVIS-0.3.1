package com.jarvis.nova

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

/**
 * Mantém a ilha dinâmica viva com o app fechado.
 *
 * A janela da ilha é uma sobreposição do processo do app. Sem um serviço em
 * primeiro plano o Android pode encerrar o processo quando o JARVIS sai da
 * tela, e a ilha some junto. Este serviço leve segura o processo enquanto a
 * ilha estiver ligada e reabre a janela salva ao iniciar.
 */
class JarvisIlhaService : Service() {
    companion object {
        private const val CANAL = "jarvis_ilha_servico"
        private const val NOTIFICACAO = 14710

        fun iniciar(contexto: Context) {
            try {
                val intent = Intent(contexto, JarvisIlhaService::class.java)
                ContextCompat.startForegroundService(contexto, intent)
            } catch (_: Exception) {
                // Sem permissão de serviço em primeiro plano, a ilha segue
                // enquanto o app estiver aberto.
            }
        }

        fun parar(contexto: Context) {
            try {
                contexto.stopService(Intent(contexto, JarvisIlhaService::class.java))
            } catch (_: Exception) {
                // Serviço já encerrado.
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        criarCanal()
        val notificacao = construirNotificacao()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICACAO,
                    notificacao,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
                )
            } else {
                startForeground(NOTIFICACAO, notificacao)
            }
        } catch (_: Exception) {
            // Sem permissão de notificação o serviço segue tentando manter a
            // ilha enquanto o app estiver aberto.
        }
        JarvisIlha.iniciarSeSalva(applicationContext, iniciarServico = false)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        JarvisIlha.iniciarSeSalva(applicationContext, iniciarServico = false)
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun criarCanal() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val gerenciador = getSystemService(NotificationManager::class.java)
            val canal = NotificationChannel(
                CANAL,
                "Ilha dinâmica",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Mantém a ilha do JARVIS visível com o app fechado."
            }
            gerenciador.createNotificationChannel(canal)
        }
    }

    private fun construirNotificacao(): Notification {
        val abertura = packageManager.getLaunchIntentForPackage(packageName)
        val destino = abertura?.let {
            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            PendingIntent.getActivity(
                this,
                NOTIFICACAO,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
        return NotificationCompat.Builder(this, CANAL)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setColor(JarvisTema.atual(this).primaria)
            .setContentTitle("J.A.R.V.I.S. · Ilha dinâmica")
            .setContentText("Ilha ativa com o app fechado")
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .apply { if (destino != null) setContentIntent(destino) }
            .build()
    }
}
