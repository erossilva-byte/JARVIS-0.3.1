package com.jarvis.nova

import android.content.Context

/**
 * Perfis de timbre da voz, guardados no próprio aparelho.
 *
 * O tom e o ritmo são os mesmos valores de `core/timbre_voz.dart`; o teste
 * `tests/test_timbre_flutter.py` confere a paridade para a tela não prometer um
 * timbre diferente do que a síntese usa.
 *
 * O grave é o timbre original do app (0,72) com ritmo acelerado (1,12): a fala
 * antiga, a 0,88, ficava lenta demais. Nada aqui envia dados e nenhum perfil
 * cria voz nova: só ajusta `setPitch` e `setSpeechRate`.
 */
object JarvisTimbre {
    const val PREFS = "jarvis_voz"
    private const val CHAVE = "timbre"

    const val PADRAO = "grave"

    /**
     * Voz local do ULTRON: tom mais grave e ritmo próprio, aplicado só com a
     * persona ULTRON ativa.
     *
     * São os mesmos valores de `pitchUltronLocal` e `velocidadeUltronLocal` em
     * `core/persona.dart`; o contrato do bloco confere a paridade. Não é um
     * perfil da lista: a tela de timbre continua sendo do JARVIS.
     */
    const val PERSONA_ULTRON = "ultron"
    const val ULTRON_PITCH = 0.55f
    const val ULTRON_VELOCIDADE = 1.02f

    /** Preferências do Flutter: é onde a persona ativa fica gravada. */
    private const val PREFS_FLUTTER = "FlutterSharedPreferences"
    private const val CHAVE_PERSONA = "flutter.jarvis.persona.ativa"

    data class Perfil(
        val id: String,
        val nome: String,
        val pitch: Float,
        val velocidade: Float,
    )

    val PERFIS = listOf(
        Perfil("grave", "Grave", 0.72f, 1.12f),
        Perfil("natural", "Natural", 1.0f, 1.28f),
        Perfil("agil", "Ágil", 1.15f, 1.45f),
        Perfil("rapida", "Rápida", 1.0f, 1.6f),
    )

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Perfil do ULTRON, para a voz local dele não soar como o JARVIS. */
    fun perfilUltron(): Perfil =
        Perfil(PERSONA_ULTRON, "ULTRON", ULTRON_PITCH, ULTRON_VELOCIDADE)

    /**
     * Persona ativa gravada pelo app (`jarvis.persona.ativa`).
     *
     * O serviço de segundo plano fala sem o Flutter de pé: sem esta leitura, o
     * ULTRON responderia no timbre do JARVIS quando o app estivesse fechado.
     * Valor ausente ou ilegível vira JARVIS — nunca começar em ULTRON.
     */
    fun personaAtiva(context: Context): String = try {
        val salvo = context
            .getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
            .getString(CHAVE_PERSONA, "")
            .orEmpty()
            .trim()
            .lowercase()
        if (salvo == PERSONA_ULTRON) PERSONA_ULTRON else "jarvis"
    } catch (_: Exception) {
        "jarvis"
    }

    fun perfil(id: String?): Perfil =
        PERFIS.firstOrNull { it.id == id?.trim()?.lowercase() } ?: PERFIS.first()

    /** Perfil de uma persona: o ULTRON tem timbre próprio, o JARVIS o escolhido. */
    fun perfilDaPersona(context: Context, persona: String?): Perfil =
        if (persona?.trim()?.lowercase() == PERSONA_ULTRON) {
            perfilUltron()
        } else {
            perfil(id(context))
        }

    /** Perfil gravado no aparelho (padrão quando nunca escolheram). */
    fun id(context: Context): String =
        perfil(prefs(context).getString(CHAVE, PADRAO)).id

    /** Grava o perfil e devolve o id realmente guardado. */
    fun definir(context: Context, id: String?): String {
        val seguro = perfil(id).id
        prefs(context).edit().putString(CHAVE, seguro).apply()
        return seguro
    }

    /** Estado para a tela: id atual e a lista com tom e ritmo. */
    fun estado(context: Context): Map<String, Any> = mapOf(
        "timbre" to id(context),
        "padrao" to PADRAO,
        "perfis" to PERFIS.map { perfil ->
            mapOf(
                "id" to perfil.id,
                "nome" to perfil.nome,
                "pitch" to perfil.pitch,
                "velocidade" to perfil.velocidade,
            )
        },
    )
}
