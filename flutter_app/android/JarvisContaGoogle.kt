package com.jarvis.nova

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.KeyStore
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import org.json.JSONArray
import org.json.JSONObject

/**
 * Conta Google (Fase 4) — OAuth 2.0 com PKCE para Gmail, Agenda e Tarefas.
 *
 * O ID de cliente não é segredo e vem do recurso `google_oauth_client_id`.
 * Sem esse recurso o app diz que a conta não está configurada e não inventa
 * conexão. Os tokens ficam cifrados com AES-256-GCM e chave do Android
 * Keystore; o refresh token nunca vai para backup nem para o Flutter. Nada de
 * segredo de cliente é guardado no APK.
 */
object JarvisContaGoogle {
    const val CANAL = "com.jarvis.nova/google"
    const val REDIRECT_URI = "com.jarvis.nova:/oauth2redirect"
    const val AUTORIZACAO = "https://accounts.google.com/o/oauth2/v2/auth"
    const val TOKEN = "https://oauth2.googleapis.com/token"
    const val REVOGAR = "https://oauth2.googleapis.com/revoke"
    const val ESCOPO_GMAIL_LEITURA = "https://www.googleapis.com/auth/gmail.readonly"
    const val ESCOPO_GMAIL_MODIFICAR = "https://www.googleapis.com/auth/gmail.modify"
    const val ESCOPO_GMAIL_ENVIAR = "https://www.googleapis.com/auth/gmail.send"
    const val ESCOPO_AGENDA = "https://www.googleapis.com/auth/calendar.readonly"
    const val ESCOPO_TAREFAS = "https://www.googleapis.com/auth/tasks.readonly"

    const val AVISO_SEM_CLIENTE =
        "Conta Google não configurada neste APK. Crie um projeto no Google Cloud, " +
        "ative Gmail API, Google Calendar API e Tasks API, gere um cliente OAuth " +
        "Android para o pacote com.jarvis.nova e preencha google_oauth_client_id. " +
        "O ID de cliente não é segredo; nenhum segredo fica no APK."

    private const val PREFS = "jarvis_conta_google"
    private const val PREFS_CACHE = "jarvis_google_cache"
    private const val CHAVE_VERIFIER = "oauth_verifier"
    private const val CHAVE_STATE = "oauth_state"
    private const val CHAVE_TOKEN = "token_cifrado"
    private const val CHAVE_REFRESH = "refresh_cifrado"
    private const val CHAVE_EMAIL = "email"
    private const val CHAVE_ESCOPOS = "escopos"
    private const val CHAVE_EXPIRA = "expiraEmMs"
    private const val CHAVE_ERRO = "ultimoErro"
    private const val CHAVE_ATUALIZADA = "atualizadaEmMs"
    private const val CHAVE_RETORNO_CODIGO = "retorno_codigo"
    private const val CHAVE_RETORNO_STATE = "retorno_state"
    private const val ALIAS = "jarvis.conta.google"
    private const val PRAZO_RENOVACAO_MS = 5 * 60_000L
    private const val PRAZO_REDE_MS = 15_000

    class RespostaApi(val status: Int, val corpo: String)

    fun escoposBase(): List<String> = listOf(
        ESCOPO_GMAIL_LEITURA, ESCOPO_AGENDA, ESCOPO_TAREFAS
    )

    fun clientId(contexto: Context): String {
        val id = contexto.resources.getIdentifier(
            "google_oauth_client_id", "string", contexto.packageName
        )
        if (id == 0) return ""
        return contexto.getString(id).trim()
    }

    fun configurado(contexto: Context): Boolean = clientId(contexto).isNotEmpty()

    fun motivoIndisponivel(contexto: Context): String =
        if (configurado(contexto)) "" else AVISO_SEM_CLIENTE

    fun erro(codigo: String, mensagem: String): Map<String, Any> = mapOf(
        "ok" to false, "dados" to JSONObject.NULL, "erro" to mensagem, "codigo" to codigo
    )

    fun ok(dados: Any?): Map<String, Any> = mapOf(
        "ok" to true, "dados" to (dados ?: JSONObject.NULL), "erro" to "", "codigo" to "ok"
    )

    private fun base64url(bytes: ByteArray): String =
        Base64.encodeToString(bytes, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)

    private fun aleatorio(bytes: Int): ByteArray {
        val saida = ByteArray(bytes)
        SecureRandom().nextBytes(saida)
        return saida
    }

    private fun sha256Base64url(texto: String): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(texto.toByteArray(Charsets.UTF_8))
        return base64url(digest)
    }

    /** Gera verificador PKCE (43+ caracteres) e desafio S256. */
    fun novoPkce(): Pair<String, String> {
        val verifier = base64url(aleatorio(32))
        return verifier to sha256Base64url(verifier)
    }

    fun urlAutorizacao(cliente: String, desafio: String, state: String): String {
        val builder = Uri.parse(AUTORIZACAO).buildUpon()
        builder.appendQueryParameter("client_id", cliente)
        builder.appendQueryParameter("redirect_uri", REDIRECT_URI)
        builder.appendQueryParameter("response_type", "code")
        builder.appendQueryParameter("scope", escoposBase().joinToString(" "))
        builder.appendQueryParameter("access_type", "offline")
        builder.appendQueryParameter("include_granted_scopes", "true")
        builder.appendQueryParameter("prompt", "consent")
        builder.appendQueryParameter("code_challenge", desafio)
        builder.appendQueryParameter("code_challenge_method", "S256")
        builder.appendQueryParameter("state", state)
        return builder.build().toString()
    }

    fun iniciar(contexto: Context): Map<String, Any> {
        val cliente = clientId(contexto)
        if (cliente.isEmpty()) return erro("nao_configurado", AVISO_SEM_CLIENTE)
        val (verifier, desafio) = novoPkce()
        val state = base64url(aleatorio(24))
        contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(CHAVE_VERIFIER, verifier)
            .putString(CHAVE_STATE, state)
            .apply()
        val url = urlAutorizacao(cliente, desafio, state)
        return try {
            val intencao = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addCategory(Intent.CATEGORY_BROWSABLE)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            contexto.startActivity(intencao)
            ok(mapOf("url" to url, "state" to state))
        } catch (falha: Exception) {
            erro("rede", "Não foi possível abrir o navegador para o consentimento: ${falha.message}")
        }
    }

    /** Guarda o retorno do redirecionamento vindo do App Link/atividade. */
    fun capturarRetorno(contexto: Context, intencao: Intent?): Boolean {
        val dados = intencao?.data ?: return false
        if (dados.scheme != "com.jarvis.nova") return false
        val caminho = dados.path ?: dados.host ?: ""
        if (!caminho.contains("oauth2redirect")) return false
        val codigo = dados.getQueryParameter("code").orEmpty()
        val state = dados.getQueryParameter("state").orEmpty()
        val erro = dados.getQueryParameter("error").orEmpty()
        contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(CHAVE_RETORNO_CODIGO, if (erro.isEmpty()) codigo else "erro:$erro")
            .putString(CHAVE_RETORNO_STATE, state)
            .apply()
        return true
    }

    fun retornoPendente(contexto: Context): Map<String, Any> {
        val prefs = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val codigo = prefs.getString(CHAVE_RETORNO_CODIGO, "").orEmpty()
        val state = prefs.getString(CHAVE_RETORNO_STATE, "").orEmpty()
        if (codigo.isEmpty()) return ok(mapOf("pendente" to false))
        return ok(mapOf("pendente" to true, "codigo" to codigo, "state" to state))
    }

    private fun consumirRetorno(contexto: Context): Pair<String, String> {
        val prefs = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val codigo = prefs.getString(CHAVE_RETORNO_CODIGO, "").orEmpty()
        val state = prefs.getString(CHAVE_RETORNO_STATE, "").orEmpty()
        prefs.edit().remove(CHAVE_RETORNO_CODIGO).remove(CHAVE_RETORNO_STATE).apply()
        return codigo to state
    }

    fun concluir(contexto: Context, codigoInformado: String, stateInformado: String): Map<String, Any> {
        val cliente = clientId(contexto)
        if (cliente.isEmpty()) return erro("nao_configurado", AVISO_SEM_CLIENTE)
        val prefs = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        var codigo = codigoInformado.trim()
        var state = stateInformado.trim()
        if (codigo.isEmpty()) {
            val (c, s) = consumirRetorno(contexto)
            codigo = c
            state = if (state.isEmpty()) s else state
        }
        val esperado = prefs.getString(CHAVE_STATE, "").orEmpty()
        if (codigo.startsWith("erro:")) {
            prefs.edit().putString(CHAVE_ERRO, "Consentimento recusado: ${codigo.removePrefix("erro:")}").apply()
            return erro("sem_conta", "O consentimento Google foi recusado (${codigo.removePrefix("erro:")}).")
        }
        if (codigo.isEmpty() || esperado.isEmpty() || state != esperado) {
            return erro("invalido", "Retorno do Google inválido ou state diferente do enviado.")
        }
        val verifier = prefs.getString(CHAVE_VERIFIER, "").orEmpty()
        if (verifier.length < 43) return erro("invalido", "Verificador PKCE ausente; inicie a conexão de novo.")
        val corpo = formUrlEncode(mapOf(
            "grant_type" to "authorization_code",
            "code" to codigo,
            "client_id" to cliente,
            "redirect_uri" to REDIRECT_URI,
            "code_verifier" to verifier,
        ))
        val resposta = http("POST", TOKEN, corpo, "application/x-www-form-urlencoded")
        if (resposta.status !in 200..299) {
            val motivo = mensagemDoErro(resposta)
            prefs.edit().putString(CHAVE_ERRO, motivo).apply()
            return erro(codigoDeHttp(resposta.status), motivo)
        }
        val json = try { JSONObject(resposta.corpo) } catch (_: Exception) { return erro("invalido", "Resposta do Google ilegível.") }
        val access = json.optString("access_token")
        val refresh = json.optString("refresh_token")
        val expiraEm = System.currentTimeMillis() + json.optLong("expires_in", 3600L) * 1000L
        val escopos = json.optString("scope").split(" ").filter { it.isNotEmpty() }
        if (access.isEmpty()) return erro("invalido", "O Google não devolveu token de acesso.")
        val email = obterEmail(access)
        prefs.edit()
            .putString(CHAVE_TOKEN, cifrar(access))
            .putString(CHAVE_REFRESH, if (refresh.isEmpty()) prefs.getString(CHAVE_REFRESH, "") else cifrar(refresh))
            .putString(CHAVE_EMAIL, email)
            .putString(CHAVE_ESCOPOS, JSONArray(escopos).toString())
            .putLong(CHAVE_EXPIRA, expiraEm)
            .putString(CHAVE_ERRO, "")
            .putLong(CHAVE_ATUALIZADA, System.currentTimeMillis())
            .remove(CHAVE_VERIFIER)
            .remove(CHAVE_STATE)
            .apply()
        return estado(contexto)
    }

    private fun obterEmail(access: String): String {
        val resposta = http(
            "GET",
            "https://gmail.googleapis.com/gmail/v1/users/me/profile",
            headers = mapOf("Authorization" to "Bearer $access")
        )
        if (resposta.status !in 200..299) return "Conta Google"
        return try {
            JSONObject(resposta.corpo).optString("emailAddress").ifEmpty { "Conta Google" }
        } catch (_: Exception) {
            "Conta Google"
        }
    }

    private fun escoposDe(contexto: Context): List<String> {
        val bruto = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(CHAVE_ESCOPOS, "[]").orEmpty()
        return try {
            val array = JSONArray(bruto)
            (0 until array.length()).mapNotNull { i -> array.optString(i).takeIf { it.isNotEmpty() } }
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun escopos(contexto: Context): List<String> = escoposDe(contexto)

    fun temEscopo(contexto: Context, escopo: String): Boolean = escoposDe(contexto).contains(escopo)

    fun estado(contexto: Context): Map<String, Any> {
        val prefs = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val token = decifrar(prefs.getString(CHAVE_TOKEN, "").orEmpty())
        val expira = prefs.getLong(CHAVE_EXPIRA, 0L)
        val email = prefs.getString(CHAVE_EMAIL, "").orEmpty()
        val conectada = !token.isNullOrEmpty() && email.isNotEmpty() && expira > System.currentTimeMillis()
        return ok(mapOf(
            "conectada" to conectada,
            "email" to email,
            "escopos" to escoposDe(contexto),
            "expiraEmMs" to expira,
            "ultimoErro" to prefs.getString(CHAVE_ERRO, "").orEmpty(),
            "atualizadaEmMs" to prefs.getLong(CHAVE_ATUALIZADA, 0L),
            "configurado" to configurado(contexto),
            "disponivel" to configurado(contexto),
            "motivo" to motivoIndisponivel(contexto),
        ))
    }

    fun accessToken(contexto: Context): String? {
        val prefs = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val expira = prefs.getLong(CHAVE_EXPIRA, 0L)
        if (expira <= System.currentTimeMillis() + PRAZO_RENOVACAO_MS) {
            if (!renovar(contexto)) return null
        }
        return decifrar(prefs.getString(CHAVE_TOKEN, "").orEmpty())
    }

    fun renovar(contexto: Context): Boolean {
        val prefs = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val cliente = clientId(contexto)
        val refresh = decifrar(prefs.getString(CHAVE_REFRESH, "").orEmpty()) ?: return false
        if (cliente.isEmpty()) return false
        val corpo = formUrlEncode(mapOf(
            "grant_type" to "refresh_token",
            "refresh_token" to refresh,
            "client_id" to cliente,
        ))
        val resposta = http("POST", TOKEN, corpo, "application/x-www-form-urlencoded")
        if (resposta.status !in 200..299) {
            prefs.edit().putString(CHAVE_ERRO, mensagemDoErro(resposta)).apply()
            return false
        }
        return try {
            val json = JSONObject(resposta.corpo)
            val access = json.optString("access_token")
            if (access.isEmpty()) return false
            val expiraEm = System.currentTimeMillis() + json.optLong("expires_in", 3600L) * 1000L
            val editor = prefs.edit()
                .putString(CHAVE_TOKEN, cifrar(access))
                .putLong(CHAVE_EXPIRA, expiraEm)
                .putString(CHAVE_ERRO, "")
                .putLong(CHAVE_ATUALIZADA, System.currentTimeMillis())
            val escopos = json.optString("scope").split(" ").filter { it.isNotEmpty() }
            if (escopos.isNotEmpty()) editor.putString(CHAVE_ESCOPOS, JSONArray(escopos).toString())
            editor.apply()
            true
        } catch (_: Exception) {
            false
        }
    }

    fun desconectar(contexto: Context): Map<String, Any> {
        val prefs = contexto.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val refresh = decifrar(prefs.getString(CHAVE_REFRESH, "").orEmpty())
            ?: decifrar(prefs.getString(CHAVE_TOKEN, "").orEmpty())
        if (!refresh.isNullOrEmpty()) {
            try {
                http(
                    "POST", REVOGAR,
                    formUrlEncode(mapOf("token" to refresh)),
                    "application/x-www-form-urlencoded"
                )
            } catch (_: Exception) {
                // A revogação externa pode falhar; os dados locais saem mesmo assim.
            }
        }
        prefs.edit().clear().apply()
        contexto.getSharedPreferences(PREFS_CACHE, Context.MODE_PRIVATE).edit().clear().apply()
        return estado(contexto)
    }

    /** Requisição autenticada; em 401 renova o token e tenta de novo uma vez. */
    fun requisicaoAutenticada(
        contexto: Context,
        metodo: String,
        url: String,
        corpo: String? = null,
        contentType: String? = "application/json",
    ): RespostaApi {
        val token = accessToken(contexto)
            ?: return RespostaApi(401, "")
        var resposta = http(
            metodo, url, corpo, contentType,
            headers = mapOf("Authorization" to "Bearer $token")
        )
        if (resposta.status == 401 && renovar(contexto)) {
            val novo = accessToken(contexto)
            if (!novo.isNullOrEmpty()) {
                resposta = http(
                    metodo, url, corpo, contentType,
                    headers = mapOf("Authorization" to "Bearer $novo")
                )
            }
        }
        return resposta
    }

    fun http(
        metodo: String,
        url: String,
        corpo: String? = null,
        contentType: String? = null,
        headers: Map<String, String> = emptyMap(),
    ): RespostaApi {
        var conexao: HttpURLConnection? = null
        return try {
            conexao = (URL(url).openConnection() as HttpURLConnection).apply {
                requestMethod = metodo
                connectTimeout = PRAZO_REDE_MS
                readTimeout = PRAZO_REDE_MS
                setRequestProperty("User-Agent", "JARVIS-Nova-Fase4")
                setRequestProperty("Accept", "application/json")
                if (!contentType.isNullOrEmpty()) setRequestProperty("Content-Type", contentType)
                for ((chave, valor) in headers) setRequestProperty(chave, valor)
                if (corpo != null) {
                    doOutput = true
                    outputStream.use { it.write(corpo.toByteArray(Charsets.UTF_8)) }
                }
            }
            val status = conexao.responseCode
            val fluxo = if (status in 200..299) conexao.inputStream else conexao.errorStream
            val texto = fluxo?.use { entrada ->
                val saida = ByteArrayOutputStream()
                entrada.copyTo(saida)
                saida.toString(Charsets.UTF_8.name())
            } ?: ""
            RespostaApi(status, texto)
        } catch (falha: Exception) {
            RespostaApi(0, falha.message ?: "")
        } finally {
            conexao?.disconnect()
        }
    }

    fun codigoDeHttp(status: Int): String = when (status) {
        401 -> "precisa_renovar"
        403 -> "sem_permissao"
        404 -> "nao_encontrado"
        429 -> "limite"
        in 500..599 -> "rede"
        0 -> "rede"
        else -> "desconhecido"
    }

    fun mensagemDoErro(resposta: RespostaApi): String {
        if (resposta.status == 0) {
            return "Não foi possível falar com o Google. Confira a conexão: ${resposta.corpo}"
        }
        var detalhe = ""
        try {
            val json = JSONObject(resposta.corpo)
            val erro = json.optJSONObject("error")
            detalhe = if (erro != null) erro.optString("message") else json.optString("error_description")
        } catch (_: Exception) {
            detalhe = resposta.corpo.take(120)
        }
        return when (resposta.status) {
            401 -> "A conta Google recusou o acesso (401). Reconecte ou renove o token."
            403 -> "A conta Google negou essa ação (403). Falta um escopo ou a conta não permite."
            404 -> "O item não existe mais na conta Google (404)."
            429 -> "O Google recusou por excesso de pedidos (429). Aguarde e tente de novo."
            in 500..599 -> "O Google está instável agora (HTTP ${resposta.status}). Tente mais tarde."
            else -> "A conta Google respondeu HTTP ${resposta.status}${if (detalhe.isEmpty()) "" else ": $detalhe"}"
        }
    }

    fun formUrlEncode(mapa: Map<String, String>): String =
        mapa.entries.joinToString("&") { (k, v) ->
            Uri.encode(k) + "=" + Uri.encode(v)
        }

    // ---- Cofre simples com Android Keystore (AES-256-GCM) ----
    private fun chave(): SecretKey {
        val armazem = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (armazem.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val gerador = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        gerador.init(
            KeyGenParameterSpec.Builder(
                ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
        )
        return gerador.generateKey()
    }

    fun cifrar(texto: String): String {
        if (texto.isEmpty()) return ""
        return try {
            val cifra = Cipher.getInstance("AES/GCM/NoPadding")
            cifra.init(Cipher.ENCRYPT_MODE, chave())
            val iv = cifra.iv
            val cripto = cifra.doFinal(texto.toByteArray(Charsets.UTF_8))
            Base64.encodeToString(iv, Base64.NO_WRAP) + ":" +
                Base64.encodeToString(cripto, Base64.NO_WRAP)
        } catch (_: Exception) {
            ""
        }
    }

    fun decifrar(texto: String): String? {
        if (texto.isEmpty()) return null
        return try {
            val partes = texto.split(":", limit = 2)
            if (partes.size != 2) return null
            val iv = Base64.decode(partes[0], Base64.NO_WRAP)
            val cripto = Base64.decode(partes[1], Base64.NO_WRAP)
            val cifra = Cipher.getInstance("AES/GCM/NoPadding")
            cifra.init(Cipher.DECRYPT_MODE, chave(), GCMParameterSpec(128, iv))
            String(cifra.doFinal(cripto), Charsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }
}
