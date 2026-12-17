package com.jarvis.nova

import android.content.Context
import android.view.accessibility.AccessibilityNodeInfo
import java.text.Normalizer
import java.util.Locale

/**
 * Toca em «Iniciar» na tela do app de mapa, pelo serviço de acessibilidade.
 *
 * O link de rota abre o app, mas o app ainda pode parar numa prévia esperando
 * um toque em «Iniciar». Com o serviço de acessibilidade autorizado, o JARVIS
 * procura esse botão só dentro do pacote do app que acabou de abrir e toca —
 * até 2 vezes, porque o botão pode aparecer antes de ficar habilitado.
 *
 * A regra de honestidade é a mesma do envio assistido: só diz que a navegação
 * começou quando a tela confirma — o botão «Iniciar» some ou aparecem as marcas
 * de navegação em andamento (encerrar, cancelar rota, sair…). Sem confirmação, o
 * resultado diz o que faltou.
 *
 * O que este arquivo **não** faz: agir sem o serviço autorizado, tocar em outro
 * botão, trocar de app ou insistir depois do prazo.
 */
object JarvisInicioDeRota {

    /** Intervalo entre duas olhadas na tela. */
    private const val PASSO_MS = 350L

    /** Total de toques em «Iniciar» na mesma tela (item 4.5 do roteiro). */
    const val MAX_TENTATIVAS = 2

    data class Resultado(
        val tentou: Boolean,
        val iniciou: Boolean,
        val situacao: String = "",
        val tentativas: Int = 1,
    )

    /**
     * Espera a tela do app [pacote] mostrar o botão «Iniciar» e toca nele.
     *
     * Bloqueia no máximo [esperaMs]; quem chama já está fora da thread da
     * interface. `situacao` é um dos valores que o núcleo Dart lê:
     * `iniciado`, `ja_navegando`, `sem_botao`, `recusado`, `sem_confirmacao`,
     * `sem_servico` ou `interrompido`.
     */
    fun iniciar(
        contexto: Context,
        pacote: String,
        esperaMs: Long = 6000L,
    ): Resultado {
        if (!JarvisAcessibilidade.servicoLigado()) {
            return Resultado(false, false, "sem_servico")
        }
        val limite = System.currentTimeMillis() + esperaMs
        var toques = 0
        var recusado = false
        while (System.currentTimeMillis() < limite) {
            try {
                val raiz = JarvisAcessibilidade.raizVisivel()
                if (raiz != null && (pacote.isBlank() ||
                        raiz.packageName?.toString() == pacote)
                ) {
                    val nos = mutableListOf<AccessibilityNodeInfo>()
                    coletar(raiz, nos, 0)
                    val botao = nos.firstOrNull { botaoIniciar(it) }
                    if (botao != null) {
                        if (toques >= MAX_TENTATIVAS) {
                            return Resultado(
                                true, false,
                                if (recusado) "recusado" else "sem_confirmacao",
                                toques
                            )
                        }
                        val clicavel = clicavel(botao)
                        val feito = clicavel?.performAction(
                            AccessibilityNodeInfo.ACTION_CLICK
                        ) == true
                        if (feito) {
                            toques++
                            Thread.sleep(700)
                            val depois = JarvisAcessibilidade.raizVisivel()
                            if (depois != null) {
                                val restantes = mutableListOf<AccessibilityNodeInfo>()
                                coletar(depois, restantes, 0)
                                if (navegando(restantes) ||
                                    restantes.none { botaoIniciar(it) }
                                ) {
                                    return Resultado(true, true, "iniciado", toques)
                                }
                            } else {
                                // A janela sumiu: não há como confirmar a navegação.
                                return Resultado(true, false, "sem_confirmacao", toques)
                            }
                        } else {
                            toques++
                            recusado = true
                        }
                    } else if (navegando(nos)) {
                        return Resultado(true, true, "ja_navegando", maxOf(1, toques))
                    }
                }
            } catch (_: Exception) {
                // Nó reciclado ou janela trocando; tenta de novo no próximo passo.
            }
            try {
                Thread.sleep(PASSO_MS)
            } catch (_: InterruptedException) {
                return Resultado(true, false, "interrompido", maxOf(1, toques))
            }
        }
        if (toques > 0 && recusado) return Resultado(true, false, "recusado", toques)
        if (toques > 0) return Resultado(true, false, "sem_confirmacao", toques)
        return Resultado(true, false, "sem_botao", 1)
    }

    /** Rótulos do botão que começa a navegação, já normalizados. */
    private val INICIAR = setOf(
        "iniciar", "iniciar agora", "iniciar rota", "iniciar navegacao",
        "iniciar viagem", "comecar", "comecar agora", "comecar rota",
        "comecar navegacao", "comecar viagem", "vamos", "vamos la",
        "ir", "ir agora", "navegar",
        "start", "start now", "start route", "start navigation",
        "start driving", "go", "go now", "navigate",
    )

    /** Marcas de que a navegação já está em andamento na tela. */
    private val NAVEGANDO = setOf(
        "encerrar", "encerrar rota", "encerrar navegacao", "encerrar viagem",
        "cancelar rota", "cancelar navegacao", "finalizar rota",
        "finalizar viagem", "sair da rota", "sair da navegacao",
        "fim da rota", "fim da navegacao", "parar", "parar navegacao",
        "parar rota", "parar viagem",
        "end", "end route", "end navigation", "stop", "stop navigation",
        "cancel route", "exit navigation", "finish",
    )

    private fun botaoIniciar(no: AccessibilityNodeInfo): Boolean {
        if (no.isPassword || no.isEditable || !no.isVisibleToUser) return false
        val rotulo = normalizar(no.text?.toString().orEmpty())
        val descricao = normalizar(no.contentDescription?.toString().orEmpty())
        return rotulo in INICIAR || descricao in INICIAR
    }

    private fun navegando(nos: List<AccessibilityNodeInfo>): Boolean =
        nos.any { no ->
            val rotulo = normalizar(no.text?.toString().orEmpty())
            val descricao = normalizar(no.contentDescription?.toString().orEmpty())
            rotulo in NAVEGANDO || descricao in NAVEGANDO
        }

    private fun clicavel(no: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        var atual: AccessibilityNodeInfo? = no
        var subiu = 0
        while (atual != null && !atual.isClickable && subiu < 4) {
            atual = atual.parent
            subiu++
        }
        return atual?.takeIf { it.isClickable }
    }

    private fun coletar(
        no: AccessibilityNodeInfo?,
        saida: MutableList<AccessibilityNodeInfo>,
        profundidade: Int,
    ) {
        if (no == null || profundidade > 16 || saida.size >= 200) return
        try {
            if (!no.isPassword && no.isVisibleToUser) saida.add(no)
            for (i in 0 until no.childCount) coletar(no.getChild(i), saida, profundidade + 1)
        } catch (_: Exception) {
            // Ramo reciclado; o resto da tela continua válido.
        }
    }

    private fun normalizar(texto: String): String {
        val semAcento = Normalizer.normalize(texto, Normalizer.Form.NFD)
            .replace(Regex("[\\u0300-\\u036f]"), "")
            .lowercase(Locale.ROOT)
        return semAcento.replace(Regex("\\s+"), " ").trim()
    }
}
