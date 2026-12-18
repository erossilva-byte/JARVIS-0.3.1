package com.jarvis.nova

import android.content.Context

/**
 * Textos do serviço em segundo plano por persona — Fase 5.3 do roteiro.
 *
 * A notificação fixa e os avisos de alta prioridade diziam “JARVIS” mesmo com
 * o ULTRON no comando. As frases aqui são as mesmas de
 * `lib/core/textos_do_servico.dart`; o contrato do bloco 186 confere que os
 * dois lados não divergem.
 */
object JarvisTextosDoModo {
    private const val PREFS_FLUTTER = "FlutterSharedPreferences"
    private const val CHAVE_PERSONA = "flutter.jarvis.persona.modo"

    /** `true` quando o modo ULTRON está ativo. */
    fun ehUltron(context: Context): Boolean = try {
        context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
            .getString(CHAVE_PERSONA, "jarvis")?.trim()?.lowercase() == "ultron"
    } catch (_: Exception) {
        false
    }

    /** Nome na notificação fixa do serviço. */
    fun nomeApp(context: Context): String =
        if (ehUltron(context)) "ULTRON" else "J.A.R.V.I.S. Nova"

    /** Título do aviso de alta prioridade quando o JARVIS acorda. */
    fun tituloAtivo(context: Context): String =
        if (ehUltron(context)) "ULTRON no comando" else "JARVIS ativo"

    /** Texto da notificação fixa enquanto ouve o comando. */
    fun ouvindo(context: Context): String = if (ehUltron(context)) {
        "ULTRON no comando · ouvindo"
    } else {
        "JARVIS ativo · ouvindo sua pergunta ou comando"
    }

    /** Pedido curto no aviso, logo depois de acordar. */
    fun pedido(context: Context): String =
        if (ehUltron(context)) "Diga o comando." else "Pergunte ou dê um comando…"

    /** Repetição quando o reconhecedor não entendeu. */
    fun naoEntendi(context: Context): String = if (ehUltron(context)) {
        "Não entendi. Repita."
    } else {
        "Não entendi. Fale de novo, por favor…"
    }

    /** Pedido de confirmação antes de tocar na tela. */
    fun confirmarToque(context: Context): String = if (ehUltron(context)) {
        "Confirme: confirmar ou cancelar."
    } else {
        "Confirme o toque: diga confirmar ou cancelar."
    }

    /** Aviso enquanto executa um toque na tela. */
    fun agindoNaTela(context: Context): String =
        if (ehUltron(context)) "Agindo na tela." else "Agindo na tela…"

    /** Frase de abertura com o alvo: “Abrindo a visão…”. */
    fun abrindo(context: Context, alvo: String): String {
        val limpo = alvo.trim()
        return if (limpo.isEmpty()) "Abrindo…" else "Abrindo $limpo…"
    }
}
