package com.jarvis.nova

import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Portão de energia por RMS adaptativo — Fase 2, bloco 2D.
 *
 * Decide se um bloco PCM 16 bits tem fala, acompanhando devagar o piso de
 * ruído do ambiente. É puro: não abre microfone, não usa Android e não aloca
 * por bloco — dá para testar com blocos sintéticos (silêncio, fala, silêncio)
 * sem emulador.
 *
 * A abertura exige RMS acima de [FATOR_ABERTURA] vezes o ruído; o fechamento
 * só acontece abaixo de [FATOR_FECHAMENTO] vezes. A histerese evita que o
 * portão fique piscando no fim de cada sílaba.
 */
class PortaoDeEnergia(val taxa: Int = 16000) {
    companion object {
        /** Piso inicial de ruído (0.006 ≈ -44 dBFS). */
        const val RUIDO_INICIAL = 0.006f
        /** Piso mínimo; silêncio digital absoluto não deixa o limiar em zero. */
        const val RUIDO_MINIMO = 0.004f
        /** Acima de 3x o ruído ambiente, conta como fala. */
        const val FATOR_ABERTURA = 3.0f
        /** Enquanto o portão está aberto, basta passar de 1,8x o ruído. */
        const val FATOR_FECHAMENTO = 1.8f
        /** Teto do piso aprendido: ambiente muito barulhento não vira surdo. */
        const val RUIDO_MAXIMO = 0.04f
        /** Suavização do piso de ruído (só no silêncio). */
        const val ALFA_RUIDO = 0.05f
    }

    /** Verdadeiro quando o último bloco manteve o portão aberto. */
    var abriu: Boolean = false
        private set

    /** Silêncio seguido, em milissegundos, desde o último bloco com fala. */
    var silencioMs: Int = 0
        private set

    /** Piso de ruído aprendido até agora. */
    var ruido: Float = RUIDO_INICIAL
        private set

    /** Portão fechado? */
    fun fechou(): Boolean = !abriu

    /**
     * Processa um bloco PCM 16 bits (mono, na taxa do construtor).
     *
     * Devolve true quando o bloco conta como fala. Não aloca: só soma quadrados
     * e atualiza o estado.
     */
    fun temFala(bloco: ShortArray): Boolean {
        if (bloco.isEmpty() || taxa <= 0) return false
        var soma = 0.0
        for (amostra in bloco) {
            val x = amostra / 32768.0
            soma += x * x
        }
        val rms = sqrt(soma / bloco.size).toFloat()
        val quadroMs = max(1, bloco.size * 1000 / taxa)
        val limiarAbre = max(RUIDO_MINIMO, ruido * FATOR_ABERTURA)
        val limiarFecha = max(RUIDO_MINIMO * 0.8f, ruido * FATOR_FECHAMENTO)
        if (rms >= limiarAbre || (abriu && rms >= limiarFecha)) {
            abriu = true
            silencioMs = 0
            return true
        }
        silencioMs += quadroMs
        abriu = false
        // O piso de ruído só acompanha o silêncio, devagar e com teto.
        ruido = min(RUIDO_MAXIMO, ruido * (1f - ALFA_RUIDO) + rms * ALFA_RUIDO)
        if (ruido < RUIDO_MINIMO) ruido = RUIDO_MINIMO
        return false
    }

    /** Volta ao estado inicial depois de um trecho descartado ou avaliado. */
    fun reiniciar() {
        abriu = false
        silencioMs = 0
        ruido = RUIDO_INICIAL
    }
}
