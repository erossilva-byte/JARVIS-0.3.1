package com.jarvis.nova

import android.accessibilityservice.AccessibilityService
import android.animation.ValueAnimator
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * HUD — a pílula fixa do JARVIS por cima dos outros apps.
 *
 * Uma pílula pequena mostra a hora (se ligada), o silêncio do toque, o estado
 * falado do JARVIS e a música que está tocando (título de verdade, lido da
 * sessão de mídia). Um toque abre os botões escolhidos; arrastar muda a
 * pílula de lugar e a escolha fica gravada para a próxima abertura.
 *
 * A personalização (posição, tamanho, opacidade, relógio, animações e quais
 * botões aparecem) vem do Flutter no canal `com.jarvis.nova/hud` e fica
 * guardada nas preferências nativas. Metade dos botões é resolvida aqui mesmo
 * — volume, toque, início, voltar, fechar e abrir o app — porque essas não
 * podem depender de um motor Flutter respondendo. As outras (calar, ler a
 * tela, música, lanterna) voltam pelo mesmo canal e são executadas pelo Dart.
 *
 * Exige “Exibir sobre outros apps”; sem a autorização, [mostrar] devolve
 * `sem_permissao` e nada é desenhado por cima de ninguém.
 */
object JarvisHud {
    const val CANAL = "com.jarvis.nova/hud"
    private const val PREFS = "jarvis_hud"

    /**
     * As 13 ações, na ordem do HUD.
     *
     * Mesma lista de `acoesDoHud` em `core/hud.dart`; o teste
     * `hud_paridade_test.dart` falha se as duas divergirem.
     */
    val BOTOES = listOf(
        "falar", "pararFala", "lerTela", "musica", "proxima", "anterior",
        "lanterna", "mudo", "volumeMais", "volumeMenos", "inicio", "voltar",
        "fechar",
    )

    private val ROTULOS = mapOf(
        "falar" to "Falar",
        "pararFala" to "Calar",
        "lerTela" to "Tela",
        "musica" to "Música",
        "proxima" to "Próxima",
        "anterior" to "Anterior",
        "lanterna" to "Lanterna",
        "mudo" to "Mudo",
        "volumeMais" to "Vol+",
        "volumeMenos" to "Vol−",
        "inicio" to "Início",
        "voltar" to "Voltar",
        "fechar" to "Fechar",
    )

    /** Personalização recebida do Flutter; os mesmos campos de `ConfigHud`. */
    data class ConfigHud(
        val posicao: String = "topoEsquerda",
        val escala: Float = 1.0f,
        val opacidade: Float = 1.0f,
        val mostrarHora: Boolean = true,
        val animacoes: Boolean = true,
        val botoes: List<String> = BOTOES,
    )

    private var app: Context? = null
    private var gerenciador: WindowManager? = null
    private var janela: View? = null
    private var pilulaView: View? = null
    private var ativo = false
    private var canal: MethodChannel? = null
    private var relogio: TextView? = null
    private var linhaEstado: TextView? = null
    private var painel: LinearLayout? = null
    private var painelAberto = false
    private var configAtual = ConfigHud()
    private var estadoVoz = ""
    private var pulso: ValueAnimator? = null
    private var paramsAtuais: WindowManager.LayoutParams? = null
    private val principal = Handler(Looper.getMainLooper())

    /** O relógio anda sozinho: a pílula não pode ficar com a hora de ontem. */
    private val tique = object : Runnable {
        override fun run() {
            atualizar()
            if (ativo) principal.postDelayed(this, 1_000L)
        }
    }

    /** Registra o canal: o Dart liga as ações de app em `HudControle`. */
    fun registrar(contexto: Context, engine: FlutterEngine) {
        app = contexto.applicationContext
        canal = MethodChannel(engine.dartExecutor.binaryMessenger, CANAL)
        canal?.setMethodCallHandler { chamada, resultado ->
            when (chamada.method) {
                "estado" -> resultado.success(estado())
                "mostrar" -> {
                    val base = app
                    if (base == null) {
                        resultado.success(estado() + mapOf("motivo" to "sem_contexto"))
                    } else {
                        val config = chamada.argument<Map<*, *>>("config")
                        if (config != null) {
                            val nova = lerConfigDoMapa(config)
                            salvarConfig(base, nova)
                        }
                        resultado.success(mostrar(base))
                    }
                }
                "esconder" -> resultado.success(esconder())
                "aplicarConfig" -> {
                    val base = app
                    val config = chamada.argument<Map<*, *>>("config")
                    if (base == null || config == null) {
                        resultado.success(estado())
                    } else {
                        valorConfig(base, config)
                        resultado.success(estado())
                    }
                }
                "voz" -> {
                    estadoVoz = chamada.argument<String>("voz").orEmpty()
                    // A ilha dinâmica mostra o mesmo estado falado, sem precisar
                    // de outro aviso do Flutter.
                    JarvisIlha.definirVoz(estadoVoz)
                    atualizar()
                    resultado.success(estado())
                }
                "abrirAjusteSobreposicao" -> {
                    abrirAjuste()
                    resultado.success(null)
                }
                else -> resultado.notImplemented()
            }
        }
    }

    /** Aplica a configuração nova, gravando e redesenhando a pílula se ativa. */
    private fun valorConfig(base: Context, mapa: Map<*, *>) {
        val nova = lerConfigDoMapa(mapa)
        salvarConfig(base, nova)
        if (!ativo) return
        removerJanela()
        mostrar(base)
    }

    private fun lerConfigDoMapa(mapa: Map<*, *>): ConfigHud {
        fun numero(chave: String, padrao: Float): Float {
            val valor = mapa[chave]
            return if (valor is Number) valor.toFloat() else padrao
        }

        val posicao = mapa["posicao"]?.toString()
            ?.takeIf { it in POSICOES } ?: "topoEsquerda"
        val botoesBrutos = mapa["botoes"]
        val escolhidos = mutableListOf<String>()
        when (botoesBrutos) {
            is List<*> -> for (item in botoesBrutos) {
                val chave = item?.toString()?.trim().orEmpty()
                if (chave in BOTOES && chave !in escolhidos) escolhidos.add(chave)
            }
            is String -> for (item in botoesBrutos.split(",")) {
                val chave = item.trim()
                if (chave in BOTOES && chave !in escolhidos) escolhidos.add(chave)
            }
        }
        val ordenados = BOTOES.filter { it in escolhidos }.ifEmpty { BOTOES }
        return ConfigHud(
            posicao = posicao,
            escala = numero("escala", 1.0f).coerceIn(0.8f, 1.5f),
            opacidade = numero("opacidade", 1.0f).coerceIn(0.35f, 1.0f),
            mostrarHora = mapa["mostrarHora"] != false,
            animacoes = mapa["animacoes"] != false,
            botoes = ordenados,
        )
    }

    private val POSICOES = setOf(
        "topoEsquerda", "topoCentro", "topoDireita", "baseEsquerda", "baseDireita",
    )

    private fun salvarConfig(base: Context, cfg: ConfigHud) {
        try {
            base.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("posicao", cfg.posicao)
                .putFloat("escala", cfg.escala)
                .putFloat("opacidade", cfg.opacidade)
                .putBoolean("mostrarHora", cfg.mostrarHora)
                .putBoolean("animacoes", cfg.animacoes)
                .putString("botoes", cfg.botoes.joinToString(","))
                .apply()
        } catch (_: Exception) {
            // Sem armazenamento a escolha vale só nesta abertura.
        }
    }

    private fun lerConfigSalva(base: Context): ConfigHud {
        return try {
            val prefs = base.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val posicao = prefs.getString("posicao", "topoEsquerda")
                ?.takeIf { it in POSICOES } ?: "topoEsquerda"
            val botoes = prefs.getString("botoes", null)
                ?.split(",")
                ?.map { it.trim() }
                ?.filter { it in BOTOES }
                ?.distinct()
                ?.ifEmpty { null }
                ?: BOTOES
            ConfigHud(
                posicao = posicao,
                escala = prefs.getFloat("escala", 1.0f).coerceIn(0.8f, 1.5f),
                opacidade = prefs.getFloat("opacidade", 1.0f).coerceIn(0.35f, 1.0f),
                mostrarHora = prefs.getBoolean("mostrarHora", true),
                animacoes = prefs.getBoolean("animacoes", true),
                botoes = botoes,
            )
        } catch (_: Exception) {
            ConfigHud()
        }
    }

    fun estado(): Map<String, Any> {
        val base = app ?: return mapOf(
            "ativo" to false,
            "permissao" to false,
            "hora" to "",
            "mudo" to false,
            "faixa" to "",
            "tocando" to false,
            "motivo" to "sem_contexto",
            "voz" to "",
        )
        val audio = base.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val (faixa, tocando) = midia(base)
        return mapOf(
            "ativo" to ativo,
            "permissao" to podeSobrepor(base),
            "hora" to SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date()),
            "mudo" to (audio?.ringerMode != AudioManager.RINGER_MODE_NORMAL),
            "faixa" to faixa,
            "tocando" to tocando,
            "motivo" to "",
            "voz" to estadoVoz,
        )
    }

    /** Mostra a pílula. Chamar duas vezes não cria duas pílulas. */
    fun mostrar(contexto: Context): Map<String, Any> {
        val base = contexto.applicationContext
        app = base
        if (!podeSobrepor(base)) {
            return estado() + mapOf("motivo" to "sem_permissao")
        }
        if (ativo) return estado()
        val gerenciadorJanelas =
            base.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                ?: return estado() + mapOf("motivo" to "falhou")
        val cfg = lerConfigSalva(base)
        configAtual = cfg
        val densidade = base.resources.displayMetrics.density
        fun dp(valor: Int) = (valor * densidade).toInt()

        val raiz = LinearLayout(base).apply { orientation = LinearLayout.VERTICAL }
        // A cor segue a persona gravada (vermelho no modo ULTRON). A janela é
        // nativa e não recebe a paleta do Flutter, então lê a mesma preferência.
        val ultron = personaUltron(base)
        val corPilula = if (ultron) "#E61A0A0A" else "#E60B1220"
        val corStatus = if (ultron) "#FF8A80" else "#8FD3E8"
        val corBotao = if (ultron) "#2A1014" else "#1E2A3A"

        val pilula = LinearLayout(base).apply {
            orientation = LinearLayout.VERTICAL
            background = fundo(Color.parseColor(corPilula), dp(18))
            setPadding(dp(14), dp(8), dp(14), dp(8))
            elevation = dp(8).toFloat()
            alpha = cfg.opacidade
            scaleX = cfg.escala
            scaleY = cfg.escala
            pivotX = 0f
            pivotY = 0f
        }
        val relogio = TextView(base).apply {
            setTextColor(Color.WHITE)
            textSize = 15f
            visibility = if (cfg.mostrarHora) View.VISIBLE else View.GONE
        }
        val linha = TextView(base).apply {
            setTextColor(Color.parseColor(corStatus))
            textSize = 10f
        }
        pilula.addView(relogio)
        pilula.addView(linha)

        val painel = LinearLayout(base).apply {
            orientation = LinearLayout.VERTICAL
            visibility = View.GONE
            alpha = 0f
            setPadding(0, dp(6), 0, 0)
        }
        val visiveis = BOTOES.filter { it in cfg.botoes }.ifEmpty { BOTOES }
        for (fileiraDeIds in visiveis.chunked(3)) {
            val fileira = LinearLayout(base).apply {
                orientation = LinearLayout.HORIZONTAL
            }
            for (id in fileiraDeIds) {
                val botao = TextView(base).apply {
                    text = ROTULOS[id] ?: id
                    setTextColor(Color.WHITE)
                    textSize = 11f
                    gravity = Gravity.CENTER
                    setPadding(dp(8), dp(7), dp(8), dp(7))
                    background = fundo(Color.parseColor(corBotao), dp(10))
                    isClickable = true
                    setOnClickListener { tocar(id) }
                }
                val parametros = LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f
                )
                parametros.setMargins(dp(3), dp(3), dp(3), dp(3))
                fileira.addView(botao, parametros)
            }
            painel.addView(fileira)
        }
        raiz.addView(pilula)
        raiz.addView(painel)

        // Posição e arrasto: cada posição guarda o próprio deslocamento.
        val larguraTela = base.resources.displayMetrics.widthPixels
        val larguraAprox = dp(210)
        val xPadrao = when (cfg.posicao) {
            "topoCentro" -> max(dp(12), (larguraTela - larguraAprox) / 2)
            "topoDireita", "baseDireita" -> max(dp(12), larguraTela - larguraAprox - dp(12))
            else -> dp(12)
        }
        val baseEmbaixo = cfg.posicao.startsWith("base")
        val yPadrao = if (baseEmbaixo) dp(96) else dp(64)
        val prefs = base.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val parametrosJanela = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            },
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = if (baseEmbaixo) {
                Gravity.BOTTOM or Gravity.START
            } else {
                Gravity.TOP or Gravity.START
            }
            x = prefs.getInt("x_${cfg.posicao}", xPadrao)
            y = prefs.getInt("y_${cfg.posicao}", yPadrao)
        }

        // Arrastar move; tocar (sem arrastar) abre ou fecha o painel.
        var desceuEmX = 0f
        var desceuEmY = 0f
        var comecouEmX = 0
        var comecouEmY = 0
        var arrastou = false
        pilula.setOnTouchListener { _, evento ->
            when (evento.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    desceuEmX = evento.rawX
                    desceuEmY = evento.rawY
                    comecouEmX = parametrosJanela.x
                    comecouEmY = parametrosJanela.y
                    arrastou = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = evento.rawX - desceuEmX
                    val dy = evento.rawY - desceuEmY
                    if (abs(dx) > dp(6) || abs(dy) > dp(6)) arrastou = true
                    if (arrastou) {
                        parametrosJanela.x = comecouEmX + dx.roundToInt()
                        parametrosJanela.y = comecouEmY + dy.roundToInt()
                        try {
                            gerenciadorJanelas.updateViewLayout(raiz, parametrosJanela)
                        } catch (_: Exception) {
                            // Janela removida no meio do arrasto.
                        }
                    }
                    true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    if (arrastou) {
                        try {
                            prefs.edit()
                                .putInt("x_${cfg.posicao}", parametrosJanela.x)
                                .putInt("y_${cfg.posicao}", parametrosJanela.y)
                                .apply()
                        } catch (_: Exception) {
                            // Sem armazenamento: a posição vale só agora.
                        }
                    } else if (evento.actionMasked == MotionEvent.ACTION_UP) {
                        alternarPainel(base, painel, dp(6))
                    }
                    true
                }
                else -> false
            }
        }
        return try {
            gerenciadorJanelas.addView(raiz, parametrosJanela)
            gerenciador = gerenciadorJanelas
            janela = raiz
            pilulaView = pilula
            paramsAtuais = parametrosJanela
            this.relogio = relogio
            linhaEstado = linha
            this.painel = painel
            painelAberto = false
            ativo = true
            atualizar()
            principal.removeCallbacks(tique)
            principal.postDelayed(tique, 1_000L)
            estado()
        } catch (_: Exception) {
            limpar()
            estado() + mapOf("motivo" to "falhou")
        }
    }

    /** Abre ou fecha o painel de botões, com animação quando ligada. */
    private fun alternarPainel(base: Context, painel: LinearLayout, deslocamento: Int) {
        val cfg = configAtual
        painelAberto = !painelAberto
        if (!cfg.animacoes) {
            painel.animate().cancel()
            painel.visibility = if (painelAberto) View.VISIBLE else View.GONE
            painel.alpha = if (painelAberto) 1f else 0f
            return
        }
        painel.animate().cancel()
        if (painelAberto) {
            painel.visibility = View.VISIBLE
            painel.alpha = 0f
            painel.translationY = -deslocamento.toFloat()
            painel.animate()
                .alpha(1f)
                .translationY(0f)
                .setDuration(180L)
                .start()
        } else {
            painel.animate()
                .alpha(0f)
                .translationY(-deslocamento.toFloat())
                .setDuration(140L)
                .withEndAction {
                    if (!painelAberto) painel.visibility = View.GONE
                }
                .start()
        }
    }

    /** Tira a pílula da tela; o relógio para junto. */
    fun esconder(): Map<String, Any> {
        principal.removeCallbacks(tique)
        removerJanela()
        limpar()
        return estado()
    }

    private fun removerJanela() {
        pulso?.cancel()
        pulso = null
        val gerenciadorJanelas = gerenciador
        val vista = janela
        try {
            if (gerenciadorJanelas != null && vista != null) {
                gerenciadorJanelas.removeView(vista)
            }
        } catch (_: Exception) {
            // Já removida pela janela do sistema.
        }
    }

    private fun limpar() {
        janela = null
        pilulaView = null
        gerenciador = null
        paramsAtuais = null
        relogio = null
        linhaEstado = null
        painel = null
        painelAberto = false
        ativo = false
    }

    private fun atualizar() {
        val estado = estado()
        relogio?.text = (estado["hora"] ?: "").toString()
        val partes = mutableListOf<String>()
        val faixa = (estado["faixa"] ?: "").toString().trim()
        when {
            faixa.isEmpty() -> partes.add("sem música")
            estado["tocando"] == true -> partes.add("▶ $faixa")
            else -> partes.add("⏸ $faixa")
        }
        when (estado["voz"]?.toString().orEmpty()) {
            "ouvindo" -> partes.add("ouvindo")
            "falando" -> partes.add("falando")
            "pensando" -> partes.add("pensando")
        }
        if (estado["mudo"] == true) partes.add("mudo")
        linhaEstado?.text = partes.joinToString(" · ")
        atualizarPulso(
            estado["tocando"] == true && configAtual.animacoes,
            configAtual.escala,
        )
    }

    /** Pulso leve da pílula enquanto há música tocando, se as animações estão ligadas. */
    private fun atualizarPulso(ligado: Boolean, escala: Float) {
        val vista = pilulaView ?: return
        if (!ligado) {
            pulso?.cancel()
            pulso = null
            vista.scaleX = escala
            vista.scaleY = escala
            return
        }
        if (pulso?.isRunning == true) return
        pulso = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 1800L
            repeatCount = ValueAnimator.INFINITE
            repeatMode = ValueAnimator.REVERSE
            addUpdateListener { animacao ->
                val fator = animacao.animatedValue as Float
                val novo = escala * (1f + 0.035f * fator)
                vista.scaleX = novo
                vista.scaleY = novo
            }
            start()
        }
    }

    private fun tocar(id: String) {
        val base = app ?: return
        when (id) {
            "falar" -> abrirApp(base)
            "mudo" -> alternarMudo(base)
            "volumeMais" -> volume(base, subir = true)
            "volumeMenos" -> volume(base, subir = false)
            "inicio" -> global(AccessibilityService.GLOBAL_ACTION_HOME)
            "voltar" -> global(AccessibilityService.GLOBAL_ACTION_BACK)
            "fechar" -> {
                esconder()
                return
            }
            else -> canal?.invokeMethod("acao", mapOf("id" to id), retorno(base))
        }
        atualizar()
    }

    /** Resposta do Dart: vira toast curto. A pílula continua no lugar. */
    private fun retorno(base: Context) = object : MethodChannel.Result {
        override fun success(resultado: Any?) {
            val texto = resultado?.toString().orEmpty()
            if (texto.isNotEmpty()) aviso(base, texto)
        }

        override fun error(codigo: String, mensagem: String?, detalhes: Any?) {
            aviso(base, mensagem ?: "O HUD não conseguiu executar.")
        }

        override fun notImplemented() {
            aviso(base, "Essa ação do HUD não está disponível neste app.")
        }
    }

    private fun abrirApp(base: Context) {
        try {
            base.startActivity(
                Intent(base, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP)
            )
        } catch (_: Exception) {
            aviso(base, "Não consegui abrir o JARVIS.")
        }
    }

    private fun alternarMudo(base: Context) {
        val audio = base.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (audio == null) {
            aviso(base, "Este aparelho não tem controle de áudio.")
            return
        }
        try {
            val silencioso = audio.ringerMode != AudioManager.RINGER_MODE_NORMAL
            audio.ringerMode = if (silencioso) {
                AudioManager.RINGER_MODE_NORMAL
            } else {
                AudioManager.RINGER_MODE_SILENT
            }
        } catch (_: Exception) {
            // Aparelho com política (DND de trabalho) recusa; a pílula avisa.
            aviso(base, "O Android não deixou mudar o modo do toque.")
        }
    }

    private fun volume(base: Context, subir: Boolean) {
        val audio = base.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (audio == null) {
            aviso(base, "Este aparelho não tem controle de volume.")
            return
        }
        try {
            audio.adjustStreamVolume(
                AudioManager.STREAM_MUSIC,
                if (subir) AudioManager.ADJUST_RAISE else AudioManager.ADJUST_LOWER,
                AudioManager.FLAG_SHOW_UI,
            )
        } catch (_: Exception) {
            aviso(base, "O Android recusou mudar o volume.")
        }
    }

    private fun global(acao: Int) {
        if (!JarvisAcessibilidade.global(acao)) {
            app?.let {
                aviso(it, "O serviço de acessibilidade está desligado: sem " +
                    "início e voltar pelo HUD.")
            }
        }
    }

    private fun aviso(base: Context, texto: String) {
        try {
            Toast.makeText(base, texto, Toast.LENGTH_SHORT).show()
        } catch (_: Exception) {
            // Sem janela para o toast; a ação já aconteceu ou já falhou.
        }
    }

    private fun fundo(cor: Int, raio: Int): GradientDrawable =
        GradientDrawable().apply {
            setColor(cor)
            cornerRadius = raio.toFloat()
        }

    /** A persona gravada pelo Flutter (mesma preferência lida pelo núcleo). */
    private fun personaUltron(base: Context): Boolean = try {
        base.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.jarvis.persona.ativa", "jarvis") == "ultron"
    } catch (_: Exception) {
        false
    }

    private fun podeSobrepor(base: Context): Boolean = try {
        Settings.canDrawOverlays(base)
    } catch (_: Exception) {
        false
    }

    private fun abrirAjuste() {
        val base = app ?: return
        try {
            base.startActivity(
                Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    android.net.Uri.parse("package:" + base.packageName),
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (_: Exception) {
            aviso(base, "Abra Ajustes › Apps › JARVIS Nova › Exibir sobre outros apps.")
        }
    }

    /** Título e estado do que toca agora, lidos da sessão de mídia. */
    private fun midia(base: Context): Pair<String, Boolean> {
        val gerenciadorSessoes =
            base.getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager
                ?: return "" to false
        val componente = ComponentName(base, JarvisNotificacaoListener::class.java)
        return try {
            val sessoes = gerenciadorSessoes.getActiveSessions(componente)
            val sessao = sessoes.firstOrNull {
                it.playbackState?.state == PlaybackState.STATE_PLAYING
            } ?: sessoes.firstOrNull() ?: return "" to false
            val titulo = sessao.metadata
                ?.getString(MediaMetadata.METADATA_KEY_TITLE)
                .orEmpty()
            titulo to (sessao.playbackState?.state == PlaybackState.STATE_PLAYING)
        } catch (_: Exception) {
            // Sem acesso às notificações o Android esconde as sessões.
            "" to false
        }
    }
}
