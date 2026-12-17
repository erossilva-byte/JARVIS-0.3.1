package com.jarvis.nova

import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager

/**
 * Roteador de entrada de áudio — Fase 7 do roteiro.
 *
 * Lê as entradas que o Android informa (microfone do aparelho, fone com fio,
 * Bluetooth) e grava a escolha nas preferências do Flutter, na mesma chave que
 * o detector lê. Quem aplica a escolha é o `JarvisKwsEngine`, com
 * `AudioRecord.setPreferredDevice`: o Android só deixa uma captura escolher o
 * microfone, não existe troca global.
 *
 * Sem a entrada pedida, o sistema continua no microfone padrão — nada falha e
 * nada é prometido.
 */
object JarvisEntradaAudio {

    private const val PREFS = "FlutterSharedPreferences"
    private const val CHAVE = "flutter.jarvis.entrada.audio"

    const val AUTO = "auto"
    const val APARELHO = "aparelho"
    const val FONE = "fone"
    const val BLUETOOTH = "bluetooth"

    private val VALORES = setOf(AUTO, APARELHO, FONE, BLUETOOTH)

    /** Escolha gravada; valor desconhecido volta ao automático. */
    fun preferencia(contexto: Context): String = try {
        val valor = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(CHAVE, AUTO) ?: AUTO
        if (valor in VALORES) valor else AUTO
    } catch (_: Exception) {
        AUTO
    }

    /** Grava a escolha e devolve o valor realmente aceito. */
    fun definirPreferencia(contexto: Context, valor: String): String {
        val seguro = if (valor in VALORES) valor else AUTO
        try {
            contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(CHAVE, seguro).apply()
        } catch (_: Exception) {
            // Sem armazenamento a escolha vale só nesta sessão; nada quebra.
        }
        return seguro
    }

    /** Tipo de dispositivo do Android para o nome guardado; 0 quando é auto. */
    fun tipoDe(nome: String): Int = when (nome) {
        FONE -> AudioDeviceInfo.TYPE_WIRED_HEADSET
        BLUETOOTH -> AudioDeviceInfo.TYPE_BLUETOOTH_SCO
        APARELHO -> AudioDeviceInfo.TYPE_BUILTIN_MIC
        else -> 0
    }

    /**
     * Entradas de captura agora, sem repetir tipo.
     *
     * A lista é do sistema: o app só a traduz. USB conta como fone com fio.
     */
    fun disponiveis(contexto: Context): List<Map<String, Any>> {
        val am = contexto.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return emptyList()
        val vistos = mutableSetOf<String>()
        val saida = mutableListOf<Map<String, Any>>()
        try {
            for (info in am.getDevices(AudioManager.GET_DEVICES_INPUTS)) {
                val tipo = when (info.type) {
                    AudioDeviceInfo.TYPE_BUILTIN_MIC -> APARELHO
                    AudioDeviceInfo.TYPE_WIRED_HEADSET,
                    AudioDeviceInfo.TYPE_USB_HEADSET,
                    AudioDeviceInfo.TYPE_USB_DEVICE -> FONE
                    AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> BLUETOOTH
                    else -> continue
                }
                if (!vistos.add(tipo)) continue
                val nome = info.productName?.toString()?.trim().orEmpty()
                saida.add(
                    mapOf(
                        "tipo" to tipo,
                        "nome" to nome.ifEmpty {
                            when (tipo) {
                                FONE -> "Fone com fio"
                                BLUETOOTH -> "Bluetooth"
                                else -> "Microfone do aparelho"
                            }
                        },
                    )
                )
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return saida
    }

    /** Estado para a tela: disponíveis e escolha gravada. */
    fun estado(contexto: Context): Map<String, Any> = mapOf(
        "disponiveis" to disponiveis(contexto),
        "preferida" to preferencia(contexto),
    )

    /** Dispositivo do tipo pedido, quando o aparelho tem um conectado agora. */
    fun dispositivo(contexto: Context, tipo: Int): AudioDeviceInfo? {
        if (tipo == 0) return null
        val am = contexto.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return null
        return try {
            am.getDevices(AudioManager.GET_DEVICES_INPUTS).firstOrNull { it.type == tipo }
        } catch (_: Exception) {
            null
        }
    }
}
