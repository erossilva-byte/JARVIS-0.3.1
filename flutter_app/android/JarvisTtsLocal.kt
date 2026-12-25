// TTS neural local — Fase 3 do roteiro (voz sempre igual, mesmo offline).
//
// STATUS: pendente de publicação do modelo pt-BR. O módulo existe e é chamado
// pelo canal, mas disponivel() devolve false até que o modelo seja instalado.
// Nenhum conjunto padrão é usado em silêncio: quando indisponível, o chamador
// cai para o TTS do aparelho com aviso explícito.
package com.jarvis.nova

import android.content.Context

object JarvisTtsLocal {
    const val ARQUIVO_MODELO = "tts-ptbr-v1"
    const val PASTA_ASSETS = "tts"

    // SHA-256 e tamanho a preencher quando o modelo for publicado.
    const val SHA256_MODELO = ""
    const val TAMANHO_MODELO = 0L

    enum class Perfil { JARVIS, ULTRON }

    fun disponivel(context: Context): Boolean {
        // TODO: conferir arquivo em assets/tts/ e SHA-256.
        return false
    }

    fun taxaDe(perfil: Perfil): Float = when (perfil) {
        Perfil.JARVIS -> 0.95f
        Perfil.ULTRON -> 1.15f
    }

    fun pitchDe(perfil: Perfil): Float = when (perfil) {
        Perfil.JARVIS -> 0.90f
        Perfil.ULTRON -> 1.05f
    }

    // Sintetiza texto para bytes PCM/WAV. Devolve null quando indisponível.
    fun sintetizar(context: Context, texto: String, perfil: Perfil): ByteArray? {
        if (!disponivel(context)) return null
        // Implementação real depende do modelo publicado.
        return null
    }

    fun avisoIndisponivel(): String =
        "A voz local não está disponível neste aparelho. Usando a voz do " +
        "sistema; o timbre pode mudar. Baixe o modelo de voz em Ajustes > Voz."
}
