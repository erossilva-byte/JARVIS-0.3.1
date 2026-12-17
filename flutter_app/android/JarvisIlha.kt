package com.jarvis.nova

import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import kotlin.math.abs

/**
 * Ilha do topo — a pílula preta do print (Fase 4 do roteiro).
 *
 * Diferente do [JarvisNucleo], que anda sozinho pela tela, esta janela fica
 * parada no alto, logo abaixo da barra de status e do recorte da câmera. Ela
 * mostra a hora, o estado da escuta, o áudio e a bateria, e leva quatro botões:
 * lanterna, música, silêncio e falar agora. No cabeçalho fica o botão de modo,
 * que diz para onde vai ("ULTRON" no JARVIS, "JARVIS" no ULTRON) e chama o
 * mesmo takeover da voz. Sem o app aberto a troca é feita aqui e gravada na
 * preferência que o app lê ao iniciar; com o app aberto, o pedido também chega
 * ao Flutter, que desenha o takeover completo.
 *
 * **Quem decide o conteúdo é o Dart.** `core/ilha.dart` monta o retrato (textos,
 * cores, o que esconder); este arquivo só desenha o que recebeu. Assim a regra
 * de convivência (tela de bloqueio, vídeo, discrição) tem um lugar só e é
 * testável sem emulador.
 *
 * Regras que este arquivo cumpre:
 * - `TYPE_APPLICATION_OVERLAY` com `SYSTEM_ALERT_WINDOW`, conferida antes de
 *   qualquer desenho (`iniciar` devolve `motivo = sem_permissao`);
 * - `FLAG_NOT_TOUCH_MODAL`: fora da pílula o toque continua indo para o app de
 *   baixo;
 * - área segura: desenha abaixo da barra de status e nunca no recorte
 *   (`LAYOUT_IN_DISPLAY_CUTOUT_MODE_NEVER`, API 28+);
 * - tela de senha: `parar` de desenho com a tela bloqueada, conferido aqui e no
 *   retrato que vem do Dart;
 * - **um único caminho de desligar**: `parar()` é o único método que remove a
 *   janela; pílula, app e núcleo chamam o mesmo comando.
 *
 * Sem Android e sem emulador nada disto é exercitado: a pré-checagem confere o
 * texto, os testes Dart conferem a regra. Falta o aparelho.
 */
object JarvisIlha {
    const val CANAL = "com.jarvis.nova/ilha"

    private const val FOLGA_DP = 6
    private const val ALTURA_BARRA_PADRAO_DP = 24
    private const val RELOGIO_MS = 30_000L
    private const val TOQUE_DUPLO_MS = 280L
    private const val LIMIAR_DO_TOQUE_DP = 10f
    private const val LIMIAR_LATERAL_DP = 16f
    private const val LIMIAR_VERTICAL_DP = 24f
    private const val LIMIAR_DESLIZE_DP = 96f
    private const val PRAZO_DESLIZE_MS = 320L

    private var app: Context? = null
    private var janela: WindowManager? = null
    private var vista: LinearLayout? = null
    private var parametros: WindowManager.LayoutParams? = null

    private var ativo = false
    private var expandida = false
    private var visivel = false
    private var discreta = false
    private var motivo = ""
    private var retrato = Retrato()

    private var textoHora: TextView? = null
    private var pontoEstado: TextView? = null
    private var textoEstado: TextView? = null
    private var textoBateria: TextView? = null
    private var botaoModo: TextView? = null
    private var raiz: LinearLayout? = null
    private var painel: LinearLayout? = null
    private var textoData: TextView? = null
    private var textoJarvis: TextView? = null
    private var textoFaixa: TextView? = null
    private var textoPrivacidade: TextView? = null
    private var textoAlarme: TextView? = null
    private var textoUltimosComandos: TextView? = null
    private var textoUsoDoDia: TextView? = null
    private var barraFaixa: ProgressBar? = null
    private val botoes = linkedMapOf<String, TextView>()
    private var ultimoToqueMs = 0L
    private var toqueAtrasado: Runnable? = null

    private val principal = Handler(Looper.getMainLooper())

    /** Quem escuta os toques (a tela traduz em frase e executa). */
    var aoAcao: ((String) -> Unit)? = null

    private val relogio = object : Runnable {
        override fun run() {
            if (!ativo) return
            textoHora?.text = Retrato.horaAgora()
            principal.postDelayed(this, RELOGIO_MS)
        }
    }

    /** Retrato que o Dart manda: já vem com texto, cor e visibilidade decididos. */
    data class Botao(val acao: String, val rotulo: String, val ligado: Boolean)

    data class Retrato(
        val hora: String = "",
        val data: String = "",
        val estado: String = "",
        val modo: String = "jarvis",
        val cor: Int = 0xFF3E8FBF.toInt(),
        val corEstado: Int = 0xFF2ED47A.toInt(),
        val pulsa: Boolean = false,
        val audio: String = "",
        val bateria: String = "?",
        val tituloFaixa: String = "",
        val tempoDaFaixa: String = "",
        val fracao: Double = 0.0,
        val privacidade: String = "",
        val proximoAlarme: String = "",
        val ultimosComandos: List<String> = emptyList(),
        val usoDoDia: String = "",
        val visivel: Boolean = true,
        val discreta: Boolean = false,
        val telaBloqueada: Boolean = false,
        val botoes: List<Botao> = emptyList(),
    ) {
        companion object {
            /** Hora do aparelho, para o relógio andar mesmo sem atualização do Dart. */
            fun horaAgora(): String {
                val agora = java.util.Calendar.getInstance()
                return "%02d:%02d".format(
                    agora.get(java.util.Calendar.HOUR_OF_DAY),
                    agora.get(java.util.Calendar.MINUTE),
                )
            }

            /** Lê a lista de linhas dos últimos comandos, sem inventar item. */
            fun comandosDeMapa(valor: Any?): List<String> {
                if (valor !is List<*>) return emptyList()
                val linhas = mutableListOf<String>()
                for (item in valor) {
                    val texto = "$item".trim()
                    if (texto.isNotEmpty()) linhas.add(texto)
                }
                return linhas
            }

            fun deMapa(dados: Map<*, *>?): Retrato {
                if (dados == null) return Retrato()
                val lista = dados["botoes"]
                val lidos = mutableListOf<Botao>()
                if (lista is List<*>) {
                    for (item in lista) {
                        if (item !is Map<*, *>) continue
                        val acao = "${item["acao"] ?: ""}".trim()
                        if (acao.isEmpty()) continue
                        lidos.add(
                            Botao(
                                acao = acao,
                                rotulo = "${item["rotulo"] ?: acao}",
                                ligado = item["ligado"] == true,
                            )
                        )
                    }
                }
                val bateria = (dados["bateria"] as? Number)?.toInt() ?: -1
                val textoBateria = "${dados["bateriaTexto"] ?: ""}".trim()
                return Retrato(
                    hora = "${dados["hora"] ?: ""}",
                    data = "${dados["data"] ?: ""}",
                    estado = "${dados["estadoTexto"] ?: ""}",
                    modo = "${dados["modo"] ?: "jarvis"}",
                    cor = (dados["corModo"] as? Number)?.toInt()
                        ?: 0xFF3E8FBF.toInt(),
                    corEstado = (dados["corEstado"] as? Number)?.toInt()
                        ?: 0xFF2ED47A.toInt(),
                    pulsa = dados["pulsa"] == true,
                    audio = "${dados["audioTexto"] ?: ""}",
                    bateria = when {
                        textoBateria.isNotEmpty() -> textoBateria
                        bateria >= 0 -> "$bateria%"
                        else -> "?"
                    },
                    tituloFaixa = "${dados["tituloFaixa"] ?: ""}",
                    tempoDaFaixa = "${dados["tempoDaFaixa"] ?: ""}",
                    fracao = (dados["fracaoFaixa"] as? Number)?.toDouble() ?: 0.0,
                    privacidade = "${dados["privacidade"] ?: ""}",
                    proximoAlarme = "${dados["proximoAlarme"] ?: ""}".trim(),
                    ultimosComandos = comandosDeMapa(dados["ultimosComandos"]),
                    usoDoDia = "${dados["usoDoDia"] ?: ""}".trim(),
                    visivel = dados["visivel"] != false,
                    discreta = dados["discreto"] == true,
                    telaBloqueada = dados["telaBloqueada"] == true,
                    botoes = lidos,
                )
            }
        }
    }

    fun estado(contexto: Context): Map<String, Any> = mapOf(
        "ativo" to ativo,
        "permissao" to podeSobrepor(contexto),
        "visivel" to (ativo && visivel),
        "discreta" to discreta,
        "expandida" to expandida,
        "motivo" to motivo,
    )

    /**
     * Sobe a pílula no topo. Devolve o estado com `iniciado` e, quando falha,
     * um `motivo` curto: `sem_permissao`, `tela_bloqueada` ou `falhou`.
     */
    fun iniciar(contexto: Context, dados: Map<*, *>?): Map<String, Any> {
        val base = contexto.applicationContext
        if (!podeSobrepor(base)) {
            motivo = "sem_permissao"
            return estado(base) + mapOf("iniciado" to false)
        }
        // Tela de senha: nada é desenhado por cima.
        if (bloqueada(base)) {
            motivo = "tela_bloqueada"
            return estado(base) + mapOf("iniciado" to false)
        }
        // Já na tela: recria para aplicar o primeiro retrato, em vez de ignorar.
        if (ativo) parar()
        return try {
            val gerenciador = base.getSystemService(Context.WINDOW_SERVICE) as WindowManager
            val layout = WindowManager.LayoutParams(
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.WRAP_CONTENT,
                tipoSobreposicao(),
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
                PixelFormat.TRANSLUCENT,
            ).apply {
                gravity = Gravity.TOP or Gravity.START
                x = 0
                y = alturaBarra(base, "status_bar_height").let {
                    if (it > 0) it + dp(base, FOLGA_DP) else dp(base, ALTURA_BARRA_PADRAO_DP)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    // Nunca no recorte: a pílula fica na área segura.
                    layoutInDisplayCutoutMode =
                        WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_NEVER
                }
            }
            val desenho = construir(base)
            gerenciador.addView(desenho, layout)
            // Centraliza só depois de medir: a pílula tem largura de conteúdo.
            desenho.post {
                val largura = desenho.width
                if (largura > 0) {
                    layout.x = ((base.resources.displayMetrics.widthPixels - largura) / 2)
                        .coerceAtLeast(0)
                    try {
                        gerenciador.updateViewLayout(desenho, layout)
                    } catch (_: Exception) {
                        // Se a janela já saiu, o próximo iniciar recalcula.
                    }
                }
            }
            app = base
            janela = gerenciador
            vista = desenho
            parametros = layout
            ativo = true
            expandida = false
            retrato = Retrato.deMapa(dados)
            motivo = ""
            visivel = retrato.visivel
            aplicar()
            principal.removeCallbacks(relogio)
            principal.postDelayed(relogio, RELOGIO_MS)
            estado(base) + mapOf("iniciado" to true)
        } catch (_: Exception) {
            parar()
            motivo = "falhou"
            estado(base) + mapOf("iniciado" to false)
        }
    }

    /** Novo retrato: atualiza textos, cor, botões e visibilidade. */
    fun atualizar(dados: Map<*, *>?): Map<String, Any> {
        val base = app ?: return mapOf("atualizado" to false)
        if (!ativo) return mapOf("atualizado" to false, "motivo" to motivo)
        retrato = Retrato.deMapa(dados)
        // Defesa em profundidade: o Dart decide, mas a tela de bloqueio é
        // conferida aqui também, porque a pílula nunca deve aparecer nela.
        if (retrato.telaBloqueada || bloqueada(base)) {
            visivel = false
        } else {
            visivel = retrato.visivel
        }
        aplicar()
        return mapOf("atualizado" to true) + estado(base)
    }

    /** Mostra ou esconde sem desligar (a janela continua, o desenho não). */
    fun definirVisivel(mostrar: Boolean): Map<String, Any> {
        val base = app
        visivel = mostrar
        vista?.visibility = if (mostrar) View.VISIBLE else View.GONE
        return if (base != null) estado(base) else mapOf("visivel" to mostrar)
    }

    /**
     * O único caminho de desligar.
     *
     * Remove a janela do gerenciador e esquece tudo. Não existe segundo
     * "desligar" que deixe a vista pendurada: pílula, app e núcleo chamam este
     * método.
     */
    fun parar() {
        principal.removeCallbacks(relogio)
        toqueAtrasado?.let { principal.removeCallbacks(it) }
        toqueAtrasado = null
        ativo = false
        expandida = false
        visivel = false
        discreta = false
        motivo = ""
        val desenho = vista
        val gerenciador = janela
        vista = null
        janela = null
        parametros = null
        app = null
        textoHora = null
        pontoEstado = null
        textoEstado = null
        textoBateria = null
        painel = null
        textoData = null
        textoJarvis = null
        textoFaixa = null
        textoPrivacidade = null
        textoAlarme = null
        textoUltimosComandos = null
        textoUsoDoDia = null
        barraFaixa = null
        botoes.clear()
        if (desenho != null && gerenciador != null) {
            try {
                gerenciador.removeView(desenho)
            } catch (_: Exception) {
                // O sistema já pode ter removido a janela.
            }
        }
    }

    /** Abre a autorização de “Exibir sobre outros apps”. */
    fun abrirAjuste(contexto: Context) {
        try {
            contexto.startActivity(
                Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:" + contexto.packageName),
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (_: Exception) {
            // Alguns aparelhos não têm essa tela; a tela do app explica o caminho.
        }
    }

    private fun aplicar() {
        val base = app ?: return
        val desenho = vista ?: return
        desenho.visibility = if (visivel) View.VISIBLE else View.GONE
        discreta = retrato.discreta
        val cor = if (discreta) 0xFF8A9AA5.toInt() else retrato.cor
        (desenho.background as? GradientDrawable)?.let {
            it.setColor(0xF00B0F14.toInt())
            it.setStroke(dp(base, 1), cor)
        }
        textoHora?.apply {
            text = retrato.hora.ifEmpty { Retrato.horaAgora() }
            setTextColor(cor)
        }
        pontoEstado?.apply {
            text = "●"
            setTextColor(if (discreta) 0xFF8A9AA5.toInt() else retrato.corEstado)
            alpha = if (retrato.pulsa && !discreta) 1f else 0.55f
        }
        textoEstado?.apply {
            // O cabeçalho fica curto: o estado completo aparece no painel.
            text = retrato.audio.ifEmpty { retrato.estado }
            setTextColor(0xFFE6F7FF.toInt())
        }
        textoBateria?.text = retrato.bateria
        textoData?.text = retrato.data
        textoJarvis?.text = retrato.estado
        textoFaixa?.apply {
            text = when {
                retrato.tituloFaixa.isEmpty() -> retrato.audio
                retrato.tempoDaFaixa.isEmpty() -> retrato.tituloFaixa
                else -> "${retrato.tituloFaixa}  ·  ${retrato.tempoDaFaixa}"
            }
            visibility = if (retrato.tituloFaixa.isEmpty() && retrato.audio.isEmpty()) {
                View.GONE
            } else {
                View.VISIBLE
            }
        }
        barraFaixa?.apply {
            progress = (retrato.fracao * 1000).toInt().coerceIn(0, 1000)
            visibility = if (retrato.tituloFaixa.isEmpty()) View.GONE else View.VISIBLE
        }
        textoPrivacidade?.apply {
            text = retrato.privacidade
            visibility = if (retrato.privacidade.isEmpty()) View.GONE else View.VISIBLE
        }
        textoAlarme?.apply {
            text = retrato.proximoAlarme
            visibility = if (retrato.proximoAlarme.isEmpty()) View.GONE else View.VISIBLE
        }
        textoUltimosComandos?.apply {
            text = retrato.ultimosComandos.joinToString("\n")
            visibility = if (retrato.ultimosComandos.isEmpty()) View.GONE else View.VISIBLE
        }
        textoUsoDoDia?.apply {
            text = retrato.usoDoDia
            visibility = if (retrato.usoDoDia.isEmpty()) View.GONE else View.VISIBLE
        }
        for ((id, botao) in botoes) {
            val informado = retrato.botoes.firstOrNull { it.acao == id }
            botao.text = informado?.rotulo ?: rotuloPadrao(id)
            val ligado = informado?.ligado == true || id == "falarAgora"
            botao.setTextColor(
                if (ligado) 0xFF061018.toInt() else 0xFFE6F7FF.toInt()
            )
            (botao.background as? GradientDrawable)?.setColor(
                if (ligado) cor else 0x3320303A
            )
        }
        // Botão de modo: o rótulo é o destino, não o modo atual.
        val contexto = app
        botaoModo?.let { botao ->
            botao.text = if (retrato.modo == "ultron") "JARVIS" else "ULTRON"
            botao.setTextColor(cor)
            if (contexto != null) {
                (botao.background as? GradientDrawable)?.setStroke(
                    dp(contexto, 1), cor
                )
            }
        }
        // A borda inteira acompanha a cor do modo.
        if (contexto != null) {
            (raiz?.background as? GradientDrawable)?.setStroke(
                dp(contexto, 1), cor
            )
        }
        painel?.visibility = if (expandida) View.VISIBLE else View.GONE
    }

    private fun rotuloPadrao(id: String): String = when (id) {
        "lanterna" -> "lanterna"
        "musica" -> "música"
        "silencio" -> "silenciar"
        "falarAgora" -> "falar agora"
        else -> id
    }

    /** Monta a pílula: cabeçalho sempre visível e painel que o toque abre. */
    private fun construir(base: Context): LinearLayout {
        val raiz = LinearLayout(base).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply {
                setColor(0xF00B0F14.toInt())
                cornerRadius = dp(base, 20).toFloat()
                setStroke(dp(base, 1), retrato.cor)
            }
            setPadding(dp(base, 14), dp(base, 6), dp(base, 14), dp(base, 8))
        }
        this.raiz = raiz

        val cabecalho = LinearLayout(base).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, 0, 0, 0)
        }
        textoHora = TextView(base).apply {
            textSize = 13f
            setPadding(0, 0, dp(base, 8), 0)
        }
        pontoEstado = TextView(base).apply {
            textSize = 10f
            setPadding(0, 0, dp(base, 6), 0)
        }
        textoEstado = TextView(base).apply {
            textSize = 11f
            maxLines = 1
            setPadding(0, 0, dp(base, 10), 0)
        }
        textoBateria = TextView(base).apply {
            textSize = 11f
            setTextColor(0xFF9FB6C6.toInt())
        }
        botaoModo = TextView(base).apply {
            text = "ULTRON"
            textSize = 11f
            gravity = Gravity.CENTER
            setPadding(dp(base, 8), dp(base, 2), dp(base, 8), dp(base, 2))
            background = GradientDrawable().apply {
                setColor(0x3320303A)
                cornerRadius = dp(base, 10).toFloat()
                setStroke(dp(base, 1), retrato.cor)
            }
            isClickable = true
            setOnClickListener { pedirTrocaDeModo(base) }
        }
        cabecalho.addView(textoHora)
        cabecalho.addView(pontoEstado)
        cabecalho.addView(textoEstado)
        cabecalho.addView(textoBateria)
        cabecalho.addView(botaoModo)
        raiz.addView(cabecalho)
        ligarGestos(base, cabecalho)

        painel = LinearLayout(base).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, dp(base, 6), 0, 0)
            visibility = View.GONE
        }
        textoData = TextView(base).apply {
            textSize = 11f
            setTextColor(0xFF9FB6C6.toInt())
        }
        textoJarvis = TextView(base).apply {
            textSize = 11f
            setTextColor(0xFFB9CBD6.toInt())
            setPadding(0, dp(base, 3), 0, 0)
        }
        textoFaixa = TextView(base).apply {
            textSize = 12f
            setTextColor(0xFFE6F7FF.toInt())
            maxLines = 1
            setPadding(0, dp(base, 4), 0, dp(base, 3))
        }
        barraFaixa = ProgressBar(
            base, null, android.R.attr.progressBarStyleHorizontal
        ).apply {
            max = 1000
            progress = 0
            visibility = View.GONE
        }
        textoPrivacidade = TextView(base).apply {
            textSize = 10f
            setTextColor(0xFFFFC478.toInt())
            visibility = View.GONE
        }
        textoAlarme = TextView(base).apply {
            textSize = 11f
            setTextColor(0xFFB9CBD6.toInt())
            setPadding(0, dp(base, 2), 0, 0)
            visibility = View.GONE
        }
        painel?.addView(textoData)
        painel?.addView(textoJarvis)
        painel?.addView(textoFaixa)
        painel?.addView(barraFaixa)
        painel?.addView(textoPrivacidade)
        painel?.addView(textoAlarme)
        textoUltimosComandos = TextView(base).apply {
            textSize = 10f
            setTextColor(0xFF9FB6C6.toInt())
            setPadding(0, dp(base, 2), 0, 0)
            visibility = View.GONE
        }
        painel?.addView(textoUltimosComandos)
        textoUsoDoDia = TextView(base).apply {
            textSize = 10f
            setTextColor(0xFF9FB6C6.toInt())
            setPadding(0, dp(base, 2), 0, 0)
            visibility = View.GONE
        }
        painel?.addView(textoUsoDoDia)
        painel?.addView(linhaDeBotoes(base))
        painel?.addView(linhaDeSilencioTemporizado(base))
        painel?.addView(linhaDeAtalhos(base))
        painel?.addView(
            TextView(base).apply {
                text = "Responder"
                textSize = 11f
                setTextColor(0xFF9FE7FF.toInt())
                setPadding(dp(base, 6), dp(base, 6), dp(base, 6), dp(base, 2))
                setOnClickListener {
                    // Abre o aparelho na resposta da última notificação e
                    // confere se há notificação respondível (bloco 204).
                    abrirTelaDoJarvis("aparelho")
                    aoAcao?.invoke("responderUltima")
                }
            }
        )
        painel?.addView(
            TextView(base).apply {
                text = "Trocar timbre"
                textSize = 11f
                setTextColor(0xFF9FE7FF.toInt())
                setPadding(dp(base, 6), dp(base, 6), dp(base, 6), dp(base, 2))
                setOnClickListener {
                    // Avança o perfil de timbre e relata (bloco 201).
                    aoAcao?.invoke("trocarTimbre")
                }
            }
        )
        painel?.addView(
            TextView(base).apply {
                text = "Parar tudo"
                textSize = 11f
                setTextColor(0xFFFFD180.toInt())
                setPadding(dp(base, 6), dp(base, 8), dp(base, 6), dp(base, 2))
                setOnClickListener {
                    // Cancela fala, música e automação pelo executor (bloco 197).
                    aoAcao?.invoke("pararTudo")
                }
            }
        )
        painel?.addView(
            TextView(base).apply {
                text = "Desligar a pílula"
                textSize = 11f
                setTextColor(0xFFFFB4A9.toInt())
                setPadding(dp(base, 6), dp(base, 8), dp(base, 6), dp(base, 2))
                setOnClickListener {
                    // Mesmo caminho do app e do núcleo: parar().
                    parar()
                }
            }
        )
        raiz.addView(painel)
        return raiz
    }

    private fun linhaDeBotoes(base: Context): LinearLayout {
        val linha = LinearLayout(base).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(base, 6), 0, dp(base, 2))
        }
        for (id in listOf("lanterna", "musica", "silencio", "falarAgora")) {
            val botao = TextView(base).apply {
                text = rotuloPadrao(id)
                textSize = 11f
                gravity = Gravity.CENTER
                setPadding(dp(base, 8), dp(base, 5), dp(base, 8), dp(base, 5))
                background = GradientDrawable().apply {
                    setColor(0x3320303A)
                    cornerRadius = dp(base, 12).toFloat()
                }
                isClickable = true
                setOnClickListener {
                    if (id == "falarAgora") {
                        // Falar agora é o mesmo gesto do toque duplo: abre o app
                        // na tela de voz e mantém o aviso no canal.
                        abrirVoz()
                        aoAcao?.invoke("falarAgora")
                    } else {
                        aoAcao?.invoke(id)
                    }
                }
            }
            val espaco = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { rightMargin = dp(base, 6) }
            linha.addView(botao, espaco)
            botoes[id] = botao
        }
        return linha
    }

    /**
     * Linha “Silenciar por 15 / 30 / 60 min” (bloco 198).
     *
     * Cada botão manda um id próprio; o Dart traduz para a frase “silencia por
     * N minutos”, que o interpretador de comandos já entende com prazo. O
     * volume anterior é guardado e devolvido pelo `JarvisComandos`. Sem app com
     * o motor ligado o toque não chega ao Dart — mesmo limite dos outros botões.
     */
    private fun linhaDeSilencioTemporizado(base: Context): LinearLayout {
        val linha = LinearLayout(base).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(base, 4), 0, dp(base, 2))
        }
        linha.addView(
            TextView(base).apply {
                text = "Silenciar por"
                textSize = 10f
                setTextColor(0xFF9FB6C6.toInt())
                setPadding(0, 0, dp(base, 6), 0)
            }
        )
        for (minutos in listOf(15, 30, 60)) {
            val rotulo = if (minutos >= 60) "${minutos / 60} h" else "$minutos min"
            val botao = TextView(base).apply {
                text = rotulo
                textSize = 11f
                gravity = Gravity.CENTER
                setPadding(dp(base, 8), dp(base, 4), dp(base, 8), dp(base, 4))
                background = GradientDrawable().apply {
                    setColor(0x3320303A)
                    cornerRadius = dp(base, 12).toFloat()
                }
                isClickable = true
                setOnClickListener { aoAcao?.invoke("silenciar$minutos") }
            }
            val espaco = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { rightMargin = dp(base, 6) }
            linha.addView(botao, espaco)
        }
        return linha
    }

    /**
     * Linha dos atalhos “Palco” e “Visão” (bloco 202).
     *
     * Cada botão abre o app com `JarvisAbrirTela.EXTRA_TELA` na chave da tela
     * (`palco` ou `visao`); o `MainActivity` transforma isso na intenção `tela`
     * que o `AbrirTela` já sabe abrir por voz. O id também vai pelo canal para o
     * Flutter confirmar o toque. Sem atividade ou permissão o toque não abre
     * nada e não há como mentir aqui.
     */
    private fun linhaDeAtalhos(base: Context): LinearLayout {
        val linha = LinearLayout(base).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(base, 2), 0, dp(base, 2))
        }
        for (atalho in listOf("Palco" to "palco", "Visão" to "visao")) {
            val botao = TextView(base).apply {
                text = atalho.first
                textSize = 11f
                gravity = Gravity.CENTER
                setPadding(dp(base, 8), dp(base, 4), dp(base, 8), dp(base, 4))
                background = GradientDrawable().apply {
                    setColor(0x3320303A)
                    cornerRadius = dp(base, 12).toFloat()
                }
                isClickable = true
                setOnClickListener {
                    abrirTelaDoJarvis(atalho.second)
                    val id = if (atalho.second == "palco") "abrirPalco" else "abrirVisao"
                    aoAcao?.invoke(id)
                }
            }
            val espaco = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { rightMargin = dp(base, 6) }
            linha.addView(botao, espaco)
        }
        return linha
    }

    /** Abre o app na tela pedida (palco, visão) pela intenção do MainActivity. */
    private fun abrirTelaDoJarvis(chave: String) {
        val base = app ?: return
        try {
            val pedido = Intent(base, MainActivity::class.java).apply {
                action = Intent.ACTION_MAIN
                putExtra(JarvisAbrirTela.EXTRA_TELA, chave)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            base.startActivity(pedido)
        } catch (_: Exception) {
            // Sem atividade ou permissão: nada abre; o id no canal continua indo.
        }
    }

    /**
     * Toque no botão de modo: a pílula assume a outra persona na hora.
     *
     * O takeover completo é do Flutter; aqui a pílula faz a parte dela sem
     * mentir: muda a cor, grava a persona na preferência que o app lê ao abrir
     * (`flutter.jarvis.persona.modo`) e avisa o Flutter para desenhar a tela.
     * Sem o motor do Flutter anexado, a preferência ainda vale da próxima vez.
     */
    private fun pedirTrocaDeModo(base: Context) {
        val indoParaUltron = retrato.modo != "ultron"
        val novoModo = if (indoParaUltron) "ultron" else "jarvis"
        val novaCor = if (indoParaUltron) 0xFFD92332.toInt() else 0xFF3E8FBF.toInt()
        retrato = retrato.copy(
            modo = novoModo,
            cor = novaCor,
            estado = if (indoParaUltron) "ULTRON assumiu" else "JARVIS de volta",
        )
        aplicar()
        try {
            base.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .edit()
                .putString("flutter.jarvis.persona.modo", novoModo)
                .apply()
        } catch (_: Exception) {
            // Sem preferência a troca vale só nesta sessão; o app dirá o motivo.
        }
        aoAcao?.invoke("trocarModo")
    }

    /**
     * Toque curto expande, duplo fala, arrasto lateral move, arrasto para cima
     * pausa a escuta e deslize rápido pede a próxima faixa. Os mesmos números
     * de `GestosDaIlha` em `core/ilha.dart`.
     */
    private fun ligarGestos(base: Context, alvo: View) {
        var inicioX = 0f
        var inicioY = 0f
        var inicioMs = 0L
        var arrastou = false
        alvo.setOnTouchListener { _, evento ->
            when (evento.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    inicioX = evento.rawX
                    inicioY = evento.rawY
                    inicioMs = android.os.SystemClock.elapsedRealtime()
                    arrastou = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = evento.rawX - inicioX
                    val dy = evento.rawY - inicioY
                    if (!arrastou && (abs(dx) > dp(base, LIMIAR_DO_TOQUE_DP) ||
                            abs(dy) > dp(base, LIMIAR_DO_TOQUE_DP))
                    ) {
                        arrastou = true
                    }
                    if (arrastou) {
                        moverNaTela(base, dx, dy)
                        inicioX = evento.rawX
                        inicioY = evento.rawY
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    val dx = evento.rawX - inicioX
                    val dy = evento.rawY - inicioY
                    val decorrido =
                        android.os.SystemClock.elapsedRealtime() - inicioMs
                    val gesto = gestoDe(dx, dy, decorrido, arrastou)
                    aplicarGesto(gesto)
                    arrastou = false
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    arrastou = false
                    true
                }
                else -> false
            }
        }
    }

    private fun gestoDe(dx: Float, dy: Float, decorridoMs: Long, arrastou: Boolean): String {
        if (!arrastou) return "toque"
        val base = app ?: return "nada"
        val horizontal = abs(dx)
        val vertical = abs(dy)
        if (horizontal >= dp(base, LIMIAR_DESLIZE_DP) &&
            horizontal > vertical &&
            decorridoMs <= PRAZO_DESLIZE_MS
        ) {
            return "proximaFaixa"
        }
        if (vertical >= dp(base, LIMIAR_VERTICAL_DP) && vertical > horizontal) {
            return if (dy < 0) "pausarEscuta" else "expandir"
        }
        if (horizontal >= dp(base, LIMIAR_LATERAL_DP) && horizontal >= vertical) {
            return "mover"
        }
        return "nada"
    }

    /** Abre o app na tela de voz; fora do app a pílula é uma janela sobreposta. */
    private fun abrirVoz() {
        val base = app ?: return
        try {
            val pedido = Intent(base, MainActivity::class.java).apply {
                action = MainActivity.ACAO_VOZ
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            base.startActivity(pedido)
        } catch (_: Exception) {
            // Sem atividade ou permissão: o aviso no canal continua valendo.
        }
    }

    private fun aplicarGesto(gesto: String) {
        when (gesto) {
            "toque" -> {
                val agora = android.os.SystemClock.elapsedRealtime()
                if (agora - ultimoToqueMs <= TOQUE_DUPLO_MS) {
                    ultimoToqueMs = 0L
                    toqueAtrasado?.let { principal.removeCallbacks(it) }
                    toqueAtrasado = null
                    abrirVoz()
                    aoAcao?.invoke("falarAgora")
                } else {
                    ultimoToqueMs = agora
                    val pendente = Runnable {
                        expandida = !expandida
                        painel?.visibility =
                            if (expandida) View.VISIBLE else View.GONE
                        toqueAtrasado = null
                    }
                    toqueAtrasado = pendente
                    principal.postDelayed(pendente, TOQUE_DUPLO_MS)
                }
            }
            "expandir" -> {
                expandida = true
                painel?.visibility = View.VISIBLE
            }
            "pausarEscuta" -> aoAcao?.invoke("pausarEscuta")
            "proximaFaixa" -> aoAcao?.invoke("proximaFaixa")
        }
    }

    /** Arrasto lateral: a janela anda junto, sem sair da tela. */
    private fun moverNaTela(base: Context, dx: Float, dy: Float) {
        val desenho = vista ?: return
        val layout = parametros ?: return
        val gerenciador = janela ?: return
        val metricas = base.resources.displayMetrics
        val margem = dp(base, FOLGA_DP)
        layout.x += dx.toInt()
        layout.y += dy.toInt()
        layout.x = layout.x.coerceIn(-margem, (metricas.widthPixels - desenho.width - margem).coerceAtLeast(-margem))
        layout.y = layout.y.coerceIn(
            alturaBarra(base, "status_bar_height") + margem,
            (metricas.heightPixels - desenho.height - margem).coerceAtLeast(margem),
        )
        try {
            gerenciador.updateViewLayout(desenho, layout)
        } catch (_: Exception) {
            // A janela pode ter sido removida no meio do arrasto.
        }
    }

    private fun podeSobrepor(contexto: Context): Boolean = try {
        Settings.canDrawOverlays(contexto)
    } catch (_: Exception) {
        false
    }

    private fun bloqueada(contexto: Context): Boolean = try {
        val guarda = contexto.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        guarda.isKeyguardLocked
    } catch (_: Exception) {
        false
    }

    private fun tipoSobreposicao(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            WindowManager.LayoutParams.TYPE_PHONE
        }

    private fun dp(contexto: Context, valor: Int): Int =
        (valor * contexto.resources.displayMetrics.density).toInt()

    private fun dp(contexto: Context, valor: Float): Float = valor * contexto.resources.displayMetrics.density

    private fun alturaBarra(contexto: Context, nome: String): Int {
        val id = contexto.resources.getIdentifier(nome, "dimen", "android")
        return if (id > 0) contexto.resources.getDimensionPixelSize(id) else 0
    }
}
