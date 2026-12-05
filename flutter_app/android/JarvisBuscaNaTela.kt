package com.jarvis.nova

import android.view.accessibility.AccessibilityNodeInfo
import java.text.Normalizer
import java.util.Locale

/**
 * Toca no primeiro resultado de uma busca, pelo serviço de acessibilidade.
 *
 * "Pesquisa e toca X" termina na tela de busca do Spotify: a busca abre, lista
 * os resultados e espera um toque. Este objeto faz esse toque — só nele — e
 * só depois de a tela do app pedido estar na frente.
 *
 * Regras para não tocar na coisa errada:
 *
 * * nada de campo de texto, senha ou nó invisível;
 * * fora os rótulos de navegação do app (Buscar, Início, Biblioteca, Filtros);
 * * prefere o que vem **depois** da barra de busca, que é onde a lista começa;
 * * uma vez por pedido, com prazo; se não achar, diz que não achou.
 */
object JarvisBuscaNaTela {

    private const val PASSO_MS = 400L

    /** Rótulos que são o app em volta da lista, nunca um resultado. */
    private val ROTULOS_DO_APP = setOf(
        "buscar", "search", "pesquisar", "procurar", "cancelar", "voltar",
        "inicio", "home", "sua biblioteca", "biblioteca", "perfil",
        "configuracoes", "filtros", "recentes", "tocando agora",
        "tocando agora no dispositivo", "ver tudo", "mostrar tudo",
    )

    data class Resultado(
        val tocou: Boolean,
        val motivo: String = "",
        val alvo: String = "",
    )

    /**
     * Espera a lista do app [pacote] e toca no primeiro resultado.
     *
     * Bloqueia no máximo [esperaMs]; quem chama já está fora da thread da
     * interface. Motivos: `sem_servico`, `sem_lista` ou `recusado`.
     */
    fun tocarPrimeiroResultado(pacote: String, esperaMs: Long = 6000L): Resultado {
        if (!JarvisAcessibilidade.servicoLigado()) {
            return Resultado(false, "sem_servico")
        }
        val limite = System.currentTimeMillis() + esperaMs
        var viuLista = false
        while (System.currentTimeMillis() < limite) {
            try {
                val raiz = JarvisAcessibilidade.raizVisivel()
                val pacoteDaTela = raiz?.packageName?.toString().orEmpty()
                if (raiz != null && (pacote.isBlank() || pacoteDaTela == pacote)) {
                    val nos = mutableListOf<AccessibilityNodeInfo>()
                    coletar(raiz, nos, 0)
                    val alvo = primeiroResultado(nos)
                    if (alvo != null) {
                        viuLista = true
                        val clicavel = clicavel(alvo)
                        if (clicavel != null &&
                            clicavel.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                        ) {
                            return Resultado(true, "tocado", textoDe(alvo))
                        }
                    }
                }
            } catch (_: Exception) {
                // Nó reciclado ou janela trocando; tenta no próximo passo.
            }
            try {
                Thread.sleep(PASSO_MS)
            } catch (_: InterruptedException) {
                break
            }
        }
        return Resultado(false, if (viuLista) "recusado" else "sem_lista")
    }

    /** Texto para o alto-falante quando o toque não aconteceu. */
    fun explicar(resultado: Resultado): String = when (resultado.motivo) {
        "sem_servico" -> "Não consigo tocar no resultado: o serviço de " +
            "acessibilidade está desligado."
        "sem_lista" -> "A busca abriu, mas não vi a lista de resultados a tempo."
        "recusado" -> "Achei um resultado, mas o app recusou o toque."
        else -> "Não consegui tocar no resultado da busca."
    }

    /**
     * Primeiro candidato a resultado, na ordem da árvore.
     *
     * A barra de busca é o primeiro campo editável; o que vem depois dela é,
     * na prática, a lista. Sem campo editável, vale a ordem da tela.
     */
    private fun primeiroResultado(nos: List<AccessibilityNodeInfo>): AccessibilityNodeInfo? {
        var inicio = 0
        for ((indice, no) in nos.withIndex()) {
            if (no.isEditable && no.isVisibleToUser) {
                inicio = indice + 1
                break
            }
        }
        for (indice in listOf(inicio, 0)) {
            for (i in indice until nos.size) {
                val no = nos[i]
                if (candidato(no)) return no
            }
        }
        return null
    }

    private fun candidato(no: AccessibilityNodeInfo): Boolean {
        if (no.isPassword || no.isEditable || !no.isVisibleToUser) return false
        val texto = textoDe(no)
        if (texto.length < 2 || texto.length > 80) return false
        val rotulo = normalizar(texto)
        if (rotulo in ROTULOS_DO_APP) return false
        if (rotulo.startsWith("resultados") || rotulo.startsWith("results")) return false
        return clicavel(no) != null
    }

    private fun textoDe(no: AccessibilityNodeInfo): String {
        val texto = no.text?.toString()?.trim().orEmpty()
        if (texto.isNotEmpty()) return texto
        return no.contentDescription?.toString()?.trim().orEmpty()
    }

    private fun clicavel(no: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        var atual: AccessibilityNodeInfo? = no
        var subiu = 0
        while (atual != null && !atual.isClickable && subiu < 4) {
            atual = atual.parent
            subiu++
        }
        return atual?.takeIf { it.isClickable && it.isVisibleToUser }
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
