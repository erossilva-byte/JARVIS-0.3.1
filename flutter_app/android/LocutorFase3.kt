package com.jarvis.nova

/**
 * Refinamentos do locutor — Fase 3 (qualidade, limiar mínimo, fallback PIN).
 *
 * Espelha `flutter_app/lib/core/locutor_fase3.dart`: verifica qualidade mínima
 * do áudio antes de cadastrar/comparar; o limiar não pode ser baixado abaixo
 * do piso (evita aceitar qualquer voz); fallback para PIN quando a voz não
 * confirma (nunca acorda por voz insegura).
 */
enum class ResultadoLocutorFinal { COMPATIVEL, INCONCLUSIVO_PEDIR_PIN }

object LocutorFase3 {
    /** Duração mínima de áudio aceita (ms). Abaixo disso, inconclusivo. */
    const val DURACAO_MINIMA_MS = 800

    /** Energia mínima (RMS) para considerar que há voz e não só silêncio. */
    const val ENERGIA_MINIMA = 0.01

    /** Piso absoluto do limiar: nem com controle o usuário pode ir abaixo disso. */
    const val LIMIAR_PISO = 0.50

    /** Texto do fallback para PIN. */
    const val TEXTO_FALLBACK_PIN =
        "A voz não confirmou quem fala. Digite o PIN para acordar o assistente."

    /** O áudio tem qualidade suficiente para cadastrar/comparar? */
    fun audioQualidadeOk(duracaoMs: Int, energiaRms: Double): Boolean {
        if (duracaoMs < DURACAO_MINIMA_MS) return false
        if (energiaRms.isNaN() || energiaRms.isInfinite()) return false
        if (energiaRms < ENERGIA_MINIMA) return false
        return true
    }

    /** Limiar final: piso + faixa segura do JarvisLocutor, arredondado ao passo 0,02. */
    fun limiarFinal(valor: Double): Double {
        val comPiso = if (valor < LIMIAR_PISO) LIMIAR_PISO else valor
        val seguro = JarvisLocutor.seguroLimiar(comPiso.toFloat()).toDouble()
        // arredonda ao passo 0,02, dentro da faixa
        val passo = 0.02
        val passos = kotlin.math.round((seguro - JarvisLocutor.LIMIAR_MINIMO) / passo)
        return JarvisLocutor.seguroLimiar(
            (JarvisLocutor.LIMIAR_MINIMO + passos * passo).toFloat()
        ).toDouble()
    }

    /** Decisão final com qualidade e fallback para PIN. */
    fun decidir(audioOk: Boolean, similaridade: Double?, limiar: Double = JarvisLocutor.LIMIAR_PADRAO.toDouble()): ResultadoLocutorFinal {
        if (!audioOk) return ResultadoLocutorFinal.INCONCLUSIVO_PEDIR_PIN
        val seguro = limiarFinal(limiar)
        val sim = similaridade
        if (sim == null || sim.isNaN()) return ResultadoLocutorFinal.INCONCLUSIVO_PEDIR_PIN
        if (sim >= seguro) return ResultadoLocutorFinal.COMPATIVEL
        return ResultadoLocutorFinal.INCONCLUSIVO_PEDIR_PIN
    }
}
