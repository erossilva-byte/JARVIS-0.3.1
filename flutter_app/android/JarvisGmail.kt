package com.jarvis.nova

import android.content.Context
import android.net.Uri
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject

/**
 * Ponte do Gmail (Fase 4).
 *
 * Lista, lê, busca, cria rascunho, responde em rascunho, envia só com
 * confirmação explícita, arquiva, etiqueta e marca como lido. Todas as
 * respostas seguem o formato estruturado ok/dados/erro/codigo. Em 401 o
 * token é renovado uma vez; em falta de escopo a resposta diz qual falta.
 */
object JarvisGmail {
    const val RISCO_LEITURA = 0
    const val RISCO_MODIFICAR = 1
    const val RISCO_ENVIAR = 2

    private const val BASE = "https://gmail.googleapis.com/gmail/v1/users/me"

    fun exigeConfirmacao(acao: String): Boolean = acao == "enviar"

    fun risco(acao: String): Int = when (acao) {
        "enviar" -> RISCO_ENVIAR
        "rascunho", "responder", "arquivar", "etiquetar", "marcarLido" -> RISCO_MODIFICAR
        else -> RISCO_LEITURA
    }

    private fun faltaEscopo(escopo: String): Map<String, Any> =
        JarvisContaGoogle.erro(
            "sem_escopo",
            "A conta conectada não tem permissão para esta ação do Gmail. " +
            "Reconecte autorizando o escopo $escopo."
        )

    private fun falha(resposta: JarvisContaGoogle.RespostaApi): Map<String, Any> =
        JarvisContaGoogle.erro(
            JarvisContaGoogle.codigoDeHttp(resposta.status),
            JarvisContaGoogle.mensagemDoErro(resposta)
        )

    fun executar(contexto: Context, acao: String, args: Map<String, Any?>): Map<String, Any> {
        if (!JarvisContaGoogle.configurado(contexto)) {
            return JarvisContaGoogle.erro("nao_configurado", JarvisContaGoogle.AVISO_SEM_CLIENTE)
        }
        val estado = JarvisContaGoogle.estado(contexto)
        val dados = estado["dados"] as? Map<*, *>
        if (dados?.get("conectada") != true) {
            return JarvisContaGoogle.erro(
                "sem_conta",
                "Nenhuma conta Google conectada. Conecte em Ajustes ▸ Conta Google."
            )
        }
        return when (acao) {
            "listar", "buscar" -> {
                if (!JarvisContaGoogle.temEscopo(contexto, JarvisContaGoogle.ESCOPO_GMAIL_LEITURA)) {
                    return faltaEscopo(JarvisContaGoogle.ESCOPO_GMAIL_LEITURA)
                }
                listar(contexto, args)
            }
            "ler" -> {
                if (!JarvisContaGoogle.temEscopo(contexto, JarvisContaGoogle.ESCOPO_GMAIL_LEITURA)) {
                    return faltaEscopo(JarvisContaGoogle.ESCOPO_GMAIL_LEITURA)
                }
                ler(contexto, (args["id"] ?: "").toString())
            }
            "rascunho", "responder" -> {
                if (!JarvisContaGoogle.temEscopo(contexto, JarvisContaGoogle.ESCOPO_GMAIL_ENVIAR)) {
                    return faltaEscopo(JarvisContaGoogle.ESCOPO_GMAIL_ENVIAR)
                }
                criarRascunho(contexto, args)
            }
            "enviar" -> {
                if (args["confirmado"] != true) {
                    return JarvisContaGoogle.erro(
                        "confirmacao_obrigatoria",
                        "Enviar e-mail exige confirmação explícita."
                    )
                }
                if (!JarvisContaGoogle.temEscopo(contexto, JarvisContaGoogle.ESCOPO_GMAIL_ENVIAR)) {
                    return faltaEscopo(JarvisContaGoogle.ESCOPO_GMAIL_ENVIAR)
                }
                enviar(contexto, args)
            }
            "arquivar" -> {
                if (!JarvisContaGoogle.temEscopo(contexto, JarvisContaGoogle.ESCOPO_GMAIL_MODIFICAR)) {
                    return faltaEscopo(JarvisContaGoogle.ESCOPO_GMAIL_MODIFICAR)
                }
                modificar(contexto, (args["id"] ?: "").toString(), adicionar = emptyList(), remover = listOf("INBOX"))
            }
            "marcarLido" -> {
                if (!JarvisContaGoogle.temEscopo(contexto, JarvisContaGoogle.ESCOPO_GMAIL_MODIFICAR)) {
                    return faltaEscopo(JarvisContaGoogle.ESCOPO_GMAIL_MODIFICAR)
                }
                modificar(contexto, (args["id"] ?: "").toString(), adicionar = emptyList(), remover = listOf("UNREAD"))
            }
            "etiquetar" -> {
                if (!JarvisContaGoogle.temEscopo(contexto, JarvisContaGoogle.ESCOPO_GMAIL_MODIFICAR)) {
                    return faltaEscopo(JarvisContaGoogle.ESCOPO_GMAIL_MODIFICAR)
                }
                val rotulo = (args["rotulo"] ?: "").toString().trim()
                if (rotulo.isEmpty()) {
                    return JarvisContaGoogle.erro("invalido", "Informe o rótulo do Gmail (ID da etiqueta).")
                }
                modificar(contexto, (args["id"] ?: "").toString(), adicionar = listOf(rotulo), remover = emptyList())
            }
            else -> JarvisContaGoogle.erro("invalido", "Ação do Gmail desconhecida: $acao")
        }
    }

    private fun listar(contexto: Context, args: Map<String, Any?>): Map<String, Any> {
        val consulta = (args["consulta"] ?: "").toString().trim()
        val limite = ((args["limite"] as? Number)?.toInt() ?: 5).coerceIn(1, 10)
        val url = "$BASE/messages?maxResults=$limite" +
            if (consulta.isEmpty()) "" else "&q=${Uri.encode(consulta)}"
        val resposta = JarvisContaGoogle.requisicaoAutenticada(contexto, "GET", url)
        if (resposta.status !in 200..299) return falha(resposta)
        val ids = try {
            val json = JSONObject(resposta.corpo)
            val lista = json.optJSONArray("messages") ?: JSONArray()
            (0 until lista.length()).mapNotNull { i -> lista.optJSONObject(i)?.optString("id") }
        } catch (_: Exception) {
            return JarvisContaGoogle.erro("invalido", "Resposta de lista do Gmail ilegível.")
        }
        val itens = mutableListOf<Map<String, Any?>>()
        for (id in ids) {
            val item = buscarMensagem(contexto, id, "metadata")
            if (item != null) itens.add(item)
        }
        return JarvisContaGoogle.ok(mapOf("itens" to itens, "consulta" to consulta))
    }

    private fun buscarMensagem(contexto: Context, id: String, formato: String): Map<String, Any?>? {
        val url = "$BASE/messages/${Uri.encode(id)}?format=$formato" +
            if (formato == "metadata") "&metadataHeaders=From&metadataHeaders=Subject" else ""
        val resposta = JarvisContaGoogle.requisicaoAutenticada(contexto, "GET", url)
        if (resposta.status !in 200..299) return null
        return try {
            lerJson(JSONObject(resposta.corpo))
        } catch (_: Exception) {
            null
        }
    }

    private fun ler(contexto: Context, id: String): Map<String, Any> {
        if (id.isEmpty()) return JarvisContaGoogle.erro("invalido", "Informe o ID do e-mail.")
        val url = "$BASE/messages/${Uri.encode(id)}?format=full"
        val resposta = JarvisContaGoogle.requisicaoAutenticada(contexto, "GET", url)
        if (resposta.status !in 200..299) return falha(resposta)
        return try {
            val json = JSONObject(resposta.corpo)
            JarvisContaGoogle.ok(lerJson(json))
        } catch (_: Exception) {
            JarvisContaGoogle.erro("invalido", "Resposta do e-mail ilegível.")
        }
    }

    private fun criarRascunho(contexto: Context, args: Map<String, Any?>): Map<String, Any> {
        val para = (args["para"] ?: "").toString().trim()
        if (para.isEmpty()) return JarvisContaGoogle.erro("invalido", "Informe para quem é o e-mail.")
        val corpo = (args["corpo"] ?: "").toString()
        val assunto = (args["assunto"] ?: "").toString()
        val threadId = (args["threadId"] ?: "").toString()
        val respostaA = (args["respostaA"] ?: "").toString()
        val mime = montarMime(para, assunto, corpo, respostaA)
        val mensagem = JSONObject().put("raw", base64url(mime))
        if (threadId.isNotEmpty()) mensagem.put("threadId", threadId)
        val requisicao = JSONObject().put("message", mensagem).toString()
        val resposta = JarvisContaGoogle.requisicaoAutenticada(
            contexto, "POST", "$BASE/drafts", requisicao, "application/json"
        )
        if (resposta.status !in 200..299) return falha(resposta)
        val id = try { JSONObject(resposta.corpo).optString("id") } catch (_: Exception) { "" }
        return JarvisContaGoogle.ok(mapOf("id" to id, "para" to para, "assunto" to assunto))
    }

    private fun enviar(contexto: Context, args: Map<String, Any?>): Map<String, Any> {
        val para = (args["para"] ?: "").toString().trim()
        if (para.isEmpty()) return JarvisContaGoogle.erro("invalido", "Informe para quem é o e-mail.")
        val corpo = (args["corpo"] ?: "").toString()
        val assunto = (args["assunto"] ?: "").toString()
        val threadId = (args["threadId"] ?: "").toString()
        val respostaA = (args["respostaA"] ?: "").toString()
        val mime = montarMime(para, assunto, corpo, respostaA)
        val requisicao = JSONObject().put("raw", base64url(mime))
        if (threadId.isNotEmpty()) requisicao.put("threadId", threadId)
        val resposta = JarvisContaGoogle.requisicaoAutenticada(
            contexto, "POST", "$BASE/messages/send", requisicao.toString(), "application/json"
        )
        if (resposta.status !in 200..299) return falha(resposta)
        val id = try { JSONObject(resposta.corpo).optString("id") } catch (_: Exception) { "" }
        return JarvisContaGoogle.ok(mapOf("id" to id, "para" to para, "assunto" to assunto))
    }

    private fun modificar(
        contexto: Context,
        id: String,
        adicionar: List<String>,
        remover: List<String>,
    ): Map<String, Any> {
        if (id.isEmpty()) return JarvisContaGoogle.erro("invalido", "Informe o ID do e-mail.")
        val corpo = JSONObject()
            .put("addLabelIds", JSONArray(adicionar))
            .put("removeLabelIds", JSONArray(remover))
            .toString()
        val resposta = JarvisContaGoogle.requisicaoAutenticada(
            contexto, "POST", "$BASE/messages/${Uri.encode(id)}/modify", corpo, "application/json"
        )
        if (resposta.status !in 200..299) return falha(resposta)
        return JarvisContaGoogle.ok(mapOf("id" to id))
    }

    private fun montarMime(para: String, assunto: String, corpo: String, respostaA: String): String {
        fun limpar(v: String) = v.replace(Regex("[\\r\\n]+"), " ").trim()
        val linhas = mutableListOf(
            "To: ${limpar(para)}",
            "Subject: ${limpar(assunto)}",
        )
        if (respostaA.trim().isNotEmpty()) linhas.add("In-Reply-To: ${limpar(respostaA)}")
        linhas.add("MIME-Version: 1.0")
        linhas.add("Content-Type: text/plain; charset=UTF-8")
        linhas.add("Content-Transfer-Encoding: 8bit")
        linhas.add("")
        linhas.add(corpo)
        return linhas.joinToString("\r\n")
    }

    private fun base64url(texto: String): String =
        Base64.encodeToString(texto.toByteArray(Charsets.UTF_8), Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)

    /** Converte a mensagem do Gmail em mapa simples para o Flutter. */
    private fun lerJson(json: JSONObject): Map<String, Any?> {
        val rotulos = mutableListOf<String>()
        json.optJSONArray("labelIds")?.let { lista ->
            for (i in 0 until lista.length()) lista.optString(i).takeIf { it.isNotEmpty() }?.let { rotulos.add(it) }
        }
        val cabecalhos = mutableMapOf<String, String>()
        val payload = json.optJSONObject("payload")
        payload?.optJSONArray("headers")?.let { lista ->
            for (i in 0 until lista.length()) {
                val h = lista.optJSONObject(i) ?: continue
                cabecalhos[h.optString("name").lowercase()] = h.optString("value")
            }
        }
        val snippet = json.optString("snippet")
        val corpo = textoDoPayload(payload).ifEmpty { snippet }
        return mapOf(
            "id" to json.optString("id"),
            "threadId" to json.optString("threadId"),
            "de" to cabecalhos["from"].orEmpty(),
            "assunto" to cabecalhos["subject"].orEmpty(),
            "resumo" to snippet,
            "corpo" to corpo,
            "dataMs" to (json.optString("internalDate").toLongOrNull() ?: 0L),
            "naoLida" to rotulos.contains("UNREAD"),
            "importante" to rotulos.contains("IMPORTANT"),
            "estrela" to rotulos.contains("STARRED"),
            "rotulos" to rotulos,
        )
    }

    private fun textoDoPayload(payload: JSONObject?): String {
        if (payload == null) return ""
        val mime = payload.optString("mimeType").lowercase()
        val corpo = payload.optJSONObject("body")
        val data = corpo?.optString("data").orEmpty()
        if (data.isNotEmpty() && (mime == "text/plain" || mime == "text/html" || mime.isEmpty())) {
            return try {
                val bytes = Base64.decode(data, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
                val texto = String(bytes, Charsets.UTF_8)
                if (mime == "text/html") texto.replace(Regex("<[^>]*>"), " ").trim() else texto.trim()
            } catch (_: Exception) {
                ""
            }
        }
        val partes = payload.optJSONArray("parts") ?: return ""
        for (i in 0 until partes.length()) {
            val texto = textoDoPayload(partes.optJSONObject(i))
            if (texto.isNotBlank()) return texto
        }
        return ""
    }
}
