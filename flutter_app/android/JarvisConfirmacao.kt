package com.jarvis.nova

import android.view.accessibility.AccessibilityNodeInfo
import java.text.Normalizer
import java.util.Locale

/**
 * Confere na tela o que o Android já fez.
 *
 * O segundo plano não tem Flutter para ler a tela: quando a ligação sai daqui
 * (com o app fechado), a única prova de que a chamada começou é a tela do
 * telefone. Este objeto lê a árvore de acessibilidade por alguns segundos,
 * procura o pacote do telefone e um sinal de chamada ("Chamando", "Encerrar
 * chamada"…) e devolve — ou não — a confirmação.
 *
 * A mesma lista de pacotes e de sinais vive em `core/confirmacao.dart`, que é
 * quem confirma no app aberto; o teste `confirmacao_paridade_test.dart` falha
 * se as duas divergirem.
 *
 * O que este arquivo não faz: discar, tocar em nada, mexer no áudio ou dizer
 * "chamando" sem ter visto.
 */
object JarvisConfirmacao {

    /** Pacotes que, na tela, são o telefone. */
    val PACOTES_DE_CHAMADA = listOf(
        "com.android.dialer",
        "com.google.android.dialer",
        "com.android.incallui",
        "com.android.server.telecom",
        "com.android.phone",
        "com.samsung.android.dialer",
        "com.samsung.android.incallui",
        "com.miui.phone",
        "com.oneplus.dialer",
        "com.oplus.dialer",
        "com.huawei.contacts",
    )

    /** Textos que só aparecem quando a chamada está acontecendo. */
    val SINAIS_DE_CHAMADA = listOf(
        "chamando",
        "discando",
        "a chamar",
        "calling",
        "dialing",
        "ligando",
        "encerrar chamada",
        "end call",
        "desligar chamada",
    )

    private const val PASSO_MS = 400L

    data class Resultado(val confirmado: Boolean, val motivo: String = "")

    /** O pacote é o do telefone? */
    fun ehDiscador(pacote: String): Boolean {
        val limpo = normalizar(pacote)
        if (limpo.isEmpty()) return false
        return PACOTES_DE_CHAMADA.any { limpo == it || limpo.startsWith("$it.") }
    }

    /**
     * Espera a tela de chamada aparecer, no máximo [esperaMs].
     *
     * Bloqueia no máximo o prazo; quem chama já está fora da thread da
     * interface. Motivos: `sem_servico`, `sem_tela`, `fora_do_discador`,
     * `sem_sinal` ou `confirmado`.
     */
    fun chamada(esperaMs: Long = 3000L): Resultado {
        if (!JarvisAcessibilidade.servicoLigado()) return Resultado(false, "sem_servico")
        val limite = System.currentTimeMillis() + esperaMs
        var viuTela = false
        var viuDiscador = false
        while (System.currentTimeMillis() < limite) {
            try {
                val raiz = JarvisAcessibilidade.raizVisivel()
                if (raiz != null) {
                    viuTela = true
                    val pacote = raiz.packageName?.toString().orEmpty()
                    val nos = mutableListOf<AccessibilityNodeInfo>()
                    coletar(raiz, nos, 0)
                    val sinal = nos.any { no ->
                        val texto = normalizar(no.text?.toString().orEmpty())
                        val descricao = normalizar(no.contentDescription?.toString().orEmpty())
                        SINAIS_DE_CHAMADA.any { texto.contains(it) || descricao.contains(it) }
                    }
                    if (sinal) return Resultado(true, "confirmado")
                    if (ehDiscador(pacote)) viuDiscador = true
                }
            } catch (_: Exception) {
                // Nó reciclado ou janela trocando; tenta no próximo passo.
            }
            try {
                Thread.sleep(PASSO_MS)
            } catch (_: InterruptedException) {
                return Resultado(false, "sem_sinal")
            }
        }
        return when {
            !viuTela -> Resultado(false, "sem_tela")
            viuDiscador -> Resultado(false, "sem_sinal")
            else -> Resultado(false, "fora_do_discador")
        }
    }

    /** A frase falada: só diz "chamando" com a tela confirmando. */
    fun frase(destino: String, numero: String, resultado: Resultado): String {
        val quem = if (numero.isBlank()) destino else "$destino ($numero)"
        if (resultado.confirmado) return "Chamando $quem — confirmei no app de telefone."
        return when (resultado.motivo) {
            "sem_servico" -> "Disquei para $quem. Não confirmei na tela porque o " +
                "serviço de acessibilidade está desligado."
            "sem_tela" -> "Disquei para $quem, mas não havia tela para conferir."
            "fora_do_discador" -> "Disquei para $quem, mas a tela que vi não é a do " +
                "telefone. Confira no aparelho."
            else -> "Disquei para $quem, mas a tela não mostrou a chamada. " +
                "Confira no telefone."
        }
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
