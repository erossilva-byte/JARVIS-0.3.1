package com.jarvis.nova

/**
 * Detector híbrido — Fase 3 (combina KWS + ASR pt-BR).
 *
 * Espelha `flutter_app/lib/core/detector_hibrido.dart`: o KWS é o gatilho
 * principal (rápido, barato); o ASR pt-BR confirma a grafia e reduz falso
 * positivo. O resultado final só acorda quando os dois concordam (ou quando
 * o KWS é forte o suficiente sozinho). Nunca acorda por voz insegura.
 *
 * Regras puras, testáveis sem emulador. Dart puro e Kotlin devem concordar.
 */
enum class ResultadoDetector { ACORDAR, IGNORAR, CONFIRMAR_COM_ASR }

object DetectorHibrido {
    /** Limiar mínimo de confiança do KWS para acordar sozinho (sem ASR). */
    const val LIMIAR_KWS_SOZINHO = 0.85

    /** KWS confiável (>= limiar) → acorda; caso contrário pede confirmação ASR. */
    fun porKws(confiancaKws: Double): ResultadoDetector {
        if (confiancaKws.isNaN() || confiancaKws.isInfinite()) return ResultadoDetector.IGNORAR
        if (confiancaKws >= LIMIAR_KWS_SOZINHO) return ResultadoDetector.ACORDAR
        if (confiancaKws >= 0.5) return ResultadoDetector.CONFIRMAR_COM_ASR
        return ResultadoDetector.IGNORAR
    }

    /** Combina KWS e ASR: acorda só se o ASR confirma a grafia do ULTRON. */
    fun combinar(confiancaKws: Double, grafiaAsr: String?): ResultadoDetector {
        val decisaoKws = porKws(confiancaKws)
        if (decisaoKws == ResultadoDetector.ACORDAR) return ResultadoDetector.ACORDAR
        if (decisaoKws == ResultadoDetector.IGNORAR) return ResultadoDetector.IGNORAR
        // KWS pede confirmação: ASR precisa confirmar a grafia.
        if (grafiaAsr != null && GrafiasUltron.aceita(grafiaAsr)) {
            return ResultadoDetector.ACORDAR
        }
        return ResultadoDetector.IGNORAR
    }

    /** Texto de log curto. */
    fun resumo(r: ResultadoDetector): String = when (r) {
        ResultadoDetector.ACORDAR -> "acordar"
        ResultadoDetector.IGNORAR -> "ignorar"
        ResultadoDetector.CONFIRMAR_COM_ASR -> "confirmar com ASR"
    }
}
