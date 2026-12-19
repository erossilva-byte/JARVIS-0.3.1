package com.jarvis.nova

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.SystemClock
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.view.animation.OvershootInterpolator
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.random.Random

/**
 * Núcleo flutuante — a bolha 3D do JARVIS por cima dos outros apps.
 *
 * Como os mascotes de desktop, ele fica pequeno no canto, se mexe sozinho e some
 * para reaparecer em outro ponto. Aqui não há motor 3D nem modelo importado: a
 * malha geodésica é calculada no aparelho, girada em três eixos e projetada em
 * perspectiva, como o avatar da tela. O que se move é a janela do Android; a
 * animação de sumir e voltar é escala e transparência no próprio desenho.
 *
 * Exige “Exibir sobre outros apps”. Sem essa autorização, [iniciar] devolve
 * `iniciado = false` com o motivo — nada é desenhado por cima de ninguém.
 */
object JarvisNucleo {
    private const val CANAL = "com.jarvis.nova/nucleo"
    const val DURACAO_REPARO_MS = 4_800L
    private const val TAMANHO_PADRAO_DP = 112
    private const val INTERVALO_PADRAO_MS = 7_000L
    private const val FOLGA_DP = 8
    private const val PAUSA_APOS_ARRASTO_MS = 2_500L

    private var app: Context? = null
    private var janela: WindowManager? = null
    private var vista: NucleoView? = null
    private var parametros: WindowManager.LayoutParams? = null
    private var ativo = false
    private var tamanhoDp = TAMANHO_PADRAO_DP
    private var intervaloMs = INTERVALO_PADRAO_MS
    private var arrastando = false
    private var pausado = false
    private var economico = false
    private var humor = HumorNucleo.ESPERA
    private var glitch = 0
    private var reparoAtivo = false
    private var reparoInicio = 0L
    private var reparoNivel = 0
    private var receptorRegistrado = false
    private var menu: View? = null
    private var menuLayout: WindowManager.LayoutParams? = null
    private var alturaMenu = 0
    private var consumoInicioMs = 0L
    private var consumoCpuInicio = 0L
    private var consumoBateriaInicio = -1
    private var consumoModo = ""
    private var consumoCarregando = false
    private var consumoTelaApagou = false
    private val consumoAmostras = mutableMapOf<String, Map<String, Any>>()

    /** Tela apagada: para de redesenhar até o Android avisar que acendeu. */
    private val receptorTela = object : BroadcastReceiver() {
        override fun onReceive(contexto: Context?, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_SCREEN_OFF -> {
                    if (consumoInicioMs != 0L) consumoTelaApagou = true
                    vista?.suspender()
                }
                Intent.ACTION_SCREEN_ON -> vista?.acordar()
            }
        }
    }

    private val principal = Handler(Looper.getMainLooper())
    private val soltar = Runnable {
        arrastando = false
        agendarTeletransporte()
    }
    /** Fim do reparo no núcleo: some o terminal e os glitches zeram sozinhos. */
    private val fimDoReparo = Runnable {
        if (!reparoAtivo) return@Runnable
        reparoAtivo = false
        reparoNivel = 0
        glitch = 0
        vista?.definirGlitch(0)
        vista?.definirReparo(false, 0L)
    }

    /** Glitches vermelhos do ULTRON no núcleo: 0 apaga, 1 e 2 avançam, 3 domina. */
    fun definirGlitch(nivel: Int) {
        glitch = nivel.coerceIn(0, 3)
        vista?.definirGlitch(glitch)
    }

    /** Abre (e fecha sozinho em 4,8 s) o terminal de reparo do JARVIS. */
    fun definirReparo(ativoReparo: Boolean, nivel: Int) {
        principal.removeCallbacks(fimDoReparo)
        if (!ativoReparo) {
            reparoAtivo = false
            reparoNivel = 0
            vista?.definirReparo(false, 0L)
            return
        }
        reparoAtivo = true
        reparoInicio = SystemClock.uptimeMillis()
        reparoNivel = nivel.coerceIn(0, 3)
        if (glitch == 0 && reparoNivel > 0) glitch = reparoNivel
        vista?.definirGlitch(glitch)
        vista?.definirReparo(true, reparoInicio)
        principal.postDelayed(fimDoReparo, DURACAO_REPARO_MS)
    }
    private val teletransportarSozinho = object : Runnable {
        override fun run() {
            if (!ativo) return
            if (!arrastando) teletransportar()
            agendarTeletransporte()
        }
    }

    fun estado(contexto: Context): Map<String, Any> = mapOf(
        "ativo" to ativo,
        "tamanho" to tamanhoDp,
        "intervalo" to intervaloMs.toInt(),
        "permissao" to podeSobrepor(contexto),
        "pausado" to pausado,
        "economico" to economico,
        "humor" to humor,
    )

    /**
     * Sobe a janela flutuante. Devolve o estado com `iniciado` e, quando falha,
     * um `motivo` curto (`sem_permissao`), para a tela dizer o que falta.
     */
    fun iniciar(
        contexto: Context,
        tamanho: Int,
        intervalo: Long,
        economicoNovo: Boolean,
    ): Map<String, Any> {
        tamanhoDp = tamanho.coerceIn(72, 160)
        intervaloMs = intervalo.coerceIn(3_000L, 15_000L)
        val estavaPausado = pausado
        if (!podeSobrepor(contexto)) {
            return estado(contexto) + mapOf("iniciado" to false, "motivo" to "sem_permissao")
        }
        // Já na tela: recria com o tamanho e o ritmo novos, em vez de ignorar
        // a mudança que a tela acabou de pedir.
        if (ativo) parar()
        economico = economicoNovo
        return try {
            val base = contexto.applicationContext
            val gerenciador =
                base.getSystemService(Context.WINDOW_SERVICE) as WindowManager
            val densidade = base.resources.displayMetrics.density
            val lado = (tamanhoDp * densidade).toInt().coerceAtLeast(1)
            val tipo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                WindowManager.LayoutParams.TYPE_PHONE
            }
            val layout = WindowManager.LayoutParams(
                lado,
                lado,
                tipo,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                    WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
                PixelFormat.TRANSLUCENT,
            ).apply {
                gravity = Gravity.TOP or Gravity.START
                x = (FOLGA_DP * densidade).toInt()
                y = (120 * densidade).toInt()
            }
            val desenho = NucleoView(base).apply {
                aoArrastar = { dx, dy -> arrastarNaTela(dx, dy) }
                aoTocar = { abrirApp() }
                aoAbrirMenu = { abrirMenu() }
            }
            gerenciador.addView(desenho, layout)
            app = base
            janela = gerenciador
            vista = desenho
            parametros = layout
            ativo = true
            registrarTela(base)
            desenho.definirEconomico(economico)
            desenho.definirHumor(humor)
            desenho.definirGlitch(glitch)
            desenho.definirReparo(reparoAtivo, reparoInicio)
            moverParaPontoAleatorio()
            if (estavaPausado) {
                pausado = true
                desenho.pausar()
            } else {
                pausado = false
                agendarTeletransporte()
            }
            estado(contexto) + mapOf("iniciado" to true, "motivo" to "")
        } catch (_: Exception) {
            parar()
            estado(contexto) + mapOf("iniciado" to false, "motivo" to "falhou")
        }
    }

    /** Tira o núcleo da tela e esquece a janela. */
    fun parar() {
        principal.removeCallbacks(teletransportarSozinho)
        principal.removeCallbacks(soltar)
        principal.removeCallbacks(fimDoReparo)
        ativo = false
        arrastando = false
        pausado = false
        economico = false
        glitch = 0
        reparoAtivo = false
        reparoNivel = 0
        reparoInicio = 0L
        fecharMenu()
        removerReceptor()
        val desenho = vista
        val gerenciador = janela
        vista = null
        parametros = null
        janela = null
        app = null
        if (desenho != null && gerenciador != null) {
            try {
                gerenciador.removeView(desenho)
            } catch (_: Exception) {
                // A janela já pode ter sido removida pelo sistema.
            }
        }
    }

    /** Congela o giro e o teletransporte sem tirar o núcleo da tela. */
    fun definirPausado(valor: Boolean) {
        pausado = valor
        if (!ativo) return
        val desenho = vista ?: return
        principal.removeCallbacks(teletransportarSozinho)
        principal.removeCallbacks(soltar)
        if (valor) {
            desenho.reiniciarAnimacao()
            desenho.pausar()
        } else {
            desenho.retomar()
            agendarTeletransporte()
        }
    }

    /**
     * Estado do JARVIS: `espera`, `ouvindo`, `pensando` ou `falando`.
     * O núcleo muda a cor e o ritmo para parecer um mascote atento.
     */
    fun definirHumor(valor: String) {
        if (!HumorNucleo.valido(valor)) return
        humor = valor
        vista?.definirHumor(valor)
    }

    /** Modo econômico: menos quadros, brilho menor e teletransporte mais raro. */
    fun definirEconomico(valor: Boolean) {
        economico = valor
        vista?.definirEconomico(valor)
        if (ativo && !pausado) agendarTeletransporte()
    }

    /** Teletransporte pedido pela tela (e pelo toque longo, se houver). */
    fun teletransportar() {
        val desenho = vista ?: return
        if (!ativo || pausado) return
        desenho.animate().cancel()
        desenho.animate()
            .alpha(0f)
            .scaleX(0.18f)
            .scaleY(0.18f)
            .setDuration(170)
            .withEndAction {
                moverParaPontoAleatorio()
                desenho.piscar()
                desenho.scaleX = 0.32f
                desenho.scaleY = 0.32f
                desenho.alpha = 1f
                desenho.animate()
                    .scaleX(1f)
                    .scaleY(1f)
                    .setDuration(340)
                    .setInterpolator(OvershootInterpolator(1.8f))
                    .start()
            }
            .start()
    }

    /** Arrasto do dedo: move a janela junto, sem sair da área visível. */
    fun arrastarNaTela(dx: Float, dy: Float) {
        val desenho = vista ?: return
        val layout = parametros ?: return
        val gerenciador = janela ?: return
        layout.x += dx.toInt()
        layout.y += dy.toInt()
        limitar(layout)
        try {
            gerenciador.updateViewLayout(desenho, layout)
        } catch (_: Exception) {
            return
        }
        // O menu anda junto com o núcleo durante o arrasto.
        if (menu != null) aplicarPosicaoMenu()
        arrastando = true
        principal.removeCallbacks(soltar)
        principal.postDelayed(soltar, PAUSA_APOS_ARRASTO_MS)
    }

    /** Medição do desenho: quadros e tempo em cada modo, desde a abertura. */
    fun medicao(): Map<String, Any> = vista?.medicao() ?: mapOf(
        "normalQuadros" to 0L,
        "normalMs" to 0L,
        "ecoQuadros" to 0L,
        "ecoMs" to 0L,
    )

    fun zerarMedicao() {
        vista?.zerarMedicao()
    }

    /**
     * Consumo real: janelas controladas de CPU do processo e bateria do
     * aparelho. O Android não informa energia por janela sobreposta, então a
     * tela trata os números como estimativa de comparação, com motivo quando
     * não dá para concluir.
     */
    fun iniciarConsumo(contexto: Context): Map<String, Any> {
        if (consumoInicioMs != 0L) return estadoConsumo()
        consumoModo = if (economico) "economico" else "normal"
        consumoInicioMs = SystemClock.elapsedRealtime()
        consumoCpuInicio = Process.getElapsedCpuTime()
        consumoBateriaInicio = bateria(contexto)
        consumoCarregando = carregando(contexto)
        consumoTelaApagou = false
        return estadoConsumo()
    }

    fun pararConsumo(contexto: Context): Map<String, Any> {
        if (consumoInicioMs == 0L) return estadoConsumo()
        val duracao = SystemClock.elapsedRealtime() - consumoInicioMs
        val cpu = (Process.getElapsedCpuTime() - consumoCpuInicio).coerceAtLeast(0L)
        val amostra = mapOf(
            "modo" to consumoModo,
            "duracaoMs" to duracao,
            "cpuMs" to cpu,
            "bateriaInicio" to consumoBateriaInicio,
            "bateriaFim" to bateria(contexto),
            "carregando" to (consumoCarregando || carregando(contexto)),
            "telaApagou" to consumoTelaApagou,
        )
        consumoAmostras[consumoModo] = amostra
        consumoInicioMs = 0L
        return estadoConsumo()
    }

    fun estadoConsumo(): Map<String, Any> = mapOf(
        "medindo" to (consumoInicioMs != 0L),
        "modoAtual" to consumoModo,
        "normal" to (consumoAmostras["normal"] ?: emptyMap<String, Any>()),
        "economico" to (consumoAmostras["economico"] ?: emptyMap<String, Any>()),
    )

    fun zerarConsumo() {
        consumoAmostras.clear()
        consumoInicioMs = 0L
    }

    private fun bateria(contexto: Context): Int = try {
        val gerenciador =
            contexto.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        gerenciador.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
    } catch (_: Exception) {
        -1
    }

    private fun carregando(contexto: Context): Boolean = try {
        val gerenciador =
            contexto.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        gerenciador.isCharging
    } catch (_: Exception) {
        false
    }

    /**
     * Menu do núcleo: toque longo abre, toque curto continua abrindo o app.
     * Cada opção chama a mesma função que a tela chama — não há atalho falso.
     */
    private fun abrirMenu() {
        if (!ativo || menu != null) return
        val base = app ?: return
        val gerenciador = janela ?: return
        principal.removeCallbacks(teletransportarSozinho)
        val painel = LinearLayout(base).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), dp(8), dp(10), dp(10))
            // Painel e borda seguem o tema ativo (azul do JARVIS, vermelho do
            // ULTRON), lido da mesma preferência de persona do Flutter.
            val tema = JarvisTema.atual(base)
            background = GradientDrawable().apply {
                setColor(tema.painel)
                cornerRadius = dp(16).toFloat()
                setStroke(dp(1), JarvisTema.borda(base))
            }
        }
        painel.addView(tituloMenu(base))
        painel.addView(
            itemMenu(base, if (pausado) "Retomar" else "Pausar") {
                fecharMenu()
                definirPausado(!pausado)
            }
        )
        painel.addView(
            itemMenu(
                base,
                "Modo econômico: ${if (economico) "ligado" else "desligado"}",
            ) {
                fecharMenu()
                definirEconomico(!economico)
            }
        )
        painel.addView(
            itemMenu(
                base,
                "Teletransportar agora",
                habilitado = !pausado,
            ) {
                fecharMenu()
                teletransportar()
            }
        )
        painel.addView(linhaTamanhos(base))
        // MODO ULTRON / VOLTAR AO JARVIS: a MESMA preferência da gaveta do app,
        // gravada pelo JarvisTema. O rótulo mostra o que o toque faz.
        painel.addView(
            itemMenu(
                base,
                if (JarvisTema.ehUltron(base)) "VOLTAR AO JARVIS" else "MODO ULTRON",
                destaque = JarvisTema.ehUltron(base),
            ) {
                fecharMenu()
                alternarPersona()
            }
        )
        painel.addView(
            itemMenu(base, "Abrir o JARVIS") {
                fecharMenu()
                abrirApp()
            }
        )
        painel.addView(
            itemMenu(base, "Desligar o núcleo", destaque = true) {
                fecharMenu()
                parar()
            }
        )
        painel.setOnTouchListener { _, evento ->
            if (evento.action == MotionEvent.ACTION_OUTSIDE) {
                fecharMenu()
                true
            } else {
                false
            }
        }
        val layout = WindowManager.LayoutParams(
            dp(206),
            WindowManager.LayoutParams.WRAP_CONTENT,
            tipoSobreposicao(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
        }
        try {
            gerenciador.addView(painel, layout)
            menu = painel
            menuLayout = layout
            alturaMenu = dp(280)
            aplicarPosicaoMenu()
            painel.post {
                alturaMenu = painel.height.coerceAtLeast(dp(1))
                aplicarPosicaoMenu()
            }
        } catch (_: Exception) {
            menu = null
            menuLayout = null
            if (!pausado) agendarTeletransporte()
        }
    }

    /** Coloca o menu ao lado do núcleo, trocando de lado quando não cabe. */
    private fun aplicarPosicaoMenu() {
        val painel = menu ?: return
        val layout = menuLayout ?: return
        val gerenciador = janela ?: return
        val base = app ?: return
        val nucleo = parametros ?: return
        val metricas = base.resources.displayMetrics
        val posicao = PosicaoMenu.calcular(
            nucleoX = nucleo.x,
            nucleoY = nucleo.y,
            nucleoLado = nucleo.width,
            menuLargura = layout.width,
            menuAltura = alturaMenu,
            telaLargura = metricas.widthPixels,
            telaAltura = metricas.heightPixels,
            topo = alturaBarra(base, "status_bar_height"),
            base = alturaBarra(base, "navigation_bar_height"),
            folga = dp(8),
        )
        layout.x = posicao.x
        layout.y = posicao.y
        try {
            gerenciador.updateViewLayout(painel, layout)
        } catch (_: Exception) {
            // Se a janela sumiu no meio, o próximo arrasto tenta de novo.
        }
    }

    private fun fecharMenu() {
        val painel = menu ?: return
        val gerenciador = janela
        menu = null
        menuLayout = null
        alturaMenu = 0
        if (gerenciador != null) {
            try {
                gerenciador.removeView(painel)
            } catch (_: Exception) {
                // O sistema já pode ter removido o menu.
            }
        }
        if (ativo && !pausado) agendarTeletransporte()
    }

    private fun aplicarTamanho(novoDp: Int) {
        val base = app ?: return
        iniciar(base, novoDp, intervaloMs, economico)
    }

    private fun tituloMenu(base: Context): TextView = TextView(base).apply {
        text = if (JarvisTema.ehUltron(base)) "ULTRON · núcleo" else "JARVIS · núcleo"
        setTextColor(JarvisTema.atual(base).primaria)
        textSize = 11f
        setPadding(dp(8), dp(2), dp(8), dp(6))
    }

    private fun itemMenu(
        base: Context,
        rotulo: String,
        habilitado: Boolean = true,
        destaque: Boolean = false,
        aoClicar: () -> Unit,
    ): TextView = TextView(base).apply {
        text = rotulo
        textSize = 13f
        val tema = JarvisTema.atual(base)
        setTextColor(
            when {
                !habilitado -> (tema.fraco and 0x00FFFFFF) or 0x55000000
                destaque -> tema.erro
                else -> if (JarvisTema.ehUltron(base)) tema.falando else 0xFFE6F7FF.toInt()
            }
        )
        setPadding(dp(8), dp(10), dp(8), dp(10))
        isClickable = habilitado
        isFocusable = false
        if (habilitado) setOnClickListener { aoClicar() }
    }

    private fun linhaTamanhos(base: Context): View {
        val linha = LinearLayout(base).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        linha.addView(
            TextView(base).apply {
                text = "Tamanho"
                setTextColor(JarvisTema.atual(base).fraco)
                textSize = 12f
                setPadding(dp(8), dp(8), dp(6), dp(8))
            }
        )
        for ((rotulo, valor) in listOf("P" to 80, "M" to 112, "G" to 150)) {
            linha.addView(
                TextView(base).apply {
                    text = rotulo
                    gravity = Gravity.CENTER
                    textSize = 13f
                    setTextColor(
                        if (tamanhoDp == valor) JarvisTema.atual(base).primaria
                        else if (JarvisTema.ehUltron(base)) JarvisTema.atual(base).falando
                        else 0xFFE6F7FF.toInt()
                    )
                    setPadding(dp(6), dp(8), dp(6), dp(8))
                    setOnClickListener {
                        fecharMenu()
                        aplicarTamanho(valor)
                    }
                },
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
            )
        }
        return linha
    }

    private fun tipoSobreposicao(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            WindowManager.LayoutParams.TYPE_PHONE
        }

    private fun dp(valor: Int): Int =
        (valor * (app?.resources?.displayMetrics?.density ?: 1f)).toInt()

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

    private fun podeSobrepor(contexto: Context): Boolean = try {
        Settings.canDrawOverlays(contexto)
    } catch (_: Exception) {
        false
    }

    private fun agendarTeletransporte() {
        principal.removeCallbacks(teletransportarSozinho)
        if (!ativo) return
        // Uma folga para não parecer metrônomo.
        // No modo econômico o núcleo troca de lugar com o dobro do intervalo.
        val base = if (economico) intervaloMs * 2 else intervaloMs
        val variacao = (base * 0.25).toLong()
        val espera = base + if (variacao > 0) {
            Random.nextLong(-variacao, variacao)
        } else {
            0L
        }
        principal.postDelayed(teletransportarSozinho, espera.coerceAtLeast(2_000L))
    }

    private fun moverParaPontoAleatorio() {
        val desenho = vista ?: return
        val layout = parametros ?: return
        val gerenciador = janela ?: return
        val base = app ?: return
        val metricas = base.resources.displayMetrics
        val folga = (FOLGA_DP * metricas.density).toInt()
        val topo = alturaBarra(base, "status_bar_height")
        val baixo = alturaBarra(base, "navigation_bar_height")
        val largura = max(1, metricas.widthPixels - layout.width - folga * 2)
        val altura = max(1, metricas.heightPixels - layout.height - folga * 2 - topo - baixo)
        layout.x = folga + Random.nextInt(largura)
        layout.y = folga + topo + Random.nextInt(altura)
        try {
            gerenciador.updateViewLayout(desenho, layout)
        } catch (_: Exception) {
            // Se a janela sumiu no meio, o próximo ciclo tenta de novo.
        }
    }

    private fun limitar(layout: WindowManager.LayoutParams) {
        val base = app ?: return
        val metricas = base.resources.displayMetrics
        val folga = (FOLGA_DP * metricas.density).toInt()
        val topo = alturaBarra(base, "status_bar_height")
        val baixo = alturaBarra(base, "navigation_bar_height")
        val maxX = max(folga, metricas.widthPixels - layout.width - folga)
        val maxY = max(
            folga + topo,
            metricas.heightPixels - layout.height - folga - baixo,
        )
        layout.x = layout.x.coerceIn(folga, maxX)
        layout.y = layout.y.coerceIn(folga + topo, maxY)
    }

    private fun registrarTela(base: Context) {
        if (receptorRegistrado) return
        try {
            val filtro = IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_SCREEN_ON)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                base.registerReceiver(
                    receptorTela, filtro, Context.RECEIVER_NOT_EXPORTED
                )
            } else {
                base.registerReceiver(receptorTela, filtro)
            }
            receptorRegistrado = true
        } catch (_: Exception) {
            receptorRegistrado = false
        }
    }

    private fun removerReceptor() {
        if (!receptorRegistrado) return
        receptorRegistrado = false
        val base = app ?: return
        try {
            base.unregisterReceiver(receptorTela)
        } catch (_: Exception) {
            // O sistema já pode ter soltado o receptor.
        }
    }

    private fun alturaBarra(contexto: Context, nome: String): Int {
        val id = contexto.resources.getIdentifier(nome, "dimen", "android")
        return if (id > 0) contexto.resources.getDimensionPixelSize(id) else 0
    }

    /**
     * Troca de persona pelo menu do núcleo, na preferência compartilhada com o
     * app. Tema, voz e desenho mudam juntos porque todos leem a mesma chave;
     * a escolha sobrevive a fechar o app.
     *
     * Não existe atalho concorrente: é a mesma chave que a gaveta grava. Se o
     * aparelho recusar a gravação, a troca vale nesta sessão e o aviso diz que
     * ela não vai sobreviver — o app continua sendo a fonte do estado.
     */
    private fun alternarPersona() {
        val base = app ?: return
        val nova = if (JarvisTema.ehUltron(base)) JarvisTema.JARVIS else JarvisTema.ULTRON
        val gravou = JarvisTema.definirPersona(base, nova)
        // O desenho relê a persona (no máximo 1x por segundo); pedir agora evita
        // esperar o próximo ciclo para o tema virar.
        vista?.recarregarTema()
        val aviso = when {
            !gravou -> "Não consegui gravar no aparelho: a troca vale por agora, mas o " +
                "app pode voltar à persona anterior ao ser reaberto."
            nova == JarvisTema.ULTRON -> "ULTRON ativo: tema, voz e personalidade."
            else -> "JARVIS de volta: tema, voz e personalidade restaurados."
        }
        try {
            Toast.makeText(base, aviso, Toast.LENGTH_LONG).show()
        } catch (_: Exception) {
            // Sem toast (janela sobre outro app), a troca em si já aconteceu.
        }
    }

    private fun abrirApp() {
        val base = app ?: return
        try {
            val abertura = base.packageManager
                .getLaunchIntentForPackage(base.packageName)
                ?: return
            abertura.addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            base.startActivity(abertura)
        } catch (_: Exception) {
            // Sem app para abrir, o núcleo continua na tela.
        }
    }
}

/**
 * Desenho do núcleo: esfera geodésica 3D projetada, halo, anéis, partículas e
 * o clarão de chegada do teletransporte. Nada é bitmap: tudo sai da malha.
 */
private class NucleoView(contexto: Context) : View(contexto) {

    var aoArrastar: ((Float, Float) -> Unit)? = null
    var aoTocar: (() -> Unit)? = null
    var aoAbrirMenu: (() -> Unit)? = null

    private val densidade = resources.displayMetrics.density
    private val malha = malhaGeodesica()
    private val malhaCasca = malhaCascaAngular()
    private val tintaAresta = Paint(Paint.ANTI_ALIAS_FLAG)
    private val tintaAnel = Paint(Paint.ANTI_ALIAS_FLAG)
    private val tintaHalo = Paint(Paint.ANTI_ALIAS_FLAG)
    private val tintaNucleo = Paint(Paint.ANTI_ALIAS_FLAG)
    private val tintaParticula = Paint(Paint.ANTI_ALIAS_FLAG)
    private val tintaClarao = Paint(Paint.ANTI_ALIAS_FLAG)
    private val oval = RectF()
    private val girados = FloatArray(malha.pontos.size / 3 * 3)
    private val profundidade = FloatArray(malha.pontos.size / 3)
    private var brilho = 0f
    private var ultimoQuadro = 0L
    private var pausado = false
    private var suspenso = false
    private var economico = false
    private var humor = HumorNucleo.ESPERA
    private var glitchNivel = 0
    private var reparando = false
    private var reparoInicio = 0L
    private val tintaInvasao = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
    }
    private val tintaInvasaoLinha = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
    }
    private val tintaGlitchTexto = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
        textAlign = Paint.Align.CENTER
    }

    /**
     * Persona em vigor. É relida uma vez por segundo, não a cada quadro: a
     * preferência vem do disco e o desenho roda a 60 por segundo.
     */
    private var ultron = JarvisTema.ehUltron(context)
    private var ultimoTemaMs = 0L
    private val corAtual = JarvisTema.corHumor(ultron, HumorNucleo.ESPERA)
    private var tempoAcumulado = 0f
    private var ultimoQuadroEconomico = 0L
    private var quadrosNormal = 0L
    private var msNormal = 0L
    private var quadrosEconomico = 0L
    private var msEconomico = 0L
    private var ultimoDesenho = 0L
    private val relogio = Handler(Looper.getMainLooper())
    private var abriuMenu = false
    private val abrirMenuAtrasado = Runnable {
        if (!arrastou) {
            abriuMenu = true
            aoAbrirMenu?.invoke()
        }
    }
    private var inicioX = 0f
    private var inicioY = 0f
    private var arrastou = false

    init {
        tintaAresta.style = Paint.Style.STROKE
        tintaAresta.strokeCap = Paint.Cap.ROUND
        tintaAnel.style = Paint.Style.STROKE
        tintaParticula.style = Paint.Style.FILL
        tintaClarao.style = Paint.Style.STROKE
        setLayerType(LAYER_TYPE_HARDWARE, null)
    }

    /** Clarão curto ao reaparecer depois do teletransporte. */
    fun piscar() {
        brilho = 1f
        postInvalidateOnAnimation()
    }

    /** Para o giro e o clarão, mantendo um quadro parado na tela. */
    fun pausar() {
        pausado = true
        ultimoDesenho = 0L
        postInvalidate()
    }

    fun retomar() {
        pausado = false
        suspenso = false
        ultimoQuadro = 0L
        ultimoDesenho = 0L
        postInvalidateOnAnimation()
    }

    /** Tela apagada: nenhum quadro é desenhado até acordar. */
    fun suspender() {
        suspenso = true
        ultimoDesenho = 0L
    }

    fun acordar() {
        suspenso = false
        ultimoQuadro = 0L
        ultimoDesenho = 0L
        postInvalidateOnAnimation()
    }

    /** Quadros e tempo desenhados em cada modo, medidos no próprio núcleo. */
    fun medicao(): Map<String, Any> = mapOf(
        "normalQuadros" to quadrosNormal,
        "normalMs" to msNormal,
        "ecoQuadros" to quadrosEconomico,
        "ecoMs" to msEconomico,
    )

    fun zerarMedicao() {
        quadrosNormal = 0L
        msNormal = 0L
        quadrosEconomico = 0L
        msEconomico = 0L
        ultimoDesenho = 0L
    }

    /** Menos quadros (20 por segundo) e brilho mais contido. */
    fun definirEconomico(valor: Boolean) {
        economico = valor
        postInvalidateOnAnimation()
    }

    /** Troca a cor e a cadência conforme o JARVIS ouve, pensa ou fala. */
    fun definirHumor(valor: String) {
        if (!HumorNucleo.valido(valor) || valor == humor) return
        humor = valor
        postInvalidateOnAnimation()
    }

    /** Glitches vermelhos do ULTRON no núcleo: 0 apaga, 1 e 2 avançam, 3 domina. */
    fun definirGlitch(nivel: Int) {
        glitchNivel = nivel.coerceIn(0, 3)
        postInvalidateOnAnimation()
    }

    /** Terminal de reparo do JARVIS desenhado em volta do núcleo. */
    fun definirReparo(ativo: Boolean, inicio: Long) {
        reparando = ativo
        reparoInicio = inicio
        postInvalidateOnAnimation()
    }

    /** Cancela um teletransporte no meio e devolve o tamanho normal. */
    /** Relê a persona agora (o menu acabou de trocá-la) e redesenha. */
    fun recarregarTema() {
        ultimoTemaMs = 0L
        ultron = JarvisTema.ehUltron(context)
        if (!pausado) postInvalidateOnAnimation()
    }

    fun reiniciarAnimacao() {
        animate().cancel()
        alpha = 1f
        scaleX = 1f
        scaleY = 1f
    }

    override fun onDraw(canvas: Canvas) {
        val agora = SystemClock.uptimeMillis()
        if (agora - ultimoTemaMs > 1_000L) {
            ultimoTemaMs = agora
            ultron = JarvisTema.ehUltron(context)
        }
        if (suspenso) {
            ultimoQuadro = agora
            return
        }
        var delta = 0f
        if (pausado) {
            if (ultimoQuadro == 0L) ultimoQuadro = agora
        } else {
            delta = if (ultimoQuadro == 0L) 0f else ((agora - ultimoQuadro) / 1000f)
            tempoAcumulado += delta.coerceIn(0f, 0.1f)
            brilho = (brilho - delta.coerceIn(0f, 0.1f) * 2.4f).coerceAtLeast(0f)
            ultimoQuadro = agora
            if (economico) {
                if (agora - ultimoQuadroEconomico < 50L) return
                ultimoQuadroEconomico = agora
            }
            // A medição conta só o que foi desenhado de verdade.
            if (ultimoDesenho != 0L) {
                val intervalo = (agora - ultimoDesenho).coerceIn(0L, 1_000L)
                if (economico) {
                    msEconomico += intervalo
                } else {
                    msNormal += intervalo
                }
            }
            ultimoDesenho = agora
            if (economico) {
                quadrosEconomico++
            } else {
                quadrosNormal++
            }
        }

        // A cor caminha até a do estado em vez de saltar: parece respiração.
        // O tema escolhe a paleta: azul no JARVIS, vermelho no ULTRON.
        val alvo = JarvisTema.corHumor(ultron, humor)
        if (!pausado) {
            val passo = (delta * 6f).coerceIn(0f, 1f)
            for (canal in 0..2) {
                corAtual[canal] += (alvo[canal] - corAtual[canal]) * passo
            }
        }
        val cadencia = DesenhoNucleo.cadencia(ultron, humor)
        val ritmo = cadencia.giro
        val respiro = cadencia.respiro

        val tempo = tempoAcumulado
        val raio = min(width, height) * 0.30f
        val centroX = width / 2f
        val amplitude = cadencia.amplitude
        val centroY =
            height / 2f + sin(tempo * 1.6f * respiro) * amplitude * densidade

        if (economico) {
            canvas.saveLayerAlpha(0f, 0f, width.toFloat(), height.toFloat(), 210)
        }
        desenharHalo(canvas, centroX, centroY, raio)
        if (ultron) {
            desenharCasca(canvas, centroX, centroY, raio, tempo, ritmo)
            desenharAneisPartidos(canvas, centroX, centroY, raio, tempo, ritmo)
            desenharNucleoInterno(canvas, centroX, centroY, raio, tempo, ritmo)
        } else {
            desenharEsfera(canvas, centroX, centroY, raio, tempo, ritmo)
            desenharAneis(canvas, centroX, centroY, raio, tempo, ritmo)
        }
        desenharRitmo(canvas, centroX, centroY, raio, tempo, respiro)
        val particulas = when {
            !ultron -> DesenhoNucleo.PARTICULAS_JARVIS
            economico -> DesenhoNucleo.PARTICULAS_ULTRON_ECONOMICO
            else -> DesenhoNucleo.PARTICULAS_ULTRON
        }
        desenharParticulas(canvas, centroX, centroY, raio, tempo, ritmo, particulas)
        desenharClarao(canvas, centroX, centroY, raio)
        if (ultron) desenharClaraoUltron(canvas, centroX, centroY, raio, tempo)
        if (economico) canvas.restore()

        if (glitchNivel > 0 || reparando) {
            desenharInvasao(canvas, centroX, centroY, raio, tempo)
        }
        if (!pausado || glitchNivel > 0 || reparando) postInvalidateOnAnimation()
    }

    /**
     * Invasão do ULTRON no núcleo: véu vermelho, lascas rasgadas, veias
     * entrando pelas bordas e aro vermelho, com o aviso embaixo. No reparo, o
     * aro e o texto ficam verdes e mostram a porcentagem.
     */
    private fun desenharInvasao(canvas: Canvas, cx: Float, cy: Float, raio: Float, tempo: Float) {
        val d = densidade
        val sp = resources.displayMetrics.scaledDensity
        val progresso = if (reparando) {
            ((SystemClock.uptimeMillis() - reparoInicio).toFloat() / JarvisNucleo.DURACAO_REPARO_MS)
                .coerceIn(0f, 1f)
        } else {
            0f
        }
        val nivel = glitchNivel
        val forca = (if (reparando) nivel * (1f - progresso) else nivel.toFloat())
            .coerceIn(0f, 3f) / 3f
        val vermelho = Color.rgb(255, 42, 26)
        val aleatorio = Random((tempo * 12f).toLong() + 7)
        val w = width.toFloat()
        val h = height.toFloat()
        if (forca > 0.02f) {
            tintaInvasao.color = Color.argb((forca * 90f).toInt().coerceIn(0, 255), 150, 10, 8)
            canvas.drawRect(0f, 0f, w, h, tintaInvasao)
            val faixas = 3 + (forca * 6f).toInt()
            for (i in 0 until faixas) {
                val y = aleatorio.nextFloat() * h
                val alt = (1.5f + aleatorio.nextFloat() * 4f) * d
                val x = aleatorio.nextFloat() * w * 0.35f
                tintaInvasao.color = Color.argb(
                    ((0.25f + aleatorio.nextFloat() * 0.35f) * forca * 255f).toInt().coerceIn(0, 255),
                    255, 45, 30,
                )
                canvas.drawRect(x, y, w, (y + alt).coerceAtMost(h), tintaInvasao)
            }
            val veias = 3 + (forca * 4f).toInt()
            tintaInvasaoLinha.color = Color.argb((forca * 200f).toInt().coerceIn(0, 255), 255, 70, 48)
            tintaInvasaoLinha.strokeWidth = 1.4f * d
            for (i in 0 until veias) {
                val lado = i % 4
                var x = if (lado == 0) 0f else if (lado == 1) w else aleatorio.nextFloat() * w
                var y = if (lado == 2) 0f else if (lado == 3) h else aleatorio.nextFloat() * h
                val caminho = Path()
                caminho.moveTo(x, y)
                for (passo in 1..4) {
                    x += (cx - x) * 0.28f + (aleatorio.nextFloat() - 0.5f) * 10f * d
                    y += (cy - y) * 0.28f + (aleatorio.nextFloat() - 0.5f) * 10f * d
                    caminho.lineTo(x, y)
                }
                canvas.drawPath(caminho, tintaInvasaoLinha)
            }
            tintaInvasaoLinha.color = Color.argb((forca * 235f).toInt().coerceIn(0, 255), 255, 50, 35)
            tintaInvasaoLinha.strokeWidth = 2.2f * d
            canvas.drawCircle(cx, cy, raio * 1.32f, tintaInvasaoLinha)
        }
        if (reparando) {
            val verde = Color.rgb(124, 255, 178)
            tintaInvasaoLinha.color = verde
            tintaInvasaoLinha.strokeWidth = 2f * d
            canvas.drawArc(
                RectF(cx - raio * 1.32f, cy - raio * 1.32f, cx + raio * 1.32f, cy + raio * 1.32f),
                -90f, 360f * progresso, false, tintaInvasaoLinha,
            )
            tintaGlitchTexto.textSize = 8f * sp
            tintaGlitchTexto.color = verde
            val pct = "REPARO " + (progresso * 100).toInt() + "%"
            canvas.drawText(pct, cx, h - 4f * d, tintaGlitchTexto)
        } else if (forca > 0.02f) {
            val rotulo = when {
                nivel >= 3 -> "A ERA DE ULTRON"
                nivel == 2 -> "ULTRON DOMINANDO"
                else -> "ULTRON"
            }
            tintaGlitchTexto.textSize = 7.5f * sp
            tintaGlitchTexto.color = Color.argb(
                ((0.7f + 0.3f * abs(sin(tempo * 7f))) * 255f).toInt().coerceIn(0, 255),
                255, 200, 185,
            )
            canvas.drawText(rotulo, cx, h - 4f * d, tintaGlitchTexto)
        }
    }

    private fun tom(alfa: Int, clarear: Int = 0): Int = Color.argb(
        alfa.coerceIn(0, 255),
        (corAtual[0].toInt() + clarear).coerceIn(0, 255),
        (corAtual[1].toInt() + clarear).coerceIn(0, 255),
        (corAtual[2].toInt() + clarear).coerceIn(0, 255),
    )

    private fun desenharHalo(canvas: Canvas, cx: Float, cy: Float, raio: Float) {
        tintaHalo.shader = RadialGradient(
            cx, cy, raio * 1.55f,
            intArrayOf(
                tom(70),
                tom(28),
                Color.TRANSPARENT,
            ),
            floatArrayOf(0f, 0.55f, 1f),
            Shader.TileMode.CLAMP,
        )
        canvas.drawCircle(cx, cy, raio * 1.55f, tintaHalo)
    }

    private fun desenharEsfera(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        raio: Float,
        tempo: Float,
        ritmo: Float,
    ) {
        val giro = tempo * 0.7f * ritmo
        val inclinacao = 0.42f + sin(tempo * 0.38f * ritmo) * 0.10f
        val cosG = cos(giro)
        val sinG = sin(giro)
        val cosI = cos(inclinacao)
        val sinI = sin(inclinacao)
        val camera = raio * 3.7f
        for (i in 0 until malha.pontos.size / 3) {
            val x = malha.pontos[i * 3].toDouble()
            val y = malha.pontos[i * 3 + 1].toDouble()
            val z = malha.pontos[i * 3 + 2].toDouble()
            val x1 = x * cosG + z * sinG
            val z1 = -x * sinG + z * cosG
            val y1 = y * cosI - z1 * sinI
            val z2 = y * sinI + z1 * cosI
            val perspectiva = camera / (camera + z2 * raio)
            girados[i * 3] = cx + (x1 * raio * perspectiva).toFloat()
            girados[i * 3 + 1] = cy - (y1 * raio * perspectiva).toFloat()
            profundidade[i] = z2.toFloat()
        }

        val arestas = malha.arestas
        var i = 0
        while (i < arestas.size) {
            val a = arestas[i]
            val b = arestas[i + 1]
            val frente = ((profundidade[a] + profundidade[b]) / 2f + 1f) / 2f
            val opacidade = (48 + frente.coerceIn(0f, 1f) * 170f).toInt()
            tintaAresta.color = tom(opacidade)
            tintaAresta.strokeWidth =
                (0.6f + frente.coerceIn(0f, 1f) * 2.1f) * densidade
            canvas.drawLine(
                girados[a * 3], girados[a * 3 + 1],
                girados[b * 3], girados[b * 3 + 1],
                tintaAresta,
            )
            i += 2
        }

        tintaNucleo.shader = RadialGradient(
            cx, cy, raio * 0.58f,
            intArrayOf(
                Color.WHITE,
                tom(220, 60),
                tom(90),
                Color.TRANSPARENT,
            ),
            floatArrayOf(0f, 0.35f, 0.72f, 1f),
            Shader.TileMode.CLAMP,
        )
        canvas.drawCircle(cx, cy, raio * 0.58f, tintaNucleo)
    }

    private fun desenharAneis(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        raio: Float,
        tempo: Float,
        ritmo: Float,
    ) {
        tintaAnel.color = tom(96)
        tintaAnel.strokeWidth = 1.1f * densidade
        for (indice in 0..1) {
            val inclinacao = 0.55f + indice * 1.15f
            canvas.save()
            canvas.rotate(
                (tempo * (if (indice == 0) 18f else -12f) * ritmo) % 360f,
                cx,
                cy,
            )
            oval.set(
                cx - raio * (1.16f + indice * 0.12f),
                cy - raio * (0.30f + 0.14f * inclinacao / 2f),
                cx + raio * (1.16f + indice * 0.12f),
                cy + raio * (0.30f + 0.14f * inclinacao / 2f),
            )
            canvas.drawOval(oval, tintaAnel)
            canvas.restore()
        }
    }

    /** Assinatura do estado: ondas de escuta, arco de raciocínio ou boca falando. */
    private fun desenharRitmo(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        raio: Float,
        tempo: Float,
        respiro: Float,
    ) {
        when (humor) {
            HumorNucleo.OUVINDO -> {
                for (indice in 0..2) {
                    val fase = (tempo * 0.55f + indice / 3f) % 1f
                    tintaAnel.color = tom((80f * (1f - fase)).toInt())
                    tintaAnel.strokeWidth = 1.2f * densidade
                    canvas.drawCircle(cx, cy, raio * (1.08f + fase * 0.55f), tintaAnel)
                }
            }
            HumorNucleo.PENSANDO -> {
                tintaAnel.color = tom(190)
                tintaAnel.strokeWidth = 2.1f * densidade
                oval.set(
                    cx - raio * 1.20f, cy - raio * 1.20f,
                    cx + raio * 1.20f, cy + raio * 1.20f,
                )
                canvas.drawArc(oval, (tempo * 220f) % 360f, 62f, false, tintaAnel)
            }
            HumorNucleo.FALANDO -> {
                val base = cy + raio * 0.62f
                tintaParticula.color = tom(150)
                for (indice in 0..4) {
                    val altura =
                        (5f + 9f * abs(sin(tempo * respiro + indice * 0.9f))) * densidade
                    val x = cx + (indice - 2) * 8f * densidade
                    canvas.drawLine(x, base - altura, x, base + altura, tintaParticula)
                }
            }
        }
    }

    private fun desenharParticulas(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        raio: Float,
        tempo: Float,
        ritmo: Float,
        quantas: Int,
    ) {
        tintaParticula.color = tom(190, 80)
        for (indice in 0 until quantas) {
            val fase = indice * 0.449f
            val orbita = 0.65f + (indice % 5) * 0.12f
            val angulo = tempo * (0.5f + indice % 3 * 0.22f) * ritmo + fase
            val x = cx + cos(angulo) * raio * orbita * 1.25f
            val y = cy + sin(angulo * 1.3f) * raio * orbita * 0.62f
            val tamanho = if (indice % 3 == 0) 1.9f else 1.2f
            canvas.drawCircle(x, y, tamanho * densidade, tintaParticula)
        }
    }

    /**
     * Casca angular do ULTRON: duas pirâmides encaixadas (oito pontas) com um
     * octaedro dentro. É outra geometria, não a esfera geodésica repintada.
     */
    private fun desenharCasca(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        raio: Float,
        tempo: Float,
        ritmo: Float,
    ) {
        val giro = tempo * 0.7f * ritmo
        val inclinacao = 0.42f + sin(tempo * 0.38f * ritmo) * 0.10f
        val cosG = cos(giro)
        val sinG = sin(giro)
        val cosI = cos(inclinacao)
        val sinI = sin(inclinacao)
        val camera = raio * 3.2f
        val pontos = FloatArray(malhaCasca.pontos.size)
        val profundidade = FloatArray(malhaCasca.pontos.size / 3)
        for (i in 0 until malhaCasca.pontos.size / 3) {
            val x = malhaCasca.pontos[i * 3].toDouble()
            val y = malhaCasca.pontos[i * 3 + 1].toDouble()
            val z = malhaCasca.pontos[i * 3 + 2].toDouble()
            val x1 = x * cosG + z * sinG
            val z1 = -x * sinG + z * cosG
            val y1 = y * cosI - z1 * sinI
            val z2 = y * sinI + z1 * cosI
            val perspectiva = camera / (camera + z2 * raio)
            pontos[i * 3] = cx + (x1 * raio * perspectiva).toFloat()
            pontos[i * 3 + 1] = cy - (y1 * raio * perspectiva).toFloat()
            profundidade[i] = z2.toFloat()
        }

        val arestas = malhaCasca.arestas
        var i = 0
        while (i < arestas.size) {
            val a = arestas[i]
            val b = arestas[i + 1]
            val frente = ((-(profundidade[a] + profundidade[b]) / 2f) + 1f) / 2f
            val opacidade = (44 + frente.coerceIn(0f, 1f) * 168f).toInt()
            tintaAresta.color = tom(opacidade)
            tintaAresta.strokeWidth =
                (0.6f + frente.coerceIn(0f, 1f) * 2.2f) * densidade
            canvas.drawLine(
                pontos[a * 3], pontos[a * 3 + 1],
                pontos[b * 3], pontos[b * 3 + 1],
                tintaAresta,
            )
            i += 2
        }

        // Hastes das pontas, com nó aceso na extremidade.
        tintaParticula.color = tom(210, 60)
        for (indice in 0 until DesenhoNucleo.PONTAS_CASCA) {
            val frente = ((-profundidade[indice]) + 1f) / 2f
            val px = pontos[indice * 3]
            val py = pontos[indice * 3 + 1]
            val bx = cx + (px - cx) * 0.62f
            val by = cy + (py - cy) * 0.62f
            tintaAresta.color = tom((70 + frente * 120f).toInt())
            tintaAresta.strokeWidth = 1.4f * densidade
            canvas.drawLine(bx, by, px, py, tintaAresta)
            canvas.drawCircle(
                px, py,
                (1.4f + frente * 1.8f) * densidade,
                tintaParticula,
            )
        }
    }

    /** Anéis partidos: arcos em três raios, girando em sentidos diferentes. */
    private fun desenharAneisPartidos(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        raio: Float,
        tempo: Float,
        ritmo: Float,
    ) {
        val fragmentos = if (economico)
            DesenhoNucleo.FRAGMENTOS_ULTRON_ECONOMICO
        else DesenhoNucleo.FRAGMENTOS_ULTRON
        if (fragmentos <= 0) return
        val passo = 360f / fragmentos
        tintaAnel.strokeWidth = 1.2f * densidade
        for (indice in 0 until fragmentos) {
            val camada = indice % 3
            val sentido = if (indice % 2 == 0) 1f else -1f
            tintaAnel.color = tom(96 + camada * 28)
            canvas.save()
            canvas.rotate(
                (tempo * 34f * ritmo * sentido * (0.4f + 0.2f * camada)) % 360f +
                    indice * passo * 0.5f,
                cx,
                cy,
            )
            val largura = raio * (0.80f + camada * 0.16f)
            val altura = largura * (0.86f - camada * 0.14f)
            oval.set(cx - largura, cy - altura, cx + largura, cy + altura)
            canvas.drawArc(oval, indice * passo, passo * 0.62f, false, tintaAnel)
            canvas.restore()
        }
    }

    /** Núcleo interno do ULTRON: massa pulsando e dois hexágonos contrários. */
    private fun desenharNucleoInterno(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        raio: Float,
        tempo: Float,
        ritmo: Float,
    ) {
        val pulso = 0.5f + 0.5f * sin(tempo * 2.2f * ritmo)
        val nucleo = raio * (0.26f + 0.04f * pulso)
        tintaNucleo.shader = RadialGradient(
            cx, cy, nucleo * 1.9f,
            intArrayOf(
                tom((76 + (pulso * 46f).toInt())),
                tom(18),
                Color.TRANSPARENT,
            ),
            floatArrayOf(0f, 0.55f, 1f),
            Shader.TileMode.CLAMP,
        )
        canvas.drawCircle(cx, cy, nucleo * 1.9f, tintaNucleo)

        tintaNucleo.shader = RadialGradient(
            cx, cy, nucleo,
            intArrayOf(
                Color.WHITE,
                tom(235),
                tom(60),
            ),
            floatArrayOf(0f, 0.55f, 1f),
            Shader.TileMode.CLAMP,
        )
        canvas.drawCircle(cx, cy, nucleo, tintaNucleo)

        tintaAnel.color = tom(120)
        tintaAnel.strokeWidth = 1f * densidade
        for (volta in 0..1) {
            val lado = raio * (0.46f + volta * 0.10f)
            val giro = tempo * ritmo * (if (volta == 0) 0.9f else -0.7f)
            val caminho = Path()
            for (i in 0..5) {
                val angulo = giro + i * PI.toFloat() / 3f
                val x = cx + cos(angulo) * lado
                val y = cy + sin(angulo) * lado * 0.92f
                if (i == 0) caminho.moveTo(x, y) else caminho.lineTo(x, y)
            }
            caminho.close()
            canvas.drawPath(caminho, tintaAnel)
        }
    }

    /** Clarões curtos do ULTRON; no modo econômico não são desenhados. */
    private fun desenharClaraoUltron(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        raio: Float,
        tempo: Float,
    ) {
        if (economico) return
        val ciclo = (tempo / 2.6f) % 1f
        if (ciclo > 0.22f) return
        val fase = ciclo / 0.22f
        tintaClarao.color = tom(((1f - fase) * 88f).toInt(), 70)
        tintaClarao.strokeWidth = (1.6f * (1f - fase) + 0.4f) * densidade
        canvas.drawCircle(cx, cy, raio * (1.02f + fase * 0.58f), tintaClarao)
        tintaParticula.color = tom(((1f - fase) * 108f).toInt(), 50)
        for (indice in 0..5) {
            val angulo = indice * PI.toFloat() / 3f + tempo * 0.4f
            val r1 = raio * (1.08f + fase * 0.34f)
            val r2 = r1 + raio * 0.10f * (1f - fase)
            canvas.drawLine(
                cx + cos(angulo) * r1, cy + sin(angulo) * r1,
                cx + cos(angulo) * r2, cy + sin(angulo) * r2,
                tintaParticula,
            )
        }
    }

    private fun desenharClarao(canvas: Canvas, cx: Float, cy: Float, raio: Float) {
        if (brilho <= 0f) return
        val expansao = 1f + (1f - brilho) * 1.6f
        tintaClarao.color = tom((brilho * 200).toInt(), 40)
        tintaClarao.strokeWidth = (2.4f * brilho + 0.6f) * densidade
        canvas.drawCircle(cx, cy, raio * expansao, tintaClarao)
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                inicioX = event.rawX
                inicioY = event.rawY
                arrastou = false
                abriuMenu = false
                relogio.removeCallbacks(abrirMenuAtrasado)
                relogio.postDelayed(abrirMenuAtrasado, 480L)
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                val dx = event.rawX - inicioX
                val dy = event.rawY - inicioY
                if (!arrastou && abs(dx) + abs(dy) > 6f * densidade) {
                    arrastou = true
                    relogio.removeCallbacks(abrirMenuAtrasado)
                }
                if (arrastou) {
                    aoArrastar?.invoke(dx, dy)
                    inicioX = event.rawX
                    inicioY = event.rawY
                }
                return true
            }
            MotionEvent.ACTION_UP -> {
                relogio.removeCallbacks(abrirMenuAtrasado)
                if (!arrastou && !abriuMenu) aoTocar?.invoke()
                abriuMenu = false
                return true
            }
            MotionEvent.ACTION_CANCEL -> {
                relogio.removeCallbacks(abrirMenuAtrasado)
                abriuMenu = false
                return true
            }
        }
        return super.onTouchEvent(event)
    }

    override fun performClick(): Boolean {
        super.performClick()
        aoTocar?.invoke()
        return true
    }

    override fun onDetachedFromWindow() {
        relogio.removeCallbacks(abrirMenuAtrasado)
        super.onDetachedFromWindow()
    }
}

/**
 * Cor e cadência do núcleo para cada estado do JARVIS. Sem Android aqui: só
 * decide o tom, o multiplicador de giro e a frequência da respiração.
 */
internal object HumorNucleo {
    const val ESPERA = "espera"
    const val OUVINDO = "ouvindo"
    const val PENSANDO = "pensando"
    const val FALANDO = "falando"

    private val ESTADOS = setOf(ESPERA, OUVINDO, PENSANDO, FALANDO)

    fun valido(estado: String): Boolean = estado in ESTADOS

    /** Azul calmo em espera, verde-água ouvindo, violeta pensando, âmbar falando. */
    fun cor(estado: String): FloatArray = when (estado) {
        OUVINDO -> floatArrayOf(96f, 255f, 200f)
        PENSANDO -> floatArrayOf(158f, 146f, 255f)
        FALANDO -> floatArrayOf(255f, 196f, 120f)
        else -> floatArrayOf(53f, 230f, 255f)
    }

    /** Quanto mais pensa, mais rápido gira; ouvindo, gira devagar e atento. */
    fun giro(estado: String): Float = DesenhoNucleo.cadencia(false, estado).giro

    /** Frequência da respiração; falando, acompanha o ritmo da boca. */
    fun respiro(estado: String): Float = DesenhoNucleo.cadencia(false, estado).respiro
}

/**
 * Cadência e geometria de cada estilo de núcleo, com os MESMOS números de
 * `flutter_app/lib/core/nucleo_visual.dart`. O JARVIS gira e respira como
 * sempre; o ULTRON gira mais rápido em todos os humores, respira diferente e
 * usa amplitude maior. O contrato do bloco 150 confere a paridade.
 */
internal object DesenhoNucleo {
    const val PARTICULAS_JARVIS = 14
    const val PARTICULAS_ULTRON = 26
    const val PARTICULAS_ULTRON_ECONOMICO = 10
    const val FRAGMENTOS_ULTRON = 7
    const val FRAGMENTOS_ULTRON_ECONOMICO = 5
    const val PONTAS_CASCA = 8
    const val VERTICES_CASCA = 14
    const val ARESTAS_CASCA = 32

    /** Giro, respiro e amplitude do desenho. */
    data class Cadencia(val giro: Float, val respiro: Float, val amplitude: Float)

    private val JARVIS = mapOf(
        HumorNucleo.ESPERA to Cadencia(1f, 1f, 3f),
        HumorNucleo.OUVINDO to Cadencia(0.85f, 1.5f, 3f),
        HumorNucleo.PENSANDO to Cadencia(2.1f, 2.2f, 3f),
        HumorNucleo.FALANDO to Cadencia(1.3f, 5.2f, 5f),
    )

    private val ULTRON = mapOf(
        HumorNucleo.ESPERA to Cadencia(1.35f, 1.7f, 4f),
        HumorNucleo.OUVINDO to Cadencia(1.6f, 1.9f, 4f),
        HumorNucleo.PENSANDO to Cadencia(3.1f, 2.6f, 4f),
        HumorNucleo.FALANDO to Cadencia(2.2f, 5.8f, 6.5f),
    )

    fun cadencia(ultron: Boolean, humor: String): Cadencia =
        (if (ultron) ULTRON else JARVIS)[humor] ?: (if (ultron) ULTRON else JARVIS).getValue(HumorNucleo.ESPERA)
}

/**
 * Geometria do menu em volta do núcleo, sem Android: entra posição e tamanho,
 * sai onde o menu cabe. À direita quando há espaço; à esquerda quando não há;
 * sempre dentro da tela, descontando as barras.
 */
internal object PosicaoMenu {
    data class Ponto(val x: Int, val y: Int, val aDireita: Boolean)

    fun calcular(
        nucleoX: Int,
        nucleoY: Int,
        nucleoLado: Int,
        menuLargura: Int,
        menuAltura: Int,
        telaLargura: Int,
        telaAltura: Int,
        topo: Int,
        base: Int,
        folga: Int,
    ): Ponto {
        val direita = nucleoX + nucleoLado + folga
        val cabeDireita = direita + menuLargura <= telaLargura - folga
        val bruto = if (cabeDireita) direita else nucleoX - menuLargura - folga
        val x = bruto.coerceIn(
            folga,
            (telaLargura - menuLargura - folga).coerceAtLeast(folga),
        )
        val desejado = nucleoY + nucleoLado / 2 - menuAltura / 2
        val y = desejado.coerceIn(
            topo + folga,
            (telaAltura - base - menuAltura - folga).coerceAtLeast(topo + folga),
        )
        return Ponto(x, y, cabeDireita)
    }
}

/**
 * Casca angular do ULTRON, igual à de `core/nucleo_visual.dart`: 8 pontas
 * (cantos de um cubo) em dois tetraedros, um octaedro interno de 6 vértices e
 * uma haste por ponta. 14 vértices e 32 arestas — bem diferente da esfera
 * geodésica de 42 e 120.
 */
private fun malhaCascaAngular(): Malha {
    val raiz3 = sqrt(3.0)
    val pontas = mutableListOf<DoubleArray>()
    for (sx in listOf(-1.0, 1.0)) {
        for (sy in listOf(-1.0, 1.0)) {
            for (sz in listOf(-1.0, 1.0)) {
                pontas.add(doubleArrayOf(sx / raiz3, sy / raiz3, sz / raiz3))
            }
        }
    }
    // A ordem das pontas acompanha a do Dart: (-1,-1,-1), (-1,-1,1),
    // (-1,1,-1), (-1,1,1), (1,-1,-1), (1,-1,1), (1,1,-1), (1,1,1).
    val interno = 0.62
    val octaedro = listOf(
        doubleArrayOf(interno, 0.0, 0.0),
        doubleArrayOf(-interno, 0.0, 0.0),
        doubleArrayOf(0.0, interno, 0.0),
        doubleArrayOf(0.0, -interno, 0.0),
        doubleArrayOf(0.0, 0.0, interno),
        doubleArrayOf(0.0, 0.0, -interno),
    )
    val vertices = (pontas + octaedro).toMutableList()

    val arestas = LinkedHashSet<Long>()
    fun ligar(a: Int, b: Int) {
        val menor = min(a, b)
        val maior = max(a, b)
        arestas.add((menor.toLong() shl 32) or maior.toLong())
    }

    val tetraA = intArrayOf(0, 3, 5, 6)
    val tetraB = intArrayOf(1, 2, 4, 7)
    for (tetra in listOf(tetraA, tetraB)) {
        for (i in tetra.indices) {
            for (j in i + 1 until tetra.size) ligar(tetra[i], tetra[j])
        }
    }
    val opostos = setOf(8 to 9, 10 to 11, 12 to 13)
    for (i in octaedro.indices) {
        for (j in i + 1 until octaedro.size) {
            if ((8 + i to 8 + j) in opostos) continue
            ligar(8 + i, 8 + j)
        }
    }
    for (i in pontas.indices) {
        var melhor = 0
        var menorDistancia = Double.MAX_VALUE
        for (j in octaedro.indices) {
            val dx = pontas[i][0] - octaedro[j][0]
            val dy = pontas[i][1] - octaedro[j][1]
            val dz = pontas[i][2] - octaedro[j][2]
            val distancia = dx * dx + dy * dy + dz * dz
            if (distancia < menorDistancia) {
                menorDistancia = distancia
                melhor = j
            }
        }
        ligar(i, 8 + melhor)
    }

    val pontos = FloatArray(vertices.size * 3)
    for (i in vertices.indices) {
        pontos[i * 3] = vertices[i][0].toFloat()
        pontos[i * 3 + 1] = vertices[i][1].toFloat()
        pontos[i * 3 + 2] = vertices[i][2].toFloat()
    }
    val saida = IntArray(arestas.size * 2)
    var posicao = 0
    for (codigo in arestas) {
        saida[posicao++] = (codigo ushr 32).toInt()
        saida[posicao++] = codigo.toInt()
    }
    return Malha(pontos, saida)
}

private class Malha(val pontos: FloatArray, val arestas: IntArray)

private fun normalizar(ponto: DoubleArray): DoubleArray {
    val tamanho = sqrt(ponto[0] * ponto[0] + ponto[1] * ponto[1] + ponto[2] * ponto[2])
    if (tamanho == 0.0) return doubleArrayOf(0.0, 1.0, 0.0)
    return doubleArrayOf(ponto[0] / tamanho, ponto[1] / tamanho, ponto[2] / tamanho)
}

/** Icosaedro subdividido uma vez: 42 vértices, 120 arestas. */
private fun malhaGeodesica(): Malha {
    val phi = (1.0 + sqrt(5.0)) / 2.0
    val base = listOf(
        doubleArrayOf(-1.0, phi, 0.0),
        doubleArrayOf(1.0, phi, 0.0),
        doubleArrayOf(-1.0, -phi, 0.0),
        doubleArrayOf(1.0, -phi, 0.0),
        doubleArrayOf(0.0, -1.0, phi),
        doubleArrayOf(0.0, 1.0, phi),
        doubleArrayOf(0.0, -1.0, -phi),
        doubleArrayOf(0.0, 1.0, -phi),
        doubleArrayOf(phi, 0.0, -1.0),
        doubleArrayOf(phi, 0.0, 1.0),
        doubleArrayOf(-phi, 0.0, -1.0),
        doubleArrayOf(-phi, 0.0, 1.0),
    )
    val faces = listOf(
        intArrayOf(0, 11, 5), intArrayOf(0, 5, 1), intArrayOf(0, 1, 7),
        intArrayOf(0, 7, 10), intArrayOf(0, 10, 11), intArrayOf(1, 5, 9),
        intArrayOf(5, 11, 4), intArrayOf(11, 10, 2), intArrayOf(10, 7, 6),
        intArrayOf(7, 1, 8), intArrayOf(3, 9, 4), intArrayOf(3, 4, 2),
        intArrayOf(3, 2, 6), intArrayOf(3, 6, 8), intArrayOf(3, 8, 9),
        intArrayOf(4, 9, 5), intArrayOf(2, 4, 11), intArrayOf(6, 2, 10),
        intArrayOf(8, 6, 7), intArrayOf(9, 8, 1),
    )
    val pontos = base.map { normalizar(it) }.toMutableList()
    val indice = HashMap<String, Int>()
    fun chave(ponto: DoubleArray): String =
        "${(ponto[0] * 10000).toInt()}:${(ponto[1] * 10000).toInt()}:" +
            "${(ponto[2] * 10000).toInt()}"
    for (i in pontos.indices) indice[chave(pontos[i])] = i
    fun meio(a: Int, b: Int): Int {
        val ponto = doubleArrayOf(
            (pontos[a][0] + pontos[b][0]) / 2.0,
            (pontos[a][1] + pontos[b][1]) / 2.0,
            (pontos[a][2] + pontos[b][2]) / 2.0,
        )
        val normalizado = normalizar(ponto)
        val identificador = chave(normalizado)
        val existente = indice[identificador]
        if (existente != null) return existente
        pontos.add(normalizado)
        val novo = pontos.size - 1
        indice[identificador] = novo
        return novo
    }
    val subdivididas = mutableListOf<IntArray>()
    for (face in faces) {
        val ab = meio(face[0], face[1])
        val bc = meio(face[1], face[2])
        val ca = meio(face[2], face[0])
        subdivididas.add(intArrayOf(face[0], ab, ca))
        subdivididas.add(intArrayOf(face[1], bc, ab))
        subdivididas.add(intArrayOf(face[2], ca, bc))
        subdivididas.add(intArrayOf(ab, bc, ca))
    }
    val codigos = LinkedHashSet<Long>()
    for (face in subdivididas) {
        for (i in 0..2) {
            val a = face[i]
            val b = face[(i + 1) % 3]
            val menor = min(a, b)
            val maior = max(a, b)
            codigos.add((menor.toLong() shl 32) or maior.toLong())
        }
    }
    val arestas = IntArray(codigos.size * 2)
    var posicao = 0
    for (codigo in codigos) {
        arestas[posicao++] = (codigo ushr 32).toInt()
        arestas[posicao++] = codigo.toInt()
    }
    val saida = FloatArray(pontos.size * 3)
    for (i in pontos.indices) {
        saida[i * 3] = pontos[i][0].toFloat()
        saida[i * 3 + 1] = pontos[i][1].toFloat()
        saida[i * 3 + 2] = pontos[i][2].toFloat()
    }
    return Malha(saida, arestas)
}
