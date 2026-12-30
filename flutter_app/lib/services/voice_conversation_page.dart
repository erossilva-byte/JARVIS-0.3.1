import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:record/record.dart';
import 'package:material_ui/material_ui.dart';

import '../core/acessibilidade.dart';
import '../core/agenda.dart';
import '../core/arquivo_analise.dart';
import '../core/reconhecimento_voz.dart';
import '../core/cadastro_voz.dart';
import '../core/voz_motor.dart';
import '../core/casa_inteligente.dart';
import '../core/acessibilidade_voz.dart';
import '../core/academia.dart';
import '../core/ocr_local.dart';
import '../core/instalacao_habilidade_remota.dart';
import '../core/execucao_sandbox.dart';
import '../core/rag_vetorial.dart';
import '../core/mcp_remoto.dart';
import '../core/anexo_email.dart';
import '../core/aparelho.dart';
import '../core/conta_google.dart';
import '../core/circuito.dart';
import '../core/circuito_em_uso.dart';
import '../core/circuito_no_chat.dart';
import '../core/clima.dart';
import '../core/confirmacao_tela.dart';
import '../core/documentos.dart';
import '../core/email_acoes.dart';
import '../core/novidades.dart';
import '../core/sugestao_resposta.dart';
import '../core/edicao_circuito.dart';
import '../core/conversa.dart';
import '../core/especialidades.dart';
import '../core/identidade_do_assistente.dart';
import '../core/estado_voz.dart';
import '../core/fala_em_fluxo.dart';
import '../core/aprendizado_erros.dart'
    show CorrecaoAprendida, correcaoExplicita, mensagemCorrecaoAprendida;
import '../core/habilidades.dart';
import '../core/historico_voz.dart';
import '../core/hora_data.dart';
import '../core/memoria_busca.dart';
import '../core/mapa_voz.dart';
import '../core/enem.dart';
import '../core/gestos_mao.dart';
import '../core/cursor_mao.dart';
import '../core/modos_chat.dart';
import '../core/treino_semanal.dart';
import '../core/palco.dart';
import '../core/pedido_abrir.dart';
import '../core/pesquisa_web.dart';
import '../core/persona.dart';
import '../core/personalidade.dart';
import '../core/pessoas.dart';
import '../core/proatividade.dart';
import '../core/sequencia_ultron.dart';
import '../core/stream_buffer.dart';
import '../core/tela_assistida.dart';
import '../core/visao.dart';
import '../nucleo/humor_nucleo.dart';
import '../nucleo/nucleo_controle.dart';
import '../ui_common.dart';
import 'abrir_app.dart';
import 'ativacao_ultron_page.dart';
import 'autopilot_store.dart';
import 'apelido.dart';
import 'aparelho_service.dart';
import 'abrir_tela.dart';
import 'avatar_fala_controller.dart';
import 'ferramentas_ia_service.dart';
import 'acessibilidade_service.dart';
import 'atualizacao_service.dart';
import 'ocr_service.dart';
import 'instalacao_habilidade_service.dart';
import 'execucao_sandbox_service.dart';
import 'rag_vetorial_service.dart';
import 'mcp_remoto_service.dart';
import 'agenda_store.dart';
import 'circuito_page.dart';
import 'clima_service.dart';
import 'comandos_android_service.dart';
import 'treino_semanal_store.dart';
import 'consentimento_visao.dart';
import 'documentos_android.dart';
import 'documentos_page.dart';
import 'documentos_store.dart';
import 'localizacao_service.dart';
import 'conversa_store.dart';
import 'persona_store.dart';
import 'anexo_arquivo.dart';
import 'academia_store.dart';
import 'modo_chat_store.dart';
import 'executor_app.dart';
import 'estudo_page.dart';
import 'fala_jarvis.dart';
import 'google_service.dart';
import 'aprendizado_service.dart';
import 'abertura_service.dart';
import 'habilidades_service.dart';
import 'palco_service.dart';
import 'historico_page.dart';
import 'kws_bridge.dart';
import 'kws_controller.dart';
import 'historico_voz_service.dart';
import 'ilha_service.dart';
import 'memoria_conversa_store.dart';
import 'memoria_store.dart';
import 'palco_page.dart';
import 'personalidade_store.dart';
import 'pesquisa_web_service.dart';
import 'pessoas_store.dart';
import 'proatividade_store.dart';
import 'provider_service.dart';
import 'sistema_android.dart';
import 'ultron_cena.dart';
import 'tarefas_da_voz.dart';
import 'visao_imagem.dart';
import 'visao_page.dart';
import 'visao_service.dart';
import 'reconhecimento_voz_service.dart';
import 'cadastro_voz_service.dart';
import 'casa_inteligente_service.dart';
import 'voz_jarvis.dart';
import 'voz_tela_cheia_page.dart';

class VoiceConversationPage extends StatefulWidget {
  const VoiceConversationPage(
      {super.key,
      required this.initialCommand,
      this.fromVoice = false,
      this.conversa,
      this.voz = const VozJarvis(),
      this.fala,
      this.historico,
      this.habilidadesServico,
      this.tela,
      this.atualizacao,
      this.ocr,
      this.habilidadesRemotas,
      this.sandbox,
      this.rag,
      this.mcp,
      this.tarefas,
      this.pesquisa,
      this.documentos,
      this.agenda,
      this.noticias,
      this.abertura,
      this.comporEmail,
      this.comporEmailComAnexo,
      this.anexos,
      this.agora,
      this.google,
      this.provedor,
      this.escolherFoto,
      this.escolherArquivo,
      this.analisadorVisao,
      this.embutida = false,
      this.onModoChat,
      this.onAbrirTreinos,
      this.ouvirAoAbrir = false});

  final String initialCommand;

  /// Acordou com uma palma: abre a conversa já ouvindo pelo microfone.
  final bool ouvirAoAbrir;

  /// Origem do comando: só a captura pelo KWS nativo pode dizer "capturado por voz".
  final bool fromVoice;

  /// Conversa existente (histórico); nulo cria uma nova.
  final Conversa? conversa;

  /// Voz de resposta; testes podem injetar uma implementação falsa.
  final VozJarvis voz;

  /// Fala completa (Fish Audio com volta para a voz local); nulo monta a
  /// padrão com [voz]. Injetável para teste, como a voz local.
  final FalaJarvis? fala;

  /// Histórico de execuções; nulo usa o armazenamento do aparelho.
  final HistoricoVozGateway? historico;

  /// Habilidades em Markdown do aparelho; nulo lê a pasta padrão.
  final HabilidadesService? habilidadesServico;

  /// Automação de tela; nulo usa a ponte Android com o consentimento do app.
  final AcessibilidadeService? tela;

  /// Atualização OTA; nulo usa a ponte Android. Injetável para teste.
  final AtualizacaoService? atualizacao;

  /// OCR local; nulo usa a ponte Android. Injetável para teste.
  final OcrService? ocr;

  /// Instalação remota de habilidades. Injetável para teste.
  final InstalacaoHabilidadeService? habilidadesRemotas;

  /// Execução de código em sandbox. Injetável para teste.
  final ExecucaoSandboxService? sandbox;

  /// RAG vetorial sobre a memória. Injetável para teste.
  final RagVetorialService? rag;

  /// MCP remoto. Injetável para teste.
  final McpRemotoService? mcp;

  /// Tarefas do aparelho pedidas por voz (música, mensagem, ligação, núcleo);
  /// nulo usa a ponte Android real. Injetável para teste.
  final TarefasDaVoz? tarefas;

  /// Pesquisa na internet; nulo usa a busca real (Bing RSS + leitura das
  /// páginas + provedor configurado). Injetável para teste.
  final PesquisaWebService? pesquisa;

  /// Notícias recentes (manchetes do Google Notícias); nulo usa a rede.
  final Future<List<ItemPalco>> Function()? noticias;

  /// Texto da abertura do app (e-mails novos e notícias); injetável em teste.
  final Future<String> Function()? abertura;

  /// Documentos locais; nulo usa o armazenamento do aparelho. Injetável para teste.
  final DocumentosStore? documentos;

  /// Agenda local (compromissos e registro de ações); nulo usa a do aparelho.
  final AgendaStore? agenda;

  /// Abre o app de e-mail com o rascunho; nulo usa a ponte Android.
  /// Injetável para teste — nada é enviado sem o “sim”.
  final Future<ResultadoAparelho> Function({
    required String destinatario,
    required String assunto,
    required String corpo,
  })? comporEmail;

  /// Abre o app de e-mail com o documento anexado; nulo usa a ponte Android.
  /// Injetável para teste — o anexo só sai no “sim”.
  final Future<ResultadoAparelho> Function({
    required String destinatario,
    required String assunto,
    required String corpo,
    required String anexoCaminho,
    required String anexoNome,
    required String anexoMime,
  })? comporEmailComAnexo;

  /// Onde o anexo temporário é escrito antes de abrir o app de e-mail;
  /// nulo grava na pasta temporária do aparelho. Injetável para teste.
  final AnexoArquivo? anexos;

  /// Relógio da agenda; nulo usa o relógio do aparelho. Injetável para teste.
  final DateTime Function()? agora;

  /// Conexão opcional com Gmail e Google Agenda; nulo usa a do aparelho.
  final GoogleService? google;

  /// Provedor de IA; nulo usa o do aparelho. Injetável para teste.
  final ProviderService? provedor;

  /// Escolhe e prepara uma foto da galeria para analisar no chat; nulo usa o
  /// seletor do aparelho. Injetável para teste.
  final Future<ImagemParaAnalise?> Function()? escolherFoto;

  /// Escolhe um arquivo (PDF, DOCX, planilha, texto ou imagem) para analisar
  /// no chat; nulo usa o seletor Android. Injetável para teste.
  final Future<ResultadoEscolhaDocumento> Function()? escolherArquivo;

  /// Visão de imagem; nulo usa o provedor configurado no cofre. Injetável para
  /// teste — a foto só sai depois da autorização.
  final AnalisadorVisao? analisadorVisao;

  /// Embutida na tela principal: sem AppBar próprio, o cabeçalho fica com a
  /// Central de Comando (botão de voltar e Mudo).
  final bool embutida;

  /// Avisa a tela principal quando o modo de conversa muda por texto ou voz.
  final ValueChanged<String>? onModoChat;

  /// Abre a aba Treinos do modo Personal quando o pedido vem por voz/texto.
  final VoidCallback? onAbrirTreinos;

  @override
  State<VoiceConversationPage> createState() => _VoiceConversationPageState();
}

class _VoiceConversationPageState extends State<VoiceConversationPage>
    with RouteAware {
  late final ProviderService service =
      widget.provedor ?? ProviderService(secrets: PlatformSecretStore());
  final ExecutorComandosAndroid _comandos = ExecutorComandosAndroid();
  late final AcessibilidadeService _tela =
      widget.tela ?? AcessibilidadeService();
  late final AtualizacaoService _atualizacao =
      widget.atualizacao ?? AtualizacaoService();
  late final CasaInteligenteService _casa = CasaInteligenteService();
  late final OcrService _ocr = widget.ocr ?? OcrService();
  late final InstalacaoHabilidadeService _habilidadesRemotas =
      widget.habilidadesRemotas ?? InstalacaoHabilidadeService();
  late final ExecucaoSandboxService _sandbox =
      widget.sandbox ?? ExecucaoSandboxService();
  late final RagVetorialService _rag = widget.rag ?? RagVetorialService();
  late final McpRemotoService _mcp = widget.mcp ?? McpRemotoService();
  final List<ServidorMcp> _servidoresMcp = [];
  late final TarefasDaVoz _tarefas = widget.tarefas ?? TarefasDaVoz();
  late final PesquisaWebService _pesquisa =
      widget.pesquisa ?? PesquisaWebService();

  /// Memória das conversas: o que fica guardado no aparelho e volta como
  /// contexto quando o assunto se repete (bloco 140).
  late final Future<MemoriaConversaStore> _memoriaConversa =
      MemoriaConversaStore.abrir();

  /// Toque aguardando “sim”: guarda o alvo, a tela de quando perguntei e a hora.
  ConfirmacaoDeToque? _confirmacaoTela;

  /// O comando pendente, para a conversa separar “sim”, “não” e assunto novo.
  TocarNaTela? get _telaPendente =>
      _confirmacaoTela == null ? null : TocarNaTela(_confirmacaoTela!.alvo);

  /// Circuito montado ou editado nesta conversa, à espera do atalho do
  /// simulador.
  Circuito? _circuitoPronto;

  /// Título curto do circuito do cartão.
  String _circuitoTitulo = '';
  String _pedidoPendente = '';
  late final HistoricoVozGateway _historico =
      widget.historico ?? HistoricoVozService();
  int _sequenciaComandos = 0;

  /// Modo gestos de mão (fase P4): estado em memória, com timeout de 5 min.
  EstadoGestosMao _modoGestosMao = estadoInicialGestosMao();
  EstadoCursorMao _modoCursorMao = estadoInicialCursorMao();
  late final TextEditingController composer =
      TextEditingController(text: widget.initialCommand);
  late Conversa conversa;

  ConversaStore? store;
  MemoriaStore? memoria;
  DocumentosStore? _documentos;
  AgendaStore? _agendaStore;

  /// Análise de fotos anexadas no chat; mesma regra de consentimento do Modo Visão.
  late final AnalisadorVisao _visao =
      widget.analisadorVisao ?? VisaoService(secrets: PlatformSecretStore());

  /// Conexão opcional com Gmail e Google Agenda (tokens no cofre seguro).
  late final GoogleService _google =
      widget.google ?? GoogleService(agora: widget.agora);

  /// Ação de agenda ou e-mail preparada, esperando “sim” ou “não”.
  _AcaoPendenteAgenda? _pendenteAcao;

  /// Rascunho de e-mail sem endereço: aguardando a pessoa dizer o e-mail.
  String? _emailPendenteEndereco;
  PedidoEmail? _emailPendentePedido;
  AnexoRascunho? _emailPendenteAnexo;
  List<int>? _emailPendenteBytes;
  String _emailPendenteAviso = '';

  /// Rascunho da pendência de e-mail atual: permite anexar depois de preparar.
  RascunhoEmail? _rascunhoPendente;

  /// Anexo temporário do caminho sem conta (app de e-mail do aparelho).
  late final AnexoArquivo _anexos =
      widget.anexos ?? const AnexoArquivoDispositivo();
  PessoasStore? pessoas;

  DateTime _agora() => (widget.agora ?? DateTime.now)();
  Personalidade _personalidade = const Personalidade();
  final List<String> _angulosRecentes = [];
  bool enviando = false;
  String? erro;
  String? aviso;
  String? provedorNome;
  AiProvider? provedorAtivo;
  bool enviouInicial = false;
  bool vozAtiva = true;

  VozJarvis get voz => widget.voz;

  /// Fish Audio quando ligado; a voz do aparelho quando ele não pode falar.
  late final FalaJarvis _fala = widget.fala ?? FalaJarvis(local: widget.voz);

  /// Bateria, carga e rede para o plano de fala (economia automática).
  Future<(int?, bool, String)> _lerEstadoDoAparelho() async {
    final estado = await AparelhoService().status();
    return (estado.bateria, estado.carregando, estado.rede);
  }

  /// Texto parcial da resposta em streaming, já agrupado pelo buffer.
  String parcial = '';
  StreamBuffer? _buffer;

  /// Fala em fluxo: as frases saem enquanto a resposta ainda está chegando.
  FalasEmFluxo _falasEmFluxo = FalasEmFluxo();

  /// Fila da fala: uma frase de cada vez, na ordem em que chegou.
  Future<void> _filaFala = Future<void>.value();

  /// Já foi falado algo desta resposta?
  bool _falouEmFluxo = false;

  /// Reconhecimento de voz no chat principal: ouvindo agora.
  bool _ouvindoVoz = false;

  /// Nome do locutor identificado pelo cadastro de voz (null se não identificado).
  String? _locutorIdentificado;

  /// Muda a cada resposta; fala enfileirada de uma resposta antiga é descartada.
  int _geracaoFala = 0;

  /// Bloco de pessoas da requisição em andamento, para anexar à resposta (inclusive se parar).
  ContextoPessoasConversa _contextoPessoaAtual =
      const ContextoPessoasConversa.nenhum();
  StreamSubscription<String>? _assinatura;

  /// Gesto do aparelho (celular virado para baixo) interrompe a resposta.
  StreamSubscription<KwsCommandEvent>? _calarSub;

  @override
  void initState() {
    super.initState();
    // Um único chat por sessão: sair e voltar continua nele; só fechar e abrir
    // o JARVIS começa outra conversa (o processo é novo).
    conversa = widget.conversa ??
        ConversaStore.conversaAberta ??
        Conversa.nova(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            agora: DateTime.now());
    ConversaStore.conversaAberta = conversa;
    unawaited(_preparar());
    // Retrato de bateria/rede para a fala decidir economia sem perguntar ao
    // Android a cada frase.
    unawaited(EstadoVoz.atualizar(ler: _lerEstadoDoAparelho));
    _calarSub = KwsController.commandBus.listen((evento) {
      if (evento.type != 'calou' || !mounted) return;
      if (_assinatura != null) _parar();
      unawaited(_fala.parar());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _enviarInicialSeConfigurado();
      if (widget.ouvirAoAbrir) unawaited(_iniciarReconhecimentoVoz());
    });
  }

  /// Abertura do app: mostra “você tem N e-mails novos” e as notícias
  /// recentes, uma vez por abertura. Sem rede, conta ou novidade, fica calado:
  /// falha aqui nunca atrapalha a conversa.
  Future<void> _mostrarNovidadesAoAbrir() async {
    if (_aberturaJaAnunciada || widget.conversa != null) return;
    _aberturaJaAnunciada = true;
    try {
      final texto = widget.abertura != null
          ? await widget.abertura!()
          : await _montarAbertura();
      final limpo = texto.trim();
      if (!mounted || limpo.isEmpty) return;
      _concluirLocal(
        '',
        ok: true,
        mensagemRecebida: limpo,
        acao: 'abertura do app',
        registrarPedido: false,
      );
    } catch (_) {
      // Sem armazenamento, rede ou conta: a abertura segue sem alerta.
    }
  }

  Future<String> _montarAbertura() async {
    final google = await _googleSeConectado();
    Future<String> conta() async {
      try {
        return (await google?.conexao())?.email ?? '';
      } catch (_) {
        return '';
      }
    }

    return AberturaService(
      emails: google == null
          ? null
          : () => google.emailsImportantes(agora: _agora()),
      conta: google == null ? null : conta,
      noticias: widget.noticias ?? () => PalcoService().noticiasRecentes(),
      agora: _agora,
    ).boasVindas();
  }

  /// “Quais as notícias de hoje?”, “notícias recentes”: manchetes do Google
  /// Notícias, sem tema. Pedido com assunto continua indo para o palco.
  Future<bool> _tratarNoticias(String texto) async {
    if (!pedidoDeNoticiasRecentes(texto)) return false;
    try {
      final itens = widget.noticias != null
          ? await widget.noticias!()
          : await PalcoService().noticiasRecentes();
      final resposta = textoNoticiasRecentes(itens,
          cabecalho: 'Notícias recentes (Google Notícias):');
      _concluirLocal(
        texto,
        ok: resposta.isNotEmpty,
        mensagemRecebida: resposta.isEmpty
            ? 'O Google Notícias respondeu, mas não trouxe manchetes agora. '
                'Tente de novo em alguns minutos.'
            : resposta,
        acao: 'notícias recentes',
      );
    } on PalcoException catch (falha) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: falha.message,
        acao: 'notícias recentes',
      );
    } catch (_) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: 'Não consegui buscar as notícias agora. Confira a '
            'conexão e tente de novo.',
        acao: 'notícias recentes',
      );
    }
    return true;
  }

  Future<void> _preparar() async {
    try {
      store = await ConversaStore.abrir();
      if (!mounted) return;
      if (widget.conversa == null &&
          composer.text.trim().isEmpty &&
          store!.rascunho.trim().isNotEmpty) {
        composer.text = store!.rascunho;
      }
      // Abrir a tela não é assunto: conversa sem mensagem não entra no histórico.
      if (conversa.mensagens.isNotEmpty) await store!.salvar(conversa);
    } catch (_) {
      // Sem armazenamento disponível (teste ou plataforma sem plugin), a tela segue em memória.
      store = null;
    }
    try {
      memoria = await MemoriaStore.abrir();
    } catch (_) {
      memoria = null;
    }
    try {
      _documentos = widget.documentos ?? await DocumentosStore.abrir();
    } catch (_) {
      _documentos = null;
    }
    try {
      pessoas = await PessoasStore.abrir();
    } catch (_) {
      pessoas = null;
    }
  }

  Future<void> _persistir() async {
    final atual = store;
    if (atual == null) return;
    await atual.salvar(conversa);
  }

  /// O alerta de abertura (e-mail novo e notícias recentes) aparece uma vez
  /// por processo: fechar e abrir o JARVIS de novo, ele volta.
  static bool _aberturaJaAnunciada = false;

  Future<void> _enviarInicialSeConfigurado() async {
    if (enviouInicial || !mounted) return;
    enviouInicial = true;
    if (widget.initialCommand.trim().isEmpty) {
      unawaited(_mostrarNovidadesAoAbrir());
      return;
    }
    // Comandos locais não precisam de provedor; _enviar decide isso antes de pedir a chave.
    await _enviar();
  }

  /// Sequência do ULTRON pela voz: glitches, ativação e terminal de reparo.
  final SequenciaUltron _sequenciaUltron = SequenciaUltron();
  Timer? _timerReparoUltron;
  Timer? _tiqueReparoUltron;
  int _nivelGlitch = 0;
  bool _reparoUltronAberto = false;
  int _msReparoUltron = 0;
  bool _irritacaoAberta = false;
  int _msIrritacao = 0;
  Timer? _tiqueIrritacao;

  Future<void> _enviar({AiProvider? provedor}) async {
    final texto = composer.text.trim();
    if (texto.isEmpty || enviando) return;
    // A fala que mexe com o ULTRON é tratada antes de qualquer outro comando:
    // “a era de ULTRON comece”, as três menções, os glitches e o reparo.
    if (await _tratarFalaUltron(texto)) return;
    // Ensinar apelido de contato: “o apelido do Murilo é Murilin”. A regra
    // exige marcador explícito, então conversa comum não vira apelido.
    final apelido = await AprenderApelido.executar(texto);
    if (apelido != null) {
      _concluirLocal(
        texto,
        ok: apelido.ok,
        mensagemRecebida: apelido.mensagem,
        acao: apelido.acao,
      );
      return;
    }
    // Aprender tarefa pelo chat: “aprenda a tarefa X: passo 1; passo 2”
    // grava uma habilidade em Markdown na pasta local do app; “quais tarefas
    // você aprendeu” lista e “esqueça a tarefa X” apaga só o que foi aprendido.
    final aprender = await AprenderTarefaService.executar(texto);
    if (aprender != null) {
      _concluirLocal(
        texto,
        ok: aprender.ok,
        mensagemRecebida: aprender.mensagem,
        acao: aprender.acao,
      );
      return;
    }
    // Correção explícita vira regra no caderno de erros: “quando eu pedir X,
    // faça Y” e “se X falhar, tente Y”. Só com o par completo.
    final correcao = correcaoExplicita(texto);
    if (correcao != null) {
      final guardada = await AprendizadoService.registrarCorrecao(correcao);
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: mensagemCorrecaoAprendida(
            CorrecaoAprendida(
                gatilho: correcao.gatilho, correcao: correcao.correcao),
            guardada.caderno.regras.length),
        acao: 'correção aprendida',
      );
      return;
    }
    // Pendência de agenda ou e-mail: “sim” executa, “não” cancela e assunto
    // novo descarta sem salvar, enviar nem abrir nada.
    if (await _tratarRespostaPendente(texto)) return;
    // Mapa da voz: “quais telas você abre?” é respondida no aparelho, sem
    // provedor, e aponta a tela com a lista completa.
    final mapa = respostaMapaDaVoz(texto);
    if (mapa != null) {
      composer.clear();
      unawaited(store?.limparRascunho());
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: mapa,
        acao: 'mapa da voz',
      );
      return;
    }
    // Pesquisa na internet: “pesquise sobre…”, “procure na internet…” e
    // “pesquise… na internet” buscam resultados, leem as páginas e respondem
    // com as fontes. Vem antes do palco para pedidos explícitos de pesquisa
    // (inclusive de notícias) não virarem só cartões de manchete.
    if (pedidoDePesquisa(texto) != null) {
      await _responderPesquisa(texto);
      return;
    }
    // Notícias recentes sem tema: “quais as notícias de hoje?”. Vem antes do
    // palco para manchete geral não abrir a tela de busca.
    if (await _tratarNoticias(texto)) return;
    // Modo palco: “mostra fotos de…”, “me mostra um vídeo sobre…” ou “traz as
    // últimas notícias de…” abrem a tela já pesquisando. Vem antes do provedor
    // porque a pesquisa do palco não usa chave e não depende da conversa.
    final palco = pedidoPalco(texto);
    if (palco != null) {
      if (!mounted) return;
      composer.clear();
      unawaited(store?.limparRascunho());
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => PalcoPage(pedidoInicial: palco)));
      return;
    }
    // Treino semanal do modo Personal: “montar treino”, “analisa meu treino”,
    // “treino inspirado”, “muda o treino de quarta para 19 horas”, “sugere
    // outro exercício para sexta” e “tira a flexão de sexta”. Vem antes da
    // Academia para não cair em “treino de peito” nem em “próximo exercício”.
    final pedidoTreino = intencaoTreinoSemanal(texto);
    if (pedidoTreino != null) {
      final atual = await TreinoSemanalStore.carregar();
      final resultado = executarComandoTreinoSemanal(atual, pedidoTreino);
      if (resultado.ok) {
        await TreinoSemanalStore.salvar(resultado.plano);
      }
      if (resultado.sessao != null) {
        // P12: “treino de hoje” liga a sessão ao dia da semana do plano.
        await AcademiaStore.salvar(resultado.sessao);
        if (mounted) {
          unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const EstudoPage(iniciarEmAcademia: true))));
        }
      } else if (resultado.abrir && mounted) {
        widget.onAbrirTreinos?.call();
      }
      _concluirLocal(
        texto,
        ok: resultado.ok,
        mensagemRecebida: resultado.mensagem,
        acao: 'treino semanal',
      );
      return;
    }
    // Modo academia: “treino de peito”, “próximo exercício”, “qual o exercício
    // atual” e “parar treino”. “Modo academia” sozinho cai no pedidoAbrir.
    final pedidoAcademia = intencaoAcademia(texto);
    if (pedidoAcademia != null && pedidoAcademia.acao != 'abrir') {
      final resultado = await _executarAcademiaVoz(pedidoAcademia);
      composer.clear();
      unawaited(store?.limparRascunho());
      _concluirLocal(
        texto,
        ok: resultado.ok,
        mensagemRecebida: resultado.mensagem,
        acao: resultado.acao,
      );
      return;
    }
    // Modos de conversa: “modo Estudo”, “modo Personal”, “modo ENEM”,
    // “modo Investimento”, “modo normal” e ligar/desligar a troca automática.
    // Vem após a Academia para “modo academia” continuar abrindo a tela dela.
    final pedidoModo = intencaoModoChat(texto);
    if (pedidoModo != null) {
      composer.clear();
      unawaited(store?.limparRascunho());
      final falaModo = await _executarModoChatVoz(pedidoModo);
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: falaModo,
        acao: 'modo de conversa',
      );
      return;
    }
    // Modo ENEM: matérias, temas, perguntas e contas passo a passo.
    final modoEnemAtual = await ModoChatStore.carregarModo();
    final falaEnem = responderEnem(texto, modo: modoEnemAtual);
    if (falaEnem.isNotEmpty) {
      composer.clear();
      unawaited(store?.limparRascunho());
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: falaEnem,
        acao: 'modo ENEM',
      );
      return;
    }
    // Gestos de mão (fase P4): “modo gestos de mão”, “desativar gestos de mão”
    // e “estado dos gestos de mão”. Sem detector real: responde com o mapeamento
    // e o limite honesto (MediaPipe Hands não instalado). Vem antes de abrir
    // tela para “modo gestos de mão” não cair em “gestos e modo noturno”.
    final pedidoGestosMao = pedidoVozGestosMao(texto);
    if (pedidoGestosMao != null) {
      final resposta = executarPedidoVozGestosMao(_modoGestosMao,
          pedidoGestosMao, _agora().millisecondsSinceEpoch);
      _modoGestosMao = resposta.estado;
      composer.clear();
      unawaited(store?.limparRascunho());
      _concluirLocal(
        texto,
        ok: resposta.ok,
        mensagemRecebida: resposta.fala,
        acao: 'gestos de mão',
      );
      return;
    }
    // Cursor de mão (fase P5/P6): “modo cursor de mão”, “desativar cursor de mão”
    // e “estado do cursor de mão”. Sem detector real: responde com o mapeamento
    // e o limite honesto. Vem antes de abrir tela.
    final pedidoCursorMao = pedidoVozCursorMao(texto);
    if (pedidoCursorMao != null) {
      final resposta = executarPedidoVozCursorMao(
          _modoCursorMao, pedidoCursorMao, _agora().millisecondsSinceEpoch);
      _modoCursorMao = resposta.estado;
      composer.clear();
      unawaited(store?.limparRascunho());
      _concluirLocal(
        texto,
        ok: resposta.ok,
        mensagemRecebida: resposta.fala,
        acao: 'cursor de mão',
      );
      return;
    }
    // Chat visual por voz: “o que você vê?”, “o que está vendo?”. Abre a visão,
    // tira a foto, analisa, mostra os balões e fala o resumo (igual ao PC).
    if (pedeChatVisual(texto)) {
      composer.clear();
      unawaited(store?.limparRascunho());
      final resultado =
          await AbrirTela.abrir(TelaJarvis.visao, assunto: 'olhar');
      _concluirLocal(
        texto,
        ok: resultado.ok,
        mensagemRecebida: resultado.mensagem,
        acao: 'chat visual',
      );
      return;
    }
    // Tela do próprio JARVIS: “abre o modo visão”, “exibe o modo palco”,
    // “abre a memória”, “mostra as pessoas”. Vem antes de abrir app para o
    // Android não procurar um aplicativo chamado “visão”.
    // (o tratamento de modos de conversa vem antes, acima)
    final abrir = pedidoAbrir(texto);
    if (abrir != null) {
      composer.clear();
      unawaited(store?.limparRascunho());
      final resultado =
          await AbrirTela.abrir(abrir.tela, assunto: abrir.assunto);
      _concluirLocal(
        texto,
        ok: resultado.ok,
        mensagemRecebida: resultado.mensagem,
        acao: resultado.acao,
      );
      return;
    }
    // App de terceiro já na ação: “abre o WhatsApp na conversa da Ana”,
    // “abre o Gmail para escrever para o João”, “abre o mapa até a Rua X”.
    // Vem antes de abrir app pela lista, que só chegaria na tela inicial.
    final appComAcao = await AbrirAppComAcao.executar(texto);
    if (appComAcao != null) {
      _concluirLocal(
        texto,
        ok: appComAcao.ok,
        mensagemRecebida: appComAcao.mensagem,
        acao: appComAcao.acao,
      );
      return;
    }
    // Ficha de pessoa: entende os dados e pede o consentimento antes de
    // gravar. Vale igual para o texto e para a voz, sem provedor de IA.
    final acaoApp = await ExecutorApp.executar(texto);
    if (acaoApp != null) {
      _concluirLocal(
        texto,
        ok: acaoApp.ok,
        mensagemRecebida: acaoApp.mensagem,
        acao: acaoApp.acao,
      );
      return;
    }
    // “Ativa o núcleo” tem de vir antes de abrir app, senão o Android
    // procuraria um aplicativo chamado “núcleo”.
    final nucleo = TarefasDaVoz.pedidoDeNucleo(texto);
    if (nucleo != null) {
      final tarefa = await _tarefas.nucleo(nucleo, texto);
      _concluirLocal(
        texto,
        ok: tarefa.ok,
        mensagemRecebida: tarefa.mensagem,
        acao: tarefa.acao,
      );
      return;
    }
    // Hora e data saem do relógio do aparelho, como no segundo plano: sem
    // provedor, sem chave e sem espera.
    final relogio = respostaHoraData(texto);
    if (relogio != null) {
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: relogio.fala,
        acao: relogio.acao,
      );
      return;
    }
    // Clima e temperatura saem do lugar real do aparelho, sem provedor: a
    // pergunta "como está o tempo?" não pode virar chute de cidade.
    if (pedidoDeClima(texto)) {
      await _responderClima(texto);
      return;
    }
    final comando = await _comandos.executar(texto);
    if (comando != null) {
      _concluirComando(texto, comando);
      return;
    }
    // Circuito por prompt: monta e simula no aparelho, antes de gastar provedor
    // e antes dos fluxos que consultam o cofre seguro do Google.
    final circuito = responderPedidoDeCircuito(texto);
    if (circuito != null) {
      _concluirCircuito(texto, circuito);
      return;
    }
    // Edição do que já está no simulador: muda, refaz a conta e mostra no chat.
    final edicao = responderEdicaoDeCircuito(texto, CircuitoEmUso.atual);
    if (edicao != null) {
      _concluirEdicao(texto, edicao);
      return;
    }
    // Conexão opcional com o Google: resumo de e-mails importantes e
    // desconectar a conta (sempre com “sim”). Sem conta, tudo segue local.
    if (await _tratarGoogle(texto)) return;
    // Proatividade: briefing do dia (agenda, e-mails que pedem ação) e
    // triagem de notificações, sem provedor e sem inventar dados.
    if (await _tratarProatividade(texto)) return;
    // Agenda e rascunho de e-mail: o JARVIS prepara e só cria, remarca,
    // cancela ou abre o e-mail depois do “sim”. Vem antes do agente de trabalho
    // para “responda ao João dizendo que…” seguir por este fluxo com aprovação.
    if (await _tratarPedidoDeAgenda(texto)) return;
    if (await _tratarSugestaoResposta(texto)) return;
    if (await _tratarPedidoDeEmail(texto)) return;
    if (await _tratarAcaoEmail(texto)) return;
    // Tarefas do aparelho que já existiam em telas: música, mensagem, ligação.
    final tarefa = await _tarefas.executar(texto);
    if (tarefa != null) {
      _concluirLocal(
        texto,
        ok: tarefa.ok,
        mensagemRecebida: tarefa.mensagem,
        acao: tarefa.acao,
      );
      return;
    }
    // MCP remoto: conectar e listar ferramentas.
    if (await _tratarMcpRemoto(texto)) return;
    // Busca semântica na memória (RAG vetorial).
    if (await _tratarBuscaSemanticaMemoria(texto)) return;
    // Execução de código em sandbox.
    if (await _tratarExecucaoSandbox(texto)) return;
    // Instalação remota de habilidade em Markdown.
    if (await _tratarInstalacaoHabilidadeRemota(texto)) return;
    // OCR local: lê textos da tela ou de imagem.
    if (await _tratarOcr(texto)) return;
    // Atualização OTA por voz: checa, baixa e instala (confirmação do Android).
    if (await _tratarAtualizacao(texto)) return;
    // Casa inteligente (ESP32/Home Assistant): ligar, desligar, status, listar.
    if (await _tratarCasaInteligente(texto)) return;
    // Documentos locais: pergunta, resumo ou comparação respondidos com os
    // trechos extraídos e citados (página, aba ou bloco). Vem antes do provedor
    // geral para o pedido não virar conversa sem fonte.
    if (await _tratarPedidoDeDocumento(texto)) return;
    // Comandos de acessibilidade por voz (ler a tela, rolar, digitar, esperar,
    // voltar, início) ligados ao serviço de acessibilidade existente. O clique
    // por texto segue o fluxo seguro de confirmação da tela.
    if (await _tratarComandoAcessibilidadeVoz(texto)) return;
    // Pedido de tela: ler e rolar executam direto. O toque depende do nível do
    // Autopilot: no “Perguntar” espera o “sim”; no “Executar e contar” e no
    // “Silencioso” sai na hora e o resultado é dito pelo _concluirLocal.
    final decisao = ConversaDeTela.decidir(
      texto,
      pendente: _telaPendente,
      nivel: AutopilotConfig.nivel,
    );
    if (decisao is PedirConfirmacao) {
      await _pedirConfirmacaoTela(texto, decisao.comando);
      return;
    }
    if (decisao is ExecutarNaTela) {
      final pedido = _telaPendente == null
          ? texto
          : (_pedidoPendente.isEmpty ? texto : _pedidoPendente);
      await _executarNaTela(pedido, decisao.comando,
          registrarPedido: _telaPendente == null);
      return;
    }
    if (decisao is CancelarNaTela) {
      _cancelarToque();
      return;
    }
    // Mudou de assunto: a confirmação pendente morre sem executar nada.
    if (_confirmacaoTela != null) {
      _confirmacaoTela = null;
      _pedidoPendente = '';
    }
    _sequenciaComandos = 0;
    // Ferramentas do app via provedor de IA: agenda, e-mail, documentos.
    // Se o cofre/provedor não estiver disponível, segue o caminho normal: o
    // modo ativo ainda pode responder com a regra local.
    try {
      if (await _tratarFerramentasIa(texto)) return;
    } catch (_) {
      // Sem provedor acessível: não derruba a conversa.
    }
    AiProvider? selecionado = provedor ?? provedorAtivo;
    if (selecionado == null) {
      try {
        selecionado = await service.firstConfiguredProvider();
      } catch (_) {
        if (await _responderLocalDoModo(texto)) return;
        if (mounted) {
          setState(() =>
              erro = 'Não foi possível acessar o cofre seguro de credenciais.');
        }
        return;
      }
    }
    if (!mounted) return;
    if (selecionado == null) {
      // Sem provedor: os modos respondem com regras locais e avisam que a
      // resposta completa precisa dele. No Normal, mantém o aviso de sempre.
      if (await _responderLocalDoModo(texto)) return;
      setState(() => erro =
          'Nenhum provedor configurado. Configure o Groq, outro provedor ou ative o Zero-Key antes de enviar.');
      return;
    }
    final escolhido = selecionado;
    provedorAtivo = escolhido;
    unawaited(_fala.parar());
    // Resposta nova: a fala em fluxo recomeça do zero e a voz externa tem
    // direito a uma tentativa nova na nuvem.
    _fala.comecarResposta();
    _falasEmFluxo = FalasEmFluxo();
    _falouEmFluxo = false;
    _geracaoFala++;
    final ultima = conversa.mensagens.isEmpty ? null : conversa.mensagens.last;
    if (ultima == null || !ultima.doUsuario || ultima.texto != texto) {
      conversa.adicionar(MensagemConversa(autor: 'user', texto: texto));
    }
    composer.clear();
    unawaited(store?.limparRascunho());
    // A pergunta também precisa sobreviver a uma falha do provedor.
    unawaited(_persistir());
    HumorNucleoControle.definirPensando(true);
    setState(() {
      enviando = true;
      erro = null;
      aviso = null;
      provedorNome = escolhido.name;
      parcial = '';
    });

    final buffer = StreamBuffer(
      aoAtualizar: (atual) {
        if (!mounted) return;
        setState(() => parcial = atual);
        _falarEmFluxo(atual);
      },
    );
    _buffer = buffer;
    final historico = conversa.mensagens
        .map((m) => {'role': m.autor, 'content': m.texto})
        .toList();
    // Só entra o que a busca considerou relevante; sem resultado, nenhuma nota é enviada.
    final contextoMemoria = memoria?.contexto(texto) ??
        const ContextoMemoria(texto: '', usados: [], caracteres: 0);
    // Só o bloco seguro de pessoas (sem contato, anotação, compromisso ou histórico). Se não há
    // ficha para o nome perguntado, o próprio bloco instrui a IA a dizer que não encontrou.
    var listaPessoas = const <Pessoa>[];
    try {
      if (pessoas != null) listaPessoas = await pessoas!.listar();
    } catch (_) {
      // Falha do armazenamento seguro não impede a conversa: segue sem fichas.
      listaPessoas = const <Pessoa>[];
    }
    final contextoPessoa = contextoPessoasParaConsulta(listaPessoas, texto);
    _contextoPessoaAtual = contextoPessoa;
    // Habilidades em Markdown: só entram as que casam com a pergunta; falha de
    // leitura não impede a conversa.
    var habilidadesUsadas = const <Habilidade>[];
    try {
      final carregadas =
          await (widget.habilidadesServico ?? const HabilidadesService())
              .carregar();
      habilidadesUsadas = habilidadesQueCasam(carregadas.habilidades, texto);
    } catch (_) {
      habilidadesUsadas = const <Habilidade>[];
    }
    try {
      _personalidade = (await PersonalidadeStore.abrir()).carregar();
    } catch (_) {
      // Preferência indisponível não impede conversar; fica o padrão equilibrado.
      _personalidade = const Personalidade();
    }
    // A persona ativa entra no prompt de toda resposta da conversa: JARVIS e
    // ULTRON mudam o texto, e o assunto sensível faz a persona recuar.
    final estilo = estiloDoTurno(
      _personalidade,
      texto,
      recentes: _angulosRecentes,
      semente: conversa.mensagens.length,
      persona: PersonaAtual.atual,
    );
    if (estilo.angulo != null) {
      _angulosRecentes.add(estilo.angulo!);
      if (_angulosRecentes.length > 8) _angulosRecentes.removeAt(0);
    }
    // Especialização: CADeSIMU e programação acrescentam a instrução da área;
    // qualquer outro assunto segue com o prompt normal.
    final especialidade = blocoDaEspecialidade(especialidadeDe(texto));
    final contextoLocal = await _contextoDoLugar();
    // Memória local das conversas: só entra o que tem assunto em comum com a
    // pergunta, e falha de armazenamento não impede conversar.
    var memoriaSessao = '';
    try {
      memoriaSessao = (await _memoriaConversa).contexto(texto);
    } catch (_) {
      memoriaSessao = '';
    }
    // Caderno de erros do aparelho: lições de falhas anteriores e regras que
    // o usuário ensinou. Só entra quando há algo registrado; falha de leitura
    // não impede a conversa.
    var licoes = '';
    try {
      licoes = await AprendizadoService.blocoParaPrompt();
    } catch (_) {
      licoes = '';
    }
    final modoConversa = await ModoChatStore.carregarModo();
    final instrucaoModoConversa = instrucaoModoChat(modoConversa);
    final mensagens = montarMensagens(
      historico,
      contextoMemoria,
      pessoas: contextoPessoa.bloco,
      personalidade: estilo.prompt,
      habilidades: blocoHabilidades(habilidadesUsadas),
      especialidade: especialidade,
      modo: instrucaoModoConversa,
      contextoLocal: contextoLocal,
      memoriaSessao: memoriaSessao,
      licoes: licoes,
    );
    if (_locutorIdentificado != null &&
        _locutorIdentificado!.trim().isNotEmpty) {
      mensagens.insert(
        0,
        {
          'role': 'system',
          'content':
              'O locutor identificado por voz é "${_locutorIdentificado!}". '
              'Trate-o pelo nome quando apropriado e personalize a resposta.',
        },
      );
    }
    _assinatura = service
        .streamComplete(
      escolhido.id,
      mensagens,
    )
        .listen(
      buffer.adicionar,
      cancelOnError: true,
      onError: (Object e) {
        if (!mounted) return;
        HumorNucleoControle.definirPensando(false);
        // Resposta falhou: a fala enfileirada é descartada, não lida pela metade.
        _falasEmFluxo = FalasEmFluxo();
        _geracaoFala++;
        unawaited(_fala.parar());
        setState(() {
          enviando = false;
          parcial = '';
          _contextoPessoaAtual = const ContextoPessoasConversa.nenhum();
          erro = e.toString().replaceFirst('Bad state: ', '');
        });
      },
      onDone: () {
        if (!mounted) return;
        HumorNucleoControle.definirPensando(false);
        buffer.concluir();
        final recebido = buffer.texto;
        setState(() {
          enviando = false;
          parcial = '';
          _assinatura = null;
          if (recebido.trim().isEmpty) {
            erro = 'O provedor encerrou a resposta sem texto. Tente novamente.';
          } else {
            conversa.adicionar(MensagemConversa(
              autor: 'assistant',
              texto: recebido,
              fontes:
                  contextoMemoria.usados.map((nota) => nota.titulo).toList(),
              fichas: contextoPessoa.nomes,
              contextoPessoas: contextoPessoa.bloco,
              habilidades: habilidadesUsadas.map((h) => h.nome).toList(),
            ));
          }
        });
        if (recebido.trim().isNotEmpty) _encerrarFalaEmFluxo(recebido);
        unawaited(_persistir());
        if (recebido.trim().isNotEmpty) {
          unawaited(_guardarNaMemoria(texto, recebido));
        }
        unawaited(memoria
                ?.registrarUso(contextoMemoria.usados.map((nota) => nota.id)) ??
            Future<void>.value());
      },
    );
  }

  /// Guarda a troca na memória local, sem nuvem e sem travar a conversa.
  Future<void> _guardarNaMemoria(String pergunta, String resposta) async {
    try {
      await (await _memoriaConversa)
          .registrar(pergunta: pergunta, resposta: resposta);
    } catch (_) {
      // Memória indisponível não pode derrubar a resposta já dada.
    }
  }

  /// Onde o aparelho está, em uma linha para o modelo.
  ///
  /// Usa só a última posição guardada (sem abrir o GPS a cada pergunta). Sem
  /// posição, devolve `null` — nada de cidade inventada.
  Future<String?> _contextoDoLugar() async {
    try {
      final local = await LocalizacaoService().ultima(exigirValidade: false);
      if (local == null || !local.valida) return null;
      final lugar = local.endereco.trim().isEmpty
          ? 'coordenadas ${local.coordenadas}'
          : local.endereco.trim();
      return 'O aparelho do usuário está em $lugar. Use esse lugar para '
          'clima, fuso horário e referências locais; não invente outra cidade.';
    } catch (_) {
      return null;
    }
  }

  Future<AgendaStore?> _abrirAgenda() async {
    if (_agendaStore != null) return _agendaStore;
    try {
      _agendaStore = widget.agenda ?? await AgendaStore.abrir();
    } catch (_) {
      _agendaStore = null;
    }
    return _agendaStore;
  }

  /// Abre o app de e-mail com o rascunho. A ponte real só existe no Android.
  Future<ResultadoAparelho> _comporEmail({
    required String destinatario,
    required String assunto,
    required String corpo,
  }) {
    final injetado = widget.comporEmail;
    if (injetado != null) {
      return injetado(
          destinatario: destinatario, assunto: assunto, corpo: corpo);
    }
    return AparelhoService(acessibilidade: _tela).comporEmail(
        destinatario: destinatario, assunto: assunto, corpo: corpo);
  }

  Future<ResultadoAparelho> _abrirEmailComAnexo({
    required String destinatario,
    required String assunto,
    required String corpo,
    required String anexoCaminho,
    required String anexoNome,
    required String anexoMime,
  }) {
    final injetado = widget.comporEmailComAnexo;
    if (injetado != null) {
      return injetado(
        destinatario: destinatario,
        assunto: assunto,
        corpo: corpo,
        anexoCaminho: anexoCaminho,
        anexoNome: anexoNome,
        anexoMime: anexoMime,
      );
    }
    return AparelhoService(acessibilidade: _tela).comporEmail(
      destinatario: destinatario,
      assunto: assunto,
      corpo: corpo,
      anexoCaminho: anexoCaminho,
      anexoMime: anexoMime,
    );
  }

  Future<void> _registrarAcao({
    required String tipo,
    required String descricao,
    required String situacao,
    String detalhe = '',
  }) async {
    final loja = await _abrirAgenda();
    if (loja == null) return;
    await loja.registrar(
        tipo: tipo, descricao: descricao, situacao: situacao, detalhe: detalhe);
  }

  /// Devolve o serviço quando há conta Google conectada e utilizável.
  Future<GoogleService?> _googleSeConectado() async {
    try {
      final conexao = await _google.conexao();
      return conexao == null ? null : _google;
    } catch (_) {
      return null;
    }
  }

  /// Sugestão de resposta para cada e-mail que pede retorno: usa o provedor
  /// de IA quando existe (até [limiteSugestoesIA]) e cai na sugestão local,
  /// simples e honesta, sem provedor ou em falha. Sempre em português do
  /// Brasil e sem inventar datas, valores nem promessas.
  Future<Map<String, String>> _sugestoesDeResposta(
      List<EmailImportante> emails) async {
    final sugestoes = <String, String>{};
    var usouIA = 0;
    var iaDisponivel = true;
    for (final email in emails.where((e) => e.pedeResposta)) {
      var texto = sugestaoRespostaLocal(email);
      if (iaDisponivel && usouIA < limiteSugestoesIA) {
        final comIA = await _sugestaoComIA(email);
        if (comIA.texto != null) {
          texto = comIA.texto!;
          usouIA++;
        } else if (comIA.semProvedor) {
          iaDisponivel = false;
        }
      }
      sugestoes[chaveEmailImportante(email)] = texto;
    }
    return sugestoes;
  }

  /// Uma sugestão pelo provedor configurado; nula quando não há provedor ou
  /// quando ele falha — a conversa segue com a sugestão local.
  Future<({String? texto, bool semProvedor})> _sugestaoComIA(
      EmailImportante email) async {
    try {
      AiProvider? ativo;
      try {
        ativo = await service.firstConfiguredProvider();
      } catch (_) {
        ativo = null;
      }
      if (ativo == null) return (texto: null, semProvedor: true);
      final retorno = await service
          .completeWithFallback(montarMensagensSugestaoResposta(email));
      final limpo = limparSugestaoResposta(retorno.texto);
      return (texto: limpo, semProvedor: false);
    } on ProviderException catch (falha) {
      final semProvedor =
          falha.message.startsWith('Nenhum provedor de IA está configurado');
      return (texto: null, semProvedor: semProvedor);
    } catch (_) {
      return (texto: null, semProvedor: false);
    }
  }

  /// “responda ao João com a sugestão”: acha o e-mail de hoje da pessoa no
  /// Gmail, monta a sugestão (IA ou local) e prepara o rascunho para o “sim”.
  /// Nunca envia: com conta, o “sim” cria o rascunho no Gmail; sem conta,
  /// explica que a leitura precisa da conexão opcional e gratuita.
  Future<bool> _tratarSugestaoResposta(String texto) async {
    final pedido = pedidoDeRespostaComSugestao(texto);
    if (pedido == null) return false;
    final google = await _googleSeConectado();
    if (google == null) {
      await _registrarAcao(
        tipo: 'e-mail',
        descricao: 'Resposta com sugestão pedida sem conta Google conectada.',
        situacao: situacaoLida,
      );
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida:
            'Para sugerir uma resposta, preciso ler o e-mail: sua conta do '
            'Google não está conectada. A conexão é opcional e gratuita em '
            'Tarefas → Agenda de compromissos → Conectar Google. Sem conta, '
            'você pode ditar o texto: “responda ao João dizendo que…”. Nada '
            'foi enviado.',
        acao: 'sugerir resposta',
      );
      return true;
    }
    setState(() {
      enviando = true;
      erro = null;
      aviso = null;
    });
    try {
      final emails = await google.emailsImportantes(agora: _agora());
      final email = emailParaResponder(emails, pedido.destinatario);
      if (email == null) {
        final quem = emails.isEmpty
            ? 'Nenhum e-mail importante foi encontrado hoje no Gmail.'
            : 'Hoje os e-mails importantes são de: '
                '${emails.map((e) => e.remetente).toSet().join(', ')}.';
        await _registrarAcao(
          tipo: 'e-mail',
          descricao: 'Sugestão de resposta pedida para '
              '${pedido.destinatario}, sem e-mail encontrado.',
          situacao: situacaoLida,
        );
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida: 'Não achei um e-mail de hoje de '
              '“${pedido.destinatario}” entre os importantes. $quem Você pode '
              'ditar o texto: “responda ao ${pedido.destinatario} dizendo '
              'que…” ou pedir “resuma os e-mails importantes de hoje”. Nada '
              'foi enviado.',
          acao: 'sugerir resposta',
        );
        return true;
      }
      final comIA = await _sugestaoComIA(email);
      final sugestao = comIA.texto ?? sugestaoRespostaLocal(email);
      await _registrarAcao(
        tipo: 'e-mail',
        descricao: 'E-mail de ${email.remetente} lido para sugerir resposta: '
            '${email.assunto.isEmpty ? '(sem assunto)' : email.assunto}.',
        situacao: situacaoLida,
      );
      AnexoRascunho? anexoPronto;
      List<int>? anexoBytes;
      var avisoAnexo = '';
      final listaDocs =
          (await _abrirDocumentos())?.listar() ?? const <DocumentoLocal>[];
      final pedidoAnexo = pedidoDeAnexo(texto, listaDocs);
      if (pedidoAnexo != null) {
        final resolvido = await _resolverAnexoDoPedido(pedidoAnexo);
        anexoPronto = resolvido.anexo;
        anexoBytes = resolvido.bytes;
        avisoAnexo = resolvido.aviso;
      }
      await _prepararPendenciaEmail(
        texto,
        RascunhoEmail(
          destinatario: email.remetente,
          email: email.emailRemetente,
          assunto: assuntoDeResposta(email.assunto),
          corpo: sugestao,
          anexo: anexoPronto,
        ),
        anexoBytes: anexoBytes,
        avisoAnexo: avisoAnexo,
        enviar: frasePedeEnvioAgora(texto),
      );
      return true;
    } on GoogleErro catch (falha) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: falha.mensagem,
        acao: 'sugerir resposta',
      );
      return true;
    } catch (_) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: 'Não consegui preparar a sugestão de resposta '
            'agora. Nada foi salvo nem enviado.',
        acao: 'sugerir resposta',
      );
      return true;
    }
  }

  /// Briefing diário e triagem de notificações (Fase 5), resolvidos no
  /// aparelho: resumo curto na voz e texto detalhado na tela.
  Future<bool> _tratarProatividade(String texto) async {
    if (ehPedidoDeBriefing(texto)) {
      try {
        final briefing = await _briefingDoDia();
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: widget.fromVoice
              ? textoBriefingVoz(briefing)
              : textoBriefingTela(briefing),
          acao: 'briefing diário',
        );
      } catch (_) {
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida: 'Não consegui montar o briefing de hoje agora. '
              'Confira a agenda local e tente de novo.',
          acao: 'briefing diário',
        );
      }
      return true;
    }
    if (ehPedidoDeTriagem(texto)) {
      try {
        final lista = await AparelhoService().notificacoes();
        if (!mounted) return true;
        if (lista.isEmpty) {
          _concluirLocal(
            texto,
            ok: true,
            mensagemRecebida: 'Nenhuma notificação lida agora. O Android '
                'precisa do acesso a notificações e de alguma notificação na barra.',
            acao: 'triagem de notificações',
          );
          return true;
        }
        final triadas = triarNotificacoes([
          for (final n in lista)
            (
              titulo: n.titulo.trim().isEmpty ? n.app : n.titulo,
              texto: n.texto
            ),
        ]);
        final importantes = triadas.where((n) => n.importante).toList();
        final ruido = triadas.length - importantes.length;
        final linhas = <String>[
          'Triagem de ${lista.length} notificação(ões): '
              '${importantes.length} importante(s), $ruido de ruído.',
          if (importantes.isEmpty)
            'Nada importante agora.'
          else
            for (final n in importantes.take(5)) '- ${n.titulo}: ${n.texto}',
          'O resto foi silenciado só nesta leitura; nada foi apagado.',
        ];
        final textoFinal = linhas.join('\n');
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: widget.fromVoice
              ? respostaParaVoz(textoFinal)
              : respostaParaTela(textoFinal),
          acao: 'triagem de notificações',
        );
      } catch (_) {
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida: 'Não consegui ler as notificações agora. '
              'Autorize o acesso a notificações em Aparelho e tente de novo.',
          acao: 'triagem de notificações',
        );
      }
      return true;
    }
    return false;
  }

  /// Monta o briefing de hoje com o que existe: agenda local e, se houver
  /// conta Google conectada, e-mails que pedem resposta. O que faltar fica de
  /// fora; nada é inventado. Briefing editado hoje é respeitado.
  Future<BriefingDiario> _briefingDoDia() async {
    final store = await ProatividadeStore.abrir();
    final agora = _agora();
    final existente = store.doDia(agora);
    if (existente != null && existente.editado) return existente;
    final inicio = DateTime(agora.year, agora.month, agora.day);
    final fim = inicio.add(const Duration(days: 1));
    var compromissos = const <Compromisso>[];
    try {
      final agenda = _agendaStore ?? await AgendaStore.abrir();
      compromissos = agenda.entre(inicio, fim);
    } catch (_) {
      compromissos = const <Compromisso>[];
    }
    final itensAgenda = <ItemBriefing>[
      for (final c in compromissos)
        ItemBriefing(
          titulo: c.titulo,
          detalhe: '${c.inicio.hour.toString().padLeft(2, '0')}:'
              '${c.inicio.minute.toString().padLeft(2, '0')}'
              '${c.local.trim().isEmpty ? '' : ' · ${c.local}'}',
          prioridade: 2,
        ),
    ];
    final emailsAcao = <ItemBriefing>[];
    try {
      final google = await _googleSeConectado();
      if (google != null) {
        final emails = await google.emailsImportantes(agora: agora);
        for (final e in emails.where((e) => e.pedeResposta).take(5)) {
          emailsAcao.add(ItemBriefing(
            titulo: e.remetente,
            detalhe: e.assunto,
            prioridade: 2,
          ));
        }
      }
    } catch (_) {
      // Sem Gmail ou falha de rede: o briefing segue sem inventar e-mails.
    }
    final briefing = montarBriefing(
      data: agora,
      agenda: itensAgenda,
      emailsAcao: emailsAcao,
    );
    await store.salvarBriefing(briefing);
    return briefing;
  }

  /// Resumo de e-mails importantes e desconexão do Google (opcional).
  Future<bool> _tratarGoogle(String texto) async {
    if (ehPedidoDeResumoDeEmails(texto)) {
      final google = await _googleSeConectado();
      if (google == null) {
        await _registrarAcao(
          tipo: 'e-mail',
          descricao: 'Resumo de e-mails pedido sem conta Google conectada.',
          situacao: situacaoLida,
        );
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida:
              'Sua conta do Google não está conectada, então não leio sua '
              'caixa de entrada. A conexão é opcional e gratuita: abra '
              'Tarefas → Agenda de compromissos → Conectar Google. Sem conta, '
              'você continua preparando e-mails com “responda ao João dizendo '
              'que…”, que abre o app de e-mail pelo aparelho.',
          acao: 'ler e-mails',
        );
        return true;
      }
      setState(() {
        enviando = true;
        erro = null;
        aviso = null;
      });
      try {
        final emails = await google.emailsImportantes(agora: _agora());
        final sugestoes = await _sugestoesDeResposta(emails);
        final resumo =
            resumoDeEmails(
            emails, agora: _agora(), sugestoes: sugestoes);
        await _registrarAcao(
          tipo: 'e-mail',
          descricao: 'Leitura dos e-mails importantes de hoje: '
              '${emails.length} encontrado(s) no Gmail.',
          situacao: situacaoLida,
        );
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: resumo,
          acao: 'ler e-mails',
        );
      } on GoogleErro catch (falha) {
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida: falha.mensagem,
          acao: 'ler e-mails',
        );
      } catch (_) {
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida:
              'Não consegui ler seus e-mails do Gmail agora. Confira a '
              'conexão e tente de novo.',
          acao: 'ler e-mails',
        );
      }
      return true;
    }
    if (ehPedidoDeRevogarGoogle(texto)) {
      final google = await _googleSeConectado();
      if (google == null) {
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida:
              'Nenhuma conta Google está conectada neste aparelho. '
              'Nada a revogar.',
          acao: 'desconectar Google',
        );
        return true;
      }
      final conexao = await google.conta.ler();
      final quem = (conexao?.email ?? '').trim();
      final resumo = 'Desconectar a conta Google'
          '${quem.isEmpty ? '' : ' ($quem)'}:\n'
          'Os tokens serão apagados deste aparelho e o acesso será revogado. '
          'A agenda e os rascunhos voltam a ficar só neste aparelho.';
      _pendenteAcao = _AcaoPendenteAgenda(
        tipo: 'google',
        descricao: resumo,
        executar: () async {
          try {
            final avisou = await google.revogar();
            return (
              ok: true,
              mensagem: avisou
                  ? 'Google desconectado. Tokens apagados e acesso revogado.'
                  : 'Conexão removida deste aparelho. Não consegui avisar o '
                      'Google agora; você pode revogar o acesso também na sua '
                      'Conta Google.'
            );
          } on GoogleErro catch (falha) {
            return (ok: false, mensagem: falha.mensagem);
          } catch (_) {
            return (
              ok: false,
              mensagem: 'Não foi possível desconectar o Google agora. '
                  'Tente de novo pela tela Agenda e aprovação.'
            );
          }
        },
      );
      await _registrarAcao(
        tipo: 'google',
        descricao: 'Desconexão do Google preparada'
            '${quem.isEmpty ? '' : ': $quem'}.',
        situacao: situacaoPreparada,
      );
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: '$resumo\n\nConfirma? Responda sim ou não. '
            'Nada é apagado sem o seu sim.',
        acao: 'desconectar Google',
      );
      return true;
    }
    return false;
  }

  /// Agenda e-mail/agenda com a conta Google conectada: lê e muda o Google
  /// Agenda de verdade, sempre depois do “sim”.
  Future<bool> _tratarPedidoDeAgendaGoogle(
    String texto,
    PedidoAgenda pedido,
    GoogleService google,
  ) async {
    final agora = _agora();
    switch (pedido.tipo) {
      case TipoPedidoAgenda.consultar:
        final inicio =
            pedido.quando ?? DateTime(agora.year, agora.month, agora.day);
        final fim = pedido.ate ?? inicio.add(const Duration(days: 7));
        try {
          final lista = await google.eventos(inicio, fim);
          final resposta = listarCompromissos(lista,
              periodo: pedido.rotuloPeriodo, agora: agora);
          await _registrarAcao(
            tipo: 'agenda',
            descricao: 'Consulta no Google Agenda (${pedido.rotuloPeriodo}): '
                '${lista.length} evento(s).',
            situacao: situacaoLida,
          );
          _concluirLocal(
            texto,
            ok: true,
            mensagemRecebida: '$resposta\n\nFonte: Google Agenda.',
            acao: 'consultar agenda',
          );
        } on GoogleErro catch (falha) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida:
                'Não consegui consultar o Google Agenda agora: ${falha.mensagem}',
            acao: 'consultar agenda',
          );
        } catch (_) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida: 'Não consegui consultar o Google Agenda agora. '
                'Confira a conexão e tente de novo.',
            acao: 'consultar agenda',
          );
        }
        return true;
      case TipoPedidoAgenda.criar:
        final quando = pedido.quando!;
        final novo = Compromisso(
          id: '',
          titulo: pedido.titulo,
          inicio: quando,
          duracaoMinutos: duracaoPadraoCompromissoMinutos,
          participantes: pedido.participantes,
          criadoEm: agora,
          atualizadoEm: agora,
        );
        final resumo = [
          pedido.titulo,
          'Quando: '
              '${descreverQuando(quando, referencia: agora, temHora: pedido.temHora)}',
          if (pedido.participantes.isNotEmpty)
            'Com: ${pedido.participantes.join(', ')}',
          'Onde: Google Agenda',
        ].join('\n');
        _pendenteAcao = _AcaoPendenteAgenda(
          tipo: 'compromisso',
          descricao: resumo,
          executar: () async {
            try {
              final salvo = await google.criarEvento(novo);
              return (
                ok: true,
                mensagem: 'Evento criado no Google Agenda: '
                    '${descreverCompromisso(salvo, referencia: agora)}'
              );
            } on GoogleErro catch (falha) {
              return (ok: false, mensagem: falha.mensagem);
            } catch (_) {
              return (
                ok: false,
                mensagem: 'Não foi possível criar o evento no Google Agenda '
                    'agora. Nada foi salvo.'
              );
            }
          },
        );
        await _registrarAcao(
          tipo: 'compromisso',
          descricao: 'Novo evento preparado para o Google Agenda: '
              '${pedido.titulo} — '
              '${descreverQuando(quando, referencia: agora, temHora: pedido.temHora)}',
          situacao: situacaoPreparada,
          detalhe: 'Google Agenda',
        );
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: '$resumo\n\nConfirma? Responda sim ou não. '
              'Nada é salvo no Google Agenda sem o seu sim.',
          acao: 'preparar compromisso',
        );
        return true;
      case TipoPedidoAgenda.remarcar:
        List<Compromisso> eventos;
        try {
          eventos = await google.eventos(
            agora.subtract(const Duration(days: 1)),
            agora.add(const Duration(days: 120)),
          );
        } on GoogleErro catch (falha) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida:
                'Não consegui ler o Google Agenda agora: ${falha.mensagem}',
            acao: 'remarcar compromisso',
          );
          return true;
        } catch (_) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida:
                'Não consegui ler o Google Agenda agora. Confira a conexão e tente de novo.',
            acao: 'remarcar compromisso',
          );
          return true;
        }
        final alvo = selecionarCompromisso(texto, eventos, agora: agora);
        if (alvo == null) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida: 'Não achei qual evento remarcar no Google '
                'Agenda. Diga o nome ou a pessoa, por exemplo: “remarque a '
                'reunião com Maria para sexta às 9h”.',
            acao: 'remarcar compromisso',
          );
          return true;
        }
        final novoInicio = pedido.quando!;
        final atualizado =
            alvo.copiarCom(inicio: novoInicio, atualizadoEm: agora);
        final resumo = 'Remarcar no Google Agenda “${alvo.titulo}”:\n'
            'De: ${descreverQuando(alvo.inicio, referencia: agora)}\n'
            'Para: ${descreverQuando(novoInicio, referencia: agora, temHora: pedido.temHora)}'
            '${alvo.participantes.isEmpty ? '' : '\nCom: ${alvo.participantes.join(', ')}'}';
        _pendenteAcao = _AcaoPendenteAgenda(
          tipo: 'compromisso',
          descricao: resumo,
          executar: () async {
            try {
              await google.atualizarEvento(atualizado);
              return (
                ok: true,
                mensagem: 'Evento remarcado no Google Agenda para '
                    '${descreverQuando(novoInicio, referencia: agora)}.'
              );
            } on GoogleErro catch (falha) {
              return (ok: false, mensagem: falha.mensagem);
            } catch (_) {
              return (
                ok: false,
                mensagem: 'Não foi possível remarcar o evento no Google '
                    'Agenda agora. Nada foi alterado.'
              );
            }
          },
        );
        await _registrarAcao(
          tipo: 'compromisso',
          descricao: 'Remarcação preparada no Google Agenda: ${alvo.titulo} -> '
              '${descreverQuando(novoInicio, referencia: agora, temHora: pedido.temHora)}',
          situacao: situacaoPreparada,
          detalhe: 'Google Agenda',
        );
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: '$resumo\n\nConfirma? Responda sim ou não. '
              'Nada é alterado no Google Agenda sem o seu sim.',
          acao: 'remarcar compromisso',
        );
        return true;
      case TipoPedidoAgenda.cancelar:
        List<Compromisso> eventos;
        try {
          eventos = await google.eventos(
            agora.subtract(const Duration(days: 1)),
            agora.add(const Duration(days: 120)),
          );
        } on GoogleErro catch (falha) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida:
                'Não consegui ler o Google Agenda agora: ${falha.mensagem}',
            acao: 'cancelar compromisso',
          );
          return true;
        } catch (_) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida:
                'Não consegui ler o Google Agenda agora. Confira a conexão e tente de novo.',
            acao: 'cancelar compromisso',
          );
          return true;
        }
        final alvo = selecionarCompromisso(texto, eventos, agora: agora);
        if (alvo == null) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida: 'Não achei qual evento cancelar no Google '
                'Agenda. Diga o nome ou a pessoa, por exemplo: “cancele a '
                'reunião com Maria”.',
            acao: 'cancelar compromisso',
          );
          return true;
        }
        final quandoAlvo = descreverQuando(alvo.inicio, referencia: agora);
        final resumo =
            'Cancelar no Google Agenda “${alvo.titulo}” ($quandoAlvo)'
            '${alvo.participantes.isEmpty ? '' : ' com ${alvo.participantes.join(', ')}'}';
        _pendenteAcao = _AcaoPendenteAgenda(
          tipo: 'compromisso',
          descricao: resumo,
          executar: () async {
            try {
              await google.cancelarEvento(alvo.id);
              return (
                ok: true,
                mensagem: 'Evento cancelado no Google Agenda: '
                    '${alvo.titulo} ($quandoAlvo).'
              );
            } on GoogleErro catch (falha) {
              return (ok: false, mensagem: falha.mensagem);
            } catch (_) {
              return (
                ok: false,
                mensagem: 'Não foi possível cancelar o evento no Google '
                    'Agenda agora. Ele continua lá.'
              );
            }
          },
        );
        await _registrarAcao(
          tipo: 'compromisso',
          descricao: 'Cancelamento preparado no Google Agenda: '
              '${alvo.titulo} — $quandoAlvo',
          situacao: situacaoPreparada,
          detalhe: 'Google Agenda',
        );
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: '$resumo\n\nConfirma? Responda sim ou não. '
              'Nada é apagado do Google Agenda sem o seu sim.',
          acao: 'cancelar compromisso',
        );
        return true;
    }
  }

  /// Trata “sim”, “não” ou assunto novo quando há ação preparada esperando.
  Future<bool> _tratarRespostaPendente(String texto) async {
    if (_emailPendenteEndereco != null && _pendenteAcao == null) {
      final endereco = extrairEmail(texto);
      if (endereco != null) {
        final pedido = _emailPendentePedido!;
        final anexo = _emailPendenteAnexo;
        final bytesAnexo = _emailPendenteBytes;
        final avisoAnexo = _emailPendenteAviso;
        _limparEmailPendenteSemEndereco();
        await _prepararPendenciaEmail(
          texto,
          RascunhoEmail(
            destinatario: pedido.destinatario,
            email: endereco,
            assunto: pedido.assunto,
            corpo: pedido.corpo,
            anexo: anexo,
          ),
          anexoBytes: bytesAnexo,
          avisoAnexo: avisoAnexo,
        );
        return true;
      }
      if (respostaDeConfirmacao(texto) == false) {
        _limparEmailPendenteSemEndereco();
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida:
              'Cancelado. Nenhum e-mail foi preparado nem enviado.',
          acao: 'cancelar e-mail',
        );
        return true;
      }
      // Outra frase: o pedido sem endereço se perde e a conversa segue.
      _limparEmailPendenteSemEndereco();
      return false;
    }
    final pendente = _pendenteAcao;
    if (pendente == null) return false;
    // A confirmação de toque na tela continua com prioridade quando existe.
    if (_telaPendente != null) return false;
    // Com um rascunho de e-mail esperando o “sim”, “anexe o contrato.pdf”
    // acrescenta (ou troca) o anexo e mantém a aprovação pendente.
    if (pendente.tipo == 'e-mail' && _rascunhoPendente != null) {
      final lista =
          (await _abrirDocumentos())?.listar() ?? const <DocumentoLocal>[];
      final anexo = pedidoDeAnexo(texto, lista);
      if (anexo != null) {
        await _anexarAoRascunhoPendente(texto, anexo);
        return true;
      }
    }
    final resposta = respostaDeConfirmacao(texto);
    if (resposta == true) {
      await _executarPendencia(texto, registrarPedido: true);
      return true;
    }
    if (resposta == false) {
      await _cancelarPendencia(texto, registrarPedido: true);
      return true;
    }
    // Mudou de assunto: a pendência morre sem salvar, enviar nem abrir nada.
    _pendenteAcao = null;
    _rascunhoPendente = null;
    await _registrarAcao(
      tipo: pendente.tipo,
      descricao: 'Descartado por assunto novo antes da confirmação.',
      situacao: situacaoCancelada,
    );
    return false;
  }

  Future<void> _executarPendencia(String texto,
      {required bool registrarPedido}) async {
    final pendente = _pendenteAcao;
    if (pendente == null) return;
    _pendenteAcao = null;
    _rascunhoPendente = null;
    await _registrarAcao(
      tipo: pendente.tipo,
      descricao: pendente.descricao,
      situacao: situacaoConfirmada,
    );
    ({bool ok, String mensagem}) resultado;
    try {
      resultado = await pendente.executar();
    } catch (_) {
      resultado = (
        ok: false,
        mensagem: 'Não foi possível executar a ação agora. Nada foi salvo.'
      );
    }
    await _registrarAcao(
      tipo: pendente.tipo,
      descricao: resultado.ok
          ? pendente.descricao
          : '${pendente.descricao} — falhou: ${resultado.mensagem}',
      situacao: resultado.ok ? situacaoExecutada : situacaoConfirmada,
      detalhe: resultado.mensagem,
    );
    _concluirLocal(
      texto,
      ok: resultado.ok,
      mensagemRecebida: resultado.mensagem,
      acao: pendente.tipo,
      registrarPedido: registrarPedido,
    );
  }

  Future<void> _cancelarPendencia(String texto,
      {required bool registrarPedido}) async {
    final pendente = _pendenteAcao;
    if (pendente == null) return;
    _pendenteAcao = null;
    _rascunhoPendente = null;
    await _registrarAcao(
      tipo: pendente.tipo,
      descricao: 'Cancelado: ${pendente.descricao}',
      situacao: situacaoCancelada,
    );
    _concluirLocal(
      texto,
      ok: true,
      mensagemRecebida: 'Cancelado. Nada foi salvo nem enviado.',
      acao: 'cancelar ${pendente.tipo}',
      registrarPedido: registrarPedido,
    );
  }

  void _limparEmailPendenteSemEndereco() {
    _emailPendenteEndereco = null;
    _emailPendentePedido = null;
    _emailPendenteAnexo = null;
    _emailPendenteBytes = null;
    _emailPendenteAviso = '';
  }

  Future<List<int>?> _lerBytesAnexo(String documentoId) async {
    final loja = await _abrirDocumentos();
    if (loja == null) return null;
    try {
      return await loja.lerBytesAnexo(documentoId);
    } catch (_) {
      return null;
    }
  }

  String _descreverFalhaAnexo(AnexoPedido anexo) {
    if (anexo.ambiguo) {
      return 'Tenho mais de um documento parecido (${anexo.candidatos.join(', ')}). '
          'Qual deles anexar? Diga o nome, por exemplo: '
          '“anexe o ${anexo.candidatos.first}”.';
    }
    if (anexo.candidatos.isEmpty) {
      if (anexo.citado.isNotEmpty) {
        return 'Não achei “${anexo.citado}” porque nenhum documento local foi '
            'importado ainda. Importe o arquivo em Documentos e peça de novo.';
      }
      return 'Nenhum documento local ainda. Importe o arquivo em Documentos e '
          'peça de novo.';
    }
    return 'Não achei “${anexo.citado}” entre os documentos guardados '
        '(tenho: ${anexo.candidatos.join(', ')}).';
  }

  /// Confere o documento escolhido e lê os bytes do arquivo original.
  Future<({AnexoRascunho? anexo, List<int>? bytes, String aviso})>
      _resolverAnexoDoPedido(AnexoPedido anexo) async {
    final doc = anexo.documento;
    if (doc == null) {
      return (anexo: null, bytes: null, aviso: _descreverFalhaAnexo(anexo));
    }
    final bytes = await _lerBytesAnexo(doc.id);
    if (bytes == null || bytes.isEmpty) {
      return (
        anexo: null,
        bytes: null,
        aviso: 'Não consegui anexar “${doc.nome}”: o arquivo original não está '
            'guardado neste aparelho (ele foi lido antes de o anexo existir ou '
            'o arquivo foi apagado). Importe o documento de novo em Documentos '
            'para anexar.'
      );
    }
    if (bytes.length > limiteAnexoEmailBytes) {
      final tamanho = tamanhoLegivelDocumento(bytes.length);
      return (
        anexo: null,
        bytes: null,
        aviso: 'Não consegui anexar “${doc.nome}”: o arquivo tem $tamanho e o '
            'limite para anexo é 3 MB.'
      );
    }
    return (
      anexo: AnexoRascunho(
        documentoId: doc.id,
        nome: doc.nome,
        mime: mimeDoDocumento(doc.nome),
        tamanhoBytes: bytes.length,
      ),
      bytes: bytes,
      aviso: '',
    );
  }

  /// “anexe o contrato.pdf” com um rascunho esperando o “sim”: acrescenta ou
  /// troca o anexo e mantém a aprovação pendente (nada sai sem novo “sim”).
  Future<void> _anexarAoRascunhoPendente(
      String texto, AnexoPedido anexo) async {
    final atual = _rascunhoPendente;
    if (atual == null) return;
    final resolvido = await _resolverAnexoDoPedido(anexo);
    if (resolvido.anexo == null) {
      final continuacao = atual.anexo == null
          ? 'O e-mail continua preparado, sem anexo.'
          : 'O e-mail continua preparado como estava, com o anexo '
              '“${atual.anexo!.nome}”.';
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: '${resolvido.aviso} $continuacao',
        acao: 'anexar documento',
      );
      return;
    }
    final doc = anexo.documento!;
    final bytes = resolvido.bytes!;
    final trocou = atual.anexo != null;
    await _prepararPendenciaEmail(
      texto,
      atual.copiarCom(anexo: resolvido.anexo),
      anexoBytes: bytes,
      cabecalho: '${trocou ? 'Anexo trocado' : 'Anexo adicionado'}: '
          '${doc.nome} (${tamanhoLegivelDocumento(bytes.length)}).',
    );
  }

  void _definirPendenciaEmail(RascunhoEmail rascunho, String descricao,
      {List<int>? anexoBytes}) {
    _rascunhoPendente = rascunho;
    _pendenteAcao = _AcaoPendenteAgenda(
      tipo: 'e-mail',
      descricao: descricao,
      executar: () async {
        final anexo = rascunho.anexo;
        if (anexo == null) {
          try {
            final resultado = await _comporEmail(
              destinatario: rascunho.email,
              assunto: rascunho.assunto,
              corpo: rascunho.corpo,
            );
            return (ok: resultado.ok, mensagem: resultado.mensagem);
          } catch (_) {
            return (
              ok: false,
              mensagem: 'Não consegui abrir o app de e-mail neste aparelho. '
                  'Instale o Gmail ou outro app de e-mail e tente de novo; '
                  'nada foi enviado.'
            );
          }
        }
        final bytes = anexoBytes;
        if (bytes == null || bytes.isEmpty) {
          return (
            ok: false,
            mensagem: 'O anexo “${anexo.nome}” está sem conteúdo. '
                'Nada foi enviado.'
          );
        }
        try {
          final caminho =
              await _anexos.preparar(nome: anexo.nome, bytes: bytes);
          if (caminho == null || caminho.trim().isEmpty) {
            return (
              ok: false,
              mensagem: 'Não consegui preparar o anexo “${anexo.nome}” neste '
                  'aparelho. Nada foi enviado.'
            );
          }
          final resultado = await _abrirEmailComAnexo(
            destinatario: rascunho.email,
            assunto: rascunho.assunto,
            corpo: rascunho.corpo,
            anexoCaminho: caminho,
            anexoNome: anexo.nome,
            anexoMime: anexo.mime,
          );
          return (ok: resultado.ok, mensagem: resultado.mensagem);
        } catch (_) {
          return (
            ok: false,
            mensagem: 'Não consegui abrir o app de e-mail com o anexo neste '
                'aparelho. Instale o Gmail ou outro app de e-mail e tente de '
                'novo; nada foi enviado.'
          );
        }
      },
    );
  }

  Future<void> _prepararPendenciaEmail(
    String texto,
    RascunhoEmail rascunho, {
    List<int>? anexoBytes,
    String avisoAnexo = '',
    String cabecalho = '',
    bool enviar = false,
  }) async {
    var pronto = rascunho;
    var bytes = anexoBytes;
    var aviso = avisoAnexo;
    if (pronto.anexo != null && bytes == null) {
      final anexo = pronto.anexo!;
      bytes = await _lerBytesAnexo(anexo.documentoId);
      if (bytes == null || bytes.isEmpty) {
        aviso = 'Não consegui anexar “${anexo.nome}”: o arquivo original não '
            'está guardado neste aparelho. Importe o documento de novo em '
            'Documentos para anexar.';
        pronto = pronto.semAnexo();
        bytes = null;
      } else if (bytes.length > limiteAnexoEmailBytes) {
        aviso = 'Não consegui anexar “${anexo.nome}”: o arquivo passa do '
            'limite de 3 MB para anexo.';
        pronto = pronto.semAnexo();
        bytes = null;
      }
    }
    _rascunhoPendente = pronto;
    final anexo = pronto.anexo;
    final sufixoAnexo = anexo == null ? '' : ' (anexo: ${anexo.nome})';
    final descricao = descreverRascunhoEmail(pronto);
    final prefixo = cabecalho.trim().isEmpty ? '' : '${cabecalho.trim()}\n\n';
    final sufixoAviso = aviso.trim().isEmpty
        ? ''
        : '\n\nAtenção: ${aviso.trim()} O e-mail segue preparado sem anexo.';
    // Com conta Google conectada, o “sim” cria o rascunho no Gmail (nunca
    // envia), com o anexo quando há. Sem conta, o “sim” abre o app de e-mail
    // do aparelho com o rascunho e o anexo, como antes.
    final google = pronto.temEmail ? await _googleSeConectado() : null;
    if (google != null && enviar) {
      // Envio de verdade: só no “sim”. O JARVIS nunca envia sozinho.
      final bytesAnexo = bytes;
      _pendenteAcao = _AcaoPendenteAgenda(
        tipo: 'e-mail',
        descricao: 'ENVIAR e-mail para ${pronto.destinatario} '
            '<${pronto.email}> — ${pronto.assunto}$sufixoAnexo',
        executar: () async {
          try {
            await google.enviarEmail(pronto, anexoBytes: bytesAnexo);
            final comAnexo = anexo == null ? '' : ' Anexo: ${anexo.nome}.';
            return (
              ok: true,
              mensagem: 'E-mail enviado para ${pronto.destinatario} '
                  '<${pronto.email}> (${pronto.assunto}).$comAnexo Confira em '
                  'Enviados no Gmail.'
            );
          } on GoogleErro catch (falha) {
            return (ok: false, mensagem: falha.mensagem);
          } catch (_) {
            return (
              ok: false,
              mensagem: 'Não consegui enviar o e-mail agora. Confira em '
                  'Enviados no Gmail antes de repetir.'
            );
          }
        },
      );
      await _registrarAcao(
        tipo: 'e-mail',
        descricao: 'Envio preparado para ${pronto.destinatario} '
            '<${pronto.email}> — ${pronto.assunto}$sufixoAnexo',
        situacao: situacaoPreparada,
        detalhe: 'Gmail (conta conectada), envio só depois do sim',
      );
      _concluirLocal(
        texto,
        ok: aviso.trim().isEmpty,
        mensagemRecebida: '$prefixo$descricao$sufixoAviso\n\nConfirma? '
            'Responda sim ou não. O JARVIS não envia sozinho: no sim, o e-mail '
            'é enviado agora pelo Gmail para ${pronto.email}.',
        acao: 'preparar envio de e-mail',
      );
      return;
    }
    if (google != null) {
      final bytesAnexo = bytes;
      _pendenteAcao = _AcaoPendenteAgenda(
        tipo: 'e-mail',
        descricao: descricao,
        executar: () async {
          try {
            await google.criarRascunho(pronto, anexoBytes: bytesAnexo);
            final comAnexo = anexo == null ? '' : ' Anexo: ${anexo.nome}.';
            return (
              ok: true,
              mensagem: 'Rascunho criado no Gmail para ${pronto.destinatario} '
                  '<${pronto.email}> (${pronto.assunto}).$comAnexo Abra o Gmail '
                  'para revisar e enviar — o JARVIS não enviou nada.'
            );
          } on GoogleErro catch (falha) {
            return (ok: false, mensagem: falha.mensagem);
          } catch (_) {
            return (
              ok: false,
              mensagem: 'Não consegui criar o rascunho no Gmail agora. '
                  'Nada foi salvo nem enviado.'
            );
          }
        },
      );
      await _registrarAcao(
        tipo: 'e-mail',
        descricao: 'Rascunho preparado para o Gmail: ${pronto.destinatario} '
            '<${pronto.email}> — ${pronto.assunto}$sufixoAnexo',
        situacao: situacaoPreparada,
        detalhe: anexo == null
            ? 'Gmail (conta conectada)'
            : 'Gmail (conta conectada), com anexo ${anexo.nome}',
      );
      _concluirLocal(
        texto,
        ok: aviso.trim().isEmpty,
        mensagemRecebida: '$prefixo$descricao$sufixoAviso\n\nConfirma? '
            'Responda sim ou não. O JARVIS não envia sozinho: no sim, o '
            'rascunho é criado no Gmail para você revisar e enviar por lá.',
        acao: 'preparar e-mail',
      );
      return;
    }
    _definirPendenciaEmail(pronto, descricao, anexoBytes: bytes);
    await _registrarAcao(
      tipo: 'e-mail',
      descricao: 'Preparado para ${pronto.destinatario} '
          '<${pronto.email}>: ${pronto.assunto}$sufixoAnexo',
      situacao: situacaoPreparada,
    );
    _concluirLocal(
      texto,
      ok: aviso.trim().isEmpty,
      mensagemRecebida: '$prefixo$descricao$sufixoAviso\n\nConfirma? '
          'Responda sim ou não. O JARVIS não envia sozinho: no sim, o app de e-mail abre com o '
          'rascunho para você revisar e tocar em Enviar.'
          '${enviar ? ' (Sem conta Google conectada, o envio direto pelo Gmail '
              'não está disponível: quem toca em Enviar é você no app.)' : ''}',
      acao: 'preparar e-mail',
    );
  }

  /// Reconhece “responda ao João dizendo que aceito…” e prepara o rascunho.
  Future<bool> _tratarPedidoDeEmail(String texto) async {
    final listaDocs =
        (await _abrirDocumentos())?.listar() ?? const <DocumentoLocal>[];
    final combinado = interpretarPedidoEmailComAnexo(texto, listaDocs);
    final pedido = combinado.email;
    if (pedido == null) {
      if (combinado.anexo != null) {
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida:
              'Para anexar um documento, primeiro prepare o e-mail: '
              'por exemplo, “responda ao João dizendo que segue a '
              'proposta, anexe a proposta.pdf”. Nada foi enviado.',
          acao: 'anexar documento',
        );
        return true;
      }
      return false;
    }
    AnexoRascunho? anexoPronto;
    List<int>? anexoBytes;
    var avisoAnexo = '';
    final pedidoAnexo = combinado.anexo;
    if (pedidoAnexo != null) {
      final resolvido = await _resolverAnexoDoPedido(pedidoAnexo);
      anexoPronto = resolvido.anexo;
      anexoBytes = resolvido.bytes;
      avisoAnexo = resolvido.aviso;
    }
    return _executarPedidoEmail(
      texto,
      pedido,
      anexoPronto: anexoPronto,
      anexoBytes: anexoBytes,
      avisoAnexo: avisoAnexo,
      enviar: frasePedeEnvioAgora(texto),
    );
  }

  /// Resolve o endereço (pelo cofre de fichas, quando falta) e prepara a
  /// pendência do e-mail: rascunho por padrão, ou envio com [enviar].
  Future<bool> _executarPedidoEmail(
    String texto,
    PedidoEmail pedido, {
    AnexoRascunho? anexoPronto,
    List<int>? anexoBytes,
    String avisoAnexo = '',
    required bool enviar,
  }) async {
    var email = pedido.email;
    if (email.isEmpty) {
      try {
        // Se o cofre de fichas não responder rápido, segue sem endereço e
        // pergunta — melhor do que travar o pedido de e-mail.
        final lista = pessoas == null
            ? const <Pessoa>[]
            : await pessoas!
                .listar()
                .timeout(const Duration(milliseconds: 800));
        email = emailDoDestinatario(pedido.destinatario, [
              for (final p in lista)
                (nome: p.nome, apelido: p.apelido, contatos: p.contatos),
            ]) ??
            '';
      } catch (_) {
        email = '';
      }
    }
    final corpo = enviar ? corpoSemPedidoDeEnvio(pedido.corpo) : pedido.corpo;
    if (email.isNotEmpty) {
      if (corpo.isEmpty) {
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida: 'A mensagem ficou vazia: diga o texto do e-mail '
              'junto com o pedido (ex.: “envie um e-mail para o João dizendo '
              'que…”). Nada foi enviado.',
          acao: 'preparar e-mail',
        );
        return true;
      }
      await _prepararPendenciaEmail(
        texto,
        RascunhoEmail(
          destinatario: pedido.destinatario,
          email: email,
          assunto: pedido.assunto,
          corpo: corpo,
          anexo: anexoPronto,
        ),
        anexoBytes: anexoBytes,
        avisoAnexo: avisoAnexo,
        enviar: enviar,
      );
      return true;
    }
    _emailPendenteEndereco = pedido.destinatario;
    _emailPendentePedido = pedido;
    _emailPendenteAnexo = anexoPronto;
    _emailPendenteBytes = anexoBytes;
    _emailPendenteAviso = avisoAnexo;
    await _registrarAcao(
      tipo: 'e-mail',
      descricao: 'Rascunho para ${pedido.destinatario} aguardando endereço '
          'de e-mail.',
      situacao: situacaoPreparada,
    );
    final sobreAnexo = anexoPronto != null
        ? '\n\nVou anexar: ${anexoPronto.nome}.'
        : (avisoAnexo.trim().isEmpty ? '' : '\n\nSobre o anexo: $avisoAnexo');
    _concluirLocal(
      texto,
      ok: false,
      mensagemRecebida: 'Não tenho o e-mail de “${pedido.destinatario}”. '
          'Qual é o endereço? Responda só com o e-mail (ex.: '
          'nome@exemplo.com) ou diga “cancelar”. Nada foi enviado.$sobreAnexo',
      acao: 'preparar e-mail',
    );
    return true;
  }

  /// Enviar e apagar e-mail. Prepara a pendência e só executa depois do “sim”.
  Future<bool> _tratarAcaoEmail(String texto) async {
    if (await _tratarApagarEmail(texto)) return true;
    final listaDocs =
        (await _abrirDocumentos())?.listar() ?? const <DocumentoLocal>[];
    final combinado = interpretarPedidoEmailComAnexo(texto, listaDocs);
    final envio = pedidoDeEnvioEmail(combinado.textoParaEmail) ??
        pedidoDeEnvioEmail(texto);
    if (envio == null) return false;
    AnexoRascunho? anexoPronto;
    List<int>? anexoBytes;
    var avisoAnexo = '';
    final pedidoAnexo = combinado.anexo;
    if (pedidoAnexo != null) {
      final resolvido = await _resolverAnexoDoPedido(pedidoAnexo);
      anexoPronto = resolvido.anexo;
      anexoBytes = resolvido.bytes;
      avisoAnexo = resolvido.aviso;
    }
    return _executarPedidoEmail(
      texto,
      envio,
      anexoPronto: anexoPronto,
      anexoBytes: anexoBytes,
      avisoAnexo: avisoAnexo,
      enviar: true,
    );
  }

  /// “Apague o e-mail do João” / “apague o e-mail sobre a proposta”: acha o
  /// e-mail entre os importantes de hoje e prepara a lixeira para o “sim”.
  Future<bool> _tratarApagarEmail(String texto) async {
    final pedido = pedidoDeApagarEmail(texto);
    if (pedido == null) return false;
    final google = await _googleSeConectado();
    if (google == null) {
      await _registrarAcao(
        tipo: 'e-mail',
        descricao: 'Apagar e-mail pedido sem conta Google conectada.',
        situacao: situacaoLida,
      );
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: mensagemApagarSemConta,
        acao: 'apagar e-mail',
      );
      return true;
    }
    setState(() {
      enviando = true;
      erro = null;
      aviso = null;
    });
    try {
      final emails = await google.emailsImportantes(agora: _agora());
      final achado = emailParaApagar(emails, pedido.alvo);
      final email = achado.email;
      if (email == null || email.id.isEmpty) {
        final lista = emails.isEmpty
            ? 'Nenhum e-mail importante foi encontrado hoje no Gmail.'
            : 'Hoje os e-mails importantes são de: '
                '${emails.map((e) => e.remetente).toSet().join(', ')}.';
        await _registrarAcao(
          tipo: 'e-mail',
          descricao: 'Apagar e-mail pedido para “${pedido.alvo}”, sem e-mail '
              'encontrado${achado.ambiguo ? ' (mais de um)' : ''}.',
          situacao: situacaoLida,
        );
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida: achado.ambiguo
              ? 'Achei mais de um e-mail para “${pedido.alvo}”. Diga o nome '
                  'completo ou um trecho do assunto (ex.: “apague o e-mail '
                  'sobre a proposta”). Nada foi apagado.'
              : 'Não achei um e-mail de “${pedido.alvo}” entre os importantes '
                  'de hoje. $lista Nada foi apagado.',
          acao: 'apagar e-mail',
        );
        return true;
      }
      final alvo = email;
      _rascunhoPendente = null;
      _pendenteAcao = _AcaoPendenteAgenda(
        tipo: 'e-mail',
        descricao: 'Mover para a lixeira do Gmail o e-mail de '
            '${rotuloEmail(alvo)} — ${alvo.assunto}',
        executar: () async {
          try {
            await google.apagarEmail(alvo.id);
            return (ok: true, mensagem: mensagemEmailNaLixeira(alvo));
          } on GoogleErro catch (falha) {
            return (ok: false, mensagem: falha.mensagem);
          } catch (_) {
            return (
              ok: false,
              mensagem: 'Não consegui mover o e-mail para a lixeira agora. '
                  'Nada foi apagado.'
            );
          }
        },
      );
      await _registrarAcao(
        tipo: 'e-mail',
        descricao: 'Apagar preparado: ${rotuloEmail(alvo)} — ${alvo.assunto} '
            '(vai para a lixeira)',
        situacao: situacaoPreparada,
        detalhe: 'Gmail (conta conectada), lixeira só depois do sim',
      );
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: confirmacaoApagarEmail(alvo),
        acao: 'apagar e-mail',
      );
      return true;
    } on GoogleErro catch (falha) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: falha.mensagem,
        acao: 'apagar e-mail',
      );
      return true;
    } catch (_) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: 'Não consegui consultar os e-mails agora. Nada foi '
            'apagado.',
        acao: 'apagar e-mail',
      );
      return true;
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  /// Reconhece consulta, criação, remarcação e cancelamento de compromisso.
  Future<bool> _tratarPedidoDeAgenda(String texto) async {
    final agora = _agora();
    final pedido = pedidoDeAgenda(texto, agora: agora);
    if (pedido == null) return false;
    // Com conta Google conectada, a agenda de verdade é a do Google; sem
    // conta, continua a agenda local do aparelho.
    final google = await _googleSeConectado();
    if (google != null) {
      return _tratarPedidoDeAgendaGoogle(texto, pedido, google);
    }
    final loja = await _abrirAgenda();
    if (loja == null) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida:
            'O armazenamento da agenda não está disponível neste aparelho.',
        acao: 'agenda local',
      );
      return true;
    }
    switch (pedido.tipo) {
      case TipoPedidoAgenda.consultar:
        final inicio =
            pedido.quando ?? DateTime(agora.year, agora.month, agora.day);
        final fim = pedido.ate ?? inicio.add(const Duration(days: 7));
        final lista = loja.entre(inicio, fim);
        final resposta = listarCompromissos(lista,
            periodo: pedido.rotuloPeriodo, agora: agora);
        await _registrarAcao(
          tipo: 'agenda',
          descricao: 'Consulta (${pedido.rotuloPeriodo}): '
              '${lista.length} compromisso(s).',
          situacao: situacaoLida,
        );
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: resposta,
          acao: 'consultar agenda',
        );
        return true;
      case TipoPedidoAgenda.criar:
        final quando = pedido.quando!;
        final novo = Compromisso(
          id: '',
          titulo: pedido.titulo,
          inicio: quando,
          duracaoMinutos: duracaoPadraoCompromissoMinutos,
          participantes: pedido.participantes,
          criadoEm: agora,
          atualizadoEm: agora,
        );
        final resumo = [
          pedido.titulo,
          'Quando: '
              '${descreverQuando(quando, referencia: agora, temHora: pedido.temHora)}',
          if (pedido.participantes.isNotEmpty)
            'Com: ${pedido.participantes.join(', ')}',
        ].join('\n');
        _pendenteAcao = _AcaoPendenteAgenda(
          tipo: 'compromisso',
          descricao: resumo,
          executar: () async {
            final resultado = await loja.salvarCompromisso(novo);
            if (!resultado.ok) {
              return (
                ok: false,
                mensagem:
                    resultado.erro ?? 'Não foi possível salvar o compromisso.'
              );
            }
            final salvo = resultado.valor!;
            return (
              ok: true,
              mensagem: 'Compromisso salvo: '
                  '${descreverCompromisso(salvo, referencia: agora)}'
            );
          },
        );
        await _registrarAcao(
          tipo: 'compromisso',
          descricao: 'Novo compromisso preparado: ${pedido.titulo} — '
              '${descreverQuando(quando, referencia: agora, temHora: pedido.temHora)}',
          situacao: situacaoPreparada,
        );
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: '$resumo\n\nConfirma? Responda sim ou não. '
              'Nada é salvo sem o seu sim.',
          acao: 'preparar compromisso',
        );
        return true;
      case TipoPedidoAgenda.remarcar:
        final alvo = selecionarCompromisso(texto, loja.listar(), agora: agora);
        if (alvo == null) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida: 'Não achei qual compromisso remarcar. Diga o '
                'nome ou a pessoa, por exemplo: “remarque a reunião com Maria '
                'para sexta às 9h”.',
            acao: 'remarcar compromisso',
          );
          return true;
        }
        final novoInicio = pedido.quando!;
        final atualizado =
            alvo.copiarCom(inicio: novoInicio, atualizadoEm: agora);
        final resumo = 'Remarcar “${alvo.titulo}”:\n'
            'De: ${descreverQuando(alvo.inicio, referencia: agora)}\n'
            'Para: ${descreverQuando(novoInicio, referencia: agora, temHora: pedido.temHora)}'
            '${alvo.participantes.isEmpty ? '' : '\nCom: ${alvo.participantes.join(', ')}'}';
        _pendenteAcao = _AcaoPendenteAgenda(
          tipo: 'compromisso',
          descricao: resumo,
          executar: () async {
            final resultado = await loja.salvarCompromisso(atualizado);
            if (!resultado.ok) {
              return (
                ok: false,
                mensagem:
                    resultado.erro ?? 'Não foi possível remarcar o compromisso.'
              );
            }
            return (
              ok: true,
              mensagem: 'Compromisso remarcado para '
                  '${descreverQuando(novoInicio, referencia: agora)}.'
            );
          },
        );
        await _registrarAcao(
          tipo: 'compromisso',
          descricao: 'Remarcação preparada: ${alvo.titulo} -> '
              '${descreverQuando(novoInicio, referencia: agora, temHora: pedido.temHora)}',
          situacao: situacaoPreparada,
        );
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: '$resumo\n\nConfirma? Responda sim ou não. '
              'Nada é alterado sem o seu sim.',
          acao: 'remarcar compromisso',
        );
        return true;
      case TipoPedidoAgenda.cancelar:
        final alvo = selecionarCompromisso(texto, loja.listar(), agora: agora);
        if (alvo == null) {
          _concluirLocal(
            texto,
            ok: false,
            mensagemRecebida: 'Não achei qual compromisso cancelar. Diga o '
                'nome ou a pessoa, por exemplo: “cancele a reunião com Maria”.',
            acao: 'cancelar compromisso',
          );
          return true;
        }
        final quandoAlvo = descreverQuando(alvo.inicio, referencia: agora);
        final resumo = 'Cancelar “${alvo.titulo}” ($quandoAlvo)'
            '${alvo.participantes.isEmpty ? '' : ' com ${alvo.participantes.join(', ')}'}.';
        _pendenteAcao = _AcaoPendenteAgenda(
          tipo: 'compromisso',
          descricao: resumo,
          executar: () async {
            final apagou = await loja.cancelar(alvo.id);
            if (!apagou) {
              return (
                ok: false,
                mensagem: 'Não foi possível cancelar esse compromisso. '
                    'Ele continua na agenda.'
              );
            }
            return (
              ok: true,
              mensagem: 'Compromisso cancelado: ${alvo.titulo} ($quandoAlvo).'
            );
          },
        );
        await _registrarAcao(
          tipo: 'compromisso',
          descricao: 'Cancelamento preparado: ${alvo.titulo} — $quandoAlvo',
          situacao: situacaoPreparada,
        );
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: '$resumo\n\nConfirma? Responda sim ou não. '
              'Nada é apagado sem o seu sim.',
          acao: 'cancelar compromisso',
        );
        return true;
    }
  }

  Future<DocumentosStore?> _abrirDocumentos() async {
    if (_documentos != null) return _documentos;
    try {
      _documentos = widget.documentos ?? await DocumentosStore.abrir();
    } catch (_) {
      _documentos = null;
    }
    return _documentos;
  }

  /// Trata pedido sobre documentos locais; `false` quando não é um deles.
  Future<bool> _tratarPedidoDeDocumento(String texto) async {
    final docsStore = await _abrirDocumentos();
    final lista = docsStore?.listar() ?? const <DocumentoLocal>[];
    final pedido = pedidoDeDocumento(texto, temDocumentos: lista.isNotEmpty);
    if (pedido == null) return false;
    if (docsStore == null || lista.isEmpty) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida:
            'Nenhum documento local ainda. Abra Documentos (em Arquivos) e importe '
            'um PDF, DOCX, XLSX, CSV ou TXT. Depois pergunte “resuma o documento” '
            'ou “quais são os prazos?”.',
        acao: 'documentos locais',
      );
      return true;
    }
    await _responderDocumentos(texto, docsStore, lista, pedido);
    return true;
  }

  /// Responde com os trechos dos documentos locais e registra as citações.
  Future<void> _responderDocumentos(
    String texto,
    DocumentosStore docsStore,
    List<DocumentoLocal> lista,
    PedidoDocumento pedido,
  ) async {
    final escolhidos =
        selecionarDocumentos(pedido.textoOriginal, lista, tipo: pedido.tipo);
    if (escolhidos.isEmpty) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida:
            'Nenhum documento guardado corresponde a esse pedido.',
        acao: 'documentos locais',
      );
      return;
    }
    if (pedido.tipo == TipoPedidoDocumento.comparar && escolhidos.length < 2) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida:
            'Para comparar, preciso de dois documentos guardados e '
            'citados na frase. Importe o segundo em Documentos e diga os nomes.',
        acao: 'comparar documentos',
      );
      return;
    }
    await _responderComEscolhidos(texto, pedido, escolhidos);
  }

  /// Responde com os trechos dos documentos escolhidos e registra as citações.
  Future<void> _responderComEscolhidos(
    String texto,
    PedidoDocumento pedido,
    List<DocumentoLocal> escolhidos,
  ) async {
    unawaited(_fala.parar());
    _registrarPedido(texto);
    composer.clear();
    unawaited(store?.limparRascunho());
    final contexto = montarContextoDocumentos(escolhidos, pedido.textoOriginal,
        tipo: pedido.tipo);
    if (contexto.vazio) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: 'Não encontrei trechos legíveis nesses documentos.',
        acao: 'documentos locais',
      );
      return;
    }
    setState(() {
      enviando = true;
      erro = null;
      aviso = null;
      parcial = '';
    });
    var resposta = '';
    var usouIA = false;
    var avisoResposta = '';
    try {
      final retorno = await service
          .completeWithFallback(montarMensagensDeDocumentos(pedido, contexto));
      resposta = retorno.texto.trim();
      if (resposta.isEmpty) throw StateError('resposta vazia');
      usouIA = true;
    } on ProviderException catch (falha) {
      final semProvedor =
          falha.message.startsWith('Nenhum provedor de IA está configurado');
      avisoResposta = semProvedor
          ? 'Sem provedor de IA configurado; mostro os trechos que li dos documentos.'
          : 'Não foi possível resumir com IA agora; mostro os trechos que li dos documentos.';
    } catch (_) {
      avisoResposta =
          'Não foi possível resumir com IA agora; mostro os trechos que li dos documentos.';
    }
    if (!usouIA) {
      resposta =
          respostaLocalDeDocumentos(pedido, contexto, aviso: avisoResposta);
    }
    if (!mounted) return;
    _sequenciaComandos = 0;
    setState(() {
      conversa.adicionar(MensagemConversa(
        autor: 'assistant',
        texto: resposta,
        citacoesDocumentos: contexto.citacoes,
      ));
      enviando = false;
      erro = null;
      aviso = avisoResposta.isEmpty ? null : avisoResposta;
      parcial = '';
    });
    final falado = resposta
        .replaceAll(RegExp(r'\[[^\]]+\]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    unawaited(_falar(falado));
    unawaited(_persistir());
    unawaited(_guardarNaMemoria(texto, resposta));
    unawaited(_historico.registrar(
      pedido: texto,
      acao: usouIA ? 'documentos locais com IA' : 'documentos locais (trechos)',
      ok: true,
      mensagem: resposta,
      origem: widget.fromVoice ? OrigemExecucao.voz : OrigemExecucao.digitado,
    ));
  }

  Future<void> _abrirCitacaoDocumento(CitacaoDocumento citacao) async {
    final docsStore = await _abrirDocumentos();
    if (!mounted) return;
    if (docsStore == null) {
      setState(() =>
          aviso = 'O armazenamento local de documentos não está disponível.');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          DocumentosPage(store: docsStore, inicialId: citacao.documentoId),
    ));
  }

  /// Menu de anexo do chat principal: foto ou arquivo.
  Future<void> _abrirMenuDeAnexo() async {
    if (enviando) return;
    final escolha = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('anexar-foto'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Foto'),
              subtitle: const Text('Escolher da galeria e analisar'),
              onTap: () => Navigator.of(ctx).pop('foto'),
            ),
            ListTile(
              key: const ValueKey('anexar-documento'),
              leading: const Icon(Icons.description_outlined),
              title: const Text('Arquivo'),
              subtitle: const Text('PDF, DOCX, planilha, texto ou imagem'),
              onTap: () => Navigator.of(ctx).pop('arquivo'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || escolha == null) return;
    if (escolha == 'foto') {
      await _anexarFoto();
    } else {
      await _anexarArquivo();
    }
  }

  /// Captura uma amostra curta de áudio e identifica o locutor pelo perfil ativo
  /// (biometria). Define [_locutorIdentificado] quando reconhece.
  Future<void> _identificarLocutorBiometrico() async {
    try {
      final cadastro = CadastroVozService();
      final perfis = await cadastro.carregar();
      // Compara com todos os perfis biométricos, não apenas com o ativo: várias
      // pessoas podem ter voz cadastrada no mesmo aparelho.
      final temBiometrico = perfis.any(
          (p) => p.biometrico || p.vetor != null || p.vetores.isNotEmpty);
      if (!temBiometrico) return;
      final gravador = AudioRecorder();
      final temPermissao = await gravador.hasPermission();
      if (!temPermissao) {
        await gravador.dispose();
        return;
      }
      final chunks = <int>[];
      StreamSubscription<Uint8List>? sub;
      try {
        final stream = await gravador.startStream(const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ));
        sub = stream.listen((data) => chunks.addAll(data));
        await Future.delayed(const Duration(seconds: 3));
        await gravador.stop();
        await sub.cancel();
      } catch (_) {
        await gravador.stop();
        await sub?.cancel();
        await gravador.dispose();
        return;
      }
      await gravador.dispose();
      final bytes = Uint8List.fromList(chunks);
      final samples = <double>[];
      final bd = ByteData.sublistView(bytes);
      for (var i = 0; i + 1 < bytes.length; i += 2) {
        final v = bd.getInt16(i, Endian.little);
        samples.add(v / 32768.0);
      }
      final analise = analisarVoz(samples, 16000);
      final vetor = (analise['v'] as List?)?.cast<double>();
      if (vetor == null || vetor.isEmpty) return;
      final resultado = identificarLocutorDetalhado(perfis, vetor);
      final estado = resultado['estado']?.toString() ?? 'sem-perfil';
      if (!mounted) return;
      if (estado == 'compativel') {
        final nome = resultado['nome']?.toString() ?? '';
        _locutorIdentificado = nome.isEmpty ? null : nome;
        if (nome.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Olá, $nome. Voz reconhecida.')),
          );
        }
      } else if (estado == 'inconclusivo') {
        _locutorIdentificado = null;
        final nomes = ((resultado['ambiguos'] as List?) ?? const [])
            .map((c) => c is Map ? c['nome']?.toString() : null)
            .whereType<String>()
            .where((n) => n.isNotEmpty)
            .toList();
        final texto = nomes.length > 1
            ? 'A voz ficou parecida com ${nomes.join(' e ')}. Não vou adivinhar; diga o nome.'
            : 'A voz ficou parecida com um perfil, mas não deu para confirmar. Repita em local silencioso.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(texto)),
        );
      } else {
        _locutorIdentificado = null;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Voz não reconhecida. Usando transcrição.')),
        );
      }
    } catch (_) {
      _locutorIdentificado = null;
    }
  }

  /// Reconhecimento de voz no chat principal: ouve, transcreve e preenche o
  /// campo de texto. Idioma escolhido em `ReconhecimentoVozService`.
  ///
  /// Aliases: reconhecer voz, falar, ouvir, microfone, STT, speech.
  Future<void> _iniciarReconhecimentoVoz() async {
    if (enviando) return;
    if (_ouvindoVoz) {
      if (mounted) setState(() => _ouvindoVoz = false);
      return;
    }
    if (mounted) setState(() => _ouvindoVoz = true);
    try {
      final servico = ReconhecimentoVozService();
      final idioma = await servico.carregarIdioma();
      // Identificação biométrica do locutor (perfil ativo), antes de responder.
      await _identificarLocutorBiometrico();
      // Tenta o reconhecedor nativo do aparelho via canal de voz.
      final canal = const MethodChannel('com.jarvis.nova/voz');
      final resultado = await canal.invokeMethod<Object?>('reconhecer',
          <String, Object?>{'idioma': idioma});
      String texto = '';
      if (resultado is String) {
        texto = resultado;
      } else if (resultado is Map) {
        texto = (resultado['texto'] ?? resultado['text'] ?? '').toString();
      }
      texto = normalizarTranscricao(texto);
      // Verificação de locutor e personalização (cadastro de voz).
      try {
        final cadastro = CadastroVozService();
        final perfil = await cadastro.perfilAtivo();
        // Com perfis biométricos, a identificação acima já comparou todos os perfis.
        // A verificação por texto é só compatibilidade de versões antigas.
        if (perfil != null && !perfil.biometrico && mounted) {
          if (vozVerificada(perfil, texto, limiar: 0.3)) {
            _locutorIdentificado = perfil.nome;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Olá, ${perfil.nome}. Voz reconhecida.')),
            );
          } else {
            _locutorIdentificado = null;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Voz não reconhecida. Usando transcrição.')),
            );
          }
        }
      } catch (_) {
        _locutorIdentificado = null;
      }
      if (!mounted) return;
      if (!transcricaoValida(texto)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(mensagemTranscricaoVazia)),
        );
        return;
      }
      composer.text = texto;
      composer.selection = TextSelection.collapsed(offset: composer.text.length);
      unawaited(store?.salvarRascunho(texto));
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(mensagemReconhecimentoIndisponivel)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(mensagemReconhecimentoIndisponivel)),
        );
      }
    } finally {
      if (mounted) setState(() => _ouvindoVoz = false);
    }
  }

  /// Alias: reconhecer voz/fala/microfone/STT/speech no chat.
  // ignore: unused_element
  Future<void> _reconhecerVozNoChat() => _iniciarReconhecimentoVoz();
  // ignore: unused_element
  Future<void> _ouvirVozNoChat() => _iniciarReconhecimentoVoz();
  // ignore: unused_element
  Future<void> _falarNoChat() => _iniciarReconhecimentoVoz();
  // ignore: unused_element
  Future<void> _microfoneNoChat() => _iniciarReconhecimentoVoz();
  // ignore: unused_element
  Future<void> _sttNoChat() => _iniciarReconhecimentoVoz();
  // ignore: unused_element
  Future<void> _speechNoChat() => _iniciarReconhecimentoVoz();

  /// Escolhe uma foto da galeria, já reduzida para o envio.
  Future<ImagemParaAnalise?> _escolherFotoPadrao() async {
    final escolhida = await escolherImagemPadrao(OrigemImagem.galeria);
    if (escolhida == null) return null;
    return prepararImagemParaEnvio(escolhida.bytes,
        nome: escolhida.nome, mime: escolhida.mime);
  }

  /// Anexa uma foto: analisa e responde no chat principal, com autorização.
  Future<void> _anexarFoto() async {
    if (enviando) return;
    final pergunta = composer.text.trim();
    ImagemParaAnalise? imagem;
    String? falha;
    try {
      imagem = await (widget.escolherFoto ?? _escolherFotoPadrao)();
    } catch (erro) {
      falha = erro is StateError
          ? erro.message
          : 'Não consegui abrir a foto escolhida. Escolha outra.';
    }
    if (!mounted) return;
    if (falha != null) {
      _concluirLocal(
        pedidoDeFotoNoChat('foto', pergunta),
        ok: false,
        mensagemRecebida: falha,
        acao: 'análise de foto',
      );
      return;
    }
    if (imagem == null) return;
    await _analisarFotoNoChat(imagem, pergunta);
  }

  /// Pede a autorização de envio de imagem, como no Modo Visão.
  Future<bool> _garantirConsentimentoFoto() async {
    if (await ConsentimentoVisao.ler()) return true;
    if (!mounted) return false;
    final autorizou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enviar foto para análise?'),
        content: const Text(
            'A foto escolhida sai deste aparelho e vai para o provedor de '
            'imagem configurado (Gemini, Groq, Mistral ou OpenRouter). O '
            'JARVIS não guarda a foto e não identifica pessoas, placas nem '
            'documentos com dados pessoais.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('autorizar-foto'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Autorizar e analisar'),
          ),
        ],
      ),
    );
    if (autorizou != true) return false;
    await ConsentimentoVisao.salvar(true);
    return true;
  }

  /// Analisa a foto escolhida e responde no chat, sem guardar a imagem.
  Future<void> _analisarFotoNoChat(
      ImagemParaAnalise imagem, String pergunta) async {
    final texto = pedidoDeFotoNoChat(imagem.nome, pergunta);
    final recusa = validarImagemVisao(imagem.bytes, imagem.mime);
    if (recusa != null) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: recusa,
        acao: 'análise de foto',
      );
      return;
    }
    if (!await _garantirConsentimentoFoto()) return;
    if (!mounted) return;
    final arquivo = imagem.nome.trim().isEmpty ? 'foto' : imagem.nome.trim();
    unawaited(_fala.parar());
    _registrarPedido(texto);
    composer.clear();
    unawaited(store?.limparRascunho());
    setState(() {
      enviando = true;
      erro = null;
      aviso = null;
      parcial = '';
    });
    String resposta;
    var ok = false;
    try {
      final bruto = await _visao.analisar(imagem: imagem, pergunta: pergunta);
      final lida = respostaDeAnaliseDeFoto(bruto);
      if (lida == null) {
        resposta =
            'O provedor não devolveu uma descrição da foto “$arquivo”. Tente de novo.';
      } else {
        ok = true;
        resposta = 'Foto “$arquivo”:\n\n$lida';
      }
    } catch (erro) {
      resposta = erro is StateError
          ? erro.message
          : 'Não consegui analisar a foto “$arquivo” agora. Tente de novo em instantes.';
    }
    if (!mounted) return;
    _sequenciaComandos = 0;
    setState(() {
      conversa.adicionar(MensagemConversa(autor: 'assistant', texto: resposta));
      enviando = false;
      erro = null;
      parcial = '';
    });
    unawaited(_falar(resposta));
    unawaited(_persistir());
    unawaited(_guardarNaMemoria(texto, resposta));
    unawaited(_historico.registrar(
      pedido: texto,
      acao: 'análise de foto',
      ok: ok,
      mensagem: resposta,
      origem: widget.fromVoice ? OrigemExecucao.voz : OrigemExecucao.digitado,
    ));
    unawaited(AprendizadoService.registrarResultado(
        acao: 'análise de foto', ok: ok, mensagem: resposta));
  }

  /// Anexa um arquivo: imagem vira foto analisada; documento é lido e citado.
  Future<void> _anexarArquivo() async {
    if (enviando) return;
    final pergunta = composer.text.trim();
    ResultadoEscolhaDocumento escolha;
    try {
      escolha = await (widget.escolherArquivo ?? DocumentosAndroid.escolher)();
    } catch (_) {
      escolha = const ResultadoEscolhaDocumento.falha(
          'Não consegui abrir o seletor de arquivos.');
    }
    if (!mounted) return;
    if (escolha.cancelado) return;
    final arquivo = escolha.arquivo;
    if (!escolha.ok || arquivo == null) {
      _concluirLocal(
        pedidoDoArquivoNoChat('arquivo', pergunta),
        ok: false,
        mensagemRecebida: escolha.erro ??
            'Nada foi importado: o seletor não informou o arquivo.',
        acao: 'analisar arquivo',
      );
      return;
    }
    final mime = mimeDeImagemNoChat(nome: arquivo.nome, bytes: arquivo.bytes);
    if (mime != null) {
      try {
        final imagem = await prepararImagemParaEnvio(
          Uint8List.fromList(arquivo.bytes),
          nome: arquivo.nome,
          mime: mime,
        );
        await _analisarFotoNoChat(imagem, pergunta);
      } catch (erro) {
        _concluirLocal(
          pedidoDeFotoNoChat(arquivo.nome, pergunta),
          ok: false,
          mensagemRecebida: erro is StateError
              ? erro.message
              : 'Não consegui ler esta imagem. Escolha outra.',
          acao: 'análise de foto',
        );
      }
      return;
    }
    final docsStore = await _abrirDocumentos();
    if (!mounted) return;
    if (docsStore == null) {
      _concluirLocal(
        pedidoDoArquivoNoChat(arquivo.nome, pergunta),
        ok: false,
        mensagemRecebida:
            'O armazenamento local de documentos não está disponível.',
        acao: 'analisar arquivo',
      );
      return;
    }
    final resultado =
        await docsStore.importar(nome: arquivo.nome, bytes: arquivo.bytes);
    if (!mounted) return;
    if (!resultado.ok) {
      _concluirLocal(
        pedidoDoArquivoNoChat(arquivo.nome, pergunta),
        ok: false,
        mensagemRecebida: resultado.erro ?? 'Não consegui ler este arquivo.',
        acao: 'analisar arquivo',
      );
      return;
    }
    final doc = resultado.documento!;
    final pedido =
        pedidoDeAnaliseDoArquivo(nome: arquivo.nome, pergunta: pergunta);
    await _responderComEscolhidos(pedido.textoOriginal, pedido, [doc]);
  }

  /// Pesquisa na internet, lê as páginas e responde com as fontes.
  ///
  /// O texto cita as fontes por número; os links completos ficam em
  /// `fontesWeb` e aparecem clicáveis no balão. A fala não lê endereços.
  Future<void> _responderPesquisa(String texto) async {
    unawaited(_fala.parar());
    _registrarPedido(texto);
    composer.clear();
    unawaited(store?.limparRascunho());
    setState(() {
      enviando = true;
      erro = null;
      aviso = null;
      parcial = '';
    });
    try {
      final resultado = await _pesquisa.responder(texto);
      if (!mounted) return;
      _sequenciaComandos = 0;
      setState(() {
        conversa.adicionar(MensagemConversa(
          autor: 'assistant',
          texto: resultado.texto,
          fontesWeb: resultado.fontes,
        ));
        enviando = false;
        erro = null;
        aviso = resultado.aviso.isEmpty ? null : resultado.aviso;
        parcial = '';
      });
      final falado = resultado.texto
          .replaceAll(RegExp(r'\[\d+\]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      unawaited(_falar(falado));
      unawaited(_persistir());
      unawaited(_guardarNaMemoria(texto, resultado.texto));
      unawaited(_historico.registrar(
        pedido: texto,
        acao: 'pesquisa na web',
        ok: true,
        mensagem: resultado.texto,
        origem: widget.fromVoice ? OrigemExecucao.voz : OrigemExecucao.digitado,
      ));
    } on PesquisaWebException catch (falha) {
      if (!mounted) return;
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: falha.message,
        acao: 'pesquisa na web',
      );
    } catch (_) {
      if (!mounted) return;
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida:
            'A pesquisa falhou agora. Confira a conexão e tente de novo.',
        acao: 'pesquisa na web',
      );
    }
  }

  /// Responde a temperatura com a leitura real do lugar do aparelho.
  Future<void> _responderClima(String texto) async {
    setState(() => enviando = true);
    final servico = ClimaService();
    try {
      final frase = await servico.frase();
      _concluirLocal(texto, ok: true, mensagemRecebida: frase, acao: 'clima');
    } on ClimaIndisponivel catch (erro) {
      _concluirLocal(texto,
          ok: false, mensagemRecebida: erro.mensagem, acao: 'clima');
    } catch (_) {
      _concluirLocal(texto,
          ok: false,
          mensagemRecebida:
              'Não consegui consultar o clima agora. Tente de novo em instantes.',
          acao: 'clima');
    } finally {
      servico.close();
    }
  }

  /// Registra o circuito montado no aparelho, sem chamar provedor de IA.
  ///
  /// Não passa pelo contador de comandos do aparelho: montar circuito não toca
  /// em nada do celular. A conversa guarda o resultado, a voz lê a versão curta e
  /// o histórico registra o pedido com o mesmo formato dos outros comandos.
  void _concluirCircuito(String texto, RespostaCircuito resposta) {
    unawaited(_fala.parar());
    _registrarPedido(texto);
    conversa
        .adicionar(MensagemConversa(autor: 'assistant', texto: resposta.texto));
    composer.clear();
    unawaited(store?.limparRascunho());
    setState(() {
      enviando = false;
      erro = null;
      aviso = null;
      parcial = '';
      _circuitoPronto = resposta.ok ? resposta.projeto.circuito : null;
      _circuitoTitulo = resposta.ok ? resposta.projeto.titulo : '';
    });
    if (resposta.ok) CircuitoEmUso.definir(resposta.projeto.circuito);
    unawaited(_falar(resposta.textoFalado));
    unawaited(_persistir());
    unawaited(_historico.registrar(
      pedido: texto,
      acao: resposta.ok ? 'circuito por prompt' : 'circuito recusado',
      ok: resposta.ok,
      mensagem: resposta.texto,
      origem: widget.fromVoice ? OrigemExecucao.voz : OrigemExecucao.digitado,
    ));
  }

  /// Registra a edição feita no circuito do simulador, sem chamar provedor.
  ///
  /// Só troca o circuito do cartão quando a simulação fechou: um esquema com
  /// conta quebrada não é oferecido como pronto.
  void _concluirEdicao(String texto, RespostaEdicao resposta) {
    unawaited(_fala.parar());
    _registrarPedido(texto);
    conversa
        .adicionar(MensagemConversa(autor: 'assistant', texto: resposta.texto));
    composer.clear();
    unawaited(store?.limparRascunho());
    setState(() {
      enviando = false;
      erro = null;
      aviso = null;
      parcial = '';
      if (resposta.ok) {
        _circuitoPronto = resposta.circuito;
        if (_circuitoTitulo.isEmpty) _circuitoTitulo = 'circuito editado';
      }
    });
    if (resposta.ok) CircuitoEmUso.definir(resposta.circuito);
    unawaited(_falar(resposta.textoFalado));
    unawaited(_persistir());
    unawaited(_historico.registrar(
      pedido: texto,
      acao: resposta.ok ? 'circuito editado' : 'edição recusada',
      ok: resposta.ok,
      mensagem: resposta.texto,
      origem: widget.fromVoice ? OrigemExecucao.voz : OrigemExecucao.digitado,
    ));
  }

  /// Abre o circuito montado no simulador, com o esquema já na tela.
  void _abrirCircuito() {
    final pronto = _circuitoPronto;
    if (pronto == null) return;
    Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => CircuitoPage(inicial: pronto)));
  }

  /// Registra a resposta local de um comando sem chamar provedor de IA.
  void _concluirComando(String texto, ResultadoComando comando) =>
      _concluirLocal(
        texto,
        ok: comando.ok,
        mensagemRecebida: comando.mensagem,
        acao: comando.acao,
      );

  Future<bool> _tratarAtualizacao(String texto) async {
    final limpo = texto.trim().toLowerCase();
    if (!RegExp(r'\b(atualiza|atualização|atualizacao|update)\b').hasMatch(limpo)) {
      return false;
    }
    try {
      final release = await _atualizacao.verificar();
      if (!release.disponivel) {
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida: mensagemDoMotivo(release.motivo),
          acao: 'atualizacao',
        );
        return true;
      }
      // Confirmação do usuário antes de baixar.
      final confirmou = await _confirmarAcao(
        'Nova versão ${release.versao} disponível. Baixar e instalar agora?',
      );
      if (!confirmou) {
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida: 'Atualização cancelada pelo usuário.',
          acao: 'atualizacao',
        );
        return true;
      }
      // Baixa o APK conferindo o SHA-256 publicado.
      final baixado = await _atualizacao.baixar();
      // Confirmação final antes de abrir o instalador do Android.
      final confirmouInstalar = await _confirmarAcao(
        'APK baixado (${baixado.bytes} bytes). Instalar agora? '
        'O Android pedirá a confirmação final.',
      );
      if (!confirmouInstalar) {
        _concluirLocal(
          texto,
          ok: false,
          mensagemRecebida:
              'Download concluído, mas a instalação foi cancelada.',
          acao: 'atualizacao',
        );
        return true;
      }
      final instalacao = await _atualizacao.instalar();
      _concluirLocal(
        texto,
        ok: instalacao.ok,
        mensagemRecebida: instalacao.ok
            ? 'Atualização ${release.versao} instalada: ${instalacao.mensagem}'
            : 'Baixado (${baixado.bytes} bytes), mas a instalação falhou: ${instalacao.mensagem}',
        acao: 'atualizacao',
      );
      return true;
    } catch (e) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: 'Não foi possível atualizar: $e',
        acao: 'atualizacao',
      );
      return true;
    }
  }

  Future<bool> _tratarFerramentasIa(String texto) async {
    final provider = await service.firstConfiguredProvider();
    if (provider == null) return false;
    final agendaStore = _agendaStore ?? await AgendaStore.abrir();
    _agendaStore = agendaStore;
    final ferramentas = FerramentasIaService(
      agenda: (acao, args) async {
        if (acao != 'criar') return 'Ação de agenda não suportada.';
        final titulo = args['titulo']?.toString().trim() ?? '';
        if (titulo.isEmpty) return 'Faltou o título do compromisso.';
        final data = args['data']?.toString().trim() ?? '';
        final hora = args['hora']?.toString().trim() ?? '';
        // Confirmação do usuário.
        final ok = await _confirmarAcao(
          'Criar compromisso "$titulo" ($data $hora)?',
        );
        if (!ok) return 'Usuário cancelou a criação do compromisso.';
        DateTime inicio;
        try {
          inicio = DateTime.parse(data.isNotEmpty ? data : DateTime.now().toIso8601String());
        } catch (_) {
          inicio = DateTime.now();
        }
        if (hora.isNotEmpty) {
          final partes = hora.split(':');
          if (partes.length >= 2) {
            inicio = DateTime(
              inicio.year,
              inicio.month,
              inicio.day,
              int.tryParse(partes[0]) ?? 9,
              int.tryParse(partes[1]) ?? 0,
            );
          }
        }
        final agora = DateTime.now();
        final compromisso = Compromisso(
          id: '',
          titulo: titulo,
          inicio: inicio,
          criadoEm: agora,
          atualizadoEm: agora,
        );
        final resultado = await agendaStore.salvarCompromisso(compromisso);
        if (resultado.ok) {
          return 'Compromisso "$titulo" criado com sucesso.';
        }
        return 'Falha ao criar compromisso: ${resultado.erro}';
      },
      email: (acao, args) async {
        if (acao != 'enviar') return 'Ação de e-mail não suportada.';
        final para = args['para']?.toString().trim() ?? '';
        final assunto = args['assunto']?.toString().trim() ?? '';
        if (para.isEmpty || assunto.isEmpty) {
          return 'Faltou destinatário ou assunto.';
        }
        final corpo = args['corpo']?.toString().trim() ?? '';
        final pedido = PedidoEmail(
          destinatario: para,
          assunto: assunto,
          corpo: corpo,
          email: '',
          textoOriginal: 'enviar e-mail para $para',
        );
        await _executarPedidoEmail(
          'enviar e-mail para $para',
          pedido,
          enviar: true,
        );
        return 'E-mail preparado para $para (assunto: $assunto). '
            'Aguardando confirmação do usuário (digite “sim” para enviar).';
      },
      documentos: (acao, args) async {
        final docsStore = await _abrirDocumentos();
        final lista = docsStore?.listar() ?? const <DocumentoLocal>[];
        if (lista.isEmpty) {
          return 'Nenhum documento local guardado. Importe um em Documentos (Arquivos).';
        }
        final nome = args['caminho']?.toString().trim() ?? '';
        DocumentoLocal? escolhido;
        if (nome.isNotEmpty) {
          for (final d in lista) {
            if (d.nome.toLowerCase().contains(nome.toLowerCase())) {
              escolhido = d;
              break;
            }
          }
        }
        escolhido ??= lista.first;
        final texto = escolhido.textoCompleto;
        if (texto.trim().isEmpty) {
          return 'O documento “${escolhido.nome}” não tem texto legível.';
        }
        // Limita para não estourar o contexto.
        final limite = texto.length > 4000 ? texto.substring(0, 4000) : texto;
        return 'Documento “${escolhido.nome}”:\n$limite';
      },
    );
    final messages = <Map<String, String>>[
      {
        'role': 'system',
        'content':
            'Você é o JARVIS NOVA. Use as ferramentas quando precisar agir no aparelho. Responda em português.',
      },
      {'role': 'user', 'content': texto},
    ];
    try {
      var iteracoes = 0;
      var usouFerramenta = false;
      while (iteracoes < 3) {
        iteracoes++;
        final resp = await service.completeComFerramentas(
          provider.id,
          messages,
          tools: ferramentas.paraOpenAi(),
        );
        if (!resp.temChamadas) {
          // Se nenhuma ferramenta foi usada, deixa o fluxo normal responder
          // com streaming e prompt completo.
          if (!usouFerramenta) return false;
          // Faz a resposta final também passar pelo fluxo de streaming do chat,
          // para o texto aparecer (e ser falado) de forma incremental.
          if (!mounted) return true;
          setState(() {
            enviando = true;
            erro = null;
            aviso = null;
            parcial = '';
          });
          final buffer = StreamBuffer(
            aoAtualizar: (atual) {
              if (!mounted) return;
              setState(() => parcial = atual);
            },
          );
          _buffer = buffer;
          var recebido = resp.texto ?? '';
          try {
            await for (final chunk in service.streamComplete(
              provider.id,
              messages,
            )) {
              if (!mounted) break;
              buffer.adicionar(chunk);
            }
            buffer.concluir();
            if (buffer.texto.trim().isNotEmpty) {
              recebido = buffer.texto;
            }
          } catch (_) {
            // Mantém o texto já obtido na chamada não-streaming.
          }
          if (recebido.trim().isEmpty) return false;
          _concluirLocal(
            texto,
            ok: true,
            mensagemRecebida: recebido,
            acao: 'ia-ferramentas',
          );
          return true;
        }
        usouFerramenta = true;
        // Executa cada ferramenta e devolve o resultado ao modelo.
        messages.add({
          'role': 'assistant',
          'content': '',
        });
        for (final c in resp.chamadas) {
          final resultado = await ferramentas.executar(c.nome, c.argumentos);
          messages.add({
            'role': 'tool',
            'content': resultado,
          });
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Comandos de acessibilidade por voz ligados ao serviço existente.
  ///
  /// Interpreta o texto com o módulo `acessibilidade_voz` e executa pelo
  /// `AcessibilidadeService.executarVoz`. O clique por texto é deixado para o
  /// fluxo seguro de confirmação da tela (ConversaDeTela).
  Future<bool> _tratarComandoAcessibilidadeVoz(String texto) async {
    final comando = interpretarComandoAcessibilidade(texto);
    if (comando == null) return false;
    if (comando.acao == AcaoAcessibilidade.clicar) return false;
    if (!await _tela.consentido()) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: AcessibilidadeService.desligadoPeloApp,
        acao: 'acessibilidade',
      );
      return true;
    }
    final resultado = await _tela.executarVoz(comando);
    _concluirLocal(
      texto,
      ok: resultado.ok,
      mensagemRecebida: resultado.mensagem,
      acao: resultado.acao.isEmpty ? 'acessibilidade' : resultado.acao,
    );
    return true;
  }

  /// Casa inteligente (ESP32/Home Assistant) por voz.
  Future<bool> _tratarCasaInteligente(String texto) async {
    final comando = interpretarComandoCasaInteligente(texto);
    if (comando == null) return false;
    ResultadoCasaInteligente resultado;
    switch (comando.acao) {
      case AcaoCasaInteligente.ligar:
        resultado = await _casa.ligar(comando.alvo);
        break;
      case AcaoCasaInteligente.desligar:
        resultado = await _casa.desligar(comando.alvo);
        break;
      case AcaoCasaInteligente.status:
        resultado = await _casa.status();
        break;
      case AcaoCasaInteligente.listar:
        resultado = await _casa.listar();
        break;
      case AcaoCasaInteligente.descobrir:
        resultado = await _casa.descobrirDispositivos();
        break;
    }
    _concluirLocal(
      texto,
      ok: resultado.ok,
      mensagemRecebida: resultado.mensagem,
      acao: 'casa inteligente',
    );
    return true;
  }

  Future<bool> _confirmarAcao(String mensagem) async {
    if (!mounted) return false;
    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar ação'),
        content: Text(mensagem),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Não'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sim'),
          ),
        ],
      ),
    );
    return resultado ?? false;
  }

  Future<bool> _tratarOcr(String texto) async {
    if (!pedidoDeOcr(texto)) return false;
    try {
      if (pedidoDeOcrDeTela(texto)) {
        final r = await _ocr.lerTela();
        _concluirLocal(
          texto,
          ok: r.temTexto,
          mensagemRecebida: r.temTexto ? resumoOcr(r) : 'Nenhum texto reconhecido na tela.',
          acao: 'ocr',
        );
        return true;
      }
      // OCR de imagem exige um caminho de arquivo; sem ele, orienta o usuário.
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida:
            'Para ler o texto de uma imagem, anexe a foto no chat (clipe) '
            'ou informe o caminho do arquivo. O OCR da tela funciona dizendo '
            '“ler a tela”.',
        acao: 'ocr',
      );
      return true;
    } catch (e) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: e.toString(),
        acao: 'ocr',
      );
      return true;
    }
  }

  Future<bool> _tratarInstalacaoHabilidadeRemota(String texto) async {
    if (!pedidoDeInstalacaoHabilidade(texto)) return false;
    final url = extrairUrlHabilidade(texto);
    if (url == null) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: mensagemUrlHabilidadeInvalida,
        acao: 'instalar-habilidade',
      );
      return true;
    }
    try {
      final remota = await _habilidadesRemotas.instalar(url);
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: remota.verificado
            ? 'Habilidade “${remota.nome}” instalada e verificada (SHA-256 confere). '
                'Ela passa a valer nas próximas perguntas.'
            : 'Habilidade “${remota.nome}” registrada sem verificação: o SHA-256 '
                'do arquivo ficou guardado (${remota.hash.substring(0, 12)}…), mas '
                'não havia hash de origem para conferir.',
        acao: 'instalar-habilidade',
      );
      return true;
    } catch (e) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: e.toString(),
        acao: 'instalar-habilidade',
      );
      return true;
    }
  }

  Future<bool> _tratarExecucaoSandbox(String texto) async {
    final pedido = pedidoDeSandbox(texto);
    if (pedido == null) return false;
    try {
      final resultado = await _sandbox.executar(pedido);
      _concluirLocal(
        texto,
        ok: resultado.ok,
        mensagemRecebida: resumoResultadoSandbox(resultado),
        acao: 'sandbox',
      );
      return true;
    } catch (e) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: e.toString(),
        acao: 'sandbox',
      );
      return true;
    }
  }

  Future<bool> _tratarBuscaSemanticaMemoria(String texto) async {
    if (!pedidoDeBuscaSemanticaRag(texto)) return false;
    try {
      if (_rag.indice.isEmpty) {
        final notas = memoria?.listar() ?? const [];
        final entradas = <({String id, String texto, String origem})>[];
        for (final n in notas) {
          entradas.add((id: n.id, texto: '${n.titulo}\n${n.texto}', origem: 'memoria'));
        }
        _rag.indexar(entradas);
        await _rag.salvar();
      }
      final consulta = extrairConsultaRag(texto);
      final res = _rag.buscar(consulta, topK: 5);
      _concluirLocal(
        texto,
        ok: res.isNotEmpty,
        mensagemRecebida: resumoBuscaSemanticaRag(res),
        acao: 'rag',
      );
      return true;
    } catch (e) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: e.toString(),
        acao: 'rag',
      );
      return true;
    }
  }

  Future<bool> _tratarMcpRemoto(String texto) async {
    if (pedidoDeConexaoMcp(texto)) {
      final url = extrairUrlMcp(texto);
      if (url == null) {
        _concluirLocal(texto, ok: false, mensagemRecebida: mensagemMcpSemUrl, acao: 'mcp');
        return true;
      }
      try {
        final srv = await _mcp.conectar(url);
        _servidoresMcp.add(srv);
        final tools = _mcp.ferramentasDe(srv.id);
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida:
              'Servidor MCP conectado: ${srv.url}. '
              'Ferramentas disponíveis: ${tools.length}.',
          acao: 'mcp',
        );
        return true;
      } catch (e) {
        _concluirLocal(texto, ok: false, mensagemRecebida: e.toString(), acao: 'mcp');
        return true;
      }
    }
    if (pedidoDeListarFerramentasMcp(texto)) {
      if (_servidoresMcp.isEmpty) {
        _concluirLocal(texto, ok: false, mensagemRecebida: 'Nenhum servidor MCP conectado.', acao: 'mcp');
        return true;
      }
      final linhas = <String>['Servidores MCP e ferramentas:'];
      for (final s in _servidoresMcp) {
        final tools = _mcp.ferramentasDe(s.id);
        linhas.add('• ${s.url}: ${tools.map((t) => t.nome).join(', ')}');
      }
      _concluirLocal(texto, ok: true, mensagemRecebida: linhas.join('\n'), acao: 'mcp');
      return true;
    }
    return false;
  }

  /// Executa os pedidos de voz do modo Academia que não são só abrir a tela.
  /// A sessão fica guardada no aparelho e a tela abre já no treino pedido.
  /// Sem provedor (ou sem acesso ao cofre), o modo ativo responde com a regra
  /// local. Devolve false no Normal, para seguir o aviso de sempre.
  Future<bool> _responderLocalDoModo(String texto) async {
    final modoAtual = await ModoChatStore.carregarModo();
    if (modoAtual == 'enem') {
      final falaEnem = responderEnem(texto, modo: modoAtual);
      if (falaEnem.isNotEmpty) {
        if (!mounted) return true;
        composer.clear();
        unawaited(store?.limparRascunho());
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: falaEnem,
          acao: 'modo ENEM',
        );
        return true;
      }
    }
    final local = respostaLocalModoChat(modoAtual, texto);
    if (local.isEmpty) return false;
    if (!mounted) return true;
    composer.clear();
    unawaited(store?.limparRascunho());
    _concluirLocal(
      texto,
      ok: true,
      mensagemRecebida: local,
      acao: 'modo ${nomeModoChat(modoAtual)}',
    );
    return true;
  }

  /// Troca manual de modo por texto ou voz: guarda no aparelho, avisa a tela
  /// principal e devolve a fala de confirmação.
  Future<String> _executarModoChatVoz(IntencaoModoChat intencao) async {
    if (intencao.acao == 'auto') {
      await ModoChatStore.salvarAutoTroca(intencao.ligada);
      return intencao.ligada
          ? 'Troca automática de modo ligada.'
          : 'Troca automática de modo desligada.';
    }
    final alvo = normalizarModoChat(intencao.modo);
    await ModoChatStore.salvarModo(alvo);
    widget.onModoChat?.call(alvo);
    return 'Modo ${nomeModoChat(alvo)} ativado. ${descricaoModoChat(alvo)}';
  }

  Future<AcaoApp> _executarAcademiaVoz(IntencaoAcademia pedido) async {
    final destino = Navigator.of(context);
    if (pedido.acao == 'treino') {
      final sessao = criarSessaoAcademia(foco: pedido.foco);
      if (sessao == null) {
        return const AcaoApp(
          ok: false,
          mensagem: 'Não consegui montar o treino.',
          mensagemFalada: 'Não consegui montar o treino.',
          acao: 'academia',
        );
      }
      await AcademiaStore.salvar(sessao);
      final fala = '${fraseSessaoAcademia(sessao)} '
          '${descreverExercicioAcademia(exercicioAtualAcademia(sessao))}';
      unawaited(destino.push(MaterialPageRoute<void>(
          builder: (_) => EstudoPage(
                iniciarEmAcademia: true,
                focoInicial: pedido.foco,
              ))));
      return AcaoApp(
        ok: true,
        mensagem: fala,
        mensagemFalada: fala,
        acao: 'academia: treino de ${nomeFocoAcademia(pedido.foco)}',
      );
    }
    if (pedido.acao == 'proximo') {
      final atual = await AcademiaStore.carregar();
      final r = proximoExercicioAcademia(atual);
      if (!r.ok) {
        return AcaoApp(
          ok: false,
          mensagem: r.mensagem,
          mensagemFalada: r.mensagem,
          acao: 'academia',
        );
      }
      if (r.sessao != null && !r.acabou) await AcademiaStore.salvar(r.sessao);
      unawaited(destino.push(MaterialPageRoute<void>(
          builder: (_) => const EstudoPage(iniciarEmAcademia: true))));
      final ex = r.exercicio;
      final fala = r.acabou ? r.mensagem : '${r.mensagem} ${descreverExercicioAcademia(ex)}';
      return AcaoApp(
        ok: true,
        mensagem: fala,
        mensagemFalada: fala,
        acao: 'academia: próximo exercício',
      );
    }
    if (pedido.acao == 'atual') {
      final sessao = await AcademiaStore.carregar();
      final ex = exercicioAtualAcademia(sessao);
      final fala = ex == null
          ? 'Nenhum treino ativo. Diga treino de peito para começar.'
          : descreverExercicioAcademia(ex);
      return AcaoApp(
        ok: ex != null,
        mensagem: fala,
        mensagemFalada: fala,
        acao: 'academia: exercício atual',
      );
    }
    if (pedido.acao == 'parar') {
      await AcademiaStore.salvar(null);
      const fala = 'Treino encerrado.';
      return const AcaoApp(
        ok: true,
        mensagem: fala,
        mensagemFalada: fala,
        acao: 'academia: treino encerrado',
      );
    }
    return const AcaoApp(
      ok: false,
      mensagem: 'Pedido de academia não reconhecido.',
      mensagemFalada: 'Pedido de academia não reconhecido.',
      acao: 'academia',
    );
  }

  void _concluirLocal(
    String texto, {
    required bool ok,
    required String mensagemRecebida,
    required String acao,
    bool registrarPedido = true,
    Persona? persona,
  }) {
    unawaited(_fala.parar());
    if (registrarPedido) _registrarPedido(texto);
    _sequenciaComandos++;
    final bloqueado = _sequenciaComandos > 5;
    final mensagem = bloqueado
        ? 'Limite de cinco comandos seguidos atingido. Faça uma pergunta ou peça outra coisa para continuar.'
        : mensagemRecebida;
    conversa.adicionar(MensagemConversa(autor: 'assistant', texto: mensagem));
    composer.clear();
    unawaited(store?.limparRascunho());
    setState(() {
      enviando = false;
      erro = null;
      aviso = null;
      parcial = '';
    });
    unawaited(_falar(mensagem, persona: persona));
    unawaited(_persistir());
    // Fica no aparelho para conferir depois: o que foi pedido, a ação e o resultado.
    unawaited(_historico.registrar(
      pedido: texto,
      acao: acao,
      // No limite de comandos seguidos nada foi executado: o histórico não pode dizer que sim.
      ok: ok && !bloqueado,
      mensagem: mensagem,
      origem: widget.fromVoice ? OrigemExecucao.voz : OrigemExecucao.digitado,
    ));
    // Aprende com o resultado: falha vira lição no caderno de erros e o
    // sucesso seguinte da mesma ação marca a lição como superada.
    unawaited(AprendizadoService.registrarResultado(
        acao: acao, ok: ok && !bloqueado, mensagem: mensagem));
  }

  void _registrarPedido(String texto) {
    final ultima = conversa.mensagens.isEmpty ? null : conversa.mensagens.last;
    if (ultima == null || !ultima.doUsuario || ultima.texto != texto) {
      conversa.adicionar(MensagemConversa(autor: 'user', texto: texto));
    }
  }

  /// Pede o “sim” antes de tocar. Sem consentimento no app, nem pergunta: recusa.
  ///
  /// Antes de perguntar, a tela é lida: é a impressão dela que faz o “sim”
  /// valer para esta tela, e não para qualquer outra que apareça depois.
  Future<void> _pedirConfirmacaoTela(String texto, TocarNaTela comando) async {
    if (!await _tela.consentido()) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida: AcessibilidadeService.desligadoPeloApp,
        acao: comando.resumo,
      );
      return;
    }
    final (vista, motivo) = await _tela.lerVista();
    if (!mounted) return;
    if (vista == null) {
      _concluirLocal(
        texto,
        ok: false,
        mensagemRecebida:
            'Preciso ler a tela antes de pedir seu “sim”, e agora '
            'não consegui. $motivo',
        acao: comando.resumo,
      );
      return;
    }
    final confirmacao = ConfirmacaoDeToque(
      alvo: comando.alvo,
      impressao: vista.impressao,
      pedido: texto,
      criadaEm: DateTime.now(),
    );
    unawaited(_fala.parar());
    _registrarPedido(texto);
    conversa.adicionar(
        MensagemConversa(autor: 'assistant', texto: confirmacao.pergunta));
    composer.clear();
    unawaited(store?.limparRascunho());
    setState(() {
      _confirmacaoTela = confirmacao;
      _pedidoPendente = texto;
      enviando = false;
      erro = null;
      aviso = null;
      parcial = '';
    });
    unawaited(_falar(confirmacao.pergunta));
    unawaited(_persistir());
  }

  Future<void> _executarNaTela(
    String pedido,
    ComandoDeTela comando, {
    bool registrarPedido = true,
  }) async {
    final pendente = _confirmacaoTela;
    ResultadoTela resultado;
    if (comando is TocarNaTela && pendente != null) {
      // O “sim” foi para a tela de quando perguntei. Antes de tocar, releio e
      // confiro: prazo, mesma tela e leitura possível.
      final (vista, motivo) = await _tela.lerVista();
      final situacao = pendente.conferir(
        agora: DateTime.now(),
        impressaoAtual: vista?.impressao,
      );
      resultado = situacao == SituacaoDaConfirmacao.podeExecutar
          ? await _tela.executar(comando)
          : ResultadoTela(
              ok: false,
              acao: comando.resumo,
              telaMudou: situacao == SituacaoDaConfirmacao.telaMudou,
              mensagem: motivoDaRecusa(situacao,
                  alvo: comando.alvo, leitura: vista == null ? motivo : ''),
            );
    } else {
      resultado = await _tela.executar(comando);
    }
    if (!mounted) return;
    setState(() {
      _confirmacaoTela = null;
      _pedidoPendente = '';
    });
    _concluirLocal(
      pedido,
      ok: resultado.ok,
      mensagemRecebida: resultado.mensagem,
      acao: resultado.acao,
      registrarPedido: registrarPedido,
    );
  }

  void _cancelarToque() {
    final pendente = _confirmacaoTela;
    final pedido = _pedidoPendente;
    _confirmacaoTela = null;
    _pedidoPendente = '';
    if (pendente == null) return;
    const mensagem = 'Cancelado. Nada foi tocado na tela.';
    conversa
        .adicionar(const MensagemConversa(autor: 'assistant', texto: mensagem));
    if (mounted) setState(() {});
    unawaited(_falar(mensagem));
    unawaited(_persistir());
    unawaited(_historico.registrar(
      pedido: pedido.isEmpty ? 'cancelar o toque' : pedido,
      acao: 'cancelar o toque em "${pendente.alvo}"',
      ok: false,
      mensagem: mensagem,
      origem: widget.fromVoice ? OrigemExecucao.voz : OrigemExecucao.digitado,
    ));
  }

  /// Interrompe a geração mantendo o que já apareceu: cancelar a assinatura fecha a conexão.
  void _parar() {
    final assinatura = _assinatura;
    if (assinatura == null) return;
    _assinatura = null;
    unawaited(assinatura.cancel());
    _buffer?.concluir();
    // O que já estava na fila morre junto com a geração interrompida.
    _falasEmFluxo = FalasEmFluxo();
    _falouEmFluxo = false;
    _geracaoFala++;
    if (!mounted) return;
    final recebido = parcial;
    unawaited(_fala.parar());
    HumorNucleoControle.definirPensando(false);
    setState(() {
      enviando = false;
      if (recebido.trim().isNotEmpty) {
        conversa.adicionar(MensagemConversa(
          autor: 'assistant',
          texto: recebido,
          fichas: _contextoPessoaAtual.nomes,
          contextoPessoas: _contextoPessoaAtual.bloco,
        ));
      }
      _contextoPessoaAtual = const ContextoPessoasConversa.nenhum();
      parcial = '';
      aviso = recebido.trim().isEmpty
          ? 'Geração interrompida.'
          : 'Geração interrompida; o texto recebido foi mantido.';
    });
    unawaited(_persistir());
  }

  /// Refaz a última resposta: remove a resposta anterior e reenvia a mesma pergunta.
  Future<void> _regenerar() async {
    if (enviando || conversa.mensagens.isEmpty) return;
    if (!conversa.mensagens.last.doUsuario) {
      conversa.mensagens.removeLast();
    }
    if (conversa.mensagens.isEmpty || !conversa.mensagens.last.doUsuario) {
      return;
    }
    composer.text = conversa.mensagens.last.texto;
    await _enviar();
  }

  Future<void> _falar(String texto,
      {bool avisar = false, Persona? persona}) async {
    if (!vozAtiva || !mounted) return;
    HumorNucleoControle.iniciarFala();
    avatarIniciarFala(texto);
    try {
      final falou = await _fala.falar(texto, persona: persona);
      if (!falou && avisar && mounted) {
        final motivo = _fala.ultimoErro;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(motivo == null
                ? 'A voz do aparelho não está disponível. Instale ou atualize '
                    'a síntese de voz do Android.'
                : '$motivo A voz do aparelho também não respondeu.')));
      }
    } finally {
      HumorNucleoControle.terminarFala();
      avatarPararFala();
    }
  }

  /// Fala o que já está pronto, sem esperar a resposta inteira.
  void _falarEmFluxo(String parcial) {
    if (!vozAtiva) return;
    for (final frase in _falasEmFluxo.acrescentar(parcial)) {
      _enfileirarFala(frase);
    }
  }

  /// Fecha a resposta: o resto entra na fila e, se nada falou ainda, a resposta
  /// inteira é lida de uma vez (resposta curta sem pontuação, por exemplo).
  void _encerrarFalaEmFluxo(String texto) {
    if (!vozAtiva) return;
    for (final frase in _falasEmFluxo.acrescentar(texto, finalizar: true)) {
      _enfileirarFala(frase);
    }
    if (!_falouEmFluxo) _enfileirarFala(texto);
  }

  /// Coloca a frase na fila: a voz de resposta é uma de cada vez.
  ///
  /// A primeira frase tem prazo curto (a nuvem não pode segurar a resposta) e
  /// as seguintes já são geradas enquanto a atual toca: o áudio não fica atrás
  /// do texto na tela.
  void _enfileirarFala(String frase) {
    if (frase.trim().isEmpty) return;
    _falouEmFluxo = true;
    _fala.preparar(frase);
    final geracao = _geracaoFala;
    _filaFala = _filaFala.then((_) async {
      if (!mounted || !vozAtiva || geracao != _geracaoFala) return;
      await _falarFrase(frase);
    });
  }

  /// Fala uma frase do fluxo sem cortar a anterior: a voz externa espera o
  /// MP3 terminar e a local entra na fila do sintetizador.
  Future<void> _falarFrase(String texto) async {
    if (!vozAtiva || !mounted) return;
    HumorNucleoControle.iniciarFala();
    avatarIniciarFala(texto);
    try {
      // O prazo é o do FalaJarvis (configurável, 6 s por padrão): antes a
      // primeira frase tinha 2,5 s e caía para a voz do aparelho quase sempre.
      await _fala.falarEmFluxo(texto);
    } finally {
      HumorNucleoControle.terminarFala();
      avatarPararFala();
    }
  }

  String _textoCompletoDaMensagem(MensagemConversa mensagem) {
    final comWeb = mensagem.fontesWeb.isEmpty
        ? mensagem.texto
        : textoComFontes(mensagem.texto, mensagem.fontesWeb);
    return mensagem.citacoesDocumentos.isEmpty
        ? comWeb
        : textoComCitacoes(comWeb, mensagem.citacoesDocumentos);
  }

  Future<void> _abrirFonteWeb(FonteWeb fonte) async {
    final abriu = await SistemaAndroid.abrirUrl(fonte.url);
    if (!mounted) return;
    if (!abriu) {
      setState(() => aviso = 'Não foi possível abrir o link: ${fonte.url}');
    }
  }

  Future<void> _copiar(String texto) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Resposta copiada.')));
  }

  Future<void> _compartilhar() async {
    final texto = conversa.mensagens
        .map((m) =>
            '${m.doUsuario ? 'Você' : nomeDoAssistente()}: ${_textoCompletoDaMensagem(m)}')
        .join('\n\n');
    if (texto.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Ainda não há conversa para compartilhar.')));
      return;
    }
    final enviado = await SistemaAndroid.compartilhar(texto);
    if (!mounted) return;
    if (!enviado) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Compartilhar não está disponível nesta plataforma.')),
      );
    }
  }

  Future<void> _abrirHistorico() async {
    final atual = store;
    if (atual == null) return;
    await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => HistoricoPage(store: atual)));
    if (!mounted) return;
    // Abrir outra conversa no histórico troca o chat desta sessão; esta tela
    // passa a mostrar a escolhida em vez de uma cópia velha.
    final id = ConversaStore.conversaAberta?.id;
    final salva = id == null ? null : atual.buscar(id);
    if (salva != null) conversa = salva;
    setState(() {});
    await _persistir();
  }

  /// Trata a fala do usuário na sequência do ULTRON.
  ///
  /// Devolve `true` quando a frase foi consumida (não segue para IA nem apps).
  /// No modo JARVIS, o nome dele é conversa normal. No modo ULTRON, cada
  /// chamado só por “JARVIS” abre mais terminais até recuperar o controle.
  Future<bool> _tratarFalaUltron(String texto) async {
    if (_reparoUltronAberto) return false;
    final ehUltron = PersonaAtual.atual == Persona.ultron;
    _sequenciaUltron.sincronizarModo(ultron: ehUltron);
    // Durante os primeiros chamados os terminais continuam abertos e a próxima
    // menção ainda precisa contar; só o terceiro fecha a sequência.
    if (_sequenciaUltron.fase == FaseUltron.irritado) return false;
    final evento = _sequenciaUltron.aoOuvir(texto);
    if (evento == EventoUltron.nenhum) return false;
    // A recuperação pelo nome JARVIS só vale no modo ULTRON. No modo JARVIS,
    // o nome dele continua sendo o do próprio assistente.
    if (ehUltron &&
        evento != EventoUltron.irritado &&
        evento != EventoUltron.irritar) {
      return false;
    }
    if (!ehUltron &&
        (evento == EventoUltron.irritado || evento == EventoUltron.irritar)) {
      return false;
    }
    _sequenciaComandos = 0;
    switch (evento) {
      case EventoUltron.nenhum:
        return false;
      case EventoUltron.glitch:
        _nivelGlitch = _sequenciaUltron.nivelGlitch;
        if (mounted) setState(() {});
        unawaited(_avisarIlhaGlitch(_nivelGlitch));
        _reiniciarTimerReparoUltron();
        if (falaSoMencionaUltron(texto)) {
          _concluirLocal(
            texto,
            ok: true,
            mensagemRecebida: frasesGlitchUltron[_nivelGlitch] ??
                'Algo está errado nos meus protocolos.',
            acao: 'glitch do ULTRON nível $_nivelGlitch',
          );
          return true;
        }
        // Frase maior com o nome dele conta a menção, mas segue o curso normal.
        return false;
      case EventoUltron.ativar:
        _timerReparoUltron?.cancel();
        _timerReparoUltron = null;
        _nivelGlitch = 3;
        if (mounted) setState(() {});
        unawaited(_avisarIlhaGlitch(3));
        composer.clear();
        unawaited(store?.limparRascunho());
        await _ativarUltronPelaVoz();
        return true;
      case EventoUltron.reparar:
        unawaited(_iniciarReparoUltron());
        return true;
      case EventoUltron.irritado:
        final mencoes = _sequenciaUltron.mencoesJarvis;
        _mostrarRecuperacaoUltron(mencoes);
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida:
              frasesIrritacaoJarvis[mencoes] ?? frasesIrritacaoJarvis[2]!,
          acao: 'ULTRON se irritou com o nome JARVIS',
          persona: Persona.ultron,
        );
        return true;
      case EventoUltron.irritar:
        unawaited(_iniciarIrritacaoUltron());
        _concluirLocal(
          texto,
          ok: true,
          mensagemRecebida: frasesIrritacaoJarvis[3]!,
          acao: 'pequenos terminais do JARVIS contra a irritação do ULTRON',
          persona: Persona.ultron,
        );
        return true;
    }
  }

  /// Cada menção nova ao ULTRON cancela a contagem anterior e recomeça os 12 s
  /// até o reparo.
  void _reiniciarTimerReparoUltron() {
    _timerReparoUltron?.cancel();
    _timerReparoUltron =
        Timer(const Duration(seconds: segundosParaReparoUltron), () {
      if (_sequenciaUltron.aoExpirar() == EventoUltron.reparar) {
        unawaited(_iniciarReparoUltron());
      }
    });
  }

  /// Abre a cena de ativação do ULTRON (a mesma da gaveta) e, ao terminar,
  /// aplica a persona, religa a palavra de ativação e apaga os glitches.
  Future<void> _ativarUltronPelaVoz() async {
    if (!mounted) return;
    final personaAntes = PersonaAtual.atual;
    final gravou = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => const AtivacaoUltronPage()));
    if (!mounted) return;
    _sequenciaUltron.concluirAtivacao();
    if (PersonaAtual.atual != personaAntes) {
      unawaited(jarvisKwsController.aplicarHotword());
    }
    setState(() {
      _nivelGlitch = 0;
    });
    unawaited(_avisarIlhaGlitch(0));
    if (gravou == false) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('ULTRON ativo nesta sessão, mas o aparelho não gravou '
            'a escolha: ao reabrir, ele volta ao JARVIS.'),
      ));
    }
  }

  /// O JARVIS retoma o controle: abre o terminal, arruma os glitches e a
  /// invasão e devolve tudo ao normal quando as linhas terminam.
  Future<void> _iniciarReparoUltron() async {
    _timerReparoUltron?.cancel();
    _timerReparoUltron = null;
    if (_reparoUltronAberto || !mounted) return;
    final nivel =
        _nivelGlitch > 0 ? _nivelGlitch : _sequenciaUltron.nivelGlitch;
    setState(() {
      _reparoUltronAberto = true;
      _msReparoUltron = 0;
      if (nivel > 0) _nivelGlitch = nivel;
    });
    ultronGlitch.iniciarReparo(_nivelGlitch);
    unawaited(_avisarIlhaReparo(ativo: true, nivel: _nivelGlitch));
    _tiqueReparoUltron?.cancel();
    _tiqueReparoUltron = Timer.periodic(const Duration(milliseconds: 80), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _msReparoUltron += 80);
      if (_msReparoUltron >= duracaoReparoUltronMs) {
        t.cancel();
        _concluirReparoUltron();
      }
    });
  }

  void _concluirReparoUltron() {
    _tiqueReparoUltron?.cancel();
    _tiqueReparoUltron = null;
    _timerReparoUltron?.cancel();
    _timerReparoUltron = null;
    _sequenciaUltron.concluirReparo();
    if (!mounted) return;
    setState(() {
      _reparoUltronAberto = false;
      _msReparoUltron = 0;
      _nivelGlitch = 0;
    });
    ultronGlitch.concluirReparo();
    unawaited(_avisarIlhaReparo(ativo: false, nivel: 0));
    unawaited(_avisarIlhaGlitch(0));
  }

  /// Primeiro e segundo chamados pelo nome JARVIS no modo ULTRON: abrem mais
  /// terminais e ficam na tela até o chamado seguinte.
  void _mostrarRecuperacaoUltron(int mencoes) {
    if (!mounted) return;
    setState(() {
      _irritacaoAberta = true;
      _msIrritacao = 0;
    });
    ultronGlitch.mostrarRecuperacao(mencoes);
  }

  /// Terceiro chamado: completa os terminais, roda a recuperação e devolve o
  /// controle ao JARVIS quando a animação termina.
  Future<void> _iniciarIrritacaoUltron() async {
    // Sem a tela montada a irritação não pode ficar ligada para sempre.
    if (!mounted) return;
    setState(() {
      _irritacaoAberta = true;
      _msIrritacao = 0;
    });
    ultronGlitch.iniciarIrritacao();
    _tiqueIrritacao?.cancel();
    _tiqueIrritacao = Timer.periodic(const Duration(milliseconds: 80), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _msIrritacao += 80);
      if (_msIrritacao >= duracaoIrritacaoJarvisMs) {
        t.cancel();
        unawaited(_concluirIrritacaoUltron());
      }
    });
  }

  Future<void> _aplicarVoltaJarvis() async {
    try {
      await PersonaAtual.definir(Persona.jarvis);
    } catch (_) {
      // A persona da sessão já mudou; a gravação pode falhar sem travar a volta.
    }
    try {
      await jarvisKwsController.aplicarHotword();
    } catch (_) {
      // Sem serviço de ativação, o tema e a voz já voltaram.
    }
  }

  Future<void> _concluirIrritacaoUltron() async {
    _tiqueIrritacao?.cancel();
    _tiqueIrritacao = null;
    final recuperou =
        _sequenciaUltron.mencoesJarvis >= mencoesJarvisParaIrritar ||
            _sequenciaUltron.fase == FaseUltron.irritado;
    _sequenciaUltron.concluirIrritacao();
    // O estado global precisa fechar mesmo se a tela já saiu.
    ultronGlitch.concluirIrritacao();
    _irritacaoAberta = false;
    _msIrritacao = 0;
    if (mounted) setState(() {});
    unawaited(_avisarIlhaGlitch(0));
    if (!recuperou) return;
    await _aplicarVoltaJarvis();
    if (!mounted) return;
    _concluirLocal(
      'JARVIS',
      ok: true,
      mensagemRecebida: textoRecuperacaoJarvis,
      acao: 'JARVIS recuperou o controle',
      persona: Persona.jarvis,
      registrarPedido: false,
    );
  }

  Future<void> _avisarIlhaGlitch(int nivel) async {
    // O app inteiro (fora da conversa) também recebe o nível dos glitches.
    ultronGlitch.definirNivel(nivel);
    try {
      await IlhaControle.glitch(nivel);
    } catch (_) {
      // Sem ilha nativa a cena no app continua valendo.
    }
    try {
      await NucleoControle.glitch(nivel);
    } catch (_) {
      // Sem núcleo flutuante nativo os glitches do app continuam valendo.
    }
  }

  Future<void> _avisarIlhaReparo({required bool ativo, int nivel = 0}) async {
    try {
      await IlhaControle.reparo(ativo: ativo, nivel: nivel);
    } catch (_) {
      // Sem ilha nativa o terminal no app continua valendo.
    }
    try {
      await NucleoControle.reparo(ativo: ativo, nivel: nivel);
    } catch (_) {
      // Sem núcleo flutuante nativo o terminal no app continua valendo.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rota = ModalRoute.of(context);
    if (rota != null) {
      ultronGlitch.observador.subscribe(this, rota);
      ultronGlitch.definirLocalVisivel(rota.isCurrent);
    }
  }

  @override
  void didPushNext() => ultronGlitch.definirLocalVisivel(false);

  @override
  void didPopNext() => ultronGlitch.definirLocalVisivel(true);

  @override
  void didPop() => ultronGlitch.definirLocalVisivel(false);

  @override
  void dispose() {
    ultronGlitch.observador.unsubscribe(this);
    ultronGlitch.definirLocalVisivel(false);
    // Saiu da conversa com glitches no ar: o JARVIS repara no app inteiro.
    if (_nivelGlitch > 0 || _reparoUltronAberto) {
      final nivel = _nivelGlitch > 0 ? _nivelGlitch : 2;
      ultronGlitch.iniciarReparo(nivel);
      unawaited(_avisarIlhaReparo(ativo: true, nivel: nivel));
    }
    _timerReparoUltron?.cancel();
    _tiqueReparoUltron?.cancel();
    _tiqueIrritacao?.cancel();
    final recuperarSemTela = _irritacaoAberta &&
        _sequenciaUltron.mencoesJarvis >= mencoesJarvisParaIrritar;
    if (recuperarSemTela) unawaited(_aplicarVoltaJarvis());
    if (_irritacaoAberta) {
      _sequenciaUltron.concluirIrritacao();
      ultronGlitch.concluirIrritacao();
      _irritacaoAberta = false;
      _msIrritacao = 0;
    }
    HumorNucleoControle.esquecerConversa();
    unawaited(_calarSub?.cancel() ?? Future<void>.value());
    unawaited(_assinatura?.cancel() ?? Future<void>.value());
    unawaited(_fala.parar());
    composer.dispose();
    service.close();
    if (widget.analisadorVisao == null) _visao.fechar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: widget.embutida
          ? null
          : AppBar(
        title:
            Text(conversa.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: vozAtiva ? 'Silenciar respostas' : 'Falar respostas',
            onPressed: () {
              setState(() => vozAtiva = !vozAtiva);
              if (!vozAtiva) unawaited(_fala.parar());
            },
            icon: Icon(
                vozAtiva ? Icons.volume_up_rounded : Icons.volume_off_rounded),
          ),
          IconButton(
            tooltip: 'Compartilhar conversa',
            onPressed: _compartilhar,
            icon: const Icon(Icons.share_rounded),
          ),
          IconButton(
            tooltip: 'Histórico de conversas',
            onPressed: store == null ? null : _abrirHistorico,
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            tooltip: 'Modo voz em tela cheia',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                  builder: (_) =>
                      VozTelaCheiaPage(controller: jarvisKwsController)),
            ),
            icon: const Icon(Icons.fullscreen_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (widget.initialCommand.trim().isNotEmpty)
                      _origem(colors),
                    if (provedorNome != null &&
                        (parcial.isNotEmpty ||
                            conversa.mensagens.any((m) => !m.doUsuario)))
                      Text('Resposta via $provedorNome',
                          style: const TextStyle(
                              color: Color(0xFF55DFFF), fontSize: 10)),
                    if (conversa.mensagens.isEmpty &&
                        !enviando &&
                        erro == null &&
                        parcial.isEmpty)
                      _vazio(colors),
                    for (final mensagem in conversa.mensagens)
                      _bolha(mensagem, colors),
                    if (enviando && parcial.isNotEmpty)
                      _bolha(
                          const MensagemConversa(autor: 'assistant', texto: ''),
                          colors,
                          textoEmCurso: parcial),
                    if (_pendenteAcao != null) ...[
                      Container(
                        key: const ValueKey('aprovacao-pendente'),
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: const Color(0xFF55DFFF).withValues(alpha: .08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: const Color(0xFF55DFFF)
                                  .withValues(alpha: .35)),
                        ),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Aguardando sua confirmação',
                                  style: TextStyle(
                                      color: Color(0xFF55DFFF),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 5),
                              Text(_pendenteAcao!.descricao,
                                  key: const ValueKey('aprovacao-descricao'),
                                  style: const TextStyle(
                                      fontSize: 11.5, height: 1.45)),
                              const SizedBox(height: 4),
                              const Text(
                                'Nada é salvo nem enviado antes do seu “sim”. '
                                'Diga “sim”, “não” ou “cancelar”.',
                                style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 10,
                                    height: 1.4),
                              ),
                              const SizedBox(height: 8),
                              Row(children: [
                                FilledButton(
                                  key:
                                      const ValueKey('confirmar-acao-pendente'),
                                  onPressed: () => unawaited(_executarPendencia(
                                      'sim',
                                      registrarPedido: false)),
                                  child: const Text('Confirmar'),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  key: const ValueKey('cancelar-acao-pendente'),
                                  onPressed: () => unawaited(_cancelarPendencia(
                                      'cancelar',
                                      registrarPedido: false)),
                                  child: const Text('Cancelar'),
                                ),
                              ]),
                            ]),
                      ),
                    ],
                    if (_telaPendente != null) ...[
                      Container(
                        key: const ValueKey('confirmacao-toque-tela'),
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFC66D).withValues(alpha: .08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: const Color(0xFFFFC66D)
                                  .withValues(alpha: .35)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                'Tocar em "${_telaPendente!.alvo}" na tela atual?',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(
                              'Nada é tocado antes do seu “sim”, e ele vale por 90 '
                              'segundos nesta tela: se ela mudar, eu não toco. Diga '
                              '“cancelar” para desistir.',
                              style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 10,
                                  height: 1.4),
                            ),
                            if (_confirmacaoTela != null &&
                                riscoDaAcao(_confirmacaoTela!.alvo)
                                    .isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                riscoDaAcao(_confirmacaoTela!.alvo),
                                key: const ValueKey('aviso-toque-arriscado'),
                                style: const TextStyle(
                                    color: Color(0xFFFFB86B),
                                    fontSize: 10,
                                    height: 1.4),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Row(children: [
                              FilledButton(
                                key: const ValueKey('confirmar-toque-tela'),
                                onPressed: () => unawaited(_executarNaTela(
                                    _pedidoPendente, _telaPendente!,
                                    registrarPedido: false)),
                                child: const Text('Tocar'),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                key: const ValueKey('cancelar-toque-tela'),
                                onPressed: _cancelarToque,
                                child: const Text('Cancelar'),
                              ),
                            ]),
                          ],
                        ),
                      ),
                    ],
                    if (_telaPendente == null &&
                        _pendenteAcao == null &&
                        !enviando &&
                        conversa.mensagens.isNotEmpty &&
                        !conversa.mensagens.last.doUsuario)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _regenerar,
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Regenerar resposta',
                              style: TextStyle(fontSize: 11)),
                        ),
                      ),
                    if (enviando)
                      Padding(
                        padding: EdgeInsets.all(16),
                        child: Row(children: [
                          SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                          SizedBox(width: 10),
                          Text('${nomeDoAssistente()} está processando…',
                              style: TextStyle(fontSize: 11)),
                        ]),
                      ),
                    if (aviso != null) ...[
                      const SizedBox(height: 10),
                      Text(aviso!,
                          style: const TextStyle(
                              color: Color(0xFFFFC66D),
                              fontSize: 11,
                              height: 1.4)),
                    ],
                    if (erro != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: colors.errorContainer.withValues(alpha: .18),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                              color: colors.error.withValues(alpha: .35)),
                        ),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Icon(Icons.cloud_off_rounded,
                                    color: colors.error, size: 18),
                                const SizedBox(width: 8),
                                Text('Não foi possível responder',
                                    style: TextStyle(
                                        color: colors.error,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700)),
                              ]),
                              const SizedBox(height: 6),
                              Text(erro!,
                                  style: const TextStyle(
                                      fontSize: 11.5, height: 1.45)),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: enviando ? null : () => _enviar(),
                                  icon: const Icon(Icons.refresh_rounded,
                                      size: 17),
                                  label: const Text('Tentar de novo'),
                                ),
                              ),
                            ]),
                      ),
                    ],
                  ],
                ),
              ),
              if (_circuitoPronto != null) _cartaoCircuito(),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Row(
                    children: [
                      IconButton(
                        key: const ValueKey('anexar-no-chat'),
                        tooltip: 'Anexar arquivo ou foto',
                        onPressed: enviando ? null : _abrirMenuDeAnexo,
                        icon: const Icon(Icons.attach_file_rounded),
                      ),
                      IconButton(
                        key: const ValueKey(
                            'microfone-no-chat reconhecer-voz-no-chat falar-no-chat '
                            'ouvir-no-chat voz-no-chat stt-no-chat speech-no-chat'),
                        tooltip: rotuloBotaoReconhecimentoVoz,
                        onPressed: enviando ? null : _iniciarReconhecimentoVoz,
                        icon: Icon(_ouvindoVoz
                            ? Icons.mic_rounded
                            : Icons.mic_none_rounded),
                      ),
                      Expanded(
                        child: TextField(
                          controller: composer,
                          minLines: 1,
                          maxLines: 4,
                          enabled: !enviando,
                          onChanged: (valor) =>
                              unawaited(store?.salvarRascunho(valor)),
                          decoration: InputDecoration(
                            hintText: 'Digite uma mensagem…',
                            filled: true,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none),
                          ),
                          onSubmitted: (_) => _enviar(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (enviando)
                        IconButton.filledTonal(
                          tooltip: 'Parar geração',
                          onPressed: _parar,
                          icon: const Icon(Icons.stop_rounded),
                        )
                      else
                        IconButton.filled(
                          tooltip: 'Enviar mensagem',
                          onPressed: () => _enviar(),
                          icon: const Icon(Icons.send_rounded),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_nivelGlitch > 0 || _reparoUltronAberto || _irritacaoAberta)
            Positioned.fill(
              child: CenaUltronOverlay(
                nivel: _nivelGlitch > 0 ? _nivelGlitch : 2,
                reparando: _reparoUltronAberto,
                msReparo: _msReparoUltron,
                irritando: _irritacaoAberta,
                msIrritacao: _msIrritacao,
                mencoesJarvis: _sequenciaUltron.mencoesJarvis,
              ),
            ),
        ],
      ),
    );
  }

  /// Cartão do circuito montado: título, estado da simulação e o atalho para o
  /// simulador. Fica acima do campo de texto e some quando outra resposta chega.
  Widget _cartaoCircuito() {
    final circuito = _circuitoPronto!;
    final simulado = circuito.simular();
    return Container(
      key: const ValueKey('conversa-circuito-pronto'),
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cyan.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cyan.withValues(alpha: .28)),
      ),
      child: Row(children: [
        Icon(Icons.science_outlined, color: cyan, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Circuito: $_circuitoTitulo',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            Text(
                '${circuito.elementos.length} trechos · '
                '${simulado.calculado ? 'simulação fechada' : 'simulação falhou'}',
                style: TextStyle(color: muted, fontSize: 10)),
          ]),
        ),
        TextButton(
          key: const ValueKey('conversa-abrir-simulador'),
          onPressed: _abrirCircuito,
          child: const Text('Abrir no simulador'),
        ),
      ]),
    );
  }

  Widget _origem(ColorScheme colors) => Container(
        padding: const EdgeInsets.all(13),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: .35),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.graphic_eq_rounded, color: Color(0xFF55DFFF)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      widget.fromVoice
                          ? 'Comando capturado por voz'
                          : 'Comando digitado',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 12)),
                  const SizedBox(height: 5),
                  Text(widget.initialCommand,
                      style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 5),
                  Text(
                      widget.fromVoice
                          ? 'Reconhecimento de fala no dispositivo · pt-BR'
                          : 'Enviado pelo campo de conversa',
                      style: const TextStyle(color: Colors.grey, fontSize: 10)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _vazio(ColorScheme colors) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Column(
          children: [
            Icon(Icons.forum_outlined, color: Color(0xFF55DFFF), size: 28),
            SizedBox(height: 9),
            Text('A conversa começa com o comando acima.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            SizedBox(height: 5),
            Text(
                'A resposta aparece aos poucos; você pode interromper a geração a qualquer momento.',
                textAlign: TextAlign.center,
                style:
                    TextStyle(color: Colors.grey, fontSize: 11, height: 1.4)),
          ],
        ),
      );

  Widget _bolha(MensagemConversa mensagem, ColorScheme colors,
      {String? textoEmCurso}) {
    final texto = textoEmCurso ?? mensagem.texto;
    final showFontes = mensagem.fontes.isNotEmpty;
    return Align(
      alignment:
          mensagem.doUsuario ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        margin: const EdgeInsets.only(top: 9),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: mensagem.doUsuario
              ? const Color(0xFF123047)
              : colors.surfaceContainerHighest.withValues(alpha: .5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(texto, style: const TextStyle(fontSize: 13, height: 1.45)),
            if (mensagem.contextoPessoas.isNotEmpty) ...[
              const SizedBox(height: 6),
              Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: Material(
                  color: Colors.transparent,
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(top: 2),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    iconColor: const Color(0xFF55DFFF),
                    collapsedIconColor: const Color(0xFF55DFFF),
                    title: Text(
                      mensagem.fichas.isEmpty
                          ? 'Fichas: nenhuma correspondência'
                          : mensagem.fichas.length == 1
                              ? 'Ficha usada: ${mensagem.fichas.single}'
                              : 'Fichas citadas: ${mensagem.fichas.join(', ')}',
                      style: const TextStyle(
                          color: Color(0xFF55DFFF), fontSize: 10),
                    ),
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: SelectableText(
                          mensagem.contextoPessoas,
                          style: const TextStyle(fontSize: 10.5, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (showFontes) ...[
              const SizedBox(height: 6),
              Text('O que lembrei: ${mensagem.fontes.join(', ')}',
                  style:
                      const TextStyle(color: Color(0xFF55DFFF), fontSize: 10)),
            ],
            if (mensagem.fontesWeb.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Fontes usadas:',
                  style: TextStyle(
                      color: Color(0xFF55DFFF),
                      fontSize: 10,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              for (var i = 0; i < mensagem.fontesWeb.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: InkWell(
                    key: ValueKey('fonte-web-${mensagem.fontesWeb[i].url}'),
                    onTap: () => _abrirFonteWeb(mensagem.fontesWeb[i]),
                    child: Text(
                      '[${i + 1}] ${mensagem.fontesWeb[i].titulo}\n'
                      '${mensagem.fontesWeb[i].url}',
                      style: const TextStyle(
                        color: Color(0xFF55DFFF),
                        fontSize: 10,
                        height: 1.3,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
            ],
            if (mensagem.citacoesDocumentos.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Documentos usados:',
                  style: TextStyle(
                      color: Color(0xFF55DFFF),
                      fontSize: 10,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              for (final citacao in mensagem.citacoesDocumentos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: InkWell(
                    key: ValueKey(
                        'citacao-documento-${citacao.documentoId}-${citacao.trechoNumero}'),
                    onTap: () => _abrirCitacaoDocumento(citacao),
                    child: Text(
                      '[${citacao.indiceDocumento}] ${citacao.documentoNome} · '
                      '${citacao.rotulo}',
                      style: const TextStyle(
                        color: Color(0xFF55DFFF),
                        fontSize: 10,
                        height: 1.3,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
            ],
            if (mensagem.habilidades.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Habilidades usadas: ${mensagem.habilidades.join(', ')}',
                  style:
                      const TextStyle(color: Color(0xFF55DFFF), fontSize: 10)),
            ],
            if (!mensagem.doUsuario && textoEmCurso == null) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: 'Ouvir resposta',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _falar(texto, avisar: true),
                      icon: const Icon(Icons.volume_up_rounded, size: 16),
                    ),
                    IconButton(
                      tooltip: 'Copiar resposta',
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          _copiar(_textoCompletoDaMensagem(mensagem)),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                    ),
                  ],
                ),
              ),
            ],
            if (textoEmCurso != null) ...[
              const SizedBox(height: 6),
              const Text('recebendo…',
                  style: TextStyle(color: Colors.grey, fontSize: 9)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Ação preparada que espera confirmação explícita na conversa.
class _AcaoPendenteAgenda {
  _AcaoPendenteAgenda({
    required this.tipo,
    required this.descricao,
    required this.executar,
  });

  /// `compromisso`, `e-mail` ou `google`.
  final String tipo;

  /// Resumo mostrado antes de confirmar.
  final String descricao;

  /// Só roda depois do “sim” ou do toque em Confirmar.
  final Future<({bool ok, String mensagem})> Function() executar;
}
