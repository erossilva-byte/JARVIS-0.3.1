package com.jarvis.nova

import android.content.Context
import android.view.accessibility.AccessibilityNodeInfo
import java.text.Normalizer
import java.util.Locale

/**
 * Toca no primeiro resultado da busca do app de música que confere com a faixa.
 *
 * `MEDIA_PLAY_FROM_SEARCH` é pedido, não garantia: quando o app só abre a
 * busca, nenhuma faixa começa. Com o serviço de acessibilidade autorizado, o
 * JARVIS procura na tela do app ([pacote] — Spotify, Deezer, YouTube Music)
 * um resultado cujo título confere com a faixa pedida e toca nele — uma vez
 * só, no primeiro que confere. A regra é a mesma para os três apps.
 *
 * A regra de honestidade é a mesma do envio assistido e da rota: tocar no
 * resultado não é sucesso. Quem confirma é a sessão de mídia, no chamador
 * (`JarvisAparelho.verificarFaixa`); aqui só se diz se o toque saiu.
 *
 * O que este arquivo **não** faz: agir sem o serviço autorizado, tocar em
 * botão genérico ("Músicas", "Tocar"), trocar de app ou tocar mais de uma vez.
 */
object JarvisFaixaSemToque {

    /** Intervalo entre duas olhadas na tela. */
    private const val PASSO_MS = 350L

    data class Resultado(
        val tentou: Boolean,
        val tocou: Boolean,
        val situacao: String = "",
    )

    /**
     * Espera até [esperaMs] aparecer na tela do app [pacote] um resultado que
     * confere com [faixa] e toca nele.
     *
     * Bloqueia no máximo [esperaMs]; quem chama já está fora da thread da
     * interface. `situacao` é um dos valores que o núcleo Dart lê: `tocado`,
     * `sem_resultado`, `recusado`, `sem_servico` ou `interrompido`.
     */
    fun tocar(
        contexto: Context,
        pacote: String,
        faixa: String,
        esperaMs: Long = 6000L,
    ): Resultado {
        val alvo = normalizar(faixa)
        if (alvo.isEmpty()) return Resultado(false, false, "sem_resultado")
        if (!JarvisAcessibilidade.servicoLigado()) {
            return Resultado(false, false, "sem_servico")
        }
        val limite = System.currentTimeMillis() + esperaMs
        while (System.currentTimeMillis() < limite) {
            try {
                val raiz = JarvisAcessibilidade.raizVisivel()
                if (raiz != null && (pacote.isBlank() ||
                        raiz.packageName?.toString() == pacote)
                ) {
                    val nos = mutableListOf<AccessibilityNodeInfo>()
                    coletar(raiz, nos, 0)
                    val achado = nos.firstOrNull { resultadoDaFaixa(it, alvo) }
                    if (achado != null) {
                        val clicavel = clicavel(achado)
                        val feito = clicavel?.performAction(
                            AccessibilityNodeInfo.ACTION_CLICK
                        ) == true
                        return Resultado(
                            true, feito, if (feito) "tocado" else "recusado"
                        )
                    }
                }
            } catch (_: Exception) {
                // Nó reciclado ou janela trocando; tenta de novo no próximo passo.
            }
            try {
                Thread.sleep(PASSO_MS)
            } catch (_: InterruptedException) {
                return Resultado(true, false, "interrompido")
            }
        }
        return Resultado(true, false, "sem_resultado")
    }

    /** Rótulos genéricos da busca que não são uma faixa. */
    private val GENERICOS = setOf(
        "musicas", "artistas", "albuns", "playlists", "mostrar tudo",
        "tudo", "filtros", "recentes", "seguindo", "tocar", "play",
        "pesquisar", "buscar", "resultados", "podcasts", "episodios",
    )

    private fun resultadoDaFaixa(
        no: AccessibilityNodeInfo,
        alvo: String,
    ): Boolean {
        if (no.isPassword || no.isEditable || !no.isVisibleToUser) return false
        val texto = normalizar(no.text?.toString().orEmpty())
        val descricao = normalizar(no.contentDescription?.toString().orEmpty())
        return confere(texto, alvo) || confere(descricao, alvo)
    }

    /**
     * O rótulo confere com a faixa: igual, título contido no pedido (ou o
     * contrário, por palavra inteira) ou todas as palavras longas do pedido
     * presentes no rótulo. Palavra curta ("de", "a") não decide sozinha.
     */
    private fun confere(rotulo: String, alvo: String): Boolean {
        if (rotulo.length < 3 || rotulo in GENERICOS) return false
        if (rotulo == alvo) return true
        if (rotulo.length >= 4 && " $alvo ".contains(" $rotulo ")) return true
        if (alvo.length >= 4 && " $rotulo ".contains(" $alvo ")) return true
        val palavras = alvo.split(" ").filter { it.length >= 3 }
        return palavras.size >= 2 && palavras.all { " $rotulo ".contains(" $it ") }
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
        return semAcento
            .replace(Regex("[^a-z0-9]+"), " ")
            .trim()
            .replace(Regex("\\s+"), " ")
    }
}
