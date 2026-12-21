import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/acessibilidade.dart';
import '../core/circuito.dart';
import '../core/circuito_em_uso.dart';
import '../core/circuito_no_chat.dart';
import '../core/clima.dart';
import '../core/confirmacao_tela.dart';
import '../core/edicao_circuito.dart';
import '../core/conversa.dart';
import '../core/especialidades.dart';
import '../core/identidade_do_assistente.dart';
import '../core/estado_voz.dart';
import '../core/fala_em_fluxo.dart';
import '../core/habilidades.dart';
import '../core/historico_voz.dart';
import '../core/hora_data.dart';
import '../core/memoria_busca.dart';
import '../core/mapa_voz.dart';
import '../core/palco.dart';
import '../core/pedido_abrir.dart';
import '../core/pesquisa_web.dart';
import '../core/persona.dart';
import '../core/personalidade.dart';
import '../core/pessoas.dart';
import '../core/sequencia_ultron.dart';
import '../core/stream_buffer.dart';
import '../core/tela_assistida.dart';
import '../nucleo/humor_nucleo.dart';
import '../nucleo/nucleo_controle.dart';
import '../ui_common.dart';
import 'abrir_app.dart';
import 'ativacao_ultron_page.dart';
import 'autopilot_store.dart';
import 'apelido.dart';
import 'aparelho_service.dart';
import 'abrir_tela.dart';
import 'acessibilidade_service.dart';
import 'circuito_page.dart';
import 'clima_service.dart';
import 'comandos_android_service.dart';
import 'localizacao_service.dart';
import 'conversa_store.dart';
import 'persona_store.dart';
import 'executor_app.dart';
import 'fala_jarvis.dart';
import 'habilidades_service.dart';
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
import 'provider_service.dart';
import 'sistema_android.dart';
import 'ultron_cena.dart';
import 'tarefas_da_voz.dart';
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
      this.tarefas,
      this.pesquisa});

  final String initialCommand;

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

  /// Tarefas do aparelho pedidas por voz (música, mensagem, ligação, núcleo);
  /// nulo usa a ponte Android real. Injetável para teste.
  final TarefasDaVoz? tarefas;

  /// Pesquisa na internet; nulo usa a busca real (Bing RSS + leitura das
  /// páginas + provedor configurado). Injetável para teste.
  final PesquisaWebService? pesquisa;

  @override
  State<VoiceConversationPage> createState() => _VoiceConversationPageState();
}

class _VoiceConversationPageState extends State<VoiceConversationPage>
    with RouteAware {
  late final ProviderService service =
      ProviderService(secrets: PlatformSecretStore());
  final ExecutorComandosAndroid _comandos = ExecutorComandosAndroid();
  late final AcessibilidadeService _tela =
      widget.tela ?? AcessibilidadeService();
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
  TocarNaTela? get _telaPendente => _confirmacaoTela == null
      ? null
      : TocarNaTela(_confirmacaoTela!.alvo);

  /// Circuito montado ou editado nesta conversa, à espera do atalho do
  /// simulador.
  Circuito? _circuitoPronto;

  /// Título curto do circuito do cartão.
  String _circuitoTitulo = '';
  String _pedidoPendente = '';
  late final HistoricoVozGateway _historico =
      widget.historico ?? HistoricoVozService();
  int _sequenciaComandos = 0;
  late final TextEditingController composer =
      TextEditingController(text: widget.initialCommand);
  late Conversa conversa;

  ConversaStore? store;
  MemoriaStore? memoria;
  PessoasStore? pessoas;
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
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _enviarInicialSeConfigurado());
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

  Future<void> _enviarInicialSeConfigurado() async {
    if (enviouInicial || !mounted) return;
    enviouInicial = true;
    if (widget.initialCommand.trim().isEmpty) return;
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
    // Tela do próprio JARVIS: “abre o modo visão”, “exibe o modo palco”,
    // “abre a memória”, “mostra as pessoas”. Vem antes de abrir app para o
    // Android não procurar um aplicativo chamado “visão”.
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
    // Circuito por prompt: monta e simula no aparelho, antes de gastar provedor.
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
    AiProvider? selecionado = provedor ?? provedorAtivo;
    if (selecionado == null) {
      try {
        selecionado = await service.firstConfiguredProvider();
      } catch (_) {
        if (mounted) {
          setState(() =>
              erro = 'Não foi possível acessar o cofre seguro de credenciais.');
        }
        return;
      }
    }
    if (!mounted) return;
    if (selecionado == null) {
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
    _assinatura = service
        .streamComplete(
      escolhido.id,
      montarMensagens(
        historico,
        contextoMemoria,
        pessoas: contextoPessoa.bloco,
        personalidade: estilo.prompt,
        habilidades: blocoHabilidades(habilidadesUsadas),
        especialidade: especialidade,
        contextoLocal: contextoLocal,
        memoriaSessao: memoriaSessao,
      ),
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
      final local =
          await LocalizacaoService().ultima(exigirValidade: false);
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
        mensagemRecebida: 'Preciso ler a tela antes de pedir seu “sim”, e agora '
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
    try {
      // O prazo é o do FalaJarvis (configurável, 6 s por padrão): antes a
      // primeira frase tinha 2,5 s e caía para a voz do aparelho quase sempre.
      await _fala.falarEmFluxo(texto);
    } finally {
      HumorNucleoControle.terminarFala();
    }
  }

  String _textoCompletoDaMensagem(MensagemConversa mensagem) =>
      mensagem.fontesWeb.isEmpty
          ? mensagem.texto
          : textoComFontes(mensagem.texto, mensagem.fontesWeb);

  Future<void> _abrirFonteWeb(FonteWeb fonte) async {
    final abriu = await SistemaAndroid.abrirUrl(fonte.url);
    if (!mounted) return;
    if (!abriu) {
      setState(() =>
          aviso = 'Não foi possível abrir o link: ${fonte.url}');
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
        (evento == EventoUltron.irritado ||
            evento == EventoUltron.irritar)) {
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
          mensagemRecebida: frasesIrritacaoJarvis[mencoes] ??
              frasesIrritacaoJarvis[2]!,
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
    final nivel = _nivelGlitch > 0 ? _nivelGlitch : _sequenciaUltron.nivelGlitch;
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
    final recuperou = _sequenciaUltron.mencoesJarvis >= mencoesJarvisParaIrritar ||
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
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
                if (widget.initialCommand.trim().isNotEmpty) _origem(colors),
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
                  _bolha(const MensagemConversa(autor: 'assistant', texto: ''),
                      colors,
                      textoEmCurso: parcial),
                if (_telaPendente != null) ...[
                  Container(
                    key: const ValueKey('confirmacao-toque-tela'),
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFC66D).withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color:
                              const Color(0xFFFFC66D).withValues(alpha: .35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tocar em "${_telaPendente!.alvo}" na tela atual?',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(
                          'Nada é tocado antes do seu “sim”, e ele vale por 90 '
                          'segundos nesta tela: se ela mudar, eu não toco. Diga '
                          '“cancelar” para desistir.',
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 10, height: 1.4),
                        ),
                        if (_confirmacaoTela != null &&
                            riscoDaAcao(_confirmacaoTela!.alvo).isNotEmpty) ...[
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
                          color: Color(0xFFFFC66D), fontSize: 11, height: 1.4)),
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
                              icon: const Icon(Icons.refresh_rounded, size: 17),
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
