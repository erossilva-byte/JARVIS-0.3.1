package com.jarvis.nova

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Process
import android.os.SystemClock
import androidx.core.content.ContextCompat
import java.text.Normalizer
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.abs

/**
 * Grafias do ULTRON para o caminho híbrido — Fase 2, bloco 2D.
 *
 * Espelha `flutter_app/lib/core/grafias_ultron.dart`: normaliza sem acento,
 * minúsculas e espaços; aceita por distância de edição até 1 só em alvo com
 * 5 letras ou mais; mantém "Jarvis" e "ultravioleta"/"elétrico"/"elétron"
 * de fora. A lista é uma só no contrato; os testes conferem as duas.
 */
object GrafiasUltron {
    val grafias: List<String> = listOf(
        "ultron", "ultrons", "ultran", "ultrin", "altron", "alltron",
        "utron", "ul tron", "ultra on", "ultraon", "ultrão", "outron", "autron",
        "ultrô", "ultrom", "ultro",
    )

    val rejeitadas: List<String> = listOf(
        "jarvis", "ultravioleta", "ultravioletas",
        "elétrico", "elétricos", "elétrica", "elétricas",
        "elétron", "elétrons",
    )

    fun normalizar(texto: String): String {
        val semAcento = Normalizer.normalize(texto.trim().lowercase(), Normalizer.Form.NFD)
            .replace(Regex("\\p{M}+"), "")
        return semAcento.replace(Regex("[^a-z\\s]"), " ")
            .replace(Regex("\\s+"), " ")
            .trim()
    }

    private fun reservada(normalizado: String): Boolean {
        if (normalizado.isEmpty()) return false
        if (normalizado == "jarvis") return true
        if (normalizado.startsWith("ultraviolet")) return true
        if (normalizado.startsWith("eletric")) return true
        if (normalizado == "eletron" || normalizado == "eletrons") return true
        return false
    }

    private fun distanciaAteUm(a: String, b: String): Boolean {
        if (abs(a.length - b.length) > 1) return false
        if (a.length == b.length) {
            var diferencas = 0
            for (i in a.indices) {
                if (a[i] != b[i] && ++diferencas > 1) return false
            }
            return diferencas == 1
        }
        val curto = if (a.length < b.length) a else b
        val longo = if (a.length < b.length) b else a
        var i = 0
        var j = 0
        var pulou = false
        while (i < curto.length && j < longo.length) {
            if (curto[i] == longo[j]) {
                i++
                j++
                continue
            }
            if (pulou) return false
            pulou = true
            j++
        }
        return true
    }

    /**
     * Devolve a grafia que casou (ex.: "ultron") ou null.
     *
     * Compara o texto normalizado inteiro, cada palavra e pares de palavras
     * com as grafias; depois tenta distância 1 em alvos com 5 letras ou mais.
     * Qualquer palavra reservada ("jarvis", "elétrico", "ultravioleta",
     * "elétron") rejeita a frase inteira.
     */
    fun grafiaDe(texto: String): String? {
        val normalizado = normalizar(texto)
        if (normalizado.isEmpty() || reservada(normalizado)) return null
        val tokens = normalizado.split(" ")
        if (tokens.any { reservada(it) }) return null
        val candidatos = LinkedHashSet<String>()
        candidatos.add(normalizado)
        for (i in tokens.indices) {
            candidatos.add(tokens[i])
            if (i + 1 < tokens.size) candidatos.add(tokens[i] + " " + tokens[i + 1])
        }
        for (alvo in grafias) {
            val alvoNormal = normalizar(alvo)
            val alvoJunto = alvoNormal.replace(" ", "")
            for (candidato in candidatos) {
                val junto = candidato.replace(" ", "")
                if (candidato == alvoNormal || junto == alvoJunto) return alvo
            }
        }
        for (alvo in grafias) {
            val alvoJunto = normalizar(alvo).replace(" ", "")
            if (alvoJunto.length < 5) continue
            for (candidato in candidatos) {
                val junto = candidato.replace(" ", "")
                if (junto.isEmpty() || junto.length > 12) continue
                if (distanciaAteUm(junto, alvoJunto)) return alvo
            }
        }
        return null
    }

    fun aceita(texto: String): Boolean = grafiaDe(texto) != null
}

/**
 * Detector híbrido do ULTRON — Fase 2, bloco 2D.
 *
 * Caminho alternativo ao KWS: portão de energia → captura do trecho (com
 * anel de pré-roll de 2 s) até 1,2 s de silêncio → `JarvisAsrLocal` transcreve
 * → `GrafiasUltron` aceita → locutor (quando há perfil ligado). Só então
 * chama [Listener.onCandidato]. Nada sai do aparelho.
 *
 * Não substitui o KWS: o serviço só escolhe este detector quando a opção
 * `jarvis.escuta.hibrida` está ligada para o modo em vigor. Se o modelo de
 * ASR faltar, [disponivel] é falso e o serviço volta ao KWS com aviso.
 */
class JarvisDetectorHibrido(
    private val context: Context,
    private val listener: Listener,
    private val locutor: ((ShortArray, Int) -> Boolean)? = null,
) : MotorDeEscuta {
    interface Listener {
        fun onCandidato(texto: String, grafia: String)
        fun onEstado(estado: String)
        fun onErro(mensagem: String)
        fun onReciclar(motivo: String)
        fun onRejeitado(motivo: String) {}
    }

    companion object {
        const val TAXA = 16000
        /** Anel de pré-roll: o trecho começa antes de o portão abrir. */
        const val PREROLL_MS = 2000
        /** Fecha o trecho depois de 1,2 s sem fala. */
        const val SILENCIO_FECHAMENTO_MS = 1200
        /** Teto de duração do trecho avaliado. */
        const val DURACAO_MAXIMA_MS = 6000
        const val BLOCO_MS = 100
        const val BLOCO = TAXA * BLOCO_MS / 1000
        const val PREROLL_BLOCOS = PREROLL_MS / BLOCO_MS
        const val VIDA_MAX_MS = 10 * 60_000L
        const val MAX_FALHAS_LEITURA = 5

        /** Tempo (ms) do portão abrir até a decisão do último candidato. */
        @Volatile var ultimaDecisaoMs: Long = 0L
    }

    private val running = AtomicBoolean(false)
    @Volatile private var recorder: AudioRecord? = null
    @Volatile private var worker: Thread? = null
    private val asr by lazy { JarvisAsrLocal(context) }

    fun disponivel(): Boolean = asr.disponivel()

    fun motivoIndisponivel(): String = asr.motivoIndisponivel()

    override fun isRunning(): Boolean = running.get()

    private fun microfoneLivre(): Boolean {
        val t = worker
        return recorder == null && (t == null || !t.isAlive)
    }

    override fun pararEAguardar(esperaMs: Long): Boolean {
        stop()
        val limite = SystemClock.uptimeMillis() + maxOf(0L, esperaMs)
        while (SystemClock.uptimeMillis() < limite) {
            if (microfoneLivre()) return true
            try {
                Thread.sleep(40L)
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
                break
            }
        }
        return microfoneLivre()
    }

    override fun start() {
        if (running.get()) return
        val anterior = worker
        if (anterior != null && anterior.isAlive) {
            try { anterior.join(1200) } catch (_: InterruptedException) { Thread.currentThread().interrupt() }
            if (anterior.isAlive) {
                listener.onErro("O detector híbrido anterior ainda está encerrando; evitei iniciar dois microfones simultaneamente.")
                return
            }
        }
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            listener.onErro("Permissão de microfone não concedida.")
            return
        }
        if (!disponivel()) {
            listener.onErro(motivoIndisponivel())
            return
        }
        running.set(true)
        worker = Thread({ runLoop() }, "Jarvis-Hibrido").also { it.start() }
    }

    override fun stop() {
        running.set(false)
        val atual = recorder
        if (atual != null) {
            try {
                if (atual.recordingState == AudioRecord.RECORDSTATE_RECORDING) atual.stop()
            } catch (_: Exception) { }
        }
        val t = worker
        if (t != null && t !== Thread.currentThread()) {
            t.interrupt()
            try { t.join(1200) } catch (_: InterruptedException) { Thread.currentThread().interrupt() }
        }
    }

    private fun runLoop() {
        var audio: AudioRecord? = null
        try {
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            listener.onEstado("Preparando escuta híbrida do ULTRON")
            val minBuffer = AudioRecord.getMinBufferSize(
                TAXA,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            if (minBuffer <= 0) {
                throw IllegalStateException("O microfone do aparelho não aceitou a configuração da escuta híbrida.")
            }
            val bufferBytes = maxOf(minBuffer * 2, TAXA / 5 * 2)
            val novo = AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                TAXA,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                bufferBytes,
            )
            if (novo.state != AudioRecord.STATE_INITIALIZED) {
                try { novo.release() } catch (_: Exception) { }
                throw IllegalStateException("Não foi possível abrir o microfone para a escuta híbrida.")
            }
            audio = novo
            recorder = novo
            novo.startRecording()
            if (novo.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                throw IllegalStateException("O microfone não entrou em estado de gravação.")
            }
            val portao = PortaoDeEnergia(TAXA)
            val anel = Array(PREROLL_BLOCOS) { ShortArray(BLOCO) }
            var anelProximo = 0
            var anelCheios = 0
            val bloco = ShortArray(BLOCO)
            var captura: ShortArray? = null
            var capturaLen = 0
            var dentroDaFala = false
            var inicioFala = 0L
            var inicioDeteccao = 0L
            var falhas = 0
            val nascimento = SystemClock.uptimeMillis()
            listener.onEstado("Híbrido do ULTRON ativo · portão de voz + ASR local · áudio não enviado à rede")
            while (running.get() && !Thread.currentThread().isInterrupted) {
                if (SystemClock.uptimeMillis() - nascimento >= VIDA_MAX_MS) {
                    running.set(false)
                    listener.onReciclar("tempo")
                    return
                }
                val lidos = try {
                    novo.read(bloco, 0, bloco.size, AudioRecord.READ_BLOCKING)
                } catch (_: Throwable) {
                    -1
                }
                if (lidos < 0) {
                    falhas++
                    if (falhas >= MAX_FALHAS_LEITURA) {
                        running.set(false)
                        listener.onReciclar("leitura")
                        return
                    }
                    try { Thread.sleep(20L) } catch (_: InterruptedException) { Thread.currentThread().interrupt() }
                    continue
                }
                if (lidos == 0) continue
                falhas = 0
                val atual = if (lidos == bloco.size) bloco else bloco.copyOf(lidos)
                val temFala = portao.temFala(atual)
                if (!dentroDaFala) {
                    System.arraycopy(atual, 0, anel[anelProximo], 0, minOf(atual.size, BLOCO))
                    anelProximo = (anelProximo + 1) % PREROLL_BLOCOS
                    if (anelCheios < PREROLL_BLOCOS) anelCheios++
                    if (temFala) {
                        dentroDaFala = true
                        inicioDeteccao = SystemClock.uptimeMillis()
                        inicioFala = inicioDeteccao
                        val novoBuffer = ShortArray(TAXA * (DURACAO_MAXIMA_MS / 1000 + 1))
                        captura = novoBuffer
                        capturaLen = 0
                        val inicioAnel = (anelProximo - anelCheios + PREROLL_BLOCOS) % PREROLL_BLOCOS
                        for (k in 0 until anelCheios) {
                            val origem = anel[(inicioAnel + k) % PREROLL_BLOCOS]
                            val caber = minOf(origem.size, novoBuffer.size - capturaLen)
                            if (caber <= 0) break
                            System.arraycopy(origem, 0, novoBuffer, capturaLen, caber)
                            capturaLen += caber
                        }
                    }
                } else {
                    val alvo = captura
                    if (alvo != null) {
                        val caber = minOf(atual.size, alvo.size - capturaLen)
                        if (caber > 0) {
                            System.arraycopy(atual, 0, alvo, capturaLen, caber)
                            capturaLen += caber
                        }
                    }
                    val decorrido = SystemClock.uptimeMillis() - inicioFala
                    val cheio = alvo != null && capturaLen >= alvo.size
                    val terminou = portao.fechou() && portao.silencioMs >= SILENCIO_FECHAMENTO_MS
                    if (terminou || cheio || decorrido >= DURACAO_MAXIMA_MS) {
                        dentroDaFala = false
                        val trecho = captura?.copyOf(capturaLen) ?: ShortArray(0)
                        captura = null
                        portao.reiniciar()
                        if (trecho.size >= TAXA / 5) {
                            val texto = asr.transcrever(trecho, TAXA)
                            val aceito = texto.isNotEmpty() && GrafiasUltron.aceita(texto)
                            val grafia = if (aceito) {
                                GrafiasUltron.grafiaDe(texto) ?: texto.trim()
                            } else {
                                null
                            }
                            if (grafia != null) {
                                if (locutor != null && !locutor.invoke(trecho, TAXA)) {
                                    listener.onRejeitado("locutor")
                                } else {
                                    ultimaDecisaoMs = SystemClock.uptimeMillis() - inicioDeteccao
                                    listener.onCandidato(texto, grafia)
                                    running.set(false)
                                    return
                                }
                            }
                        }
                    }
                }
            }
        } catch (e: Throwable) {
            if (running.get()) {
                val mensagem = e.message ?: e.javaClass.simpleName
                listener.onErro("Falha na escuta híbrida: $mensagem")
            }
        } finally {
            running.set(false)
            recorder = null
            if (audio != null) {
                try {
                    if (audio.recordingState == AudioRecord.RECORDSTATE_RECORDING) audio.stop()
                } catch (_: Exception) { }
                try { audio.release() } catch (_: Exception) { }
            }
            worker = null
        }
    }
}
