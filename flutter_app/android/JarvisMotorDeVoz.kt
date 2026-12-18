package com.jarvis.nova

import android.content.Context
import android.content.Intent
import android.speech.tts.TextToSpeech

/**
 * Motor de síntese de voz escolhido nas Ajustes (Fase 3 do roteiro).
 *
 * O Android deixa mais de um motor de TTS instalado (o do Google e outros).
 * Aqui fica a preferência gravada no aparelho e a lista dos motores que o
 * sistema informa. Quem troca o motor de verdade é `JarvisVoz`, que reinicia o
 * `TextToSpeech` com o pacote escolhido; se o motor preferido não iniciar, ele
 * volta ao padrão e registra o aviso.
 *
 * O Android não diz por motor se ele fala português; só o motor em uso é
 * consultado em `JarvisVoz`, por isso `portugues` só aparece no motor em uso.
 */
object JarvisMotorDeVoz {
    const val PREFS = "jarvis_voz"
    private const val CHAVE = "motor"

    /** Pacote conhecido do motor de síntese do Google. */
    const val GOOGLE = "com.google.android.tts"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Pacote preferido; vazio significa o motor padrão do aparelho. */
    fun preferido(context: Context): String =
        prefs(context).getString(CHAVE, "").orEmpty().trim()

    /** Grava o preferido e devolve o pacote guardado. */
    fun definir(context: Context, pacote: String?): String {
        val limpo = pacote.orEmpty().trim()
        prefs(context).edit().putString(CHAVE, limpo).apply()
        return limpo
    }

    private const val PREFS_FLUTTER = "FlutterSharedPreferences"
    private const val CHAVE_PERSONA = "flutter.jarvis.persona.modo"

    /** Persona em vigor no aparelho: "ultron" ou "jarvis". */
    fun persona(context: Context): String = try {
        context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
            .getString(CHAVE_PERSONA, "jarvis")?.trim()?.lowercase() ?: "jarvis"
    } catch (_: Exception) {
        "jarvis"
    }

    /** `true` quando o modo ULTRON está ativo. */
    fun ehUltron(context: Context): Boolean = persona(context) == "ultron"

    /** Motor padrão do sistema, quando o Android informa. */
    fun padraoDoSistema(context: Context): String = try {
        android.provider.Settings.Secure.getString(
            context.contentResolver,
            android.provider.Settings.Secure.TTS_DEFAULT_SYNTH
        ).orEmpty().trim()
    } catch (_: Exception) {
        ""
    }

    /**
     * Pacote a passar ao TextToSpeech.
     *
     * Preferido instalado → padrão do sistema → no ULTRON, o Google é trocado
     * pelo primeiro motor não-Google instalado. Vazio é o padrão do aparelho.
     */
    fun escolher(context: Context): String {
        val pacotes = instalados(context)
            .mapNotNull { it["pacote"] as? String }
            .filter { it.isNotBlank() }
        val pref = preferido(context)
        var escolhido = if (pref.isNotBlank() && pacotes.contains(pref)) pref else ""
        if (escolhido.isBlank()) {
            val padrao = padraoDoSistema(context)
            if (padrao.isNotBlank() && pacotes.contains(padrao)) escolhido = padrao
        }
        if (ehUltron(context) && ehGoogle(escolhido)) {
            val outro = pacotes.firstOrNull { !ehGoogle(it) }
            if (outro != null) escolhido = outro
        }
        return escolhido
    }

    /** `true` quando o pacote é do motor do Google. */
    fun ehGoogle(pacote: String): Boolean {
        val p = pacote.trim().lowercase()
        return p == GOOGLE ||
            (p.contains("google") && (p.contains("tts") || p.contains("speech")))
    }

    /**
     * Motores de síntese instalados, como o Android informa.
     *
     * Sem `portugues` para os outros motores: o Android não responde isso sem
     * inicializar cada um. O motor em uso recebe o valor consultado.
     */
    fun instalados(
        context: Context,
        emUso: String = "",
        portuguesEmUso: Boolean = false,
    ): List<Map<String, Any>> {
        val intent = Intent(TextToSpeech.Engine.INTENT_ACTION_TTS_SERVICE)
        val servicos = try {
            context.packageManager.queryIntentServices(intent, 0)
        } catch (_: Exception) {
            emptyList()
        }
        val vistos = mutableSetOf<String>()
        val saida = mutableListOf<Map<String, Any>>()
        for (servico in servicos) {
            val pacote = servico.serviceInfo?.packageName?.trim().orEmpty()
            if (pacote.isEmpty() || !vistos.add(pacote)) continue
            val rotulo = try {
                servico.loadLabel(context.packageManager).toString()
            } catch (_: Exception) {
                pacote
            }
            val item = mutableMapOf<String, Any>(
                "pacote" to pacote,
                "rotulo" to rotulo
            )
            if (emUso.isNotEmpty() && pacote == emUso) {
                item["portugues"] = portuguesEmUso
            }
            saida.add(item)
        }
        return saida
    }
}
