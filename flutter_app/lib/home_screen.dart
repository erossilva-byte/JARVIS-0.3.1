import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'catalog.dart';
import 'drawer.dart';
import 'command_center.dart';
import 'nucleo/humor_nucleo.dart';
import 'nucleo/nucleo_page.dart';
import 'hologram.dart';
import 'pages.dart';
import 'provider_settings_page.dart';
import 'systems_view.dart';
import 'ui_common.dart';
import 'services/kws_bridge.dart';
import 'services/kws_controller.dart';
import 'services/abrir_tela.dart';
import 'core/identidade_do_assistente.dart';
import 'core/persona.dart';
import 'services/aparelho_service.dart';
import 'services/arquivos_page.dart';
import 'services/documentos_android.dart';
import 'services/documentos_page.dart';
import 'services/ativacao_ultron_page.dart';
import 'services/retorno_jarvis_page.dart';
import 'services/persona_store.dart';
import 'services/atualizacao_page.dart';
import 'services/conversa_store.dart';
import 'services/dispositivo_page.dart';
import 'services/localizacao_service.dart';
import 'services/gestos_page.dart';
import 'services/habilidades_page.dart';
import 'services/historico_page.dart';
import 'services/hud_service.dart';
import 'services/kws_settings_page.dart';
import 'services/memoria_page.dart';
import 'services/palco_page.dart';
import 'services/pareamento_page.dart';
import 'services/memoria_store.dart';
import 'services/pessoas_page.dart';
import 'services/personalidade_page.dart';
import 'services/personalidade_store.dart';
import 'services/pessoas_store.dart';
import 'services/sistema_android.dart';
import 'services/timbre_page.dart';
import 'services/tutorial_page.dart';
import 'services/voice_conversation_page.dart';
import 'services/cadastro_voz_page.dart';
import 'services/visao_page.dart';
import 'services/voz_externa_page.dart';
import 'services/voz_jarvis.dart';
import 'services/voz_tela_cheia_page.dart';

// Interface clássica restaurada: HUD central, barra superior, painel lateral,
// monitor do sistema, comandos rápidos e conversa.
class LegacyHomeScreen extends StatefulWidget {
  const LegacyHomeScreen({super.key});
  @override
  State<LegacyHomeScreen> createState() => _LegacyHomeScreenState();
}

class _LegacyHomeScreenState extends State<LegacyHomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 20),
  )..repeat();
  late final TextEditingController composer = TextEditingController();
  late final TextEditingController search = TextEditingController();
  StreamSubscription<KwsCommandEvent>? voiceSubscription;
  StreamSubscription<IntencaoSistema>? sistemaSubscription;
  String query = '';
  int tab = 0;

  /// Jarvis acordado pela palavra de ativação: a tela mostra que ele está
  /// ativo e o microfone já está aberto pelo serviço em primeiro plano.
  bool ativo = false;

  /// Mudo ligado: o JARVIS para de escutar e de falar até o usuário desligar.
  bool mudo = false;
  Timer? ativoTimer;
  String clock = '';
  Timer? clockTimer;

  /// Atualiza a posição guardada de tempos em tempos, sem pedir nada ao
  /// usuário: o clima responde com o lugar certo mesmo depois de horas.
  Timer? localTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateClock();
    clockTimer =
        Timer.periodic(const Duration(seconds: 1), (_) => _updateClock());
    unawaited(_ativarKwsAoAbrir());
    jarvisKwsController.addListener(_refreshKws);
    unawaited(_ligarSistema());
    unawaited(_atualizarLocalizacao());
    localTimer = Timer.periodic(
        const Duration(minutes: 20), (_) => unawaited(_atualizarLocalizacao()));
    voiceSubscription = KwsController.commandBus.listen((event) {
      if (!mounted) {
        return;
      }
      if (event.type == 'wake') {
        _marcarAtivo(event.text);
      } else if (event.type == 'command_result' &&
          event.text.trim().isNotEmpty) {
        _desmarcarAtivo();
        _openConversation(event.text.trim(), fromVoice: true);
      } else if (event.type == 'command_error' && event.message.isNotEmpty) {
        _mostrarAvisoVoz(_mensagemVozAmigavel(event.message));
      } else if (event.type == 'calou') {
        // Celular virado para baixo: o Android já parou a fala; a tela confirma.
        _desmarcarAtivo();
        if (event.message.isNotEmpty) _mostrarAvisoVoz(event.message);
      }
    });
  }

  /// Mantém o detector ativo sempre que o app abre. Se o usuário já autorizou
  /// o microfone, o serviço em primeiro plano continua ouvindo em segundo plano;
  /// na primeira vez o Android mostra o pedido de permissão.
  Future<void> _ativarKwsAoAbrir() async {
    final status = await jarvisKwsController.initialize();
    if (!mounted) return;
    // O mudo fica gravado no aparelho: reabrir o app não volta a escutar.
    if (status.mudo != mudo) setState(() => mudo = status.mudo);
    if (status.mudo) return;
    if (!status.available || status.listening || !status.ok) return;
    // A tela abriu porque o JARVIS foi chamado: o microfone é do comando agora.
    // Ligar o detector aqui tomava a captura e o comando voltava como
    // "não consegui entender" mesmo com a fala clara.
    if (status.comandoAtivo) return;
    await jarvisKwsController.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Modo de animação reduzida (Seção 3D): com a preferência do sistema ligada, o núcleo
    // para de girar em vez de continuar consumindo quadros.
    final reduzir = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduzir) {
      motion.stop();
      motion.value = 0;
    } else if (!motion.isAnimating) {
      motion.repeat();
    }
  }

  void _updateClock() {
    if (!mounted) {
      return;
    }
    final now = DateTime.now();
    setState(() => clock =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}');
  }

  /// Mostra o aviso "JARVIS ATIVO" e confirma com o Android que a tela veio
  /// para a frente e o microfone está ativo.
  /// Avisa o HUD nativo do estado falado, sem atrapalhar se ele não existir.
  void _avisarHudVoz(String estado) {
    unawaited(() async {
      try {
        await HudControle.informarVoz(estado);
      } catch (_) {
        // Fora do Android ou HUD desligado: nada a avisar.
      }
    }());
  }

  void _marcarAtivo(String palavra) {
    if (!mounted || mudo) return;
    setState(() => ativo = true);
    _avisarHudVoz('ouvindo');
    unawaited(() async {
      try {
        await AparelhoService().ativarEmSegundoPlano();
      } catch (_) {
        // Fora do Android não há o que ativar; a tela já mostrou o aviso.
      }
    }());
    ativoTimer?.cancel();
    ativoTimer = Timer(const Duration(seconds: 25), _desmarcarAtivo);
  }

  /// Lê e guarda a posição quando o app está aberto. Sem permissão já
  /// concedida, o serviço não abre pedido nenhum — só devolve o que existir.
  Future<void> _atualizarLocalizacao() async {
    try {
      await LocalizacaoService().atualizar();
    } catch (_) {
      // Fora do Android ou sem GPS: segue sem posição.
    }
  }

  void _abrirDispositivo() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const DispositivoPage()));
  }

  void _desmarcarAtivo() {
    ativoTimer?.cancel();
    if (!mounted || !ativo) return;
    setState(() => ativo = false);
    _avisarHudVoz('');
  }

  /// Liga e desliga o mudo do microfone pela tela principal.
  ///
  /// Com o mudo ligado o detector de palavra é parado de verdade (não é só um
  /// selo na tela) e a fala em andamento é interrompida. Desligar volta a
  /// escutar pelo mesmo caminho do botão de voz, com o motivo real quando falha.
  Future<void> _alternarMudo() async {
    // Lê o estado real antes de alternar: a ilha pode ter mudado o mudo
    // enquanto o app estava aberto, e o botão não pode brigar com ela.
    var atual = mudo;
    try {
      final status = await jarvisKwsController.refresh();
      if (status.available) atual = status.mudo;
    } catch (_) {
      // Sem a ponte nativa vale o estado local desta sessão.
    }
    if (!mounted) return;
    if (atual != mudo) setState(() => mudo = atual);
    final novo = !atual;
    if (novo) {
      ativoTimer?.cancel();
      if (mounted) setState(() => ativo = false);
      try {
        await const VozJarvis().parar();
      } catch (_) {
        // Nada falando: nada a interromper.
      }
    }
    KwsStatus? status;
    try {
      status = await jarvisKwsController.definirMudo(novo);
    } catch (_) {
      // Sem a ponte nativa o mudo ainda vale nesta sessão.
    }
    if (!mounted) return;
    setState(() => mudo = status?.mudo ?? novo);
    if (novo) {
      _mostrarAvisoVoz(
          'Mudo ligado: o microfone está desligado e o JARVIS não escuta nem fala até você desmutar.');
      return;
    }
    _mostrarAvisoVoz('Mudo desligado: o JARVIS voltou a escutar.');
    await _startVoice();
  }

  /// O menu do núcleo flutuante troca a persona por fora do Flutter: ao voltar
  /// ao primeiro plano, o app relê a preferência e muda tema, voz e desenho.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado != AppLifecycleState.resumed) return;
    final antes = PersonaAtual.atual;
    unawaited(PersonaAtual.recarregar().then((_) {
      if (mounted) setState(() {});
      // O menu do núcleo troca a persona por fora do Flutter; as frases de
      // ativação acompanham a persona (JARVIS ou ULTRON) sem esperar o app
      // ser reaberto.
      if (PersonaAtual.atual != antes) {
        unawaited(jarvisKwsController.aplicarHotword());
      }
    }));
    // O mudo pode ter mudado pela ilha ou pelo aviso do sistema enquanto o
    // app estava fora; relê o estado nativo para a tela e o detector baterem.
    unawaited(jarvisKwsController.refresh().then((status) {
      if (!mounted) return;
      if (status.mudo != mudo) {
        setState(() {
          mudo = status.mudo;
          if (mudo) ativo = false;
        });
      }
    }));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clockTimer?.cancel();
    localTimer?.cancel();
    ativoTimer?.cancel();
    jarvisKwsController.removeListener(_refreshKws);
    voiceSubscription?.cancel();
    sistemaSubscription?.cancel();
    motion.dispose();
    composer.dispose();
    search.dispose();
    super.dispose();
  }

  /// Atalhos do ícone, widget e compartilhamento entram pela mesma porta.
  Future<void> _ligarSistema() async {
    await SistemaAndroid.iniciar();
    if (!mounted) return;
    sistemaSubscription = SistemaAndroid.intencoes.listen(_abrirIntencao);
    unawaited(SistemaAndroid.atualizarWidget(_kwsLabel));
  }

  void _abrirIntencao(IntencaoSistema intencao) {
    if (!mounted) return;
    // Tela do JARVIS pedida na voz de fundo (“abre o modo visão”): o serviço
    // trouxe só a chave; quem monta a tela é o app.
    if (intencao.pediuTela) {
      final tela = intencao.telaPedida;
      if (tela == null) {
        _mostrarAvisoVoz('Não conheço essa tela do JARVIS nesta versão.');
        return;
      }
      unawaited(AbrirTela.abrir(tela).then((resultado) {
        if (!resultado.ok) _mostrarAvisoVoz(resultado.mensagem);
      }));
      return;
    }
    if (intencao.abrirPalco) {
      // A voz de fundo reconheceu “mostra fotos de…” e trouxe o pedido pronto:
      // a tela abre já pesquisando, sem passar pelo módulo nem pelo provedor.
      final pedido = intencao.pedidoPalco;
      if (pedido == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Não entendi o pedido do palco. Tente “mostra fotos de…” ou '
                '“traz as últimas notícias de…”.')));
        return;
      }
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => PalcoPage(pedidoInicial: pedido)));
      return;
    }
    if (intencao.abrirAtivo) {
      _marcarAtivo(intencao.texto);
    } else if (intencao.abrirVoz) {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VozTelaCheiaPage(controller: jarvisKwsController),
      ));
    } else if (intencao.abrirHistorico) {
      unawaited(_abrirHistorico());
    } else if (intencao.documentoCompartilhado) {
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => DocumentosPage(
              arquivoInicial: ArquivoEscolhido(
                  nome: intencao.texto, bytes: intencao.bytes!))));
    } else if (intencao.textoCompartilhado) {
      _openConversation(intencao.texto);
    } else if (intencao.abrirConversa) {
      _openConversation('');
    }
  }

  Future<void> _abrirMemoria() async {
    try {
      final store = await MemoriaStore.abrir();
      if (!mounted) return;
      await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => MemoriaPage(store: store)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('O cofre local não está disponível neste aparelho.')),
      );
    }
  }

  Future<void> _abrirPessoas() async {
    try {
      final store = await PessoasStore.abrir();
      if (!mounted) return;
      await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => PessoasPage(store: store)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'O armazenamento seguro das fichas não está disponível neste aparelho.')),
      );
    }
  }

  Future<void> _abrirPersonalidade() async {
    try {
      final store = await PersonalidadeStore.abrir();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PersonalidadePage(store: store),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'As preferências de personalidade não estão disponíveis neste aparelho.')),
      );
    }
  }

  Future<void> _abrirHistorico() async {
    try {
      final store = await ConversaStore.abrir();
      if (!mounted) return;
      await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => HistoricoPage(store: store)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('O histórico não está disponível neste aparelho.')),
      );
    }
  }

  String _mensagemVozAmigavel(String mensagem) {
    final tecnica = mensagem.contains('maxActivePaths') ||
        mensagem.contains('Exception') ||
        mensagem.contains('JNI') ||
        mensagem.contains('field ID');
    if (tecnica) {
      return 'O detector de voz local falhou. O microfone por toque continua disponível.';
    }
    return mensagem;
  }

  void _mostrarAvisoVoz(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(mensagem),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 78),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(label: 'Diagnóstico', onPressed: _openKwsSettings),
    ));
  }

  void _openConversation(String command, {bool fromVoice = false}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          VoiceConversationPage(initialCommand: command, fromVoice: fromVoice),
    ));
  }

  void _refreshKws() {
    if (!mounted) {
      return;
    }
    HumorNucleoControle.definirEscuta(
        jarvisKwsController.phase == KwsPhase.listening);
    setState(() {});
    unawaited(SistemaAndroid.atualizarWidget(_kwsLabel));
  }

  /// Estado real do detector local. Substitui o antigo "ONLINE" fixo da gaveta,
  /// que não media nada e afirmava saúde do sistema sem verificação.
  String get _kwsLabel {
    switch (jarvisKwsController.phase) {
      case KwsPhase.listening:
        return 'KWS ESCUTANDO';
      case KwsPhase.unavailable:
        return 'KWS INDISPONÍVEL';
      case KwsPhase.error:
        return 'KWS COM FALHA';
      case KwsPhase.idle:
        return 'KWS PRONTO';
      case KwsPhase.starting:
        return 'KWS INICIANDO';
      case KwsPhase.stopping:
        return 'KWS ENCERRANDO';
      case KwsPhase.unknown:
        return 'KWS NÃO VERIFICADO';
    }
  }

  HologramEstado get _holoEstado => switch (jarvisKwsController.phase) {
        KwsPhase.listening => HologramEstado.ouvindo,
        KwsPhase.starting || KwsPhase.stopping => HologramEstado.processando,
        KwsPhase.error || KwsPhase.unavailable => HologramEstado.erro,
        _ => HologramEstado.espera,
      };

  Color get _kwsColor {
    switch (jarvisKwsController.phase) {
      case KwsPhase.listening:
      case KwsPhase.idle:
        return const Color(0xFF64E6B1);
      case KwsPhase.unavailable:
        return const Color(0xFFFFC66D);
      case KwsPhase.error:
        return const Color(0xFFFF8A80);
      case KwsPhase.starting:
      case KwsPhase.stopping:
      case KwsPhase.unknown:
        return muted;
    }
  }

  void _openModule(String name) {
    if (name == 'Memória semântica') {
      unawaited(_abrirMemoria());
      return;
    }
    if (name == 'Pessoas e contexto') {
      unawaited(_abrirPessoas());
      return;
    }
    if (name == 'Personalização') {
      unawaited(_abrirPersonalidade());
      return;
    }
    if (name == 'Visão e OCR') {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const VisaoPage()));
      return;
    }
    if (name == 'Arquivos') {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const ArquivosPage()));
      return;
    }
    if (name == 'Habilidades em Markdown') {
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const HabilidadesPage()));
      return;
    }
    if (name == 'Atualizações') {
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AtualizacaoPage()));
      return;
    }
    if (name == 'Pareamento Windows') {
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const PareamentoPage()));
      return;
    }
    if (name == 'Gestos e modo noturno') {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const GestosPage()));
      return;
    }
    if (name == 'Perfis de timbre') {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const TimbrePage()));
      return;
    }
    final matches = modules.where((item) => item.name == name);
    if (matches.isEmpty) {
      return;
    }
    final module = matches.first;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ModulePage(module: module),
    ));
  }

  /// Tutorial: chaves, permissões e o estado de cada função, num lugar só.
  void _openTutorial() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const TutorialPage()));

  /// Ativa o ULTRON (com a cena) ou volta ao JARVIS, direto.
  ///
  /// A explicação da troca aparece só na primeira vez, como o dono decidiu;
  /// depois disso a gaveta troca sem perguntar e a volta é sempre imediata.
  Future<void> _abrirUltron() async {
    final personaAntes = PersonaAtual.atual;
    if (PersonaAtual.atual == Persona.ultron) {
      // Cena de volta: o núcleo do ULTRON vira o do JARVIS devagar e a
      // transição é falada nos dois sentidos. A persona só troca ao terminar.
      final gravou = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(builder: (_) => const RetornoJarvisPage()));
      if (!mounted) return;
      if (PersonaAtual.atual != personaAntes) {
        unawaited(jarvisKwsController.aplicarHotword());
      }
      setState(() {});
      if (gravou == null) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(gravou
            ? 'JARVIS de volta: persona, voz e núcleo restaurados.'
            : 'JARVIS ativo nesta sessão, mas o aparelho não gravou a escolha.'),
      ));
      return;
    }
    var avisar = true;
    try {
      avisar = !(await PersonaStore.abrir()).confirmacaoVista();
    } catch (_) {
      // Sem preferências, a explicação aparece: nunca trocar em silêncio.
      avisar = true;
    }
    if (avisar) {
      if (!mounted) return;
      final confirmou = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          key: const ValueKey('confirmar-ultron'),
          backgroundColor: panel,
          title: const Text('Ativar o ULTRON?',
              style: TextStyle(color: Color(0xFFFF8A80))),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final linha in oQueMudaNoUltron)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('· $linha',
                      style: TextStyle(fontSize: 12, color: muted)),
                ),
              Text(
                  'Ele é um personagem de ficção: recua em assunto '
                  'sensível e nunca ameaça de verdade.',
                  style: TextStyle(fontSize: 11, color: muted)),
            ],
          ),
          actions: [
            TextButton(
                key: const ValueKey('cancelar-ultron'),
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Agora não')),
            FilledButton(
                key: const ValueKey('confirmar-ultron-sim'),
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Ativar ULTRON')),
          ],
        ),
      );
      if (confirmou != true) return;
      try {
        await (await PersonaStore.abrir()).marcarConfirmacaoVista(true);
      } catch (_) {
        // Não gravar o aviso só faz a explicação aparecer de novo.
      }
    }
    if (!mounted) return;
    final gravou = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => const AtivacaoUltronPage()));
    if (!mounted) return;
    if (PersonaAtual.atual != personaAntes) {
      unawaited(jarvisKwsController.aplicarHotword());
    }
    setState(() {});
    if (gravou == false) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('ULTRON ativo nesta sessão, mas o aparelho não gravou '
            'a escolha: ao reabrir, ele volta ao JARVIS.'),
      ));
    }
  }

  void _openSettings() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SettingsPage(controller: jarvisKwsController),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        titleSpacing: 12,
        title: Row(children: [
          BrandMark(),
          SizedBox(width: 9),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(nomeDoAssistenteEmCaixa(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.45,
                        fontWeight: FontWeight.w700)),
                Text('PERSONAL AI SYSTEM',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 7.5, letterSpacing: 1.5, color: muted)),
              ])),
        ]),
        actions: [
          IconButton(
              tooltip: 'Voz e palavra de ativação',
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) =>
                          KwsSettingsPage(controller: jarvisKwsController))),
              icon: Icon(Icons.graphic_eq_rounded, color: cyan)),
          IconButton(
              tooltip: 'Modo voz em tela cheia',
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) =>
                          VozTelaCheiaPage(controller: jarvisKwsController))),
              icon: Icon(Icons.fullscreen_rounded, color: cyan)),
          IconButton(
              key: const ValueKey('abrir-dispositivo-central'),
              tooltip: 'Status do celular',
              onPressed: _abrirDispositivo,
              icon: Icon(Icons.phone_android_rounded, color: cyan)),
          IconButton(
              key: const ValueKey('historico-button'),
              tooltip: 'Histórico de conversas',
              onPressed: _abrirHistorico,
              icon: Icon(Icons.history_rounded, color: cyan)),
          IconButton(
              key: const ValueKey('settings-button'),
              tooltip: 'Configurações',
              onPressed: _openSettings,
              icon: Icon(Icons.tune_rounded, color: cyan)),
          const SizedBox(width: 6),
        ],
      ),
      drawer: JarvisDrawer(
        onSelectTab: (value) => setState(() => tab = value),
        onProviders: _openProviderSettings,
        onKws: _openKwsSettings,
        onVozExterna: _openVozExterna,
        onCadastroVoz: _openCadastroVoz,
        onNucleo: _openNucleo,
        onModule: _openModule,
        onSettings: _openSettings,
        onTutorial: _openTutorial,
        onUltron: _abrirUltron,
        ultronLabel: PersonaAtual.atual == Persona.ultron
            ? 'VOLTAR AO JARVIS'
            : 'MODO ULTRON',
        kwsLabel: _kwsLabel,
        kwsColor: _kwsColor,
      ),
      body: SafeArea(
          child: Column(children: [
        if (mudo)
          Container(
            key: const ValueKey('jarvis-mudo'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: const Color(0xFFFFC66D).withValues(alpha: .14),
            child: const Row(children: [
              Icon(Icons.mic_off_rounded, color: Color(0xFFFFC66D), size: 16),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'JARVIS MUDO · microfone desligado e fala interrompida',
                  style: TextStyle(fontSize: 10.5, color: Color(0xFFFFC66D)),
                ),
              ),
            ]),
          ),
        if (ativo && !mudo)
          Container(
            key: const ValueKey('jarvis-ativo'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: cyan.withValues(alpha: .14),
            child: Row(children: [
              Icon(Icons.mic_rounded, color: cyan, size: 16),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'JARVIS ATIVO · microfone aberto, pode falar',
                  style: TextStyle(fontSize: 10.5, color: cyan),
                ),
              ),
            ]),
          ),
        Expanded(
            child: tab == 0
                ? CommandCenter(
                    animation: motion,
                    clock: clock,
                    composer: composer,
                    moduleCount: modules.length,
                    onConversation: _openConversation,
                    onVoiceStart: _startVoice,
                    onProviders: _openProviderSettings,
                    onKws: _openKwsSettings,
                    onSystems: () => setState(() => tab = 1),
                    holograma: _holoEstado,
                    mudo: mudo,
                    onMute: _alternarMudo,
                  )
                : SystemsView(
                    query: query,
                    search: search,
                    onQuery: (value) => setState(() => query = value),
                    onOpen: (module) => _openModule(module.name),
                    onProviders: _openProviderSettings,
                    onKws: _openKwsSettings,
                  )),
      ])),
      bottomNavigationBar: NavigationBar(
        height: 66,
        backgroundColor: const Color(0xFF08121E),
        indicatorColor: cyan.withValues(alpha: .13),
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: [
          NavigationDestination(
              icon: Icon(Icons.blur_circular_rounded),
              selectedIcon: Icon(Icons.blur_on_rounded, color: cyan),
              label: 'Comando'),
          NavigationDestination(
              icon: Icon(Icons.grid_view_rounded),
              selectedIcon: Icon(Icons.grid_view_rounded, color: cyan),
              label: 'Sistemas'),
        ],
      ),
    );
  }

  Future<void> _startVoice() async {
    if (mudo) {
      _mostrarAvisoVoz(
          'Microfone mudo. Desmute no botão Mudo ou na ilha para eu voltar a escutar.');
      return;
    }
    try {
      final status = await jarvisKwsController.start();
      if (!mounted) {
        return;
      }
      if (status.mudo) {
        setState(() => mudo = true);
        _mostrarAvisoVoz(
            'Microfone mudo. Desmute no botão Mudo ou na ilha para eu voltar a escutar.');
        return;
      }
      if (status.listening) {
        _mostrarAvisoVoz('Escuta KWS iniciada.');
      } else {
        _mostrarAvisoVoz(_mensagemVozAmigavel(
            status.error.isNotEmpty ? status.error : status.detail));
      }
    } catch (error) {
      if (mounted) {
        _mostrarAvisoVoz(
            'Não foi possível iniciar a escuta. Abra o diagnóstico para ver o detalhe.');
      }
    }
  }

  void _openProviderSettings() => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ProviderSettingsPage()));
  void _openKwsSettings() => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => KwsSettingsPage(controller: jarvisKwsController)));

  /// Voz por ID e chave do serviço externo, a partir da gaveta.
  void _openVozExterna() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const VozExternaPage()));

  /// Cadastro de voz biométrico do usuário, a partir da gaveta.
  void _openCadastroVoz() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const CadastroVozPage()));

  /// Núcleo flutuante: a tela existia só dentro do avatar, fora da gaveta.
  void _openNucleo() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const NucleoPage()));
}
