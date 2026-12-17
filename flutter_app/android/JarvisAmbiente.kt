package com.jarvis.nova

import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.KeyguardManager
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import java.util.concurrent.Executor

/**
 * Ambiente da tela para a pílula — bloco 195.
 *
 * O bloco 194 fez a pílula ler bateria, mídia, lanterna e escuta. Faltavam as
 * regras de convivência da Fase 4 do roteiro: esconder na tela de bloqueio e
 * em vídeo/jogo, e mostrar o indicador de privacidade (microfone/câmera em uso).
 *
 * Quem decide o que fazer com isto é o Dart (`core/ilha.dart` e
 * `core/ambiente_da_pilula.dart`); este arquivo só informa o que o Android deixa:
 * - **tela bloqueada**: `KeyguardManager.isKeyguardLocked`, conferido a cada
 *   leitura (não depende de permissão);
 * - **app em foco**: o último pacote visto pelo serviço de acessibilidade
 *   (`JarvisAcessibilidade.pacoteEmFoco()`); sem o serviço ligado fica vazio e
 *   a pílula não esconde nada;
 * - **microfone/câmera em uso**: `AppOpsManager.startWatchingActive`, só na
 *   API 30+ (`Build.VERSION_CODES.R`). Sem esse Android (ou se o sistema
 *   recusar) `privacidadeDisponivel` fica falso: a pílula não acende indicador
 *   que não veio do sistema.
 *
 * Limite honesto: em Android sem a permissão privilegiada `WATCH_APPOPS` o
 * sistema pode informar só o uso do próprio app; o indicador do sistema
 * (ponto verde) continua sendo a fonte oficial para os outros apps.
 */
object JarvisAmbiente {
    private val principal = Handler(Looper.getMainLooper())
    private val executor = Executor { tarefa -> principal.post(tarefa) }

    @Volatile
    private var microfoneEmUso = false

    @Volatile
    private var cameraEmUso = false

    @Volatile
    private var vigiando = false

    /** Estado do ambiente agora, sem inventar o que o Android não informou. */
    fun ler(contexto: Context): Map<String, Any> {
        val base = contexto.applicationContext
        garantirVigilancia(base)
        val bloqueada = try {
            val guarda = base.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            guarda.isKeyguardLocked
        } catch (_: Exception) {
            false
        }
        val disponivel = vigiando
        val alarme = lerProximoAlarme(base)
        return mapOf(
            "telaBloqueada" to bloqueada,
            "appEmFoco" to JarvisAcessibilidade.pacoteEmFoco(),
            "microfoneEmUso" to (disponivel && microfoneEmUso),
            "cameraEmUso" to (disponivel && cameraEmUso),
            "privacidadeDisponivel" to disponivel,
            "proximoAlarme" to mapOf(
                "disponivel" to true,
                "quandoMs" to alarme.first,
                "rotulo" to alarme.second,
            ),
        )
    }

    /**
     * Próximo alarme do aparelho (bloco 199).
     *
     * Duas fontes: `AlarmManager.nextAlarmClock` dá o horário exato quando o
     * app do relógio usa `AlarmClockInfo`; `Settings.System.NEXT_ALARM_FORMATTED`
     * dá o texto que o próprio Android mostra na tela de bloqueio e continua
     * valendo quando só o texto existe. Sem nenhuma das duas, `quandoMs = 0` e
     * rótulo vazio — e o Dart escreve “nenhum alarme ligado”, não inventa.
     */
    private fun lerProximoAlarme(base: Context): Pair<Long, String> {
        val quando = try {
            val gerenciador = base.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            gerenciador.nextAlarmClock?.triggerTime ?: 0L
        } catch (_: Exception) {
            0L
        }
        val rotulo = try {
            Settings.System.getString(
                base.contentResolver,
                Settings.System.NEXT_ALARM_FORMATTED,
            ).orEmpty().trim()
        } catch (_: Exception) {
            ""
        }
        return quando to rotulo
    }

    /** Assina uma vez o aviso de microfone/câmera ativos (API 30+). */
    @Synchronized
    private fun garantirVigilancia(base: Context) {
        if (vigiando) return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        try {
            val ops = base.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            ops.startWatchingActive(
                arrayOf(AppOpsManager.OPSTR_RECORD_AUDIO, AppOpsManager.OPSTR_CAMERA),
                executor,
            ) { op, _uid, _pacote, ativo ->
                when (op) {
                    AppOpsManager.OPSTR_RECORD_AUDIO -> microfoneEmUso = ativo
                    AppOpsManager.OPSTR_CAMERA -> cameraEmUso = ativo
                }
            }
            vigiando = true
        } catch (_: Exception) {
            // Sem permissão ou API: a pílula segue sem indicador (disponivel=false).
            vigiando = false
        }
    }
}
