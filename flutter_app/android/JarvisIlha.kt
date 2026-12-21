package com.jarvis.nova

import android.animation.ValueAnimator
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.text.TextPaint
import android.text.TextUtils
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.Toast
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.roundToInt
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.random.Random

/**
 * Ilha dinâmica — a pílula do JARVIS no topo da tela, por cima dos outros apps.
 *
 * Tem o visual do JARVIS (borda azul com brilho; vermelha no modo ULTRON),
 * mostra a hora, a música com controles de tocar, pausar, próxima e anterior
 * (lidos e comandados pela sessão de mídia), a última notificação recebida e o
 * estado da voz. Um toque abre; deslizar troca de página; o toque nos controles
 * controla a música; o toque na notificação abre o app de origem.
 *
 * Também desenha os glitches vermelhos do ULTRON (níveis 1 e 2 e a invasão
 * dominando) e o terminal de reparo do JARVIS. Quem manda esses estados é o
 * Flutter pelo canal `com.jarvis.nova/ilha`; a notificação chega pelo
 * [JarvisNotificacaoListener].
 *
 * Exige “Exibir sobre outros apps”; sem a autorização, [mostrar] devolve
 * `sem_permissao` e nada é desenhado por cima de ninguém.
 */
object JarvisIlha {
    const val CANAL = "com.jarvis.nova/ilha"
    private const val PREFS = "jarvis_ilha"
    private const val DURACAO_REPARO_MS = 4_800L

    /** As mesmas linhas de `linhasTerminalReparo` no Dart. */
    private val LINHAS_REPARO = listOf(
        "> anomalia detectada: assinatura ULTRON",
        "> abrindo terminal de contenção...",
        "> isolando glitches vermelhos",
        "> expulsando fragmentos da invasão",
        "> restaurando protocolos J.A.R.V.I.S.",
        "> integridade confirmada. Bem-vindo de volta.",
    )

    /** Personalização recebida do Flutter; os mesmos campos de `ConfigIlha`. */
    data class ConfigIlha(
        val posicao: String = "topoCentro",
        val largura: Float = 220f,
        val altura: Float = 40f,
        val alturaExpandida: Float = 150f,
        val raio: Float = 20f,
        val opacidade: Float = 0.92f,
        val bordaEspessura: Float = 1.6f,
        val brilhoBorda: Float = 0.8f,
        val mostrarHora: Boolean = true,
        val mostrarMidia: Boolean = true,
        val mostrarNotificacoes: Boolean = true,
        val mostrarVoz: Boolean = true,
        val animacoes: Boolean = true,
        val pulsarComMusica: Boolean = true,
        val expandirAoTocar: Boolean = true,
        val autoRecolher: Float = 6f,
        val seguirPersona: Boolean = true,
        val movel: Boolean = true,
        val mostrarAcoes: Boolean = true,
        val acaoLanterna: Boolean = true,
        val acaoMusica: Boolean = true,
        val acaoMicrofone: Boolean = true,
        val acaoJarvis: Boolean = true,
    )

    private val POSICOES = setOf(
        "topoCentro", "topoEsquerda", "topoDireita",
        "baseCentro", "baseEsquerda", "baseDireita",
        "lateralEsquerda", "lateralDireita",
    )

    private var app: Context? = null
    private var gerenciador: WindowManager? = null
    private var vista: IlhaView? = null
    private var layout: WindowManager.LayoutParams? = null
    private var ativo = false
    private var paginaMudouEm = 0L
    private var canal: MethodChannel? = null

    private var config = ConfigIlha()
    private var expandida = false
    private var pagina = 0
    private var animacao: ValueAnimator? = null

    private var voz = ""
    private var hora = ""
    private var data = ""
    private var faixa = ""
    private var artista = ""
    private var tocando = false
    private var controlador: MediaController? = null
    private var notifApp = ""
    private var notifTitulo = ""
    private var notifTexto = ""
    private var notifIntent: PendingIntent? = null
    private var glitch = 0
    private var reparando = false
    private var reparoInicio = 0L
    private var reparoNivel = 0
    private var ultron = false
    private var lanternaAcesa = false
    private var cameraGerenciador: CameraManager? = null
    private var idLanterna: String? = null
    private var movelX = Int.MIN_VALUE
    private var movelY = Int.MIN_VALUE
    private var arrastoInicioX = 0f
    private var arrastoInicioY = 0f
    private var arrastoBaseX = 0
    private var arrastoBaseY = 0
    private var arrastoMoveu = false
    private var arrastandoJanela = false

    private val principal = Handler(Looper.getMainLooper())

    /** Relê hora, música e persona a cada meio segundo. */
    private val tique = object : Runnable {
        override fun run() {
            if (!ativo) return
            atualizarStatus()
            vista?.invalidate()
            principal.postDelayed(this, 500L)
        }
    }

    /** Recolhe a ilha sozinha depois do tempo escolhido. */
    private val recolherSozinha = Runnable {
        if (ativo && expandida && !reparando) recolher()
    }

    /** Fim do reparo: o terminal some e os glitches zeram mesmo sem o Flutter. */
    private val fimDoReparo = Runnable {
        if (reparando) {
            reparando = false
            glitch = 0
            reparoNivel = 0
            recolher()
            vista?.invalidate()
        }
    }

    /** Registra o canal: o Flutter liga, desliga, personaliza e manda o ULTRON. */
    fun registrar(contexto: Context, engine: FlutterEngine) {
        app = contexto.applicationContext
        canal = MethodChannel(engine.dartExecutor.binaryMessenger, CANAL)
        canal?.setMethodCallHandler { chamada, resultado ->
            val base = app
            if (base == null) {
                resultado.success(mapOf("motivo" to "sem_contexto"))
                return@setMethodCallHandler
            }
            when (chamada.method) {
                "estado" -> resultado.success(estado())
                "mostrar" -> {
                    val mapa = chamada.argument<Map<*, *>>("config")
                    if (mapa != null) {
                        config = lerConfigDoMapa(mapa)
                        salvarConfig(base, config)
                    }
                    resultado.success(mostrar(base))
                }
                "esconder" -> resultado.success(esconder())
                "aplicarConfig" -> {
                    val mapa = chamada.argument<Map<*, *>>("config")
                    if (mapa != null) {
                        val anterior = config
                        config = lerConfigDoMapa(mapa)
                        salvarConfig(base, config)
                        if (!config.movel || config.posicao != anterior.posicao) {
                            limparPosicaoMovel(base)
                        }
                        if (ativo) {
                            removerJanela()
                            mostrarJanela(base)
                        }
                    }
                    resultado.success(estado())
                }
                "voz" -> {
                    definirVoz(chamada.argument<String>("voz").orEmpty())
                    resultado.success(estado())
                }
                "glitch" -> {
                    definirGlitch((chamada.argument<Int>("nivel") ?: 0).coerceIn(0, 3))
                    resultado.success(estado())
                }
                "reparo" -> {
                    definirReparo(
                        chamada.argument<Boolean>("ativo") == true,
                        (chamada.argument<Int>("nivel") ?: 0).coerceIn(0, 3),
                    )
                    resultado.success(estado())
                }
                "abrirAjusteSobreposicao" -> {
                    abrirAjuste(base)
                    resultado.success(null)
                }
                else -> resultado.notImplemented()
            }
        }
    }

    /** Estado atual, do jeito que a tela e os testes esperam. */
    fun estado(): Map<String, Any> = mapOf(
        "ativo" to ativo,
        "permissao" to (app?.let { podeSobrepor(it) } ?: false),
        "hora" to hora,
        "faixa" to faixa,
        "artista" to artista,
        "tocando" to tocando,
        "voz" to voz,
        "notificacaoApp" to notifApp,
        "notificacaoTitulo" to notifTitulo,
        "notificacaoTexto" to notifTexto,
        "glitch" to glitch,
        "reparando" to reparando,
        "lanterna" to lanternaAcesa,
        "mudo" to (app?.let { KwsForegroundService.mudoDe(it) } ?: false),
        "motivo" to "",
    )

    /** Mostra a ilha. Chamar duas vezes não cria duas ilhas. */
    fun mostrar(contexto: Context): Map<String, Any> {
        val base = contexto.applicationContext
        app = base
        if (!podeSobrepor(base)) {
            return estado() + mapOf("motivo" to "sem_permissao", "ativo" to false)
        }
        if (ativo) {
            JarvisIlhaService.iniciar(base)
            return estado()
        }
        config = lerConfigSalva(base, config)
        lerPosicaoMovel(base, config)
        val resultado = mostrarJanela(base)
        if (resultado["ativo"] == true) {
            salvarAtivo(base, true)
            JarvisIlhaService.iniciar(base)
        }
        return resultado
    }

    /**
     * Reabre a ilha quando o processo acorda sem o Flutter (serviço da ilha ou
     * listener de notificações). Só faz algo se a ilha foi deixada ligada.
     */
    fun iniciarSeSalva(contexto: Context, iniciarServico: Boolean = true) {
        val base = contexto.applicationContext
        app = base
        if (ativo) return
        if (!lerAtivo(base) || !podeSobrepor(base)) return
        config = lerConfigSalva(base, config)
        lerPosicaoMovel(base, config)
        mostrarJanela(base)
        if (iniciarServico) JarvisIlhaService.iniciar(base)
    }

    /** Guarda se a ilha estava ligada para reabrir com o app fechado. */
    private fun salvarAtivo(base: Context, valor: Boolean) {
        try {
            base.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("ativo", valor).apply()
        } catch (_: Exception) {
            // Sem armazenamento a ilha vale só nesta sessão.
        }
    }

    private fun lerAtivo(base: Context): Boolean = try {
        base.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean("ativo", false)
    } catch (_: Exception) {
        false
    }

    /** O JARVIS Nova está ligado em “Acesso a notificações”? */
    fun acessoNotificacoesAtivo(contexto: Context): Boolean = try {
        val habilitados = Settings.Secure.getString(
            contexto.contentResolver, "enabled_notification_listeners"
        ) ?: ""
        val nome = JarvisNotificacaoListener::class.java.name
        habilitados.contains("${contexto.packageName}/$nome") ||
            habilitados.contains("${contexto.packageName}/.JarvisNotificacaoListener")
    } catch (_: Exception) {
        false
    }

    /** Lê o deslocamento salvo quando a ilha é móvel. */
    private fun lerPosicaoMovel(base: Context, cfg: ConfigIlha) {
        if (!cfg.movel) {
            movelX = Int.MIN_VALUE
            movelY = Int.MIN_VALUE
            return
        }
        try {
            val prefs = base.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val x = prefs.getInt("offsetX", Int.MIN_VALUE)
            val y = prefs.getInt("offsetY", Int.MIN_VALUE)
            movelX = x
            movelY = y
        } catch (_: Exception) {
            movelX = Int.MIN_VALUE
            movelY = Int.MIN_VALUE
        }
    }

    private fun limparPosicaoMovel(base: Context) {
        movelX = Int.MIN_VALUE
        movelY = Int.MIN_VALUE
        try {
            base.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .remove("offsetX")
                .remove("offsetY")
                .apply()
        } catch (_: Exception) {
            // Sem armazenamento vale o ponto de âncora.
        }
    }

    /** Guarda onde a ilha ficou depois de arrastada. */
    private fun salvarPosicaoMovel(base: Context) {
        if (!config.movel) return
        val l = layout ?: return
        movelX = l.x
        movelY = l.y
        try {
            base.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putInt("offsetX", l.x)
                .putInt("offsetY", l.y)
                .apply()
        } catch (_: Exception) {
            // Sem armazenamento a ilha fica onde está nesta sessão.
        }
    }

    private fun mostrarJanela(base: Context): Map<String, Any> {
        val gerenciadorJanelas =
            base.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                ?: return estado() + mapOf("motivo" to "falhou", "ativo" to false)
        val densidade = base.resources.displayMetrics.density
        fun dp(valor: Float) = (valor * densidade).roundToInt()
        val larguraPx = dp(config.largura)
        val alturaPx = dp(if (expandida || reparando) config.alturaExpandida else config.altura)
        val parametros = WindowManager.LayoutParams(
            larguraPx,
            alturaPx,
            tipoSobreposicao(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        )
        posicionar(parametros, base, larguraPx, alturaPx)
        val desenho = IlhaView(base).apply {
            aoTocar = { x, y -> tratarToque(x, y) }
            aoArrastarPagina = { direcao -> trocarPagina(direcao) }
            aoTocarControle = { acao -> tratarControle(acao) }
            aoIniciarArrasto = { x, y -> iniciarArrasto(x, y) }
            aoMoverArrasto = { x, y -> moverArrasto(x, y) }
            aoSoltarArrasto = { soltarArrasto() }
        }
        return try {
            gerenciadorJanelas.addView(desenho, parametros)
            gerenciador = gerenciadorJanelas
            vista = desenho
            layout = parametros
            ativo = true
            salvarAtivo(base, true)
            paginaMudouEm = 0L
            expandida = reparando
            if (reparando) {
                val decorrido = SystemClock.uptimeMillis() - reparoInicio
                principal.postDelayed(
                    fimDoReparo,
                    (DURACAO_REPARO_MS - decorrido).coerceAtLeast(0L),
                )
            }
            pagina = paginaInicial()
            atualizarStatus()
            sincronizarVista()
            principal.removeCallbacks(tique)
            principal.post(tique)
            estado()
        } catch (_: Exception) {
            limpar()
            estado() + mapOf("motivo" to "falhou", "ativo" to false)
        }
    }

    /** Tira a ilha da tela e esquece a janela. */
    fun esconder(): Map<String, Any> {
        app?.let {
            salvarAtivo(it, false)
            JarvisIlhaService.parar(it)
        }
        removerJanela()
        limpar()
        return estado()
    }

    /** Abre a tela do Android para autorizar o acesso às notificações. */
    private fun abrirAjusteNotificacoes() {
        val base = app ?: return
        try {
            base.startActivity(
                Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            recolher()
        } catch (_: Exception) {
            aviso(base, "Não consegui abrir o acesso às notificações.")
        }
    }

    private fun removerJanela() {
        principal.removeCallbacks(tique)
        principal.removeCallbacks(recolherSozinha)
        principal.removeCallbacks(fimDoReparo)
        animacao?.cancel()
        animacao = null
        val gerenciadorJanelas = gerenciador
        val desenho = vista
        if (gerenciadorJanelas != null && desenho != null) {
            try {
                gerenciadorJanelas.removeView(desenho)
            } catch (_: Exception) {
                // Já removida pelo sistema.
            }
        }
    }

    private fun limpar() {
        ativo = false
        expandida = false
        glitch = 0
        reparando = false
        reparoNivel = 0
        vista = null
        layout = null
        gerenciador = null
    }

    /** O Flutter avisa o estado falado: ouvindo, pensando ou falando. */
    fun definirVoz(valor: String) {
        voz = valor.trim()
        atualizarStatus()
        vista?.invalidate()
    }

    /** Glitches vermelhos: 0 apaga, 1 e 2 avançam, 3 é a invasão dominando. */
    fun definirGlitch(nivel: Int) {
        glitch = nivel.coerceIn(0, 3)
        vista?.invalidate()
    }

    /** Abre (e fecha sozinho) o terminal de reparo do JARVIS na ilha. */
    fun definirReparo(ativoReparo: Boolean, nivel: Int) {
        principal.removeCallbacks(fimDoReparo)
        if (!ativoReparo) {
            reparando = false
            reparoNivel = 0
            vista?.invalidate()
            if (ativo && expandida) agendarRecolhimento()
            return
        }
        reparando = true
        reparoInicio = SystemClock.uptimeMillis()
        reparoNivel = nivel.coerceIn(0, 3)
        if (glitch == 0 && reparoNivel > 0) glitch = reparoNivel
        if (ativo && !expandida) expandir(false)
        principal.postDelayed(fimDoReparo, DURACAO_REPARO_MS)
        vista?.invalidate()
    }

    /**
     * O listener de notificações entrega aqui a última notificação recebida.
     * A ilha abre na página dela e volta a recolher sozinha; o toque abre o
     * app de origem pelo PendingIntent da própria notificação.
     */
    fun aoReceberNotificacao(
        contexto: Context,
        nomeApp: String,
        titulo: String,
        texto: String,
        intent: PendingIntent?,
    ) {
        notifApp = nomeApp.trim()
        notifTitulo = titulo.trim()
        notifTexto = texto.trim()
        notifIntent = intent
        // Processo acordado pelo listener com o app fechado: reabre a ilha
        // salva antes de mostrar a notificação.
        if (!ativo) iniciarSeSalva(contexto)
        if (!ativo || !config.mostrarNotificacoes) return
        val paginas = paginasDe(config)
        val indice = paginas.indexOf("notificacao")
        val novaPagina = if (indice >= 0) indice else 0
        if (novaPagina != pagina) paginaMudouEm = SystemClock.uptimeMillis()
        pagina = novaPagina
        expandir(true)
    }

    /** Relê o que está tocando, a hora e a persona (azul ou vermelho). */
    private fun atualizarStatus() {
        val base = app ?: return
        val agora = Date()
        hora = SimpleDateFormat("HH:mm", Locale.getDefault()).format(agora)
        data = SimpleDateFormat("EEE, d 'de' MMM", Locale("pt", "BR")).format(agora)
        ultron = config.seguirPersona && JarvisTema.ehUltron(base)
        val (titulo, artistaLido, tocandoAgora, controladorLido) = lerMidia(base)
        faixa = titulo
        artista = artistaLido
        tocando = tocandoAgora
        controlador = controladorLido
        vista?.let { sincronizarVista(it) }
    }

    private fun sincronizarVista(destino: IlhaView? = vista) {
        val alvo = destino ?: return
        alvo.config = config
        alvo.expandida = expandida
        alvo.paginas = paginasDe(config)
        val paginaAntiga = alvo.pagina
        alvo.pagina = if (alvo.paginas.isEmpty()) {
            0
        } else {
            ((pagina % alvo.paginas.size) + alvo.paginas.size) % alvo.paginas.size
        }
        if (alvo.pagina != paginaAntiga) paginaMudouEm = SystemClock.uptimeMillis()
        alvo.hora = hora
        alvo.data = data
        alvo.faixa = faixa
        alvo.artista = artista
        alvo.tocando = tocando
        alvo.voz = voz
        alvo.ultron = ultron
        alvo.notifApp = notifApp
        alvo.notifTitulo = notifTitulo
        alvo.notifTexto = notifTexto
        alvo.acoes = acoesDe(config)
        alvo.lanternaAcesa = lanternaAcesa
        alvo.mudo = app?.let { KwsForegroundService.mudoDe(it) } ?: false
        alvo.paginaMudouEm = paginaMudouEm
        alvo.semAcessoNotificacoes = app?.let { !acessoNotificacoesAtivo(it) } ?: false
        alvo.glitch = glitch
        alvo.reparando = reparando
        alvo.reparoInicio = reparoInicio
        alvo.reparoNivel = reparoNivel
        alvo.linhasReparo = LINHAS_REPARO
        alvo.duracaoReparoMs = DURACAO_REPARO_MS
        alvo.invalidate()
    }

    private fun lerMidia(
        base: Context,
    ): QuatroMidia {
        val gerenciadorSessoes =
            base.getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager
                ?: return QuatroMidia("", "", false, null)
        val componente = ComponentName(base, JarvisNotificacaoListener::class.java)
        return try {
            val sessoes = gerenciadorSessoes.getActiveSessions(componente)
            val sessao = sessoes.firstOrNull {
                it.playbackState?.state == PlaybackState.STATE_PLAYING
            } ?: sessoes.firstOrNull() ?: return QuatroMidia("", "", false, null)
            val titulo = sessao.metadata
                ?.getString(MediaMetadata.METADATA_KEY_TITLE)
                .orEmpty()
            val artista = sessao.metadata
                ?.getString(MediaMetadata.METADATA_KEY_ARTIST)
                .orEmpty()
            QuatroMidia(
                titulo,
                artista,
                sessao.playbackState?.state == PlaybackState.STATE_PLAYING,
                sessao,
            )
        } catch (_: Exception) {
            // Sem acesso às notificações o Android esconde as sessões.
            QuatroMidia("", "", false, null)
        }
    }

    private data class QuatroMidia(
        val titulo: String,
        val artista: String,
        val tocando: Boolean,
        val controlador: MediaController?,
    )

    /** Um botão da ilha: controle de música ou ação rápida, conforme a página. */
    private fun tratarControle(acao: String) {
        val desenho = vista ?: return
        if (desenho.paginaAtual() == "acoes") {
            executarAcaoRapida(acao)
        } else {
            controleMidia(acao)
        }
    }

    /** Ações rápidas: lanterna, Spotify, mudo do microfone e abrir o JARVIS. */
    private fun executarAcaoRapida(acao: String) {
        val base = app ?: return
        when (acao) {
            "lanterna" -> alternarLanterna(base)
            "musica" -> tocarNoSpotify(base)
            "microfone" -> alternarMicrofone(base)
            "jarvis" -> abrirJarvis(base)
        }
    }

    /**
     * Mudo do microfone pela ilha. O mudo fica gravado no aparelho e o serviço
     * de escuta é encerrado; o JARVIS só volta a ouvir quando a pessoa tocar
     * de novo aqui (ou desmutar na tela principal).
     */
    private fun alternarMicrofone(base: Context) {
        val alvo = !KwsForegroundService.mudoDe(base)
        KwsForegroundService.definirMudo(base, alvo, retomar = true)
        aviso(
            base,
            if (alvo) "Microfone mudo. O JARVIS não escuta até você desmutar."
            else "Microfone liberado. O JARVIS voltou a escutar."
        )
        sincronizarVista()
    }

    /** Liga e desliga a lanterna pela câmera traseira, sem permissão de câmera. */
    private fun alternarLanterna(base: Context) {
        try {
            val ger = cameraGerenciador
                ?: (base.getSystemService(Context.CAMERA_SERVICE) as? CameraManager)?.also {
                    cameraGerenciador = it
                }
            if (ger == null) {
                aviso(base, "Lanterna indisponível neste aparelho.")
                return
            }
            val id = idLanterna ?: ger.cameraIdList.firstOrNull { cameraId ->
                try {
                    ger.getCameraCharacteristics(cameraId)
                        .get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
                } catch (_: Exception) {
                    false
                }
            }?.also { idLanterna = it }
            if (id == null) {
                aviso(base, "Este aparelho não tem lanterna.")
                return
            }
            val alvo = !lanternaAcesa
            ger.setTorchMode(id, alvo)
            lanternaAcesa = alvo
            aviso(base, if (alvo) "Lanterna ligada." else "Lanterna desligada.")
            sincronizarVista()
        } catch (_: Exception) {
            aviso(base, "Não foi possível mexer na lanterna agora.")
        }
    }

    /** Abre o Spotify e manda tocar a música pela tecla de mídia. */
    private fun tocarNoSpotify(base: Context) {
        val intent = try {
            base.packageManager.getLaunchIntentForPackage("com.spotify.music")
        } catch (_: Exception) {
            null
        }
        if (intent == null) {
            aviso(base, "O Spotify não está instalado neste aparelho.")
            return
        }
        try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            base.startActivity(intent)
            val audio = base.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            principal.postDelayed({
                try {
                    audio?.dispatchMediaKeyEvent(
                        KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_MEDIA_PLAY)
                    )
                    audio?.dispatchMediaKeyEvent(
                        KeyEvent(KeyEvent.ACTION_UP, KeyEvent.KEYCODE_MEDIA_PLAY)
                    )
                } catch (_: Exception) {
                    // O Spotify abriu, mas não aceitou a tecla de tocar.
                }
            }, 1100L)
        } catch (_: Exception) {
            aviso(base, "Não foi possível abrir o Spotify.")
        }
    }

    /** Abre o app do JARVIS. */
    private fun abrirJarvis(base: Context) {
        try {
            val intent = base.packageManager.getLaunchIntentForPackage(base.packageName) ?: return
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            base.startActivity(intent)
            recolher()
        } catch (_: Exception) {
            aviso(base, "Não foi possível abrir o JARVIS.")
        }
    }

    /** Tocar, pausar, próxima e anterior pela sessão de mídia ativa. */
    fun controleMidia(acao: String) {
        val base = app ?: return
        val alvo = controlador ?: lerMidia(base).controlador
        val transporte = alvo?.transportControls
        if (transporte == null) {
            aviso(base, "Nenhuma música ativa para controlar.")
            return
        }
        try {
            when (acao) {
                "anterior" -> transporte.skipToPrevious()
                "proxima" -> transporte.skipToNext()
                "alternar" -> if (tocando) transporte.pause() else transporte.play()
            }
            principal.postDelayed({ atualizarStatus(); vista?.invalidate() }, 350L)
        } catch (_: Exception) {
            aviso(base, "O app da música recusou o controle.")
        }
    }

    private fun abrirNotificacao() {
        val base = app ?: return
        val intent = notifIntent
        if (intent != null) {
            try {
                intent.send()
                recolher()
                return
            } catch (_: Exception) {
                // PendingIntent expirado: cai no app do JARVIS.
            }
        }
        aviso(base, "A notificação não está mais disponível.")
    }

    private fun tratarToque(x: Float, y: Float) {
        if (reparando) return
        val desenho = vista ?: return
        if (expandida) {
            val acao = desenho.acaoDoControle(x, y)
            if (acao.isNotEmpty()) {
                tratarControle(acao)
                agendarRecolhimento()
                return
            }
            if (desenho.paginaAtual() == "notificacao") {
                if (notifIntent != null) {
                    abrirNotificacao()
                } else if (app?.let { !acessoNotificacoesAtivo(it) } == true) {
                    abrirAjusteNotificacoes()
                } else {
                    abrirNotificacao()
                }
                return
            }
            recolher()
            return
        }
        if (config.expandirAoTocar) expandir(false)
    }

    /** Arrasto da janela inteira quando a ilha é móvel e está recolhida. */
    private fun iniciarArrasto(x: Float, y: Float) {
        val l = layout ?: return
        arrastoInicioX = x
        arrastoInicioY = y
        arrastoBaseX = l.x
        arrastoBaseY = l.y
        arrastoMoveu = false
        arrastandoJanela = true
    }

    private fun moverArrasto(x: Float, y: Float) {
        val l = layout ?: return
        val base = app ?: return
        val g = gerenciador ?: return
        val desenho = vista ?: return
        val metricas = base.resources.displayMetrics
        val nx = (arrastoBaseX + (x - arrastoInicioX).toInt())
            .coerceIn(0, max(0, metricas.widthPixels - l.width))
        val ny = (arrastoBaseY + (y - arrastoInicioY).toInt())
            .coerceIn(0, max(0, metricas.heightPixels - l.height))
        l.gravity = Gravity.TOP or Gravity.START
        l.x = nx
        l.y = ny
        movelX = nx
        movelY = ny
        arrastoMoveu = true
        aplicarLayout(g, desenho, l)
    }

    private fun soltarArrasto() {
        if (!arrastandoJanela) return
        arrastandoJanela = false
        if (!arrastoMoveu) return
        app?.let { salvarPosicaoMovel(it) }
    }

    private fun paginaInicial(): Int {
        val paginas = paginasDe(config)
        val acoes = paginas.indexOf("acoes")
        if (acoes >= 0) return acoes
        val midia = paginas.indexOf("midia")
        return if (midia >= 0) midia else 0
    }

    private fun trocarPagina(direcao: Int) {
        if (!ativo || reparando) return
        val paginas = paginasDe(config)
        if (paginas.size <= 1) return
        if (!expandida) expandir(false)
        pagina = ((pagina + direcao) % paginas.size + paginas.size) % paginas.size
        agendarRecolhimento()
        sincronizarVista()
    }

    private fun expandir(automatica: Boolean) {
        if (!ativo) return
        expandida = true
        sincronizarVista()
        animarJanela(dp(config.largura), dp(config.alturaExpandida))
        if (!automatica || !reparando) agendarRecolhimento()
    }

    private fun recolher() {
        if (!ativo) return
        principal.removeCallbacks(recolherSozinha)
        expandida = false
        sincronizarVista()
        animarJanela(dp(config.largura), dp(config.altura))
    }

    private fun agendarRecolhimento() {
        principal.removeCallbacks(recolherSozinha)
        if (!ativo || !expandida || reparando) return
        val espera = (config.autoRecolher.coerceIn(2f, 20f) * 1000f).toLong()
        principal.postDelayed(recolherSozinha, espera)
    }

    private fun animarJanela(alvoLargura: Int, alvoAltura: Int) {
        val parametros = layout ?: return
        val desenho = vista ?: return
        val gerenciadorJanelas = gerenciador ?: return
        animacao?.cancel()
        if (!config.animacoes) {
            parametros.width = alvoLargura
            parametros.height = alvoAltura
            app?.let { posicionar(parametros, it, alvoLargura, alvoAltura) }
            aplicarLayout(gerenciadorJanelas, desenho, parametros)
            return
        }
        val larguraInicial = parametros.width
        val alturaInicial = parametros.height
        animacao = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 220L
            addUpdateListener { valor ->
                val fator = valor.animatedValue as Float
                parametros.width =
                    (larguraInicial + (alvoLargura - larguraInicial) * fator).toInt()
                parametros.height =
                    (alturaInicial + (alvoAltura - alturaInicial) * fator).toInt()
                app?.let {
                    posicionar(parametros, it, parametros.width, parametros.height)
                }
                aplicarLayout(gerenciadorJanelas, desenho, parametros)
            }
            start()
        }
    }

    private fun aplicarLayout(
        gerenciadorJanelas: WindowManager,
        desenho: View,
        parametros: WindowManager.LayoutParams,
    ) {
        try {
            gerenciadorJanelas.updateViewLayout(desenho, parametros)
        } catch (_: Exception) {
            // Janela removida no meio da animação.
        }
    }

    /** As ações rápidas ligadas na personalização. */
    fun acoesDe(cfg: ConfigIlha): List<String> {
        val lista = mutableListOf<String>()
        if (!cfg.mostrarAcoes) return lista
        if (cfg.acaoLanterna) lista.add("lanterna")
        if (cfg.acaoMusica) lista.add("musica")
        if (cfg.acaoMicrofone) lista.add("microfone")
        if (cfg.acaoJarvis) lista.add("jarvis")
        return lista
    }

    /** As páginas abertas, na ordem do gesto; sem conteúdo vira só o relógio. */
    fun paginasDe(cfg: ConfigIlha): List<String> {
        val lista = mutableListOf<String>()
        if (acoesDe(cfg).isNotEmpty()) lista.add("acoes")
        if (cfg.mostrarMidia) lista.add("midia")
        if (cfg.mostrarNotificacoes) lista.add("notificacao")
        if (cfg.mostrarHora) lista.add("relogio")
        if (lista.isEmpty()) lista.add("relogio")
        return lista
    }

    private fun lerConfigDoMapa(mapa: Map<*, *>): ConfigIlha {
        fun numero(chave: String, padrao: Float): Float {
            val valor = mapa[chave]
            return if (valor is Number) valor.toFloat() else padrao
        }

        fun ligado(chave: String, padrao: Boolean): Boolean {
            val valor = mapa[chave]
            return if (valor is Boolean) valor else padrao
        }

        val posicao = mapa["posicao"]?.toString()?.takeIf { it in POSICOES }
            ?: "topoCentro"
        val altura = numero("altura", 40f).coerceIn(32f, 64f)
        val aberta = numero("alturaExpandida", 150f).coerceIn(110f, 240f)
        return ConfigIlha(
            posicao = posicao,
            largura = numero("largura", 220f).coerceIn(160f, 360f),
            altura = altura,
            alturaExpandida = max(aberta, altura + 40f).coerceAtMost(240f),
            raio = numero("raio", 20f).coerceIn(0f, 32f),
            opacidade = numero("opacidade", 0.92f).coerceIn(0.35f, 1f),
            bordaEspessura = numero("bordaEspessura", 1.6f).coerceIn(0f, 5f),
            brilhoBorda = numero("brilhoBorda", 0.8f).coerceIn(0f, 1f),
            mostrarHora = ligado("mostrarHora", true),
            mostrarMidia = ligado("mostrarMidia", true),
            mostrarNotificacoes = ligado("mostrarNotificacoes", true),
            mostrarVoz = ligado("mostrarVoz", true),
            animacoes = ligado("animacoes", true),
            pulsarComMusica = ligado("pulsarComMusica", true),
            expandirAoTocar = ligado("expandirAoTocar", true),
            autoRecolher = numero("autoRecolher", 6f).coerceIn(2f, 20f),
            seguirPersona = ligado("seguirPersona", true),
            movel = ligado("movel", true),
            mostrarAcoes = ligado("mostrarAcoes", true),
            acaoLanterna = ligado("acaoLanterna", true),
            acaoMusica = ligado("acaoMusica", true),
            acaoMicrofone = ligado("acaoMicrofone", true),
            acaoJarvis = ligado("acaoJarvis", true),
        )
    }

    private fun salvarConfig(base: Context, cfg: ConfigIlha) {
        try {
            base.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("posicao", cfg.posicao)
                .putFloat("largura", cfg.largura)
                .putFloat("altura", cfg.altura)
                .putFloat("alturaExpandida", cfg.alturaExpandida)
                .putFloat("raio", cfg.raio)
                .putFloat("opacidade", cfg.opacidade)
                .putFloat("bordaEspessura", cfg.bordaEspessura)
                .putFloat("brilhoBorda", cfg.brilhoBorda)
                .putBoolean("mostrarHora", cfg.mostrarHora)
                .putBoolean("mostrarMidia", cfg.mostrarMidia)
                .putBoolean("mostrarNotificacoes", cfg.mostrarNotificacoes)
                .putBoolean("mostrarVoz", cfg.mostrarVoz)
                .putBoolean("animacoes", cfg.animacoes)
                .putBoolean("pulsarComMusica", cfg.pulsarComMusica)
                .putBoolean("expandirAoTocar", cfg.expandirAoTocar)
                .putFloat("autoRecolher", cfg.autoRecolher)
                .putBoolean("seguirPersona", cfg.seguirPersona)
                .putBoolean("movel", cfg.movel)
                .putBoolean("mostrarAcoes", cfg.mostrarAcoes)
                .putBoolean("acaoLanterna", cfg.acaoLanterna)
                .putBoolean("acaoMusica", cfg.acaoMusica)
                .putBoolean("acaoMicrofone", cfg.acaoMicrofone)
                .putBoolean("acaoJarvis", cfg.acaoJarvis)
                .apply()
        } catch (_: Exception) {
            // Sem armazenamento a escolha vale só nesta abertura.
        }
    }

    /** Lida quando a tela manda mostrar sem config: o que ficou salvo. */
    private fun lerConfigSalva(base: Context, atual: ConfigIlha): ConfigIlha {
        return try {
            val prefs = base.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            ConfigIlha(
                posicao = prefs.getString("posicao", atual.posicao)
                    ?.takeIf { it in POSICOES } ?: atual.posicao,
                largura = prefs.getFloat("largura", atual.largura)
                    .coerceIn(160f, 360f),
                altura = prefs.getFloat("altura", atual.altura)
                    .coerceIn(32f, 64f),
                alturaExpandida = prefs.getFloat(
                    "alturaExpandida", atual.alturaExpandida
                ).coerceIn(110f, 240f),
                raio = prefs.getFloat("raio", atual.raio).coerceIn(0f, 32f),
                opacidade = prefs.getFloat("opacidade", atual.opacidade)
                    .coerceIn(0.35f, 1f),
                bordaEspessura = prefs.getFloat(
                    "bordaEspessura", atual.bordaEspessura
                ).coerceIn(0f, 5f),
                brilhoBorda = prefs.getFloat("brilhoBorda", atual.brilhoBorda)
                    .coerceIn(0f, 1f),
                mostrarHora = prefs.getBoolean("mostrarHora", atual.mostrarHora),
                mostrarMidia = prefs.getBoolean("mostrarMidia", atual.mostrarMidia),
                mostrarNotificacoes = prefs.getBoolean(
                    "mostrarNotificacoes", atual.mostrarNotificacoes
                ),
                mostrarVoz = prefs.getBoolean("mostrarVoz", atual.mostrarVoz),
                animacoes = prefs.getBoolean("animacoes", atual.animacoes),
                pulsarComMusica = prefs.getBoolean(
                    "pulsarComMusica", atual.pulsarComMusica
                ),
                expandirAoTocar = prefs.getBoolean(
                    "expandirAoTocar", atual.expandirAoTocar
                ),
                autoRecolher = prefs.getFloat("autoRecolher", atual.autoRecolher)
                    .coerceIn(2f, 20f),
                seguirPersona = prefs.getBoolean(
                    "seguirPersona", atual.seguirPersona
                ),
                movel = prefs.getBoolean("movel", atual.movel),
                mostrarAcoes = prefs.getBoolean("mostrarAcoes", atual.mostrarAcoes),
                acaoLanterna = prefs.getBoolean("acaoLanterna", atual.acaoLanterna),
                acaoMusica = prefs.getBoolean("acaoMusica", atual.acaoMusica),
                acaoMicrofone = prefs.getBoolean("acaoMicrofone", atual.acaoMicrofone),
                acaoJarvis = prefs.getBoolean("acaoJarvis", atual.acaoJarvis),
            )
        } catch (_: Exception) {
            atual
        }
    }

    private fun tipoSobreposicao(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

    private fun podeSobrepor(base: Context): Boolean = try {
        Settings.canDrawOverlays(base)
    } catch (_: Exception) {
        false
    }

    private fun abrirAjuste(base: Context) {
        try {
            base.startActivity(
                Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:" + base.packageName),
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (_: Exception) {
            aviso(base, "Abra Ajustes › Apps › JARVIS Nova › Exibir sobre outros apps.")
        }
    }

    private fun aviso(base: Context, texto: String) {
        try {
            Toast.makeText(base, texto, Toast.LENGTH_SHORT).show()
        } catch (_: Exception) {
            // Sem janela para o toast; a ação já falhou ou já aconteceu.
        }
    }

    private fun dp(valor: Float): Int =
        (valor * (app?.resources?.displayMetrics?.density ?: 1f)).roundToInt()

    private fun topoDaTela(base: Context): Int {
        val id = base.resources.getIdentifier("status_bar_height", "dimen", "android")
        val altura = if (id > 0) base.resources.getDimensionPixelSize(id) else 0
        return if (altura > 0) altura else dp(26f)
    }

    private fun alturaDaBarraNavegacao(base: Context): Int = try {
        val id = base.resources.getIdentifier("navigation_bar_height", "dimen", "android")
        val altura = if (id > 0) base.resources.getDimensionPixelSize(id) else 0
        if (altura > 0) altura else dp(12f)
    } catch (_: Exception) {
        dp(12f)
    }

    /** Põe a janela na âncora escolhida (topo, base ou lateral) ou onde foi arrastada. */
    private fun posicionar(
        parametros: WindowManager.LayoutParams,
        base: Context,
        larguraPx: Int,
        alturaPx: Int,
    ) {
        val metricas = base.resources.displayMetrics
        parametros.gravity = Gravity.TOP or Gravity.START
        if (config.movel && movelX != Int.MIN_VALUE && movelY != Int.MIN_VALUE) {
            parametros.x = movelX.coerceIn(0, max(0, metricas.widthPixels - larguraPx))
            parametros.y = movelY.coerceIn(0, max(0, metricas.heightPixels - alturaPx))
            return
        }
        val folga = dp(8f)
        val folgaLateral = dp(2f)
        parametros.x = when (config.posicao) {
            "topoEsquerda", "baseEsquerda" -> folga
            "lateralEsquerda" -> folgaLateral
            "topoDireita", "baseDireita" ->
                max(folga, metricas.widthPixels - larguraPx - folga)
            "lateralDireita" ->
                max(folgaLateral, metricas.widthPixels - larguraPx - folgaLateral)
            else -> max(folga, (metricas.widthPixels - larguraPx) / 2)
        }
        parametros.y = when (config.posicao) {
            "baseCentro", "baseEsquerda", "baseDireita" -> max(
                topoDaTela(base) + folga,
                metricas.heightPixels - alturaPx - alturaDaBarraNavegacao(base) - folga,
            )
            "lateralEsquerda", "lateralDireita" -> max(
                topoDaTela(base) + folga,
                (metricas.heightPixels - alturaPx) / 2,
            )
            else -> topoDaTela(base) + dp(6f)
        }
    }
}

/**
 * Desenho da ilha: pílula de HUD do JARVIS — reator arc no canto, nome
 * espaçado, moldura com cantos acesos, brilho azul e linhas de varredura.
 * Vermelha no modo ULTRON. O conteúdo vem por página (música, notificação e
 * relógio); os glitches vermelhos e o terminal de reparo são desenhados por
 * cima. Nada é bitmap.
 */
private class IlhaView(contexto: Context) : View(contexto) {
    var aoTocar: ((Float, Float) -> Unit)? = null
    var aoArrastarPagina: ((Int) -> Unit)? = null
    var aoTocarControle: ((String) -> Unit)? = null
    var aoIniciarArrasto: ((Float, Float) -> Unit)? = null
    var aoMoverArrasto: ((Float, Float) -> Unit)? = null
    var aoSoltarArrasto: (() -> Unit)? = null

    var config = JarvisIlha.ConfigIlha()
    var expandida = false
    var paginas: List<String> = listOf("midia", "notificacao", "relogio")
    var pagina = 0
    var hora = ""
    var data = ""
    var faixa = ""
    var artista = ""
    var tocando = false
    var voz = ""
    var ultron = false
    var notifApp = ""
    var notifTitulo = ""
    var notifTexto = ""
    var acoes: List<String> = listOf("lanterna", "musica", "microfone", "jarvis")
    var lanternaAcesa = false
    var mudo = false
    var paginaMudouEm = 0L
    var semAcessoNotificacoes = false
    var glitch = 0
    var reparando = false
    var reparoInicio = 0L
    var reparoNivel = 0
    var linhasReparo: List<String> = emptyList()
    var duracaoReparoMs = 4_800L

    private val densidade = resources.displayMetrics.density
    private val sp = resources.displayMetrics.scaledDensity
    private val fundo = Paint(Paint.ANTI_ALIAS_FLAG)
    private val realce = Paint(Paint.ANTI_ALIAS_FLAG)
    private val borda = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
    }
    private val arco = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
    }
    private val resplandor = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
    }
    private val texto = TextPaint(Paint.ANTI_ALIAS_FLAG)
    private val textoForte = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
    }
    private val mono = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
    }
    private val retangulo = RectF()
    private val caminho = Path()
    private val forma = Paint(Paint.ANTI_ALIAS_FLAG)
    private val halo = Paint(Paint.ANTI_ALIAS_FLAG)

    private var inicioX = 0f
    private var inicioY = 0f
    private var mexeuX = 0f
    private var mexeuY = 0f
    private var toqueRawX = 0f
    private var toqueRawY = 0f
    private var podeArrastarJanela = false
    private var arrastandoJanela = false

    private fun dp(valor: Float): Float = valor * densidade

    private fun corBase(): Int =
        if (ultron) Color.rgb(26, 6, 8) else Color.rgb(8, 16, 28)

    private fun corDestaque(): Int =
        if (ultron) Color.rgb(255, 77, 61) else Color.rgb(85, 223, 255)

    private fun comAlfa(cor: Int, alfa: Float): Int = Color.argb(
        (alfa.coerceIn(0f, 1f) * 255f).toInt(),
        Color.red(cor),
        Color.green(cor),
        Color.blue(cor),
    )


    private fun pilula(
        canvas: Canvas,
        esquerda: Float,
        topo: Float,
        direita: Float,
        base: Float,
        raio: Float,
        pincel: Paint,
    ) {
        if (direita <= esquerda || base <= topo) return
        retangulo.set(esquerda, topo, direita, base)
        canvas.drawRoundRect(retangulo, raio, raio, pincel)
    }

    private fun larguraEspacado(valor: String, pincel: TextPaint, espaco: Float): Float {
        if (valor.isEmpty()) return 0f
        var total = 0f
        for (letra in valor) total += pincel.measureText(letra.toString()) + espaco
        return total - espaco
    }

    private fun desenharEspacado(
        canvas: Canvas,
        valor: String,
        x: Float,
        baseY: Float,
        pincel: TextPaint,
        espaco: Float,
    ): Float {
        var cursor = x
        for (letra in valor) {
            val textoLetra = letra.toString()
            canvas.drawText(textoLetra, cursor, baseY, pincel)
            cursor += pincel.measureText(textoLetra) + espaco
        }
        return cursor - espaco
    }

    fun paginaAtual(): String =
        if (paginas.isEmpty()) "relogio" else paginas[pagina % paginas.size]

    private fun paginasAtivas(): List<String> =
        if (paginas.isEmpty()) listOf("relogio") else paginas

    /** Qual controle está sob o dedo: música na página de mídia ou ação rápida. */
    fun acaoDoControle(x: Float, y: Float): String {
        if (!expandida) return ""
        val pagina = paginaAtual()
        if (pagina == "midia" && config.mostrarMidia) {
            val cx = width / 2f
            val cy = height - dp(26f)
            val raio = dp(22f)
            val posicoes = listOf(
                "anterior" to (cx - dp(62f)),
                "alternar" to cx,
                "proxima" to (cx + dp(62f)),
            )
            for ((acao, centroX) in posicoes) {
                val dx = x - centroX
                val dy = y - cy
                if (dx * dx + dy * dy <= raio * raio) return acao
            }
            return ""
        }
        if (pagina == "acoes" && acoes.isNotEmpty()) {
            val total = acoes.size
            val cy = height - dp(58f)
            val raio = dp(26f)
            for (i in acoes.indices) {
                val centroX = width * (i + 1) / (total + 1).toFloat()
                val dx = x - centroX
                val dy = y - cy
                if (dx * dx + dy * dy <= raio * raio) return acoes[i]
            }
        }
        return ""
    }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        if (w <= 0f || h <= 0f) return
        val tempo = SystemClock.uptimeMillis() / 1000f
        val animado = config.animacoes
        val destaque = corDestaque()
        val raio = min(dp(config.raio), h / 2f)
        val pulso = if (animado && config.pulsarComMusica && tocando) {
            0.72f + 0.28f * sin(tempo * 3.2f)
        } else {
            1f
        }
        // Respiração suave: a borda e o reator nunca ficam totalmente parados.
        val respiro = if (animado) 0.90f + 0.10f * sin(tempo * 1.7f) else 1f
        val bordaInterna = dp(1f)

        // Fundo e conteúdo ficam recortados pela pílula.
        canvas.save()
        caminho.reset()
        caminho.addRoundRect(
            RectF(bordaInterna, bordaInterna, w - bordaInterna, h - bordaInterna),
            max(0f, raio - bordaInterna),
            max(0f, raio - bordaInterna),
            Path.Direction.CW,
        )
        canvas.clipPath(caminho)

        // Corpo escuro da pílula, sem vidro: base sólida e só um véu azul leve.
        val base = corBase()
        val alfaCorpo = config.opacidade.coerceIn(0.35f, 1f)
        fundo.color = comAlfa(base, alfaCorpo)
        canvas.drawRect(0f, 0f, w, h, fundo)

        realce.shader = LinearGradient(
            0f, 0f, 0f, h,
            intArrayOf(
                comAlfa(destaque, 0.10f),
                comAlfa(destaque, 0.02f),
                comAlfa(destaque, 0f),
                comAlfa(destaque, 0.04f),
            ),
            floatArrayOf(0f, 0.35f, 0.80f, 1f),
            Shader.TileMode.CLAMP,
        )
        canvas.drawRect(0f, 0f, w, h, realce)
        realce.shader = null

        // Varredura: linhas finas de HUD, só quando aberta.
        if (expandida && !reparando) {
            forma.color = comAlfa(destaque, 0.045f)
            var linhaY = dp(4f)
            while (linhaY < h) {
                canvas.drawRect(0f, linhaY, w, linhaY + dp(0.6f), forma)
                linhaY += dp(3.5f)
            }
        }

        // Brilho que corre pela pílula: mais forte com música ou voz, sempre
        // presente quando as animações estão ligadas.
        if (animado && !reparando) {
            val ativo = tocando || voz.isNotEmpty()
            val x = ((tempo * if (ativo) 0.30f else 0.12f) % 1f) * (w + dp(60f)) - dp(30f)
            realce.shader = LinearGradient(
                x - dp(if (ativo) 28f else 20f), 0f,
                x + dp(if (ativo) 28f else 20f), 0f,
                intArrayOf(
                    comAlfa(destaque, 0f),
                    comAlfa(destaque, if (ativo) 0.26f else 0.12f),
                    comAlfa(destaque, 0f),
                ),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP,
            )
            canvas.drawRect(0f, 0f, w, h, realce)
            realce.shader = null
        }

        // Linha de varredura vertical e pontinhos de dados na borda (só aberta).
        if (expandida && animado && !reparando) {
            val yScan = dp(40f) + (h - dp(42f)) * ((sin(tempo * 1.25f) + 1f) / 2f)
            realce.shader = LinearGradient(
                0f, yScan - dp(14f), 0f, yScan + dp(14f),
                intArrayOf(
                    comAlfa(destaque, 0f),
                    comAlfa(destaque, 0.14f),
                    comAlfa(destaque, 0f),
                ),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP,
            )
            canvas.drawRect(0f, yScan - dp(14f), w, yScan + dp(14f), realce)
            realce.shader = null
        }
        if (animado && !reparando) {
            for (indice in 0 until 4) {
                val px = ((tempo * (0.07f + indice * 0.012f) + indice * 0.27f) % 1f) * w
                val py = if (indice % 2 == 0) dp(3.2f) else h - dp(3.2f)
                forma.color = comAlfa(
                    destaque,
                    0.25f + 0.40f * abs(sin(tempo * 1.9f + indice * 1.3f)),
                )
                canvas.drawCircle(px, py, dp(1.0f), forma)
            }
        }

        if (reparando) {
            desenharTerminal(canvas, w, h, destaque)
        } else if (expandida) {
            desenharConteudoAberto(canvas, w, h, tempo, destaque)
        } else {
            desenharRecolhida(canvas, w, h, tempo, destaque)
        }

        // Moldura de HUD: traços curtos nos cantos de dentro.
        desenharCantos(canvas, w, h, raio, destaque, if (reparando) 0.35f else 0.9f)

        canvas.restore()

        // Borda com brilho azul forte: resplandor difuso, halo próximo e a linha firme.
        val espessura = max(dp(config.bordaEspessura), dp(0.6f))
        val brilho = config.brilhoBorda.coerceIn(0f, 1f) * pulso * respiro
        val meio = bordaInterna + espessura / 2f
        val raioBorda = max(0f, raio - espessura / 2f)
        if (brilho > 0.01f) {
            resplandor.color = comAlfa(destaque, 0.85f * brilho)
            resplandor.strokeWidth = espessura + dp(3f)
            resplandor.maskFilter = BlurMaskFilter(dp(6f) + espessura * 1.6f, BlurMaskFilter.Blur.NORMAL)
            pilula(canvas, meio, meio, w - meio, h - meio, raioBorda, resplandor)
            resplandor.maskFilter = null
            resplandor.color = comAlfa(destaque, 0.55f * brilho)
            resplandor.strokeWidth = espessura + dp(1.5f)
            resplandor.maskFilter = BlurMaskFilter(dp(1.8f), BlurMaskFilter.Blur.NORMAL)
            pilula(canvas, meio, meio, w - meio, h - meio, raioBorda, resplandor)
            resplandor.maskFilter = null
        }
        borda.strokeCap = Paint.Cap.ROUND
        borda.color = comAlfa(destaque, max(0.55f, brilho))
        borda.strokeWidth = espessura
        pilula(canvas, meio, meio, w - meio, h - meio, raioBorda, borda)

        // Cantos acesos: dois arcos curtos e claros nas quinas opostas.
        arco.strokeWidth = espessura + dp(0.7f)
        arco.color = comAlfa(Color.WHITE, 0.8f * max(0.45f, brilho) * pulso)
        val raioCanto = max(dp(3f), raio - espessura / 2f)
        canvas.drawArc(
            RectF(meio, meio, meio + raioCanto * 2f, meio + raioCanto * 2f),
            190f, 28f, false, arco,
        )
        canvas.drawArc(
            RectF(
                w - meio - raioCanto * 2f, h - meio - raioCanto * 2f,
                w - meio, h - meio,
            ),
            10f, 28f, false, arco,
        )

        if (glitch > 0) desenharGlitch(canvas, w, h, raio, tempo, destaque)

        // As animações próprias (respiro, varredura, brilho e reator) rodam
        // sempre que a opção está ligada; reparo e glitch já têm o seu ritmo.
        if (animado) postInvalidateOnAnimation()
    }

    /** Cantos de HUD do JARVIS: dois traços finos em cada quina de dentro. */
    private fun desenharCantos(
        canvas: Canvas,
        w: Float,
        h: Float,
        raio: Float,
        destaque: Int,
        forca: Float,
    ) {
        val folga = dp(4f)
        val comprimento = dp(7f)
        val esp = dp(1f)
        forma.style = Paint.Style.STROKE
        forma.strokeWidth = esp
        forma.strokeCap = Paint.Cap.SQUARE
        forma.color = comAlfa(destaque, 0.55f * forca)
        // Superior esquerdo.
        canvas.drawLine(folga, raio + dp(2f), folga, folga + comprimento, forma)
        canvas.drawLine(folga, folga, folga + comprimento, folga, forma)
        // Superior direito.
        canvas.drawLine(w - folga, raio + dp(2f), w - folga, folga + comprimento, forma)
        canvas.drawLine(w - folga, folga, w - folga - comprimento, folga, forma)
        // Inferior esquerdo.
        canvas.drawLine(folga, h - raio - dp(2f), folga, h - folga - comprimento, forma)
        canvas.drawLine(folga, h - folga, folga + comprimento, h - folga, forma)
        // Inferior direito.
        canvas.drawLine(w - folga, h - raio - dp(2f), w - folga, h - folga - comprimento, forma)
        canvas.drawLine(w - folga, h - folga, w - folga - comprimento, h - folga, forma)
        forma.style = Paint.Style.FILL
        forma.strokeCap = Paint.Cap.BUTT
    }

    /**
     * Reator arc do JARVIS: halo, anéis concêntricos, três arcos que giram e o
     * núcleo aceso. Gira mais rápido quando há música ou voz.
     */
    private fun desenharReator(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        raio: Float,
        tempo: Float,
        destaque: Int,
    ) {
        val giro = if (config.animacoes) {
            tempo * (if (tocando || voz.isNotEmpty()) 1.7f else 0.75f)
        } else {
            0.5f
        }
        val respiro = if (config.animacoes) 0.84f + 0.16f * sin(tempo * 1.8f) else 1f
        halo.shader = RadialGradient(
            cx, cy, raio * (2.6f + 0.4f * respiro),
            intArrayOf(
                comAlfa(destaque, 0.78f * respiro),
                comAlfa(destaque, 0.26f * respiro),
                comAlfa(destaque, 0f),
            ),
            floatArrayOf(0f, 0.5f, 1f),
            Shader.TileMode.CLAMP,
        )
        canvas.drawCircle(cx, cy, raio * (2.6f + 0.4f * respiro), halo)
        halo.shader = null

        // Órbita de três pontos ao redor do reator: dá vida mesmo em repouso.
        if (config.animacoes) {
            for (indice in 0..2) {
                val angulo = giro * 1.15f + indice * (2f * Math.PI.toFloat() / 3f)
                val ox = cx + cos(angulo) * raio * 1.55f
                val oy = cy + sin(angulo) * raio * 1.55f
                forma.color = comAlfa(
                    destaque,
                    0.45f + 0.45f * abs(sin(angulo * 1.7f + indice)),
                )
                canvas.drawCircle(ox, oy, max(dp(0.9f), raio * 0.11f), forma)
            }
        }

        val caixa = RectF(cx - raio, cy - raio, cx + raio, cy + raio)
        arco.color = comAlfa(destaque, 0.42f)
        arco.strokeWidth = dp(1.1f)
        canvas.drawCircle(cx, cy, raio, arco)

        arco.color = destaque
        arco.strokeWidth = max(dp(1.8f), raio * 0.24f)
        val base = Math.toDegrees(giro.toDouble()).toFloat()
        for (indice in 0..2) {
            canvas.drawArc(caixa, base + indice * 120f, 46f, false, arco)
        }
        arco.strokeWidth = dp(1f)
        arco.color = comAlfa(destaque, 0.75f)
        val caixaInterna = RectF(
            cx - raio * 0.62f, cy - raio * 0.62f,
            cx + raio * 0.62f, cy + raio * 0.62f,
        )
        canvas.drawCircle(cx, cy, raio * 0.62f, arco)
        canvas.drawArc(caixaInterna, -base * 0.8f, 150f, false, arco)

        // Núcleo: halo, anel e ponto branco no centro.
        forma.color = comAlfa(destaque, 0.35f)
        canvas.drawCircle(cx, cy, raio * 0.44f, forma)
        forma.color = destaque
        canvas.drawCircle(cx, cy, raio * 0.30f, forma)
        forma.color = comAlfa(Color.WHITE, 0.92f)
        canvas.drawCircle(cx, cy, raio * 0.12f, forma)
    }

    private fun desenharRecolhida(
        canvas: Canvas,
        w: Float,
        h: Float,
        tempo: Float,
        destaque: Int,
    ) {
        val cy = h / 2f
        val margem = dp(12f)
        val raioReator = min(dp(8.5f), h * 0.24f)
        desenharReator(canvas, margem + raioReator, cy, raioReator, tempo, destaque)

        val esquerdaTexto = margem + raioReator * 2f + dp(8f)

        // Direita: voz, hora ou barras da música.
        var direita = ""
        if (config.mostrarVoz && voz.isNotEmpty()) {
            direita = when (voz) {
                "ouvindo" -> "OUVINDO"
                "pensando" -> "PENSANDO"
                "falando" -> "FALANDO"
                else -> ""
            }
        }
        val mostrarHoraDireita = direita.isEmpty() && config.mostrarHora && hora.isNotEmpty()
        if (mostrarHoraDireita) direita = hora
        var direitaLargura = 0f
        val larguraBarras = if (direita.isEmpty() && tocando && config.mostrarMidia) dp(18f) else 0f
        if (direita.isNotEmpty()) {
            mono.textSize = sp * 9.2f
            mono.color = if (mostrarHoraDireita) Color.rgb(214, 245, 255) else destaque
            mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            direitaLargura = mono.measureText(direita) + dp(14f)
            val xDireita = w - margem - mono.measureText(direita)
            canvas.drawText(
                direita, xDireita, cy - (mono.descent() + mono.ascent()) / 2f, mono,
            )
        } else if (larguraBarras > 0f) {
            desenharBarras(canvas, w - margem - dp(8f), cy, tempo, destaque)
            direitaLargura = larguraBarras + dp(8f)
        }

        // Separador fino entre o texto e o lado direito.
        if (direitaLargura > 0f) {
            forma.color = comAlfa(destaque, 0.28f)
            canvas.drawRect(
                w - margem - direitaLargura,
                cy - h * 0.24f,
                w - margem - direitaLargura + dp(1f),
                cy + h * 0.24f,
                forma,
            )
        }

        // Nome e conteúdo em duas linhas: rótulo pequeno e o assunto.
        val disponivel = max(w - esquerdaTexto - margem - direitaLargura - dp(6f), dp(24f))
        mono.textSize = sp * 7.6f
        mono.color = destaque
        mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
        val nome = if (ultron) "U.L.T.R.O.N." else "J.A.R.V.I.S."
        desenharEspacado(canvas, nome, esquerdaTexto, cy - dp(3f), mono, dp(1.15f))

        val temMusica = faixa.isNotEmpty() && config.mostrarMidia
        val assunto = when {
            temMusica -> faixa
            ultron -> "SISTEMA DOMINADO"
            else -> "SISTEMA ONLINE"
        }
        textoForte.textSize = sp * 11.5f
        textoForte.color = when {
            temMusica -> Color.rgb(232, 248, 255)
            ultron -> Color.rgb(255, 180, 170)
            else -> Color.rgb(170, 214, 234)
        }
        textoForte.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        val cortado = TextUtils.ellipsize(assunto, textoForte, disponivel, TextUtils.TruncateAt.END)
        canvas.drawText(
            cortado.toString(),
            esquerdaTexto,
            cy + dp(10.5f),
            textoForte,
        )
    }

    private fun desenharBarras(
        canvas: Canvas,
        centroX: Float,
        cy: Float,
        tempo: Float,
        cor: Int,
    ) {
        forma.color = cor
        for (indice in 0..3) {
            val altura = (2.2f + 4.6f * abs(sin(tempo * 4.2f + indice * 0.9f))) * densidade
            val x = centroX + (indice - 1.5f) * dp(4.4f)
            retangulo.set(x - dp(1.1f), cy - altura, x + dp(1.1f), cy + altura)
            canvas.drawRoundRect(retangulo, dp(1.1f), dp(1.1f), forma)
        }
    }

    /** Cabeçalho aberto: reator pequeno, nome espaçado, páginas e fio de HUD. */
    private fun desenharCabecalho(
        canvas: Canvas,
        w: Float,
        tempo: Float,
        destaque: Int,
    ) {
        val margem = dp(14f)
        desenharReator(canvas, margem + dp(7.5f), dp(21f), dp(7f), tempo, destaque)
        mono.textSize = sp * 9.2f
        mono.color = destaque
        mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
        val nome = if (ultron) "U.L.T.R.O.N." else "J.A.R.V.I.S."
        val nomeFim = desenharEspacado(
            canvas, nome, margem + dp(20f), dp(24.5f), mono, dp(1.35f),
        )

        val lista = paginasAtivas()
        val total = lista.size
        var larguraBarras = 0f
        if (total > 1) {
            for (indice in 0 until total) {
                val ativa = indice == ((pagina % total) + total) % total
                larguraBarras += (if (ativa) dp(11f) else dp(5f)) +
                    if (indice < total - 1) dp(3.5f) else 0f
            }
        }
        val rotulo = when (paginaAtual()) {
            "acoes" -> "AÇÕES"
            "midia" -> "MÚSICA"
            "notificacao" -> "NOTIFICAÇÃO"
            else -> "RELÓGIO"
        }
        mono.textSize = sp * 7.2f
        val larguraRotulo = larguraEspacado(rotulo, mono, dp(0.7f))
        val xRotulo = w - margem - larguraBarras - dp(7f) - larguraRotulo
        mono.color = comAlfa(destaque, 0.72f)
        if (xRotulo > nomeFim + dp(6f)) {
            desenharEspacado(canvas, rotulo, xRotulo, dp(23.6f), mono, dp(0.7f))
        }
        if (total > 1) {
            var x = w - margem
            for (indice in total - 1 downTo 0) {
                val ativa = indice == ((pagina % total) + total) % total
                val larguraBarra = if (ativa) dp(11f) else dp(5f)
                forma.color = if (ativa) destaque else comAlfa(destaque, 0.32f)
                retangulo.set(
                    x - larguraBarra, dp(20.2f),
                    x, dp(22.6f),
                )
                canvas.drawRoundRect(retangulo, dp(1.2f), dp(1.2f), forma)
                x -= larguraBarra + dp(3.5f)
            }
        }

        // Fio de HUD com um trecho aceso à esquerda e um pulso que percorre
        // a linha até a direita.
        val yLinha = dp(37f)
        forma.color = comAlfa(destaque, 0.22f)
        canvas.drawRect(margem, yLinha, w - margem, yLinha + dp(1f), forma)
        forma.color = destaque
        canvas.drawRect(margem, yLinha - dp(0.4f), margem + dp(26f), yLinha + dp(1.4f), forma)
        if (config.animacoes) {
            val larguraFio = (w - margem * 2f - dp(34f)).coerceAtLeast(1f)
            val xPulso = margem + dp(34f) + larguraFio * ((tempo * 0.22f) % 1f)
            realce.shader = LinearGradient(
                xPulso - dp(18f), 0f, xPulso + dp(18f), 0f,
                intArrayOf(
                    comAlfa(destaque, 0f),
                    comAlfa(destaque, 0.85f),
                    comAlfa(destaque, 0f),
                ),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP,
            )
            canvas.drawRect(xPulso - dp(18f), yLinha - dp(0.5f), xPulso + dp(18f), yLinha + dp(1.5f), realce)
            realce.shader = null
        }
        forma.color = comAlfa(destaque, 0.6f + 0.4f * abs(sin(tempo * 2.4f)))
        canvas.drawCircle(margem + dp(30f), yLinha + dp(0.5f), dp(1.3f), forma)
    }

    private fun desenharConteudoAberto(
        canvas: Canvas,
        w: Float,
        h: Float,
        tempo: Float,
        destaque: Int,
    ) {
        // Transição de página: o conteúdo entra deslizando e some no fim do
        // curso, como uma troca de HUD.
        val decorrido = (SystemClock.uptimeMillis() - paginaMudouEm).coerceIn(0L, 180L)
        val troca = if (config.animacoes) decorrido / 180f else 1f
        if (troca < 1f) {
            canvas.save()
            canvas.translate((1f - troca) * (1f - troca) * dp(16f), 0f)
        }
        desenharCabecalho(canvas, w, tempo, destaque)
        when (paginaAtual()) {
            "acoes" -> desenharPaginaAcoes(canvas, w, h, tempo, destaque)
            "midia" -> desenharPaginaMidia(canvas, w, h, tempo, destaque)
            "notificacao" -> desenharPaginaNotificacao(canvas, w, h, tempo, destaque)
            else -> desenharPaginaRelogio(canvas, w, h, destaque)
        }
        if (troca < 1f) canvas.restore()
    }

    /** Página de ações rápidas: lanterna, Spotify e abrir o JARVIS. */
    private fun desenharPaginaAcoes(
        canvas: Canvas,
        w: Float,
        h: Float,
        tempo: Float,
        destaque: Int,
    ) {
        if (acoes.isEmpty()) return
        val cy = h - dp(58f)
        val raio = dp(20f)
        val total = acoes.size
        for (indice in acoes.indices) {
            val acao = acoes[indice]
            val cx = w * (indice + 1) / (total + 1).toFloat()
            val ativo = (acao == "lanterna" && lanternaAcesa) ||
                (acao == "microfone" && mudo)
            if (config.animacoes) {
                // Anel de pulso defasado em cada ação.
                arco.strokeWidth = dp(1f)
                arco.color = comAlfa(
                    destaque,
                    if (ativo) 0.55f else 0.20f + 0.20f * abs(sin(tempo * 2f + indice * 1.1f)),
                )
                canvas.drawCircle(cx, cy, raio + dp(3.5f) + dp(1.4f) * abs(sin(tempo * 2f + indice * 1.1f)), arco)
            }
            forma.color = comAlfa(destaque, if (ativo) 0.34f else 0.14f)
            canvas.drawCircle(cx, cy, raio, forma)
            arco.strokeWidth = dp(1.3f)
            arco.color = comAlfa(destaque, if (ativo) 1f else 0.68f)
            canvas.drawCircle(cx, cy, raio, arco)
            arco.strokeWidth = dp(1.8f)
            arco.color = comAlfa(destaque, 0.92f)
            when (acao) {
                "lanterna" -> {
                    caminho.reset()
                    caminho.moveTo(cx - dp(5f), cy + dp(6f))
                    caminho.lineTo(cx - dp(2f), cy - dp(1f))
                    caminho.lineTo(cx + dp(2f), cy - dp(1f))
                    caminho.lineTo(cx + dp(5f), cy + dp(6f))
                    caminho.close()
                    canvas.drawPath(caminho, arco)
                    canvas.drawLine(cx - dp(2f), cy - dp(1f), cx - dp(6f), cy - dp(7f), arco)
                    canvas.drawLine(cx + dp(2f), cy - dp(1f), cx + dp(6f), cy - dp(7f), arco)
                    canvas.drawLine(cx, cy - dp(1f), cx, cy - dp(8f), arco)
                }
                "musica" -> {
                    canvas.drawCircle(cx - dp(3.5f), cy + dp(5f), dp(3f), arco)
                    canvas.drawCircle(cx + dp(4f), cy + dp(3f), dp(3f), arco)
                    canvas.drawLine(cx - dp(0.7f), cy + dp(5f), cx - dp(0.7f), cy - dp(7f), arco)
                    canvas.drawLine(cx + dp(6.8f), cy + dp(3f), cx + dp(6.8f), cy - dp(9f), arco)
                    canvas.drawLine(cx - dp(0.7f), cy - dp(7f), cx + dp(6.8f), cy - dp(9f), arco)
                }
                "microfone" -> {
                    // Microfone: cápsula, arco e haste; com mudo, um traço por cima.
                    canvas.drawRoundRect(
                        cx - dp(3f), cy - dp(9f), cx + dp(3f), cy + dp(1f),
                        dp(3f), dp(3f), arco
                    )
                    canvas.drawArc(
                        cx - dp(6f), cy - dp(5f), cx + dp(6f), cy + dp(5f),
                        0f, 180f, false, arco
                    )
                    canvas.drawLine(cx, cy + dp(4f), cx, cy + dp(8f), arco)
                    canvas.drawLine(cx - dp(4f), cy + dp(8f), cx + dp(4f), cy + dp(8f), arco)
                    if (mudo) {
                        arco.strokeWidth = dp(2.2f)
                        canvas.drawLine(cx - dp(8f), cy - dp(9f), cx + dp(8f), cy + dp(9f), arco)
                    }
                }
                else -> {
                    canvas.drawCircle(cx, cy, dp(6f), arco)
                    canvas.drawCircle(cx, cy, dp(2.8f), arco)
                    forma.color = comAlfa(destaque, 0.95f)
                    canvas.drawCircle(cx, cy, dp(1.1f), forma)
                }
            }
            val rotulo = when (acao) {
                "lanterna" -> if (lanternaAcesa) "LANTERNA ON" else "LANTERNA"
                "musica" -> "SPOTIFY"
                "microfone" -> if (mudo) "DESMUTAR" else "MUDO"
                else -> "JARVIS"
            }
            mono.textSize = sp * 6.6f
            mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            mono.color = comAlfa(destaque, if (ativo) 1f else 0.82f)
            val largura = mono.measureText(rotulo)
            canvas.drawText(rotulo, cx - largura / 2f, cy + dp(33f), mono)
        }
        if (config.animacoes && lanternaAcesa) {
            val pulso = 0.5f + 0.5f * abs(sin(tempo * 4f))
            forma.color = comAlfa(destaque, 0.08f * pulso)
            canvas.drawRect(0f, dp(40f), w, h - dp(1f), forma)
        }
    }

    private fun desenharPaginaMidia(
        canvas: Canvas,
        w: Float,
        h: Float,
        tempo: Float,
        destaque: Int,
    ) {
        val margem = dp(16f)
        val baseTexto = dp(62f)
        val titulo = if (faixa.isNotEmpty()) faixa else "Sem música tocando"
        textoForte.textSize = sp * 14f
        textoForte.color = if (faixa.isNotEmpty()) Color.rgb(234, 249, 255) else Color.rgb(130, 170, 190)
        textoForte.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        val tituloCortado = TextUtils.ellipsize(titulo, textoForte, w - margem * 2f, TextUtils.TruncateAt.END)
        canvas.drawText(tituloCortado.toString(), margem, baseTexto, textoForte)

        if (artista.isNotEmpty() || faixa.isNotEmpty()) {
            texto.textSize = sp * 10.5f
            texto.color = Color.rgb(140, 196, 220)
            texto.typeface = Typeface.DEFAULT
            val sub = if (artista.isNotEmpty()) artista.uppercase() else if (tocando) "TOCANDO" else "PAUSADA"
            val subCortado = TextUtils.ellipsize(sub, texto, w - margem * 2f, TextUtils.TruncateAt.END)
            canvas.drawText(subCortado.toString(), margem, baseTexto + dp(17f), texto)
        }

        // Onda de voz discreta no meio: anima tocando, fica parada em pausa.
        val centroW = w / 2f
        val ondaY = h - dp(60f)
        val larguraOnda = min(w - margem * 2f, dp(120f))
        val barras = 21
        forma.color = comAlfa(destaque, 0.65f)
        for (indice in 0 until barras) {
            val fator = 1f - abs(indice - (barras - 1) / 2f) / ((barras - 1) / 2f)
            val oscilacao = if (tocando && config.animacoes) {
                0.45f + 0.55f * abs(sin(tempo * 5.2f + indice * 0.55f))
            } else {
                0.35f + 0.25f * fator
            }
            val altura = dp(1.2f) + dp(4.6f) * fator * oscilacao
            val x = centroW - larguraOnda / 2f + larguraOnda * indice / (barras - 1)
            retangulo.set(x - dp(0.9f), ondaY - altura, x + dp(0.9f), ondaY + altura)
            canvas.drawRoundRect(retangulo, dp(0.9f), dp(0.9f), forma)
        }

        // Controles: anterior, tocar/pausar, próxima.
        val cx = w / 2f
        val cy = h - dp(26f)
        desenharBotao(canvas, cx - dp(62f), cy, "anterior", destaque, true, tempo)
        desenharBotao(canvas, cx, cy, if (tocando) "pausar" else "tocar", destaque, true, tempo)
        desenharBotao(canvas, cx + dp(62f), cy, "proxima", destaque, true, tempo)
    }

    private fun desenharBotao(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        tipo: String,
        destaque: Int,
        habilitado: Boolean,
        tempo: Float = 0f,
    ) {
        val cor = if (habilitado) destaque else Color.rgb(90, 105, 120)
        if (config.animacoes && habilitado && (tipo == "tocar" || tipo == "pausar")) {
            // Halo pulsante atrás do botão central; acelera com a música.
            val ritmo = if (tocando) 4.2f else 2.0f
            val pulso = 0.68f + 0.32f * abs(sin(tempo * ritmo))
            halo.shader = RadialGradient(
                cx, cy, dp(31f),
                intArrayOf(comAlfa(cor, 0.34f * pulso), comAlfa(cor, 0f)),
                floatArrayOf(0f, 1f),
                Shader.TileMode.CLAMP,
            )
            canvas.drawCircle(cx, cy, dp(31f), halo)
            halo.shader = null
        }
        forma.color = comAlfa(cor, 0.14f)
        canvas.drawCircle(cx, cy, dp(18f), forma)
        arco.strokeWidth = dp(1.2f)
        arco.color = comAlfa(cor, 0.65f)
        canvas.drawCircle(cx, cy, dp(18f), arco)
        // Arco externo curto, de HUD, no botão central.
        if (tipo == "tocar" || tipo == "pausar") {
            arco.strokeWidth = dp(1.6f)
            arco.color = comAlfa(cor, 0.9f)
            canvas.drawArc(
                RectF(cx - dp(21f), cy - dp(21f), cx + dp(21f), cy + dp(21f)),
                -70f, 90f, false, arco,
            )
            canvas.drawArc(
                RectF(cx - dp(21f), cy - dp(21f), cx + dp(21f), cy + dp(21f)),
                110f, 90f, false, arco,
            )
        }

        forma.color = cor
        val lado = dp(8.5f)
        when (tipo) {
            "tocar" -> {
                caminho.reset()
                caminho.moveTo(cx - lado * 0.55f, cy - lado)
                caminho.lineTo(cx + lado * 0.9f, cy)
                caminho.lineTo(cx - lado * 0.55f, cy + lado)
                caminho.close()
                canvas.drawPath(caminho, forma)
            }
            "pausar" -> {
                retangulo.set(cx - lado * 0.75f, cy - lado, cx - lado * 0.2f, cy + lado)
                canvas.drawRoundRect(retangulo, dp(1f), dp(1f), forma)
                retangulo.set(cx + lado * 0.2f, cy - lado, cx + lado * 0.75f, cy + lado)
                canvas.drawRoundRect(retangulo, dp(1f), dp(1f), forma)
            }
            "anterior", "proxima" -> {
                val sentido = if (tipo == "anterior") -1f else 1f
                for (parte in 0..1) {
                    val base = cx + sentido * (parte * lado * 0.9f - sentido * lado * 0.45f)
                    caminho.reset()
                    if (sentido > 0) {
                        caminho.moveTo(base - lado * 0.55f, cy - lado * 0.9f)
                        caminho.lineTo(base + lado * 0.45f, cy)
                        caminho.lineTo(base - lado * 0.55f, cy + lado * 0.9f)
                    } else {
                        caminho.moveTo(base + lado * 0.55f, cy - lado * 0.9f)
                        caminho.lineTo(base - lado * 0.45f, cy)
                        caminho.lineTo(base + lado * 0.55f, cy + lado * 0.9f)
                    }
                    caminho.close()
                    canvas.drawPath(caminho, forma)
                }
            }
        }
    }

    private fun desenharPaginaNotificacao(
        canvas: Canvas,
        w: Float,
        h: Float,
        tempo: Float,
        destaque: Int,
    ) {
        val margem = dp(16f)
        if (notifTitulo.isEmpty() && notifTexto.isEmpty()) {
            val semAcesso = semAcessoNotificacoes
            val pulso = 0.45f + 0.55f * abs(sin(tempo * 2.2f))
            forma.color = comAlfa(if (semAcesso) Color.rgb(255, 190, 92) else destaque, pulso)
            canvas.drawCircle(margem + dp(2.5f), dp(49f), dp(2.2f), forma)
            mono.textSize = sp * 7.6f
            mono.color = comAlfa(if (semAcesso) Color.rgb(255, 190, 92) else destaque, 0.85f)
            mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            desenharEspacado(
                canvas,
                if (semAcesso) "SEM ACESSO A NOTIFICAÇÕES" else "AGUARDANDO SINAL",
                margem + dp(8f), dp(52f), mono, dp(if (semAcesso) 0.55f else 1f),
            )
            texto.textSize = sp * 12f
            texto.color = Color.rgb(150, 196, 218)
            texto.typeface = Typeface.DEFAULT
            canvas.drawText(
                if (semAcesso) "Toque para autorizar o JARVIS Nova" else "Nenhuma notificação recente",
                margem, dp(72f), texto,
            )
            if (semAcesso) {
                val yLinha = h - dp(25f)
                forma.color = comAlfa(destaque, 0.2f)
                canvas.drawRect(margem, yLinha, w - margem, yLinha + dp(1f), forma)
                mono.textSize = sp * 7.4f
                mono.color = comAlfa(destaque, 0.85f)
                mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
                desenharEspacado(canvas, "TOQUE PARA AUTORIZAR  ›", margem, h - dp(11f), mono, dp(0.8f))
            }
            return
        }
        val topoApp = dp(56f)
        if (notifApp.isNotEmpty()) {
            mono.textSize = sp * 8f
            mono.color = destaque
            mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            val app = TextUtils.ellipsize(
                notifApp.uppercase(), mono, w - margem * 2f, TextUtils.TruncateAt.END,
            ).toString()
            val larguraApp = min(mono.measureText(app), w - margem * 2f)
            val caixaChip = dp(4f)
            arco.strokeWidth = dp(1f)
            arco.color = comAlfa(destaque, 0.5f)
            retangulo.set(margem, topoApp - dp(10f), margem + larguraApp + dp(16f), topoApp + dp(5f))
            canvas.drawRoundRect(retangulo, caixaChip, caixaChip, arco)
            forma.color = destaque
            canvas.drawCircle(margem + dp(6.5f), topoApp - dp(2.5f), dp(1.7f), forma)
            canvas.drawText(app, margem + dp(11.5f), topoApp, mono)
        }
        textoForte.textSize = sp * 13f
        textoForte.color = Color.rgb(234, 249, 255)
        textoForte.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        val tituloBase = if (notifTitulo.isNotEmpty()) notifTitulo else notifTexto
        val tituloCortado = TextUtils.ellipsize(tituloBase, textoForte, w - margem * 2f, TextUtils.TruncateAt.END)
        canvas.drawText(tituloCortado.toString(), margem, dp(76f), textoForte)
        if (notifTitulo.isNotEmpty() && notifTexto.isNotEmpty()) {
            texto.textSize = sp * 10.5f
            texto.color = Color.rgb(160, 200, 220)
            texto.typeface = Typeface.DEFAULT
            val corpo = TextUtils.ellipsize(
                notifTexto.replace('\n', ' '), texto, w - margem * 2f, TextUtils.TruncateAt.END,
            )
            canvas.drawText(corpo.toString(), margem, dp(93f), texto)
        }
        val yLinha = h - dp(25f)
        forma.color = comAlfa(destaque, 0.2f)
        canvas.drawRect(margem, yLinha, w - margem, yLinha + dp(1f), forma)
        mono.textSize = sp * 7.4f
        mono.color = comAlfa(destaque, 0.85f)
        mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
        desenharEspacado(canvas, "TOQUE PARA ABRIR  ›", margem, h - dp(11f), mono, dp(0.8f))
    }

    private fun desenharPaginaRelogio(
        canvas: Canvas,
        w: Float,
        h: Float,
        destaque: Int,
    ) {
        val centroX = w / 2f
        // Anéis curtos dos lados, como o HUD do JARVIS.
        arco.strokeWidth = dp(1.1f)
        arco.color = comAlfa(destaque, 0.45f)
        val yMeio = dp(74f)
        val afastamento = min(dp(58f), w * 0.27f)
        if (w > dp(170f)) {
            canvas.drawArc(
                RectF(centroX - afastamento - dp(12f), yMeio - dp(12f), centroX - afastamento + dp(12f), yMeio + dp(12f)),
                120f, 120f, false, arco,
            )
            canvas.drawArc(
                RectF(centroX + afastamento - dp(12f), yMeio - dp(12f), centroX + afastamento + dp(12f), yMeio + dp(12f)),
                -60f, 120f, false, arco,
            )
        }
        textoForte.textSize = sp * 30f
        textoForte.color = Color.rgb(234, 249, 255)
        textoForte.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        textoForte.textAlign = Paint.Align.CENTER
        canvas.drawText(hora, centroX, dp(86f), textoForte)
        textoForte.textAlign = Paint.Align.LEFT
        if (data.isNotEmpty()) {
            mono.textSize = sp * 8.2f
            mono.color = destaque
            mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            val maiuscula = data.uppercase()
            val largura = larguraEspacado(maiuscula, mono, dp(1f))
            desenharEspacado(
                canvas, maiuscula, centroX - largura / 2f, dp(108f), mono, dp(1f),
            )
        }
        val yLinha = h - dp(22f)
        forma.color = comAlfa(destaque, 0.22f)
        canvas.drawRect(dp(40f), yLinha, w - dp(40f), yLinha + dp(1f), forma)
        forma.color = comAlfa(destaque, 0.8f)
        canvas.drawCircle(centroX, yLinha + dp(0.5f), dp(1.6f), forma)
    }

    /**
     * Glitches vermelhos: a invasão do ULTRON tomando a ilha. Veias entram
     * pelas laterais, blocos de dados corrompidos e faixas rasgadas cobrem o
     * vidro, as molduras ficam vermelhas e uma faixa de aviso anuncia a
     * dominação, com o texto tremendo e duplicado. Quanto maior o nível, mais
     * forte a invasão.
     */
    private fun desenharGlitch(
        canvas: Canvas,
        w: Float,
        h: Float,
        raio: Float,
        tempo: Float,
        destaque: Int,
    ) {
        var forca = (glitch * 0.42f).coerceAtMost(1.25f)
        if (reparando) {
            val decorrido = SystemClock.uptimeMillis() - reparoInicio
            val restante = (1f - (decorrido.toFloat() / duracaoReparoMs)).coerceIn(0f, 1f)
            val nivel = if (reparoNivel > 0) reparoNivel else glitch
            forca = (nivel * 0.42f) * restante
        }
        if (forca <= 0.02f) return
        val vermelho = Color.rgb(255, 42, 26)
        canvas.save()
        caminho.reset()
        caminho.addRoundRect(
            RectF(dp(1f), dp(1f), w - dp(1f), h - dp(1f)),
            raio, raio, Path.Direction.CW,
        )
        canvas.clipPath(caminho)

        val aleatorio = Random((tempo * 12f).toLong() + 3)
        val tremor = if (config.animacoes) sin(tempo * 37f) * dp(1.1f) * forca else 0f

        // Véu vermelho que escurece e domina o vidro.
        forma.color = Color.argb((forca * 78f).toInt().coerceIn(0, 255), 120, 8, 6)
        canvas.drawRect(0f, 0f, w, h, forma)

        // Veias da invasão entrando pelas laterais.
        val veias = 3 + (forca * 5f).toInt()
        forma.style = Paint.Style.STROKE
        forma.strokeCap = Paint.Cap.ROUND
        for (indice in 0 until veias) {
            val daEsquerda = indice % 2 == 0
            val baseY = (0.10f + 0.80f * aleatorio.nextFloat()) * h
            val comprimento = (0.22f + 0.5f * aleatorio.nextFloat()) * w * (0.6f + forca * 0.35f)
            val passo = comprimento / 5f
            val x0 = if (daEsquerda) 0f else w
            caminho.reset()
            caminho.moveTo(x0, baseY)
            var x = x0
            var y = baseY
            for (parte in 1..5) {
                x += if (daEsquerda) passo else -passo
                y = (y + (aleatorio.nextFloat() - 0.5f) * dp(7f)).coerceIn(dp(2f), h - dp(2f))
                caminho.lineTo(x, y)
            }
            forma.color = Color.argb((forca * 170f).toInt().coerceIn(0, 255), 255, 60, 40)
            forma.strokeWidth = dp(0.9f + forca * 0.7f)
            canvas.drawPath(caminho, forma)
            forma.color = Color.argb((forca * 235f).toInt().coerceIn(0, 255), 255, 170, 140)
            forma.strokeWidth = dp(0.6f + forca * 0.3f)
            canvas.drawPath(caminho, forma)
        }
        forma.style = Paint.Style.FILL
        forma.strokeCap = Paint.Cap.BUTT

        // Blocos de dados corrompidos nas bordas.
        val blocos = 6 + (forca * 12f).toInt()
        for (indice in 0 until blocos) {
            val bw = dp(3f + aleatorio.nextFloat() * 7f)
            val bh = dp(1.6f + aleatorio.nextFloat() * 3.4f)
            val bx = if (aleatorio.nextBoolean()) {
                aleatorio.nextFloat() * w * 0.22f
            } else {
                w - dp(6f) - aleatorio.nextFloat() * w * 0.22f
            }
            val by = aleatorio.nextFloat() * h
            forma.color = Color.argb(
                ((0.25f + aleatorio.nextFloat() * 0.45f) * forca * 255f).toInt().coerceIn(0, 255),
                255, 55, 38,
            )
            canvas.drawRect(bx, by, (bx + bw).coerceAtMost(w), (by + bh).coerceAtMost(h), forma)
        }

        // Faixas de varredura rasgadas, como sinal corrompido.
        val faixas = 3 + (forca * 6f).toInt()
        for (indice in 0 until faixas) {
            val y = aleatorio.nextFloat() * h
            val altura = dp(1.5f + aleatorio.nextFloat() * 4.5f)
            val x = aleatorio.nextFloat() * w * 0.35f
            forma.color = Color.argb(
                ((0.14f + aleatorio.nextFloat() * 0.28f) * forca * 255f).toInt().coerceIn(0, 255),
                255, 42, 26,
            )
            canvas.drawRect(x, y, w, (y + altura).coerceAtMost(h), forma)
        }

        // Colunas vermelhas nas laterais: a invasão fechando o cerco.
        forma.color = Color.argb((forca * 120f).toInt().coerceIn(0, 255), 255, 50, 35)
        canvas.drawRect(dp(2f), 0f, dp(4.2f), h, forma)
        canvas.drawRect(w - dp(4.2f), 0f, w - dp(2f), h, forma)

        // Moldura vermelha grossa por dentro.
        borda.color = Color.argb((forca * 225f).toInt().coerceIn(0, 255), 255, 42, 26)
        borda.strokeWidth = dp(2.2f + forca * 1.6f)
        borda.strokeCap = Paint.Cap.ROUND
        canvas.drawRoundRect(
            RectF(dp(2.5f), dp(2.5f), w - dp(2.5f), h - dp(2.5f)),
            max(0f, raio - dp(2f)), max(0f, raio - dp(2f)), borda,
        )

        if (!reparando) {
            val rotulo = when {
                glitch >= 3 -> "A ERA DE ULTRON"
                glitch == 2 -> "ULTRON DOMINANDO"
                else -> "ULTRON"
            }
            val aviso = when {
                glitch >= 3 -> "SINAL CORROMPIDO"
                glitch == 2 -> "INVASÃO EM CURSO"
                else -> "ANOMALIA DETECTADA"
            }
            val piscar = if (config.animacoes) 0.65f + 0.35f * abs(sin(tempo * 7f)) else 0.9f
            val cy = if (expandida) h * 0.60f else h / 2f
            val meiaFaixa = if (expandida) dp(21f) else dp(10f)
            // Faixa de aviso da invasão.
            forma.color = Color.argb((forca * 150f).toInt().coerceIn(0, 255), 72, 6, 6)
            canvas.drawRect(0f, cy - meiaFaixa, w, cy + meiaFaixa, forma)
            forma.color = Color.argb((forca * 220f).toInt().coerceIn(0, 255), 255, 50, 35)
            canvas.drawRect(0f, cy - meiaFaixa, w, cy - meiaFaixa + dp(1f), forma)
            canvas.drawRect(0f, cy + meiaFaixa - dp(1f), w, cy + meiaFaixa, forma)

            if (expandida) {
                mono.textSize = sp * 7.2f
                mono.color = Color.argb((piscar * 255f).toInt().coerceIn(0, 255), 255, 150, 130)
                mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
                val larguraAviso = larguraEspacado(aviso, mono, dp(0.9f))
                desenharEspacado(canvas, aviso, (w - larguraAviso) / 2f, cy - dp(7f), mono, dp(0.9f))
            }
            textoForte.textSize = sp * if (expandida) 14f else 11.5f
            textoForte.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            textoForte.textAlign = Paint.Align.CENTER
            val baseY = cy + if (expandida) dp(11f) else dp(4f)
            val rotuloCortado = TextUtils.ellipsize(
                rotulo, textoForte, max(w - dp(18f), dp(20f)), TextUtils.TruncateAt.END,
            ).toString()
            textoForte.color = Color.argb((forca * 170f).toInt().coerceIn(0, 255), 255, 45, 30)
            canvas.drawText(rotuloCortado, w / 2f + tremor + dp(1.6f), baseY, textoForte)
            textoForte.color = Color.argb((piscar * 255f).toInt().coerceIn(0, 255), 255, 215, 200)
            canvas.drawText(rotuloCortado, w / 2f + tremor, baseY, textoForte)
            textoForte.textAlign = Paint.Align.LEFT
        }
        canvas.restore()
    }

    /**
     * Terminal de reparo: painel escuro para o texto ficar nítido sobre o
     * vidro, cabeçalho com luz verde, linhas claras em ordem, cursor piscando e
     * barra de progresso grossa com porcentagem.
     */
    private fun desenharTerminal(canvas: Canvas, w: Float, h: Float, destaque: Int) {
        val margem = dp(14f)
        val decorrido = (SystemClock.uptimeMillis() - reparoInicio).coerceAtLeast(0L)
        val progresso = (decorrido.toFloat() / duracaoReparoMs).coerceIn(0f, 1f)
        val visiveis = if (linhasReparo.isEmpty()) {
            0
        } else {
            val passo = duracaoReparoMs / (linhasReparo.size + 1)
            if (decorrido >= duracaoReparoMs) linhasReparo.size else (decorrido / passo).toInt().coerceIn(0, linhasReparo.size)
        }
        val verde = Color.rgb(124, 255, 178)
        val verdeClaro = Color.rgb(214, 255, 232)

        // Painel escuro e grade fina: o terminal fica legível sobre o vidro.
        forma.color = Color.argb(168, 2, 10, 15)
        canvas.drawRect(0f, 0f, w, h, forma)
        forma.color = comAlfa(verde, 0.06f)
        var linhaGrade = dp(5f)
        while (linhaGrade < h) {
            canvas.drawRect(0f, linhaGrade, w, linhaGrade + dp(0.6f), forma)
            linhaGrade += dp(4f)
        }

        // Faixa de estado à esquerda, como um terminal de verdade.
        forma.color = comAlfa(verde, 0.95f)
        canvas.drawRect(dp(5f), dp(9f), dp(8f), h - dp(9f), forma)

        // Cabeçalho: luz acesa, título claro e porcentagem.
        arco.strokeWidth = dp(1.2f)
        arco.color = verde
        canvas.drawCircle(margem + dp(4f), dp(16f), dp(3f), arco)
        forma.color = verde
        canvas.drawCircle(margem + dp(4f), dp(16f), dp(1.4f), forma)
        mono.textSize = sp * 9.2f
        mono.typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
        val pct = "${(progresso * 100).toInt()}%"
        val larguraPct = mono.measureText(pct)
        val titulo = TextUtils.ellipsize(
            "JARVIS · TERMINAL DE REPARO",
            mono,
            max(w - margem * 2f - larguraPct - dp(26f), dp(30f)),
            TextUtils.TruncateAt.END,
        ).toString()
        mono.color = verdeClaro
        canvas.drawText(titulo, margem + dp(11f), dp(19.2f), mono)
        mono.color = Color.rgb(150, 240, 255)
        canvas.drawText(pct, w - margem - larguraPct, dp(19.2f), mono)

        // Divisor que se preenche com o progresso.
        forma.color = comAlfa(verde, 0.30f)
        canvas.drawRect(margem, dp(26.5f), w - margem, dp(28.5f), forma)
        forma.color = verde
        canvas.drawRect(margem, dp(26.5f), margem + (w - margem * 2f) * progresso, dp(28.5f), forma)

        // Linhas do reparo, claras e maiores.
        mono.textSize = sp * 8.6f
        var y = dp(43f)
        for (indice in 0 until visiveis) {
            val ultima = indice == linhasReparo.lastIndex
            mono.color = if (ultima) Color.rgb(200, 255, 226) else verdeClaro
            val linha = TextUtils.ellipsize(
                linhasReparo[indice], mono, w - margem * 2f - dp(4f), TextUtils.TruncateAt.END
            )
            canvas.drawText(linha.toString(), margem, y, mono)
            // Sublinhado discreto para guiar a leitura.
            forma.color = comAlfa(verde, 0.10f)
            canvas.drawRect(margem, y + dp(2.2f), w - margem, y + dp(2.8f), forma)
            y += dp(14.2f)
        }
        // Cursor piscando no fim da última linha.
        if (decorrido < duracaoReparoMs && config.animacoes) {
            if ((decorrido / 380L) % 2L == 0L) {
                forma.color = verde
                canvas.drawRect(margem, y - dp(8f), margem + dp(5.5f), y - dp(0.5f), forma)
            }
        }

        // Barra de progresso grossa, com brilho.
        val barraY = h - dp(16f)
        val barraAltura = dp(6f)
        forma.color = Color.rgb(16, 52, 42)
        retangulo.set(margem, barraY, w - margem, barraY + barraAltura)
        canvas.drawRoundRect(retangulo, dp(3f), dp(3f), forma)
        if (progresso > 0f) {
            forma.color = verde
            retangulo.set(
                margem, barraY,
                margem + max((w - margem * 2f) * progresso, dp(6f)),
                barraY + barraAltura,
            )
            canvas.drawRoundRect(retangulo, dp(3f), dp(3f), forma)
            forma.color = comAlfa(Color.WHITE, 0.55f)
            retangulo.set(
                margem, barraY + dp(1f),
                margem + max((w - margem * 2f) * progresso, dp(6f)) - dp(2f),
                barraY + dp(2.6f),
            )
            canvas.drawRoundRect(retangulo, dp(1f), dp(1f), forma)
        }
        if (decorrido < duracaoReparoMs) postInvalidateOnAnimation()
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                inicioX = event.x
                inicioY = event.y
                mexeuX = 0f
                mexeuY = 0f
                toqueRawX = event.rawX
                toqueRawY = event.rawY
                arrastandoJanela = false
                podeArrastarJanela = config.movel && !expandida
                if (podeArrastarJanela) aoIniciarArrasto?.invoke(event.rawX, event.rawY)
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                mexeuX = event.x - inicioX
                mexeuY = event.y - inicioY
                if (podeArrastarJanela) {
                    val dxRaw = event.rawX - toqueRawX
                    val dyRaw = event.rawY - toqueRawY
                    if (!arrastandoJanela &&
                        Math.hypot(dxRaw.toDouble(), dyRaw.toDouble()) > dp(6f).toDouble()
                    ) {
                        arrastandoJanela = true
                    }
                    if (arrastandoJanela) aoMoverArrasto?.invoke(event.rawX, event.rawY)
                }
                return true
            }
            MotionEvent.ACTION_UP -> {
                if (arrastandoJanela) {
                    aoSoltarArrasto?.invoke()
                    arrastandoJanela = false
                    return true
                }
                if (expandida && abs(mexeuX) > dp(26f) && abs(mexeuX) > abs(mexeuY)) {
                    aoArrastarPagina?.invoke(if (mexeuX < 0f) 1 else -1)
                } else if (abs(mexeuX) <= dp(14f) && abs(mexeuY) <= dp(14f)) {
                    aoTocar?.invoke(event.x, event.y)
                }
                return true
            }
            MotionEvent.ACTION_CANCEL -> {
                if (arrastandoJanela) {
                    aoSoltarArrasto?.invoke()
                    arrastandoJanela = false
                }
                return true
            }
        }
        return super.onTouchEvent(event)
    }

    override fun performClick(): Boolean {
        super.performClick()
        return true
    }
}
