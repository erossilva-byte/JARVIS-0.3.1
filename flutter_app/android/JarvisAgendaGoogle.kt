package com.jarvis.nova

import android.content.Context
import android.net.Uri
import java.net.URLEncoder
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import org.json.JSONArray
import org.json.JSONObject

/**
 * Ponte da Agenda Google e das Tarefas (Fase 4).
 *
 * Separada do `JarvisAgenda` local (AlarmManager): aqui é o Google Calendar
 * e o Google Tasks. Tudo responde em ok/dados/erro/codigo e só executa com a
 * conta conectada e o escopo certo.
 */
object JarvisAgendaGoogle {
    private const val AGENDA = "https://www.googleapis.com/calendar/v3/calendars/primary/events"
    private const val TAREFAS = "https://www.googleapis.com/tasks/v1/lists/@default/tasks"

    private fun faltaEscopo(escopo: String): Map<String, Any> =
        JarvisContaGoogle.erro(
            "sem_escopo",
            "A conta conectada não tem permissão para a agenda. " +
            "Reconecte autorizando o escopo $escopo."
        )

    private fun falha(resposta: JarvisContaGoogle.RespostaApi): Map<String, Any> =
        JarvisContaGoogle.erro(
            JarvisContaGoogle.codigoDeHttp(resposta.status),
            JarvisContaGoogle.mensagemDoErro(resposta)
        )

    private fun contaPronta(contexto: Context, escopo: String): Map<String, Any>? {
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
        if (!JarvisContaGoogle.temEscopo(contexto, escopo)) return faltaEscopo(escopo)
        return null
    }

    private fun isoUtc(ms: Long): String {
        val formato = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
        formato.timeZone = TimeZone.getTimeZone("UTC")
        return formato.format(Date(ms))
    }

    private fun lerEvento(item: JSONObject): Map<String, Any?> {
        val inicio = item.optJSONObject("start")
        val fim = item.optJSONObject("end")
        val dataHoraInicio = inicio?.optString("dateTime").orEmpty()
        val dataInicio = inicio?.optString("date").orEmpty()
        return mapOf(
            "id" to item.optString("id"),
            "titulo" to item.optString("summary").ifEmpty { "(sem título)" },
            "inicioMs" to millis(dataHoraInicio.ifEmpty { dataInicio }),
            "fimMs" to millis(fim?.optString("dateTime").orEmpty().ifEmpty { fim?.optString("date").orEmpty() }),
            "local" to item.optString("location"),
            "link" to item.optString("htmlLink"),
            "diaInteiro" to (dataHoraInicio.isEmpty() && dataInicio.isNotEmpty()),
        )
    }

    private fun lerTarefa(item: JSONObject): Map<String, Any?> = mapOf(
        "id" to item.optString("id"),
        "titulo" to item.optString("title"),
        "concluida" to (item.optString("status") == "completed"),
        "vencimentoMs" to millis(item.optString("due")),
    )

    private fun millis(texto: String): Long {
        if (texto.isBlank()) return 0L
        return try {
            val limpo = if (texto.length == 10) "${texto}T00:00:00Z" else texto.replace(" ", "T")
            java.time.Instant.parse(limpo.replace("+0000", "Z")).toEpochMilli()
        } catch (_: Exception) {
            0L
        }
    }

    fun eventos(contexto: Context, dias: Int): Map<String, Any> {
        contaPronta(contexto, JarvisContaGoogle.ESCOPO_AGENDA)?.let { return it }
        val agora = System.currentTimeMillis()
        val fim = agora + dias.coerceIn(1, 30).toLong() * 24L * 60L * 60L * 1000L
        val url = "$AGENDA?timeMin=${enc(isoUtc(agora))}&timeMax=${enc(isoUtc(fim))}" +
            "&singleEvents=true&orderBy=startTime&maxResults=10"
        val resposta = JarvisContaGoogle.requisicaoAutenticada(contexto, "GET", url)
        if (resposta.status !in 200..299) return falha(resposta)
        return try {
            val json = JSONObject(resposta.corpo)
            val lista = json.optJSONArray("items") ?: JSONArray()
            val itens = (0 until lista.length()).mapNotNull { i -> lista.optJSONObject(i)?.let { lerEvento(it) } }
            JarvisContaGoogle.ok(mapOf("itens" to itens))
        } catch (_: Exception) {
            JarvisContaGoogle.erro("invalido", "Resposta da agenda ilegível.")
        }
    }

    fun tarefas(contexto: Context): Map<String, Any> {
        contaPronta(contexto, JarvisContaGoogle.ESCOPO_TAREFAS)?.let { return it }
        val url = "$TAREFAS?showCompleted=false&maxResults=20"
        val resposta = JarvisContaGoogle.requisicaoAutenticada(contexto, "GET", url)
        if (resposta.status !in 200..299) return falha(resposta)
        return try {
            val json = JSONObject(resposta.corpo)
            val lista = json.optJSONArray("items") ?: JSONArray()
            val itens = (0 until lista.length()).mapNotNull { i ->
                lista.optJSONObject(i)?.takeIf { it.optString("title").isNotBlank() }?.let { lerTarefa(it) }
            }
            JarvisContaGoogle.ok(mapOf("itens" to itens))
        } catch (_: Exception) {
            JarvisContaGoogle.erro("invalido", "Resposta das tarefas ilegível.")
        }
    }

    fun criarEvento(contexto: Context, args: Map<String, Any?>): Map<String, Any> {
        contaPronta(contexto, JarvisContaGoogle.ESCOPO_AGENDA)?.let { return it }
        val titulo = (args["titulo"] ?: "").toString().trim()
        if (titulo.isEmpty()) return JarvisContaGoogle.erro("invalido", "Informe o título do evento.")
        val inicioMs = (args["inicioMs"] as? Number)?.toLong() ?: 0L
        if (inicioMs <= 0L) return JarvisContaGoogle.erro("invalido", "Informe a data e a hora do evento.")
        val fimMs = (args["fimMs"] as? Number)?.toLong() ?: (inicioMs + 60L * 60L * 1000L)
        val corpo = JSONObject()
            .put("summary", titulo)
            .put("start", JSONObject().put("dateTime", isoUtc(inicioMs)))
            .put("end", JSONObject().put("dateTime", isoUtc(fimMs)))
        (args["local"] ?: "").toString().trim().takeIf { it.isNotEmpty() }?.let { corpo.put("location", it) }
        (args["descricao"] ?: "").toString().trim().takeIf { it.isNotEmpty() }?.let { corpo.put("description", it) }
        val resposta = JarvisContaGoogle.requisicaoAutenticada(
            contexto, "POST", AGENDA, corpo.toString(), "application/json"
        )
        if (resposta.status !in 200..299) return falha(resposta)
        val id = try { JSONObject(resposta.corpo).optString("id") } catch (_: Exception) { "" }
        return JarvisContaGoogle.ok(mapOf("id" to id, "titulo" to titulo, "inicioMs" to inicioMs))
    }

    fun criarTarefa(contexto: Context, args: Map<String, Any?>): Map<String, Any> {
        contaPronta(contexto, JarvisContaGoogle.ESCOPO_TAREFAS)?.let { return it }
        val titulo = (args["titulo"] ?: "").toString().trim()
        if (titulo.isEmpty()) return JarvisContaGoogle.erro("invalido", "Informe o título da tarefa.")
        val corpo = JSONObject().put("title", titulo)
        val vencimentoMs = (args["vencimentoMs"] as? Number)?.toLong() ?: 0L
        if (vencimentoMs > 0L) corpo.put("due", isoUtc(vencimentoMs))
        val resposta = JarvisContaGoogle.requisicaoAutenticada(
            contexto, "POST", TAREFAS, corpo.toString(), "application/json"
        )
        if (resposta.status !in 200..299) return falha(resposta)
        val id = try { JSONObject(resposta.corpo).optString("id") } catch (_: Exception) { "" }
        return JarvisContaGoogle.ok(mapOf("id" to id, "titulo" to titulo))
    }

    fun concluirTarefa(contexto: Context, id: String): Map<String, Any> {
        if (id.isEmpty()) return JarvisContaGoogle.erro("invalido", "Informe o ID da tarefa.")
        contaPronta(contexto, JarvisContaGoogle.ESCOPO_TAREFAS)?.let { return it }
        val corpo = JSONObject().put("id", id).put("status", "completed").toString()
        val resposta = JarvisContaGoogle.requisicaoAutenticada(
            contexto, "PUT", "$TAREFAS/${Uri.encode(id)}", corpo, "application/json"
        )
        if (resposta.status !in 200..299) return falha(resposta)
        return JarvisContaGoogle.ok(mapOf("id" to id))
    }

    private fun enc(valor: String): String = URLEncoder.encode(valor, "UTF-8")
}
