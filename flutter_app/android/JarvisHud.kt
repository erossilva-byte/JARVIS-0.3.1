package com.jarvis.nova

import android.accessibilityservice.AccessibilityService
import android.app.AlarmManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import android.view.Gravity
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

/**
 * HUD — a pílula fixa do JARVIS por cima dos outros apps.
 *
 * Uma pílula pequena mostra a hora, a bateria, o próximo alarme, quantas
 * notificações estão na barra, o silêncio do toque e a música que está tocando
 * (título de verdade, lido da sessão de mídia). Um toque abre os 12 botões e os
 * atalhos opcionais que a pessoa escolheu no app.
 *
 * Metade dos botões é resolvida aqui mesmo — volume, toque, início, voltar,
 * fechar, abrir o app e os atalhos de WhatsApp, YouTube, Spotify e câmera —
 * porque essas não podem depender de um motor Flutter respondendo. As outras
 * (calar, ler a tela, música, ler notificações, status) voltam pelo canal
 * `com.jarvis.nova/hud` e são executadas pelo Dart, com os mesmos serviços que
 * a voz usa.
 *
 * Exige “Exibir sobre outros apps”; sem a autorização, [mostrar] devolve
 * `sem_permissao` e nada é desenhado por cima de ninguém.
 */
object JarvisHud {
    const val CANAL = "com.jarvis.nova/hud"

    /**
     * As 12 ações, na ordem do HUD.
     *
     * Mesma lista de `acoesDoHud` em `core/hud.dart`; o teste
     * `hud_paridade_test.dart` falha se as duas divergirem.
     */
    val BOTOES = listOf(
        "falar", "pararFala", "lerTela", "musica", "proxima", "anterior",
        "mudo", "volumeMais", "volumeMenos", "inicio", "voltar", "fechar",
    )

    /**
     * Os atalhos opcionais, na ordem do catálogo.
     *
     * Mesma lista de `atalhosDoHud` em `core/hud.dart`; o teste
     * `hud_paridade_test.dart` falha se as duas divergirem. A escolha da pessoa
     * é lida de `jarvis.hud.atalhos`, gravada pelo Flutter.
     */
    val ATALHOS = listOf(
        "whatsapp", "camera", "youtube", "spotify", "lerNotificacoes",
        "statusAparelho",
    )

    /** Quantos atalhos cabem na pílula (o mesmo limite do Dart). */
    const val MAX_ATALHOS = 4

    private val ROTULOS_ATALHOS = mapOf(
        "whatsapp" to "WhatsApp",
        "camera" to "Câmera",
        "youtube" to "YouTube",
        "spotify" to "Spotify",
        "lerNotificacoes" to "Notif.",
        "statusAparelho" to "Status",
    )

    /** Pacote que o próprio Android abre; vazio quando quem resolve é o Dart. */
    private val PACOTES = mapOf(
        "whatsapp" to "com.whatsapp",
        "youtube" to "com.google.android.youtube",
        "spotify" to "com.spotify.music",
    )

    private val ROTULOS = mapOf(
        "falar" to "Falar",
        "pararFala" to "Calar",
        "lerTela" to "Tela",
        "musica" to "Música",
        "proxima" to "Próxima",
        "anterior" to "Anterior",
        "mudo" to "Mudo",
        "volumeMais" to "Vol+",
        "volumeMenos" to "Vol−",
        "inicio" to "Início",
        "voltar" to "Voltar",
        "fechar" to "Fechar",
    )

    private var app: Context? = null
    private var gerenciador: WindowManager? = null
    private var janela: View? = null
    private var ativo = false
    private var canal: MethodChannel? = null
    private var relogio: TextView? = null
    private var linhaEstado: TextView? = null
    private var painel: LinearLayout? = null
    private var linhaDeAtalhos: LinearLayout? = null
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
                    resultado.success(
                        if (base == null) estado() + mapOf("motivo" to "sem_contexto")
                        else mostrar(base)
                    )
                }
                "esconder" -> resultado.success(esconder())
                "abrirAjusteSobreposicao" -> {
                    abrirAjuste()
                    resultado.success(null)
                }
                else -> resultado.notImplemented()
            }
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
        )
        val audio = base.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val (faixa, tocando) = midia(base)
        val (nivel, carregando) = bateria(base)
        return mapOf(
            "ativo" to ativo,
            "permissao" to podeSobrepor(base),
            "hora" to SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date()),
            "mudo" to (audio?.ringerMode != AudioManager.RINGER_MODE_NORMAL),
            "faixa" to faixa,
            "tocando" to tocando,
            "bateria" to (nivel ?: -1),
            "carregando" to carregando,
            "alarme" to proximoAlarme(base),
            "naoLidas" to JarvisNotificacaoListener.contarVivas(),
            "motivo" to "",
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
            isClickable = true
        }
        val relogio = TextView(base).apply {
            setTextColor(Color.WHITE)
            textSize = 15f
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
            setPadding(0, dp(6), 0, 0)
        }
        for (fileiraDeIds in BOTOES.chunked(3)) {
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
        // Atalhos: uma fileira só, com todos os botões do catálogo. Quais
        // aparecem vem da preferência gravada pelo Flutter; a fileira some
        // sozinha quando a pessoa não escolheu nenhum.
        val linhaDeAtalhos = LinearLayout(base).apply {
            orientation = LinearLayout.HORIZONTAL
            visibility = View.GONE
        }
        for (id in ATALHOS) {
            val botao = TextView(base).apply {
                tag = id
                text = ROTULOS_ATALHOS[id] ?: id
                setTextColor(Color.WHITE)
                textSize = 10f
                gravity = Gravity.CENTER
                setPadding(dp(8), dp(6), dp(8), dp(6))
                background = fundo(Color.parseColor(corBotao), dp(10))
                isClickable = true
                setOnClickListener { tocar(id) }
            }
            val parametros = LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f
            )
            parametros.setMargins(dp(3), dp(3), dp(3), dp(3))
            linhaDeAtalhos.addView(botao, parametros)
        }
        painel.addView(linhaDeAtalhos)
        pilula.setOnClickListener {
            painel.visibility =
                if (painel.visibility == View.VISIBLE) View.GONE else View.VISIBLE
        }
        raiz.addView(pilula)
        raiz.addView(painel)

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
            gravity = Gravity.TOP or Gravity.START
            x = dp(12)
            y = dp(64)
        }
        return try {
            gerenciadorJanelas.addView(raiz, parametrosJanela)
            gerenciador = gerenciadorJanelas
            janela = raiz
            this.relogio = relogio
            linhaEstado = linha
            this.painel = painel
            this.linhaDeAtalhos = linhaDeAtalhos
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

    /** Tira a pílula da tela; o relógio para junto. */
    fun esconder(): Map<String, Any> {
        principal.removeCallbacks(tique)
        val gerenciadorJanelas = gerenciador
        val vista = janela
        try {
            if (gerenciadorJanelas != null && vista != null) {
                gerenciadorJanelas.removeView(vista)
            }
        } catch (_: Exception) {
            // Já removida pela janela do sistema.
        }
        limpar()
        return estado()
    }

    private fun limpar() {
        janela = null
        gerenciador = null
        relogio = null
        linhaEstado = null
        painel = null
        linhaDeAtalhos = null
        ativo = false
    }

    private fun atualizar() {
        val estado = estado()
        relogio?.text = (estado["hora"] ?: "").toString()
        val partes = mutableListOf<String>()
        // Mesma ordem do Dart (`hudEmLinha`): bateria, alarme, notificações,
        // silêncio e música — cada um só quando o Android informou de verdade.
        val nivel = (estado["bateria"] as? Int) ?: -1
        if (nivel >= 0) {
            partes.add("$nivel%" + if (estado["carregando"] == true) " ⚡" else "")
        }
        val alarme = (estado["alarme"] ?: "").toString().trim()
        if (alarme.isNotEmpty()) partes.add("⏰ $alarme")
        val novas = (estado["naoLidas"] as? Int) ?: 0
        if (novas > 0) partes.add(if (novas == 1) "1 nova" else "$novas novas")
        if (estado["mudo"] == true) partes.add("mudo")
        val faixa = (estado["faixa"] ?: "").toString().trim()
        if (faixa.isNotEmpty()) {
            partes.add(if (estado["tocando"] == true) "▶ $faixa" else "⏸ $faixa")
        } else if (partes.isEmpty() || partes.size == 1) {
            partes.add("sem música")
        }
        linhaEstado?.text = partes.joinToString(" · ")
        atualizarAtalhos()
    }

    /** Mostra só os atalhos escolhidos, na ordem do catálogo. */
    private fun atualizarAtalhos() {
        val linha = linhaDeAtalhos ?: return
        val base = app ?: return
        val escolhidos = atalhosEscolhidos(base)
        for (i in 0 until linha.childCount) {
            val botao = linha.getChildAt(i)
            botao.visibility = if (escolhidos.contains(botao.tag)) {
                View.VISIBLE
            } else {
                View.GONE
            }
        }
        linha.visibility = if (escolhidos.isEmpty()) View.GONE else View.VISIBLE
    }

    /** A escolha gravada pelo Flutter, já sem repetição e no limite. */
    private fun atalhosEscolhidos(base: Context): List<String> = try {
        val bruto = base.getSharedPreferences(
            "FlutterSharedPreferences", Context.MODE_PRIVATE
        ).getString("flutter.jarvis.hud.atalhos", "").orEmpty()
        bruto.split(',')
            .map { it.trim() }
            .filter { ATALHOS.contains(it) }
            .distinct()
            .take(MAX_ATALHOS)
    } catch (_: Exception) {
        emptyList()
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
            "camera" -> abrirCamera(base)
            "whatsapp", "youtube", "spotify" -> abrirPacote(base, id)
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

    /** Abre o app do atalho pelo pacote, sem depender do motor Flutter. */
    private fun abrirPacote(base: Context, id: String) {
        val pacote = PACOTES[id] ?: return
        val nome = ROTULOS_ATALHOS[id] ?: id
        try {
            val intencao = base.packageManager.getLaunchIntentForPackage(pacote)
            if (intencao == null) {
                aviso(base, "O $nome não está instalado neste aparelho.")
                return
            }
            base.startActivity(intencao.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_: Exception) {
            aviso(base, "Não consegui abrir o $nome.")
        }
    }

    private fun abrirCamera(base: Context) {
        try {
            base.startActivity(
                Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (_: Exception) {
            aviso(base, "Este aparelho não abriu a câmera.")
        }
    }

    /** Bateria em % e se está carregando; `null` quando o Android não informa. */
    private fun bateria(base: Context): Pair<Int?, Boolean> = try {
        val intencao = base.registerReceiver(
            null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)
        ) ?: return null to false
        val nivel = intencao.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val escala = intencao.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        val status = intencao.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        val porcento = if (nivel >= 0 && escala > 0) nivel * 100 / escala else null
        porcento to (status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL)
    } catch (_: Exception) {
        null to false
    }

    /** Horário do próximo alarme do relógio; vazio quando não há ou não dá.
     *
     * `getNextAlarmClock` só responde com o acesso de alarme exato; sem ele o
     * retorno é nulo e a pílula simplesmente não mostra horário nenhum.
     */
    private fun proximoAlarme(base: Context): String = try {
        val gerenciador =
            base.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        val proximo = gerenciador?.nextAlarmClock ?: return ""
        SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(proximo.triggerTime))
    } catch (_: Exception) {
        ""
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
