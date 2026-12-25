package com.jarvis.nova

import android.content.Context
import com.k2fsa.sherpa.onnx.FeatureConfig
import com.k2fsa.sherpa.onnx.OfflineModelConfig
import com.k2fsa.sherpa.onnx.OfflineRecognizer
import com.k2fsa.sherpa.onnx.OfflineRecognizerConfig
import com.k2fsa.sherpa.onnx.OfflineWhisperModelConfig
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest

/**
 * Reconhecimento de fala local — Fase 2, blocos 2D e 2E.
 *
 * Usa o `OfflineRecognizer` do mesmo AAR sherpa-onnx 1.13.8, com o modelo
 * Whisper tiny quantizado (int8) em `assets/asr/`: encoder, decoder e tokens.
 * Nada sai do aparelho: o trecho de áudio é transcrito aqui e descartado.
 *
 * O bloco 2E confere o SHA-256 e o tamanho dos três arquivos, como o KWS e o
 * locutor: na cópia dos assets e no modelo já instalado na primeira leitura.
 * Um arquivo trocado ou corrompido fica indisponível com motivo explícito —
 * nunca vira fallback silencioso para outro motor nem para a nuvem.
 *
 * O download e o hash de origem ficam em `tools/baixar_modelo_asr.py`
 * (`sherpa-onnx-whisper-tiny`, licença MIT).
 */
class JarvisAsrLocal(private val context: Context) {
    companion object {
        const val PASTA = "asr"
        const val ENCODER_ASSET = "asr/whisper-encoder.onnx"
        const val DECODER_ASSET = "asr/whisper-decoder.onnx"
        const val TOKENS_ASSET = "asr/tokens.txt"
        const val ENCODER_ARQUIVO = "whisper-encoder.onnx"
        const val DECODER_ARQUIVO = "whisper-decoder.onnx"
        const val TOKENS_ARQUIVO = "tokens.txt"
        const val MARCADOR = "modelo.ok"
        const val TAXA = 16000

        // Mesmos hashes de tools/baixar_modelo_asr.py (arquivos int8 renomeados).
        const val SHA_ENCODER =
            "d24fb083ae3b1041fc24e97971d60e280c9342201fbb67b0ab428a8b4a51a434"
        const val SHA_DECODER =
            "d2fece8dd42771f1df975c6c0445770d0c292bf7547c2cae04a6c0cc57540925"
        const val SHA_TOKENS =
            "b34b360dbb493e781e479794586d661700670d65564001f23024971d1f2fa126"
        const val TAM_ENCODER = 12_937_772L
        const val TAM_DECODER = 89_855_401L
        const val TAM_TOKENS = 816_730L

        const val MOTIVO_AUSENTE =
            "Modelo local de reconhecimento (ASR) ausente no APK; a escuta híbrida cai para o KWS."
        const val MOTIVO_CORROMPIDO =
            "Modelo local de reconhecimento (ASR) corrompido ou incompatível com o SHA-256 esperado."
    }

    @Volatile private var recognizer: OfflineRecognizer? = null
    @Volatile private var motivo: String = ""
    @Volatile private var estadoOk: Boolean? = null

    private fun arquivo(nome: String): File = File(File(context.filesDir, PASTA), nome)

    private fun assinatura(): String = "$SHA_ENCODER:$SHA_DECODER:$SHA_TOKENS"

    /** Calcula o SHA-256 por streaming; não carrega o arquivo inteiro na memória. */
    private fun sha256(arquivo: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        arquivo.inputStream().use { entrada ->
            val buffer = ByteArray(256 * 1024)
            while (true) {
                val lidos = entrada.read(buffer)
                if (lidos <= 0) break
                digest.update(buffer, 0, lidos)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    private fun confereArquivo(arquivo: File, hash: String, tamanho: Long): Boolean =
        arquivo.isFile && arquivo.length() == tamanho && sha256(arquivo) == hash

    private fun conferePasta(dir: File): Boolean =
        confereArquivo(File(dir, ENCODER_ARQUIVO), SHA_ENCODER, TAM_ENCODER) &&
            confereArquivo(File(dir, DECODER_ARQUIVO), SHA_DECODER, TAM_DECODER) &&
            confereArquivo(File(dir, TOKENS_ARQUIVO), SHA_TOKENS, TAM_TOKENS)

    private fun marcadorValido(): Boolean = try {
        val marca = File(File(context.filesDir, PASTA), MARCADOR)
        marca.isFile && marca.readText().trim() == assinatura() &&
            arquivo(ENCODER_ARQUIVO).length() == TAM_ENCODER &&
            arquivo(DECODER_ARQUIVO).length() == TAM_DECODER &&
            arquivo(TOKENS_ARQUIVO).length() == TAM_TOKENS
    } catch (_: Exception) {
        false
    }

    private fun gravarMarcador() {
        try {
            File(File(context.filesDir, PASTA), MARCADOR).writeText(assinatura())
        } catch (_: Exception) {
            // Sem marcador, a verificação completa volta a rodar na próxima vez.
        }
    }

    private fun temAssets(): Boolean = try {
        context.assets.open(ENCODER_ASSET).use { true } &&
            context.assets.open(DECODER_ASSET).use { true } &&
            context.assets.open(TOKENS_ASSET).use { true }
    } catch (_: Exception) {
        false
    }

    private fun copiarAsset(asset: String, destino: File) {
        val temp = File(destino.parentFile, destino.name + ".part")
        try {
            context.assets.open(asset).use { entrada ->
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
            if (!temp.renameTo(destino)) {
                temp.delete()
                throw IllegalStateException("Não foi possível instalar ${destino.name}.")
            }
        } catch (erro: Throwable) {
            temp.delete()
            throw erro
        }
    }

    /** Copia um asset para `.part`, confere SHA-256 e tamanho, e só então troca. */
    private fun instalarAsset(asset: String, destino: File, hash: String, tamanho: Long) {
        val temp = File(destino.parentFile, destino.name + ".part")
        try {
            context.assets.open(asset).use { entrada ->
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
            if (temp.length() != tamanho) {
                throw IllegalStateException("${destino.name}: tamanho inesperado (${temp.length()} bytes).")
            }
            val lido = sha256(temp)
            if (lido != hash) {
                throw IllegalStateException("${destino.name}: SHA-256 inesperado ($lido).")
            }
            destino.delete()
            if (!temp.renameTo(destino)) {
                throw IllegalStateException("Não foi possível instalar ${destino.name}.")
            }
        } catch (erro: Throwable) {
            temp.delete()
            throw erro
        }
    }

    /**
     * Garante o modelo no `filesDir`: usa o instalado se o hash bater, ou copia
     * dos assets conferindo cada arquivo. Grava o marcador só depois de conferir.
     */
    @Synchronized
    private fun garantirModelo(): Boolean {
        val dir = File(context.filesDir, PASTA)
        if (marcadorValido()) {
            estadoOk = true
            return true
        }
        val temArquivos = arquivo(ENCODER_ARQUIVO).isFile &&
            arquivo(DECODER_ARQUIVO).isFile && arquivo(TOKENS_ARQUIVO).isFile
        if (temArquivos) {
            if (conferePasta(dir)) {
                gravarMarcador()
                motivo = ""
                estadoOk = true
                return true
            }
            // Instalação antiga ou alterada: descarta e tenta os assets de novo.
            file(dir, ENCODER_ARQUIVO).delete()
            file(dir, DECODER_ARQUIVO).delete()
            file(dir, TOKENS_ARQUIVO).delete()
            File(dir, MARCADOR).delete()
        }
        if (!temAssets()) {
            motivo = MOTIVO_AUSENTE
            estadoOk = false
            return false
        }
        return try {
            if (!dir.exists() && !dir.mkdirs()) {
                throw IllegalStateException("Não foi possível criar a pasta do modelo de ASR.")
            }
            instalarAsset(ENCODER_ASSET, arquivo(ENCODER_ARQUIVO), SHA_ENCODER, TAM_ENCODER)
            instalarAsset(DECODER_ASSET, arquivo(DECODER_ARQUIVO), SHA_DECODER, TAM_DECODER)
            instalarAsset(TOKENS_ASSET, arquivo(TOKENS_ARQUIVO), SHA_TOKENS, TAM_TOKENS)
            gravarMarcador()
            motivo = ""
            estadoOk = true
            true
        } catch (erro: Throwable) {
            motivo = if (erro.message?.contains("SHA-256") == true || erro.message?.contains("tamanho") == true) {
                "$MOTIVO_CORROMPIDO ${erro.message ?: ""}".trim()
            } else {
                "Falha ao instalar o modelo local de ASR: ${erro.message ?: erro.javaClass.simpleName}"
            }
            estadoOk = false
            false
        }
    }

    private fun file(dir: File, nome: String): File = File(dir, nome)

    /** Verdadeiro quando o modelo está instalado e conferido, ou disponível nos assets. */
    fun disponivel(): Boolean {
        estadoOk?.let { if (it) return true }
        return garantirModelo()
    }

    /** Explica por que o ASR local não pode rodar agora. */
    fun motivoIndisponivel(): String =
        if (disponivel()) "" else motivo.ifEmpty { MOTIVO_AUSENTE }

    @Synchronized
    private fun obter(): OfflineRecognizer {
        recognizer?.let { return it }
        val dir = File(context.filesDir, PASTA)
        val config = OfflineRecognizerConfig(
            featConfig = FeatureConfig(sampleRate = TAXA, featureDim = 80, dither = 0.0f),
            modelConfig = OfflineModelConfig(
                whisper = OfflineWhisperModelConfig(
                    encoder = File(dir, ENCODER_ARQUIVO).absolutePath,
                    decoder = File(dir, DECODER_ARQUIVO).absolutePath,
                    language = "pt",
                    task = "transcribe",
                    tailPaddings = -1,
                ),
                tokens = File(dir, TOKENS_ARQUIVO).absolutePath,
                numThreads = 2,
                debug = false,
                provider = "cpu",
                modelType = "whisper",
            ),
            decodingMethod = "greedy_search",
            maxActivePaths = 4,
        )
        val novo = OfflineRecognizer(assetManager = null, config = config)
        recognizer = novo
        return novo
    }

    /**
     * Transcreve um trecho PCM 16 bits mono na taxa informada.
     *
     * Devolve texto vazio quando o modelo falta, o trecho é vazio ou o motor
     * falha — o detector híbrido simplesmente ignora o trecho e continua.
     */
    fun transcrever(pcm: ShortArray, taxa: Int): String {
        if (!disponivel() || pcm.isEmpty() || taxa <= 0) return ""
        val flutuantes = FloatArray(pcm.size) { pcm[it] / 32768.0f }
        val recon = try {
            obter()
        } catch (erro: Throwable) {
            motivo = "Falha ao carregar o modelo de ASR: ${erro.message ?: erro.javaClass.simpleName}"
            return ""
        }
        val stream = recon.createStream()
        return try {
            stream.acceptWaveform(flutuantes, taxa)
            recon.decode(stream)
            recon.getResult(stream).text.trim()
        } catch (_: Throwable) {
            ""
        } finally {
            try { stream.release() } catch (_: kotlin.Exception) { }
        }
    }

    /** Libera o modelo nativo; chamar quando o serviço encerrar de vez. */
    @Synchronized
    fun liberar() {
        try { recognizer?.release() } catch (_: Throwable) { }
        recognizer = null
    }
}
