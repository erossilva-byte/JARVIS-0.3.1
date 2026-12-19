package com.jarvis.nova

import android.content.Context

/**
 * Paleta do tema no lado do Kotlin: JARVIS azul, ULTRON vermelho.
 *
 * O tema é a persona: a mesma preferência que o Flutter grava
 * (`jarvis.persona.ativa`) manda aqui também. Sem isto, a janela do núcleo e a
 * notificação continuariam azuis com o app vermelho.
 *
 * São os MESMOS valores de `flutter_app/lib/core/paleta.dart`; o contrato do
 * bloco 149 confere os hex dos dois lados. Nada aqui envia dados nem baixa nada.
 */
object JarvisTema {
    const val ULTRON = "ultron"
    const val JARVIS = "jarvis"

    private const val PREFS_FLUTTER = "FlutterSharedPreferences"
    private const val CHAVE_PERSONA = "flutter.jarvis.persona.ativa"

    /** Uma paleta completa, na mesma ordem de `Paleta` no Dart. */
    data class Paleta(
        val primaria: Int,
        val fundo: Int,
        val painel: Int,
        val fraco: Int,
        val erro: Int,
        val ouvindo: Int,
        val pensando: Int,
        val falando: Int,
    )

    /** Azul do JARVIS — os valores que o app já usava na 2.2.0. */
    val AZUL = Paleta(
        primaria = 0xFF55DFFF.toInt(),
        fundo = 0xFF050A12.toInt(),
        painel = 0xFF0B1725.toInt(),
        fraco = 0xFF8CA5B9.toInt(),
        erro = 0xFFFF7166.toInt(),
        ouvindo = 0xFF8FF4FF.toInt(),
        pensando = 0xFFB5E9FF.toInt(),
        falando = 0xFFD4FAFF.toInt(),
    )

    /** Vermelho do ULTRON. */
    val VERMELHO = Paleta(
        primaria = 0xFFFF4D3D.toInt(),
        fundo = 0xFF0C0305.toInt(),
        painel = 0xFF1A0608.toInt(),
        fraco = 0xFFC79A96.toInt(),
        erro = 0xFFFF3B30.toInt(),
        ouvindo = 0xFFFF6A4D.toInt(),
        pensando = 0xFFFF9E7A.toInt(),
        falando = 0xFFFFD2C4.toInt(),
    )

    /** Persona gravada pelo app; valor ausente ou ilegível vira JARVIS. */
    fun persona(contexto: Context): String = try {
        val salvo = contexto
            .getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
            .getString(CHAVE_PERSONA, "")
            .orEmpty()
            .trim()
            .lowercase()
        if (salvo == ULTRON) ULTRON else JARVIS
    } catch (_: Exception) {
        JARVIS
    }

    fun ehUltron(contexto: Context): Boolean = persona(contexto) == ULTRON

    /**
     * Grava a persona na MESMA preferência que o Flutter lê.
     *
     * É o único lugar do lado Android que escreve `jarvis.persona.ativa`:
     * o menu do núcleo flutuante chama isto, e a gaveta do app grava a mesma
     * chave pelo `PersonaStore`. Nada de preferência nova nem de cópia.
     *
     * `commit()` e não `apply()`: quem trocou pelo menu do núcleo pode fechar o
     * app em seguida, e a próxima abertura tem que encontrar a escolha já no
     * disco. O retorno é `false` quando o aparelho recusou a gravação — a
     * troca vale nesta sessão e quem chamou avisa que não vai sobreviver.
     */
    fun definirPersona(contexto: Context, persona: String): Boolean {
        val alvo = if (persona == ULTRON) ULTRON else JARVIS
        val gravou = try {
            contexto
                .getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
                .edit()
                .putString(CHAVE_PERSONA, alvo)
                .commit()
        } catch (_: Exception) {
            false
        }
        // Troca pelo núcleo flutuante também precisa religar o detector: as
        // frases de ativação mudam junto com a persona (“Jarvis” ↔ “Ultron”).
        try {
            KwsForegroundService.aplicarHotword(contexto)
        } catch (_: Exception) {
            // Serviço desligado ou sem permissão: a próxima abertura aplica.
        }
        return gravou
    }

    fun atual(contexto: Context): Paleta = if (ehUltron(contexto)) VERMELHO else AZUL

    /** Borda dos painéis: a cor primária com transparência. */
    fun borda(contexto: Context): Int =
        (atual(contexto).primaria and 0x00FFFFFF) or 0x55000000

    /**
     * Cor do núcleo por humor, em RGB de 0 a 255 — o formato do desenho.
     *
     * No JARVIS vale a tabela histórica do `HumorNucleo`; no ULTRON as quatro
     * cores saem da paleta vermelha. A geometria muda junto (bloco 150), mas a
     * cor continua vindo daqui.
     */
    fun corHumor(contexto: Context, estado: String): FloatArray =
        corHumor(ehUltron(contexto), estado)

    /**
     * A mesma cor, com a persona já resolvida.
     *
     * O desenho do núcleo chama esta versão: ler a preferência a cada quadro
     * custaria uma consulta em disco por quadro — ele resolve a persona de
     * tempo em tempo e passa o booleano.
     */
    fun corHumor(ultron: Boolean, estado: String): FloatArray {
        if (!ultron) return HumorNucleo.cor(estado)
        val paleta = VERMELHO
        val cor = when (estado) {
            HumorNucleo.OUVINDO -> paleta.ouvindo
            HumorNucleo.PENSANDO -> paleta.pensando
            HumorNucleo.FALANDO -> paleta.falando
            else -> paleta.primaria
        }
        return floatArrayOf(
            ((cor shr 16) and 0xFF).toFloat(),
            ((cor shr 8) and 0xFF).toFloat(),
            (cor and 0xFF).toFloat(),
        )
    }
}
