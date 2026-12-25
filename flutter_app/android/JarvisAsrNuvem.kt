package com.jarvis.nova

import android.content.Context
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Transcrição explícita na nuvem (Groq) — Fase 2, bloco 2E.
 *
 * Só roda quando o usuário escolheu o motor `nuvem`, aceitou o aviso de envio
 * do áudio e configurou a chave da Groq no app. O áudio capturado aqui é
 * enviado ao Flutter (que guarda a chave no cofre) pela ponte do serviço; a
 * URL, a chave e o HTTP ficam no lado Dart. Qualquer falha volta como erro
 * explícito, nunca como troca silenciosa para o Android ou o modelo local.
 */
class JarvisAsrNuvem(private val context: Context) {
    data class Resultado(
        val ok: Boolean,
        val texto: String = "",
        val erro: String = "",
    )

    companion object {
        const val CHAVE_ACEITE = "flutter.jarvis.escuta.nuvem.aceita"
        const val ACEITO = "aceito"

        const val MOTIVO_NAO_ACEITO =
            "Aviso de envio do áudio à nuvem não aceito. Abra o app, aceite o aviso em " +
                "Transcrição do comando e tente de novo. Nada saiu do aparelho."
        const val MOTIVO_SEM_CHAVE =
            "Chave da Groq não configurada. Cadastre a chave em Provedores de IA. " +
                "Nada saiu do aparelho."
        const val MOTIVO_TEMPO =
            "A transcrição na nuvem (Groq) não respondeu a tempo. Nada foi enviado a outro motor."
        const val MOTIVO_FALHA =
            "Não foi possível falar com o Flutter para transcrever na nuvem (Groq). " +
                "Nada foi enviado a outro motor."
        const val ESPERA_MS = 60_000L

        /** O aviso de envio do áudio à nuvem foi aceito no app? */
        fun aceite(context: Context): Boolean = try {
            context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getString(CHAVE_ACEITE, "") == ACEITO
        } catch (_: Exception) {
            false
        }

        /** Caminho da nuvem disponível: existe e o aviso foi aceito. */
        fun disponivel(context: Context): Boolean = aceite(context)

        /** Motivo explícito quando a nuvem não pode rodar. */
        fun motivoIndisponivel(context: Context): String =
            if (aceite(context)) "" else MOTIVO_NAO_ACEITO
    }

    fun disponivel(): Boolean = disponivel(context)

    fun motivoIndisponivel(): String = motivoIndisponivel(context)

    /**
     * Envia o PCM 16 bits mono à transcrição na nuvem (Groq) pela ponte do
     * Flutter. Bloqueia a thread chamadora (a captura roda fora da principal)
     * até o resultado ou o prazo. Sem texto, devolve erro explícito.
     */
    fun transcrever(pcm: ShortArray, taxa: Int): Resultado {
        if (!disponivel(context)) {
            return Resultado(ok = false, erro = MOTIVO_NAO_ACEITO)
        }
        if (pcm.isEmpty()) {
            return Resultado(ok = false, erro = "Nenhuma fala foi capturada.")
        }
        val bytes = ByteArray(pcm.size * 2)
        for (i in pcm.indices) {
            val valor = pcm[i].toInt()
            bytes[i * 2] = (valor and 0xFF).toByte()
            bytes[i * 2 + 1] = ((valor shr 8) and 0xFF).toByte()
        }
        val pronto = CountDownLatch(1)
        var texto = ""
        var erro = ""
        JarvisPonteIa.transcreverNuvem(context, bytes, taxa) { resposta, motivo ->
            if (!resposta.isNullOrBlank()) texto = resposta.trim()
            if (!motivo.isNullOrBlank()) erro = motivo.trim()
            pronto.countDown()
        }
        if (!pronto.await(ESPERA_MS, TimeUnit.MILLISECONDS)) {
            return Resultado(ok = false, erro = MOTIVO_TEMPO)
        }
        if (texto.isEmpty()) {
            return Resultado(
                ok = false,
                erro = erro.ifEmpty {
                    "A transcrição na nuvem (Groq) não retornou texto. " +
                        "Nada foi enviado a outro motor."
                },
            )
        }
        return Resultado(ok = true, texto = texto)
    }
}
