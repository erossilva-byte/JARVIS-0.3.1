package com.jarvis.nova

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.content.ContextCompat
import com.k2fsa.sherpa.onnx.SpeakerEmbeddingExtractor
import com.k2fsa.sherpa.onnx.SpeakerEmbeddingExtractorConfig
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import kotlin.math.sqrt

/** Resultado da verificação de locutor (Fase 2, bloco 2B). */
enum class ResultadoLocutor { COMPATIVEL, DIFERENTE, INCONCLUSIVO, DESLIGADO }

/**
 * Reconhecimento de locutor local (Fase 2, bloco 2B).
 *
 * Usa o `SpeakerEmbeddingExtractor` do AAR sherpa-onnx 1.13.8 (confirmado na
 * sonda: classes `SpeakerEmbeddingExtractor`, `SpeakerEmbeddingExtractorConfig`
 * e `SpeakerEmbeddingManager` existem no AAR). O modelo ONNX é o
 * `3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx` (Apache-2.0),
 * baixado e conferido por `tools/baixar_modelo_locutor.py`.
 *
 * O vetor é calculado e guardado no aparelho. Nada sai do aparelho. O vetor é
 * cifrado com AES-256-GCM e chave do Android Keystore; o arquivo de preferência
 * nativo não entra em backup nem em exportação do Flutter.
 *
 * A verificação NÃO é autenticação: devolve compatível, diferente ou
 * inconclusivo. Erro ou margem curta nunca acorda o assistente.
 */
class JarvisLocutor(private val context: Context) {
    companion object {
        const val MODELO_ASSET = "locutor/locutor.onnx"
        const val MODELO_ARQUIVO = "locutor.onnx"
        const val PASTA = "locutor"
        const val MODELO_NOME =
            "3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx"
        const val MODELO_SHA256 =
            "53cab20ba8f2eb2f6e2d89ecc18e88ef3222169b61b4419cbc13666744a4574b"
        const val MODELO_LICENCA = "Apache-2.0"

        const val LIMIAR_PADRAO = 0.62f
        const val LIMIAR_MINIMO = 0.35f
        const val LIMIAR_MAXIMO = 0.90f
        const val MARGEM_MINIMA = 0.08f
        const val FRASES_CADASTRO = 3
        const val TAXA = 16000
        const val DURACAO_FRASE_MS = 2500L
        const val MIN_AMOSTRAS = 4000 // 0,25 s
        const val RMS_MINIMO = 0.004f

        private const val PREFS = "jarvis_locutor"
        private const val CHAVE_VETOR = "vetor_cifrado"
        private const val CHAVE_LIMIAR = "limiar"
        private const val KEYSTORE = "AndroidKeyStore"
        private const val ALIAS = "jarvis_locutor_vetor"
        private const val PREFS_FLUTTER = "FlutterSharedPreferences"
        private const val CHAVE_LIGADO = "flutter.jarvis.locutor.ligado"
        private const val CHAVE_IDENTIFICAR_PESSOAS =
            "flutter.jarvis.pessoas.identificarVoz"
        private const val PREFIXO_PERFIL = "perfil_"

        /** Último resultado da verificação; usado para liberar ações de risco. */
        @Volatile var ultimoResultado: ResultadoLocutor = ResultadoLocutor.DESLIGADO
            internal set

        /** O interruptor do locutor fica nas preferências do Flutter. */
        @JvmStatic fun ligadoDe(context: Context): Boolean =
            context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
                .getBoolean(CHAVE_LIGADO, false)

        /**
         * Fase 2 (2C): "identificar pessoas" — mostra quem falou nos disparos.
         * Fica nas preferências do Flutter; padrão ligado.
         */
        @JvmStatic fun identificarPessoasLigado(context: Context): Boolean =
            context.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
                .getBoolean(CHAVE_IDENTIFICAR_PESSOAS, true)

        /** Chave local do perfil de voz de uma pessoa (só o id, sem vetor). */
        @JvmStatic fun chavePerfil(pessoaId: String): String =
            PREFIXO_PERFIL + pessoaId.trim()

        /**
         * Compara um vetor com os perfis por pessoa (Fase 2, 2C).
         *
         * Só responde "informado" quando há vetor e ao menos um perfil; sem
         * isso devolve `informado = false` ("não informado"), sem inventar
         * nome nem similaridade.
         */
        @JvmStatic fun compararComPerfis(
            vetor: FloatArray?,
            perfis: Map<String, FloatArray>?,
        ): Map<String, Any> {
            if (vetor == null || vetor.isEmpty() || perfis.isNullOrEmpty()) {
                return mapOf(
                    "informado" to false,
                    "status" to "nao_informado",
                    "similaridades" to emptyMap<String, Double>(),
                )
            }
            val similares = LinkedHashMap<String, Double>()
            for ((id, perfil) in perfis) {
                if (id.isBlank() || perfil.isEmpty()) continue
                similares[id] = comparar(perfil, vetor).toDouble()
            }
            if (similares.isEmpty()) {
                return mapOf(
                    "informado" to false,
                    "status" to "nao_informado",
                    "similaridades" to emptyMap<String, Double>(),
                )
            }
            return mapOf(
                "informado" to true,
                "status" to "informado",
                "similaridades" to similares,
            )
        }

        /**
         * Decide quem falou pela margem, igual a `identificarEntrePessoas` no
         * Dart: melhor >= limiar e melhor - segunda >= margem; senão,
         * "desconhecida" (pessoa vazia).
         */
        @JvmStatic fun identificarPessoa(
            similaridades: Map<String, Double>,
            limiar: Float,
            margem: Float,
        ): Map<String, Any> {
            val validas = similaridades.entries
                .filter { it.key.isNotBlank() && !it.value.isNaN() && !it.value.isInfinite() }
                .map { it.key.trim() to it.value.coerceIn(-1.0, 1.0) }
                .sortedWith(compareByDescending<Pair<String, Double>> { it.second }
                    .thenBy { it.first })
            if (validas.isEmpty()) {
                return mapOf("pessoa" to "", "margem" to 0.0, "confianca" to 0.0)
            }
            val melhor = validas.first()
            val segunda = if (validas.size > 1) validas[1].second else 0.0
            val margemReal = melhor.second - segunda
            val banda = if (margem.isNaN() || margem < 0f) MARGEM_MINIMA else margem
            val limiarSeguro = seguroLimiar(limiar)
            if (melhor.second < limiarSeguro || margemReal < banda) {
                return mapOf(
                    "pessoa" to "",
                    "margem" to (if (margemReal < 0) 0.0 else margemReal),
                    "confianca" to melhor.second,
                )
            }
            return mapOf(
                "pessoa" to melhor.first,
                "margem" to margemReal,
                "confianca" to melhor.second,
            )
        }

        /** Limiar em uso; lido do arquivo nativo, com faixa segura. */
        @JvmStatic fun limiarDe(context: Context): Float {
            val valor = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getFloat(CHAVE_LIMIAR, LIMIAR_PADRAO)
            return seguroLimiar(valor)
        }

        @JvmStatic fun seguroLimiar(valor: Float): Float {
            if (valor.isNaN()) return LIMIAR_PADRAO
            return valor.coerceIn(LIMIAR_MINIMO, LIMIAR_MAXIMO)
        }

        /**
         * Cosseno entre dois vetores, normalizado pela norma de cada um.
         * Vetor vazio, de tamanhos diferentes ou nulo devolve 0 (sem prova).
         */
        @JvmStatic fun comparar(vetorA: FloatArray?, vetorB: FloatArray?): Float {
            if (vetorA == null || vetorB == null) return 0f
            if (vetorA.isEmpty() || vetorA.size != vetorB.size) return 0f
            var dot = 0.0
            var normaA = 0.0
            var normaB = 0.0
            for (i in vetorA.indices) {
                val a = vetorA[i].toDouble()
                val b = vetorB[i].toDouble()
                dot += a * b
                normaA += a * a
                normaB += b * b
            }
            if (normaA <= 1e-12 || normaB <= 1e-12) return 0f
            val cosseno = dot / (sqrt(normaA) * sqrt(normaB))
            return cosseno.coerceIn(-1.0, 1.0).toFloat()
        }

        /** Decide o resultado pela margem, igual a `RegraLocutor.decidir` no Dart. */
        @JvmStatic fun decidir(similaridade: Float, limiar: Float): ResultadoLocutor {
            if (similaridade.isNaN()) return ResultadoLocutor.INCONCLUSIVO
            val seguro = seguroLimiar(limiar)
            if (similaridade >= seguro) return ResultadoLocutor.COMPATIVEL
            if (similaridade <= seguro - MARGEM_MINIMA) return ResultadoLocutor.DIFERENTE
            return ResultadoLocutor.INCONCLUSIVO
        }

        /** A pessoa precisa de consentimento explícito na tela antes de gravar. */
        @JvmStatic fun textoConsentimento(): String =
            "Autorizo o JARVIS a guardar no aparelho uma impressão numérica da " +
                "minha voz, cifrada, para tentar reconhecer quando sou eu falando. " +
                "Posso apagar isso quando quiser em “Esquecer minha voz”."

        @JvmStatic fun textoEsquecer(): String =
            "Esquecer minha voz apaga o vetor guardado no aparelho. O detector " +
                "volta a aceitar qualquer voz."
    }

    private val amostrasPendentes = mutableListOf<FloatArray>()
    @Volatile private var extractor: SpeakerEmbeddingExtractor? = null
    @Volatile private var ultimoMotivo: String = ""

    /** Verdadeiro quando o modelo está instalado ou disponível nos assets. */
    fun disponivel(): Boolean {
        if (modeloInstalado()) return true
        return try {
            context.assets.open(MODELO_ASSET).use { true }
        } catch (_: Exception) {
            false
        }
    }

    /** Explica por que o locutor não pode rodar agora. */
    fun motivoIndisponivel(): String {
        if (disponivel()) return ""
        return "Modelo de locutor ausente no APK (rode tools/baixar_modelo_locutor.py)."
    }

    fun temPerfil(): Boolean = lerVetor() != null

    /** Fase 2 (2C): ids das pessoas com voz cadastrada no aparelho. */
    fun pessoasComVoz(): List<String> {
        return try {
            val todas = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).all
            todas.keys
                .filter { it.startsWith(PREFIXO_PERFIL) && todas[it] is String }
                .map { it.removePrefix(PREFIXO_PERFIL) }
                .filter { it.isNotBlank() }
                .sorted()
        } catch (_: Throwable) {
            emptyList()
        }
    }

    fun temPerfilPessoa(pessoaId: String): Boolean =
        pessoaId.isNotBlank() && lerVetorEm(chavePerfil(pessoaId)) != null

    /** Perfis por pessoa legíveis agora; vetor ilegível fica de fora. */
    fun perfisDeVoz(): Map<String, FloatArray> {
        val saida = LinkedHashMap<String, FloatArray>()
        for (id in pessoasComVoz()) {
            val vetor = lerVetorEm(chavePerfil(id))
            if (vetor != null && vetor.isNotEmpty()) saida[id] = vetor
        }
        return saida
    }

    /**
     * Identifica quem falou no trecho PCM do disparo (Fase 2, 2C).
     *
     * Só roda com o locutor ligado, "identificar pessoas" ligado e ao menos
     * um perfil de pessoa. Sem isso devolve `informado = false`.
     */
    fun identificarPessoaNoDisparo(pcm: ShortArray, taxa: Int): Map<String, Any> {
        if (!identificarPessoasLigado(context) || pcm.isEmpty() || taxa <= 0) {
            return mapOf("informado" to false, "status" to "nao_informado")
        }
        val perfis = perfisDeVoz()
        if (perfis.isEmpty()) {
            return mapOf("informado" to false, "status" to "nao_informado")
        }
        val flutuantes = FloatArray(pcm.size) { pcm[it] / 32768.0f }
        val vetor = extrairVetor(flutuantes, taxa) ?: return mapOf(
            "informado" to false,
            "status" to "nao_informado",
        )
        val comparacao = compararComPerfis(vetor, perfis)
        if (comparacao["informado"] != true) {
            return mapOf("informado" to false, "status" to "nao_informado")
        }
        @Suppress("UNCHECKED_CAST")
        val similares = comparacao["similaridades"] as Map<String, Double>
        val decisao = identificarPessoa(similares, limiarDe(context), MARGEM_MINIMA)
        return mapOf(
            "informado" to true,
            "status" to "informado",
            "pessoa" to (decisao["pessoa"] ?: ""),
            "margem" to (decisao["margem"] ?: 0.0),
            "confianca" to (decisao["confianca"] ?: 0.0),
        )
    }

    @Synchronized
    fun cadastrarPerfilPessoa(pessoaId: String, amostras: List<FloatArray>): Boolean {
        ultimoMotivo = ""
        val id = pessoaId.trim()
        if (id.isEmpty()) {
            ultimoMotivo = "Ficha sem identificação para guardar a voz."
            return false
        }
        if (!disponivel()) {
            ultimoMotivo = motivoIndisponivel()
            return false
        }
        val validas = amostras.filter { it.size >= MIN_AMOSTRAS }
        if (validas.size < FRASES_CADASTRO) {
            ultimoMotivo = "Grave ${FRASES_CADASTRO} frases válidas antes de salvar."
            return false
        }
        val vetores = ArrayList<FloatArray>(FRASES_CADASTRO)
        for (i in 0 until FRASES_CADASTRO) {
            val vetor = extrairVetor(validas[i], TAXA)
            if (vetor == null || vetor.isEmpty()) {
                ultimoMotivo = "Não foi possível calcular a impressão da voz."
                return false
            }
            vetores.add(vetor)
        }
        val dimensao = vetores[0].size
        val media = FloatArray(dimensao)
        for (vetor in vetores) {
            if (vetor.size != dimensao) {
                ultimoMotivo = "As amostras produziram vetores de tamanhos diferentes."
                return false
            }
            for (i in 0 until dimensao) media[i] += vetor[i]
        }
        for (i in 0 until dimensao) media[i] /= vetores.size.toFloat()
        normalizar(media)
        if (!gravarVetorEm(chavePerfil(id), media)) {
            ultimoMotivo = "Não foi possível cifrar o perfil da voz."
            return false
        }
        amostrasPendentes.clear()
        return true
    }

    fun removerPerfilPessoa(pessoaId: String): Boolean {
        val id = pessoaId.trim()
        if (id.isEmpty()) return false
        return try {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().remove(chavePerfil(id)).commit()
        } catch (_: Throwable) {
            false
        }
    }

    fun frasesCapturadas(): Int = amostrasPendentes.size

    fun estado(): LocutorEstado = LocutorEstado(
        disponivel = disponivel(),
        temPerfil = temPerfil(),
        ligado = ligadoDe(context),
        limiar = limiarDe(context),
        margemMinima = MARGEM_MINIMA,
        frasesCadastro = FRASES_CADASTRO,
        frasesCapturadas = amostrasPendentes.size,
        modelo = MODELO_NOME,
        modeloSha256 = MODELO_SHA256,
        motivo = motivoIndisponivel().ifEmpty { ultimoMotivo },
    )

    fun estadoMapa(): Map<String, Any> = mapOf(
        "disponivel" to disponivel(),
        "temPerfil" to temPerfil(),
        "ligado" to ligadoDe(context),
        "limiar" to limiarDe(context).toDouble(),
        "limiarPadrao" to LIMIAR_PADRAO.toDouble(),
        "limiarMinimo" to LIMIAR_MINIMO.toDouble(),
        "limiarMaximo" to LIMIAR_MAXIMO.toDouble(),
        "margemMinima" to MARGEM_MINIMA.toDouble(),
        "frasesCadastro" to FRASES_CADASTRO,
        "frasesCapturadas" to amostrasPendentes.size,
        "modelo" to MODELO_NOME,
        "modeloSha256" to MODELO_SHA256,
        "licenca" to MODELO_LICENCA,
        "motivo" to motivoIndisponivel().ifEmpty { ultimoMotivo },
        "textoConsentimento" to textoConsentimento(),
        "textoEsquecer" to textoEsquecer(),
        // Fase 2 (2C): vozes opcionais das pessoas (só ids locais).
        "pessoasComVoz" to pessoasComVoz(),
        "identificarPessoas" to identificarPessoasLigado(context),
    )

    /**
     * Grava o perfil a partir das amostras (idealmente 3 frases). Exige pelo
     * menos 3 amostras válidas com duração mínima; devolve false sem inventar
     * perfil parcial.
     */
    @Synchronized
    fun cadastrar(amostras: List<FloatArray>): Boolean {
        ultimoMotivo = ""
        if (!disponivel()) {
            ultimoMotivo = motivoIndisponivel()
            return false
        }
        val validas = amostras.filter { it.size >= MIN_AMOSTRAS }
        if (validas.size < FRASES_CADASTRO) {
            ultimoMotivo = "Grave ${FRASES_CADASTRO} frases válidas antes de salvar."
            return false
        }
        val vetores = ArrayList<FloatArray>(FRASES_CADASTRO)
        for (i in 0 until FRASES_CADASTRO) {
            val vetor = extrairVetor(validas[i], TAXA)
            if (vetor == null || vetor.isEmpty()) {
                ultimoMotivo = "Não foi possível calcular a impressão da voz."
                return false
            }
            vetores.add(vetor)
        }
        val dimensao = vetores[0].size
        val media = FloatArray(dimensao)
        for (vetor in vetores) {
            if (vetor.size != dimensao) {
                ultimoMotivo = "As amostras produziram vetores de tamanhos diferentes."
                return false
            }
            for (i in 0 until dimensao) media[i] += vetor[i]
        }
        for (i in 0 until dimensao) media[i] /= vetores.size.toFloat()
        normalizar(media)
        if (!gravarVetor(media)) {
            ultimoMotivo = "Não foi possível cifrar o perfil da voz."
            return false
        }
        amostrasPendentes.clear()
        return true
    }

    /** Apaga o vetor e as amostras pendentes. */
    @Synchronized
    fun esquecer() {
        amostrasPendentes.clear()
        ultimoMotivo = ""
        try {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().remove(CHAVE_VETOR).apply()
        } catch (_: Exception) {
            // Sem preferência, não há vetor guardado.
        }
        ultimoResultado = ResultadoLocutor.DESLIGADO
    }

    fun cancelarCadastro() {
        amostrasPendentes.clear()
    }

    /** Ajusta o limiar com faixa segura e devolve o valor gravado. */
    fun definirLimiar(valor: Float): Float {
        val seguro = seguroLimiar(valor)
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putFloat(CHAVE_LIMIAR, seguro).apply()
        return seguro
    }

    /**
     * Captura uma frase curta (2,5 s) para o cadastro. Devolve mapa com
     * `ok`, `rms`, `duracaoMs`, `motivo` e a contagem de frases capturadas.
     * O áudio só fica em memória até o cadastro; não é gravado em disco.
     */
    fun capturarFraseMapa(): Map<String, Any> {
        if (!disponivel()) {
            return mapOf(
                "ok" to false,
                "rms" to 0.0,
                "duracaoMs" to 0,
                "frases" to amostrasPendentes.size,
                "motivo" to motivoIndisponivel(),
            )
        }
        val gravada = gravarFrase()
        val amostra = gravada.first
        if (amostra == null) {
            return mapOf(
                "ok" to false,
                "rms" to gravada.third,
                "duracaoMs" to gravada.second,
                "frases" to amostrasPendentes.size,
                "motivo" to (ultimoMotivo.ifEmpty { "Não ouvi sua voz. Tente de novo." }),
            )
        }
        if (amostrasPendentes.size >= FRASES_CADASTRO) amostrasPendentes.clear()
        amostrasPendentes.add(amostra)
        return mapOf(
            "ok" to true,
            "rms" to gravada.third,
            "duracaoMs" to gravada.second,
            "frases" to amostrasPendentes.size,
            "motivo" to "",
        )
    }

    @Synchronized
    fun cadastrarMapa(): Map<String, Any> {
        val ok = cadastrar(amostrasPendentes.toList())
        val base = estadoMapa().toMutableMap()
        base["cadastrou"] = ok
        base["motivo"] = if (ok) "" else ultimoMotivo.ifEmpty { "Cadastro da voz não concluído." }
        return base
    }

    /** Fase 2 (2C): grava as frases pendentes como voz da pessoa. */
    @Synchronized
    fun cadastrarPessoaMapa(pessoaId: String): Map<String, Any> {
        val ok = cadastrarPerfilPessoa(pessoaId, amostrasPendentes.toList())
        val base = estadoMapa().toMutableMap()
        base["cadastrou"] = ok
        base["motivo"] = if (ok) "" else ultimoMotivo.ifEmpty {
            "Cadastro da voz da pessoa não concluído."
        }
        return base
    }

    /** Teste falado ("fale agora: Jarvis"): captura e compara sem mudar o perfil. */
    fun testarMapa(): Map<String, Any> {
        val base = estadoMapa().toMutableMap()
        if (!ligadoDe(context) || !temPerfil()) {
            base["resultado"] = ResultadoLocutor.DESLIGADO.name.lowercase()
            base["similaridade"] = 0.0
            base["motivo"] = if (!temPerfil()) {
                "Nenhuma voz cadastrada neste aparelho."
            } else {
                "Locutor desligado nas configurações."
            }
            return base
        }
        val gravada = gravarFrase()
        val amostra = gravada.first
        if (amostra == null) {
            base["resultado"] = ResultadoLocutor.INCONCLUSIVO.name.lowercase()
            base["similaridade"] = 0.0
            base["motivo"] = ultimoMotivo.ifEmpty { "Não ouvi sua voz. Tente de novo." }
            return base
        }
        val perfil = lerVetor()
        val vetor = extrairVetor(amostra, TAXA)
        if (perfil == null || vetor == null) {
            base["resultado"] = ResultadoLocutor.INCONCLUSIVO.name.lowercase()
            base["similaridade"] = 0.0
            base["motivo"] = "Não foi possível comparar a voz agora."
            return base
        }
        val similaridade = comparar(perfil, vetor)
        val resultado = decidir(similaridade, limiarDe(context))
        base["resultado"] = resultado.name.lowercase()
        base["similaridade"] = similaridade.toDouble()
        base["motivo"] = ""
        return base
    }

    /**
     * Verifica o trecho PCM 16 bits do disparo contra o perfil guardado.
     *
     * Só é chamado pelo serviço quando o locutor está ligado e há perfil. Erro
     * de captura/inferência devolve INCONCLUSIVO (o detector não acorda).
     */
    fun verificar(pcm: ShortArray, taxa: Int): ResultadoLocutor {
        if (!ligadoDe(context) || !temPerfil()) {
            ultimoResultado = ResultadoLocutor.DESLIGADO
            return ResultadoLocutor.DESLIGADO
        }
        if (pcm.isEmpty() || taxa <= 0) {
            ultimoResultado = ResultadoLocutor.INCONCLUSIVO
            return ultimoResultado
        }
        val perfil = lerVetor()
        if (perfil == null) {
            ultimoResultado = ResultadoLocutor.DESLIGADO
            return ultimoResultado
        }
        // Fase 3: qualidade mínima do áudio antes de comparar (fallback PIN).
        val duracaoMs = if (taxa > 0) (pcm.size * 1000L / taxa).toInt() else 0
        var soma = 0.0
        for (i in pcm.indices) {
            val v = pcm[i] / 32768.0
            soma += v * v
        }
        val rms = if (pcm.isEmpty()) 0.0 else kotlin.math.sqrt(soma / pcm.size)
        if (!LocutorFase3.audioQualidadeOk(duracaoMs, rms)) {
            ultimoResultado = ResultadoLocutor.INCONCLUSIVO
            return ultimoResultado
        }
        val flutuantes = FloatArray(pcm.size) { pcm[it] / 32768.0f }
        val vetor = extrairVetor(flutuantes, taxa)
        if (vetor == null) {
            ultimoResultado = ResultadoLocutor.INCONCLUSIVO
            return ultimoResultado
        }
        val similaridade = comparar(perfil, vetor)
        val limiarFinal = LocutorFase3.limiarFinal(limiarDe(context).toDouble()).toFloat()
        ultimoResultado = decidir(similaridade, limiarFinal)
        return ultimoResultado
    }

    /**
     * Ações de risco já confirmadas no fundo só seguem se o locutor está
     * desligado/sem perfil ou se o último disparo foi compatível.
     */
    fun permiteAcaoDeRisco(): Boolean {
        if (!ligadoDe(context)) return true
        if (!temPerfil()) return true
        return ultimoResultado == ResultadoLocutor.COMPATIVEL
    }

    // ------------------------------------------------------------- captura

    private fun gravarFrase(): Triple<FloatArray?, Int, Double> {
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            ultimoMotivo = "Permissão de microfone não concedida."
            return Triple(null, 0, 0.0)
        }
        val minBuffer = AudioRecord.getMinBufferSize(
            TAXA,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        if (minBuffer <= 0) {
            ultimoMotivo = "O microfone do aparelho não aceitou a configuração de captura."
            return Triple(null, 0, 0.0)
        }
        val bufferBytes = maxOf(minBuffer * 2, TAXA / 5 * 2)
        val audio = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            TAXA,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            bufferBytes,
        )
        if (audio.state != AudioRecord.STATE_INITIALIZED) {
            try { audio.release() } catch (_: Exception) { }
            ultimoMotivo = "Não foi possível inicializar o microfone para o cadastro."
            return Triple(null, 0, 0.0)
        }
        val bloco = ShortArray(TAXA / 10)
        val acumulado = ArrayList<Short>(TAXA * 3)
        try {
            audio.startRecording()
            if (audio.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                ultimoMotivo = "O microfone não entrou em estado de gravação."
                return Triple(null, 0, 0.0)
            }
            val limite = android.os.SystemClock.uptimeMillis() + DURACAO_FRASE_MS
            var rmsAcumulado = 0.0
            while (android.os.SystemClock.uptimeMillis() < limite) {
                val lidos = audio.read(bloco, 0, bloco.size, AudioRecord.READ_BLOCKING)
                if (lidos < 0) break
                if (lidos == 0) continue
                for (i in 0 until lidos) {
                    acumulado.add(bloco[i])
                    val v = bloco[i] / 32768.0
                    rmsAcumulado += v * v
                }
            }
            val total = acumulado.size
            val duracaoMs = (total * 1000L / TAXA).toInt()
            val rms = if (total == 0) 0.0 else sqrt(rmsAcumulado / total)
            if (total < MIN_AMOSTRAS) {
                ultimoMotivo = "Gravação curta demais. Fale por uns 2 segundos."
                return Triple(null, duracaoMs, rms)
            }
            if (rms < RMS_MINIMO) {
                ultimoMotivo = "O som chegou muito baixo. Fale mais perto do microfone."
                return Triple(null, duracaoMs, rms)
            }
            val amostras = FloatArray(total) { i -> acumulado[i] / 32768.0f }
            ultimoMotivo = ""
            return Triple(amostras, duracaoMs, rms)
        } catch (erro: Throwable) {
            ultimoMotivo = "Falha ao gravar a voz: ${erro.message ?: erro.javaClass.simpleName}"
            return Triple(null, 0, 0.0)
        } finally {
            try {
                if (audio.recordingState == AudioRecord.RECORDSTATE_RECORDING) audio.stop()
            } catch (_: Exception) { }
            try { audio.release() } catch (_: Exception) { }
        }
    }

    // ------------------------------------------------------------- modelo

    private fun modeloInstalado(): Boolean {
        val arquivo = File(File(context.filesDir, PASTA), MODELO_ARQUIVO)
        return arquivo.isFile && arquivo.length() > 0L
    }

    private fun garantirModelo(): File {
        val dir = File(context.filesDir, PASTA)
        if (!dir.exists() && !dir.mkdirs()) {
            throw IllegalStateException("Não foi possível criar a pasta do modelo de locutor.")
        }
        val destino = File(dir, MODELO_ARQUIVO)
        if (destino.isFile && destino.length() > 0L) {
            if (conferirHash(destino) == MODELO_SHA256) return destino
            destino.delete()
            throw IllegalStateException("Modelo de locutor corrompido ou diferente do contrato.")
        }
        val temp = File(dir, "$MODELO_ARQUIVO.part")
        try {
            context.assets.open(MODELO_ASSET).use { entrada ->
                FileOutputStream(temp).use { saida ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val lidos = entrada.read(buffer)
                        if (lidos <= 0) break
                        saida.write(buffer, 0, lidos)
                    }
                    saida.fd.sync()
                }
            }
            if (conferirHash(temp) != MODELO_SHA256) {
                temp.delete()
                throw IllegalStateException("SHA-256 do modelo de locutor não confere.")
            }
            if (!temp.renameTo(destino)) {
                temp.delete()
                throw IllegalStateException("Não foi possível instalar o modelo de locutor.")
            }
            return destino
        } catch (erro: Throwable) {
            temp.delete()
            throw erro
        }
    }

    private fun conferirHash(arquivo: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        arquivo.inputStream().use { entrada ->
            val buffer = ByteArray(1 shl 20)
            while (true) {
                val lidos = entrada.read(buffer)
                if (lidos <= 0) break
                digest.update(buffer, 0, lidos)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    @Synchronized
    private fun obterExtractor(): SpeakerEmbeddingExtractor {
        extractor?.let { return it }
        val caminho = garantirModelo().absolutePath
        val config = SpeakerEmbeddingExtractorConfig(
            model = caminho,
            numThreads = 2,
            debug = false,
            provider = "cpu",
        )
        val novo = SpeakerEmbeddingExtractor(config = config)
        extractor = novo
        return novo
    }

    private fun extrairVetor(samples: FloatArray, taxa: Int): FloatArray? {
        if (samples.isEmpty()) return null
        val noTaxa = if (taxa == TAXA) samples else reamostrar(samples, taxa, TAXA)
        if (noTaxa.size < MIN_AMOSTRAS) return null
        return try {
            val ext = obterExtractor()
            val stream = ext.createStream()
            try {
                stream.acceptWaveform(noTaxa, TAXA)
                stream.inputFinished()
                ext.compute(stream)
            } finally {
                try { stream.release() } catch (_: Exception) { }
            }
        } catch (erro: Throwable) {
            ultimoMotivo = "Falha no modelo de locutor: ${erro.message ?: erro.javaClass.simpleName}"
            null
        }
    }

    /** Reamostragem linear simples para levar qualquer taxa a 16 kHz. */
    private fun reamostrar(origem: FloatArray, de: Int, para: Int): FloatArray {
        if (de == para || origem.isEmpty()) return origem
        val razao = de.toDouble() / para.toDouble()
        val tamanho = maxOf(1, (origem.size / razao).toInt())
        val saida = FloatArray(tamanho)
        for (i in 0 until tamanho) {
            val posicao = i * razao
            val i0 = posicao.toInt().coerceIn(0, origem.size - 1)
            val i1 = (i0 + 1).coerceIn(0, origem.size - 1)
            val fracao = (posicao - i0).toFloat()
            saida[i] = origem[i0] * (1f - fracao) + origem[i1] * fracao
        }
        return saida
    }

    private fun normalizar(vetor: FloatArray) {
        var norma = 0.0
        for (v in vetor) norma += v * v
        norma = sqrt(norma)
        if (norma <= 1e-12) return
        for (i in vetor.indices) vetor[i] = (vetor[i] / norma).toFloat()
    }

    // ------------------------------------------------------------- cifra

    private fun chaveCifra(): SecretKey {
        val armazenamento = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (armazenamento.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val gerador = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        val spec = KeyGenParameterSpec.Builder(
            ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .build()
        gerador.init(spec)
        return gerador.generateKey()
    }

    private fun gravarVetor(vetor: FloatArray): Boolean =
        gravarVetorEm(CHAVE_VETOR, vetor)

    private fun gravarVetorEm(chave: String, vetor: FloatArray): Boolean {
        return try {
            val bytes = ByteBuffer.allocate(vetor.size * 4)
                .order(ByteOrder.LITTLE_ENDIAN)
                .apply { for (v in vetor) putFloat(v) }
                .array()
            val cifra = Cipher.getInstance("AES/GCM/NoPadding")
            cifra.init(Cipher.ENCRYPT_MODE, chaveCifra())
            val textoCifrado = cifra.doFinal(bytes)
            val iv = cifra.iv
            val juntos = ByteArray(1 + iv.size + textoCifrado.size)
            juntos[0] = iv.size.toByte()
            System.arraycopy(iv, 0, juntos, 1, iv.size)
            System.arraycopy(textoCifrado, 0, juntos, 1 + iv.size, textoCifrado.size)
            val texto = Base64.encodeToString(juntos, Base64.NO_WRAP)
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(chave, texto).commit()
        } catch (_: Throwable) {
            false
        }
    }

    private fun lerVetor(): FloatArray? = lerVetorEm(CHAVE_VETOR)

    private fun lerVetorEm(chave: String): FloatArray? {
        return try {
            val texto = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(chave, null)
            if (texto.isNullOrBlank()) return null
            val juntos = Base64.decode(texto, Base64.NO_WRAP)
            if (juntos.size < 2) return null
            val tamanhoIv = juntos[0].toInt() and 0xFF
            if (tamanhoIv <= 0 || 1 + tamanhoIv >= juntos.size) return null
            val iv = juntos.copyOfRange(1, 1 + tamanhoIv)
            val textoCifrado = juntos.copyOfRange(1 + tamanhoIv, juntos.size)
            val cifra = Cipher.getInstance("AES/GCM/NoPadding")
            cifra.init(Cipher.DECRYPT_MODE, chaveCifra(), GCMParameterSpec(128, iv))
            val bytes = cifra.doFinal(textoCifrado)
            if (bytes.isEmpty() || bytes.size % 4 != 0) return null
            val buffer = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
            FloatArray(bytes.size / 4) { buffer.float }
        } catch (_: Throwable) {
            null
        }
    }
}

/** Retrato do locutor para o diagnóstico e para a tela. */
data class LocutorEstado(
    val disponivel: Boolean,
    val temPerfil: Boolean,
    val ligado: Boolean,
    val limiar: Float,
    val margemMinima: Float,
    val frasesCadastro: Int,
    val frasesCapturadas: Int,
    val modelo: String,
    val modeloSha256: String,
    val motivo: String,
)
