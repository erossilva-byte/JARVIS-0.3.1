import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/acessibilidade.dart';
import '../core/anexo.dart';
import '../core/mensagem_blocos.dart';
import '../core/circuito.dart';
import '../core/circuito_em_uso.dart';
import '../core/circuito_no_chat.dart';
import '../core/clima.dart';
import '../core/confirmacao_tela.dart';
import '../core/edicao_circuito.dart';
import '../core/continuidade_resposta.dart';
import '../core/conversa.dart';
import '../core/correcao_na_conversa.dart';
import '../core/especialidades.dart';
import '../core/estado_voz.dart';
import '../core/fala_em_fluxo.dart';
import '../core/ferramentas.dart';
import '../core/habilidades.dart';
import '../core/historico_voz.dart';
import '../core/hora_data.dart';
import '../core/laco_agente.dart';
import '../core/memoria_busca.dart';
import '../core/mapa_voz.dart';
import '../core/modo_confiante.dart';
import '../core/palco.dart';
import '../core/palco_chat.dart';
import '../core/pedido_abrir.dart';
import '../core/personalidade.dart';
import '../core/persona.dart';
import '../core/humor_ultron.dart';
import '../core/pessoas.dart';
import '../core/plano_da_conversa.dart';
import '../core/plano_persistente.dart';
import '../core/sandbox_codigo.dart';
import '../core/textos_da_conversa.dart';
import '../core/troca_persona.dart';
import '../core/stream_buffer.dart';
import '../core/tela_assistida.dart';
import '../core/visao.dart';
import '../core/web_busca.dart';
import '../nucleo/humor_nucleo.dart';
import '../ui_common.dart';
import 'abrir_app.dart';
import 'agente_service.dart';
import 'anexo_service.dart';
import 'apelido.dart';
import 'bloco_conversa.dart';
import 'aparelho_service.dart';
import 'abrir_tela.dart';
import 'acessibilidade_service.dart';
import 'circuito_page.dart';
import 'clima_service.dart';
import 'comandos_android_service.dart';
import 'compositor_anexo.dart';
import 'consentimento_visao.dart';
import 'localizacao_service.dart';
import 'continuidade_resposta_store.dart';
import 'conversa_store.dart';
import 'executor_app.dart';
import 'fala_jarvis.dart';
import 'persona_service.dart';
import 'habilidades_service.dart';
import 'historico_page.dart';
import 'hotword_modo_service.dart';
import 'kws_bridge.dart';
import 'kws_controller.dart';
import 'historico_voz_service.dart';
import 'memoria_conversa_store.dart';
import 'memoria_store.dart';
import 'modo_confiante_store.dart';
import 'palco_page.dart';
import 'palco_service.dart';
import 'personalidade_store.dart';
import 'pessoas_store.dart';
import 'planos_store.dart';
import 'provider_service.dart';
import 'sandbox_codigo_service.dart';
import 'sistema_android.dart';
import 'takeover_page.dart';
import 'tarefas_da_voz.dart';
import 'visao_page.dart' as visao;
import 'visao_service.dart';
import 'voz_jarvis.dart';
import 'voz_tela_cheia_page.dart';
import 'web_busca_service.dart';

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
      this.modoConfiante});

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

  /// Interruptor do modo confiante do toque; nulo usa o armazenamento do
  /// aparelho. Injetável para teste.
  final PreferenciaModoConfiante? modoConfiante;

  @override
  State<VoiceConversationPage> createState() => _VoiceConversationPageState();
}

class _VoiceConversationPageState extends State<VoiceConversationPage> {
  late final ProviderService service =
      ProviderService(secrets: PlatformSecretStore());
  final ExecutorComandosAndroid _comandos = ExecutorComandosAndroid();
  late final AcessibilidadeService _tela =
      widget.tela ?? AcessibilidadeService();
  late final TarefasDaVoz _tarefas = widget.tarefas ??
      TarefasDaVoz(pararFala: () async {
        await _fala.parar();
        return true;
      });

  /// Modo confiante: toque de navegação em app conhecido sai sem a pergunta.
  late final PreferenciaModoConfiante _modoConfiante =
      widget.modoConfiante ?? ModoConfianteStore();
  bool _confianteLigado = false;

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

  /// Recibos das ações locais desta conversa (bloco 7A): toda ação que fecha
  /// em `_concluirLocal` deixa um recibo de sucesso, de falha ou pendente.
  final HistoricoDeRecibos _recibos = HistoricoDeRecibos();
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

  /// Fase 6: imagens anexadas à mensagem em construção. Os bytes de envio
  /// ficam só em memória e valem para a análise da vez.
  final AnexoService _anexoService = AnexoService();
  List<BlocoImagem> _anexos = const [];
  final Map<String, Uint8List> _bytesDeAnexo = {};
  bool _consentimentoVisao = false;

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
    // Apelidos ensinados no aparelho: a conversa não espera por eles, mas
    // quando chegam a Fase 2 corrige o nome dito e sugere o pedido certo.
    unawaited(_tarefas.carregarApelidos());
    unawaited(_preparar());
    unawaited(_lerConsentimentoVisao());
    // O interruptor vale para os toques desta sessão; falha de leitura mantém
    // a pergunta do “sim” como caminho.
    unawaited(() async {
      final ligado = await _modoConfiante.carregar();
      if (!mounted) return;
      _confianteLigado = ligado;
    }());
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

  Future<void> _lerConsentimentoVisao() async {
    final ligado = await ConsentimentoVisao.ler();
    if (!mounted) return;
    setState(() => _consentimentoVisao = ligado);
  }

  Future<void> _pedirConsentimentoVisao() async {
    final aceito = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Modo visão'),
        content: const Text(
            'Para analisar uma imagem anexada, o JARVIS envia a foto e a sua '
            'pergunta à visão configurada. Sem esta autorização, a imagem fica '
            'só neste aparelho e não é analisada nem enviada.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogo).pop(false),
            child: const Text('Agora não'),
          ),
          FilledButton(
            key: const ValueKey('anexo-confirmar-consentimento'),
            onPressed: () => Navigator.of(dialogo).pop(true),
            child: const Text('Autorizar'),
          ),
        ],
      ),
    );
    if (aceito != true) return;
    await ConsentimentoVisao.salvar(true);
    if (!mounted) return;
    setState(() => _consentimentoVisao = true);
  }

  /// Envia mensagem com imagens: guarda a mensagem do usuário com os blocos,
  /// pede o consentimento de visão e só então analisa a primeira imagem.
  Future<void> _enviarComAnexos(String texto, List<BlocoImagem> anexos) async {
    if (enviando) return;
    final primeiro = anexos.first;
    final bytesEnvio = _bytesDeAnexo[primeiro.idLocal];
    final legenda = texto.trim();
    final blocos = <BlocoConversa>[
      if (legenda.isNotEmpty) BlocoTexto(legenda),
      for (final anexo in anexos)
        anexo.idLocal == primeiro.idLocal && legenda.isNotEmpty
            ? BlocoImagem(
                idLocal: anexo.idLocal,
                mime: anexo.mime,
                textoAlternativo: textoAlternativoDeImagem(
                    legenda: legenda, origem: anexo.origem.name),
                origem: anexo.origem,
                legenda: legenda,
                fonte: anexo.fonte,
                licenca: anexo.licenca,
                url: anexo.url,
                caminhoMiniatura: anexo.caminhoMiniatura,
                largura: anexo.largura,
                altura: anexo.altura,
                dataMs: anexo.dataMs,
              )
            : anexo,
    ];
    unawaited(_fala.parar());
    _registrarPedido(legenda.isEmpty ? 'imagem anexada' : legenda);
    conversa.adicionar(MensagemConversa(
      autor: 'user',
      texto: legenda,
      blocos: blocos,
    ));
    composer.clear();
    unawaited(store?.limparRascunho());
    setState(() {
      enviando = true;
      erro = null;
      aviso = null;
      parcial = '';
      _anexos = const [];
    });
    final idsEnviados = anexos.map((b) => b.idLocal).toSet();
    _bytesDeAnexo.removeWhere((id, _) => idsEnviados.contains(id));
    await _persistir();

    final ligado = await ConsentimentoVisao.ler();
    if (!mounted) return;
    setState(() => _consentimentoVisao = ligado);
    if (!ligado) {
      conversa.adicionar(const MensagemConversa(
          autor: 'assistant', texto: avisoSemConsentimento));
      await _persistir();
      if (!mounted) return;
      setState(() => enviando = false);
      unawaited(_falar(avisoSemConsentimento));
      return;
    }
    if (bytesEnvio == null || bytesEnvio.isEmpty) {
      final falha = explicacaoSemAnalise(
          'A imagem desta sessão não está mais disponível para análise.');
      conversa.adicionar(
          MensagemConversa(autor: 'assistant', texto: falha));
      await _persistir();
      if (!mounted) return;
      setState(() => enviando = false);
      unawaited(_falar(falha));
      return;
    }
    try {
      final servico = VisaoService(secrets: PlatformSecretStore());
      final resposta = await servico.analisar(
        imagem: ImagemParaAnalise(
          bytes: bytesEnvio,
          mime: 'image/jpeg',
          nome: '${primeiro.idLocal}.jpg',
        ),
        pergunta: legenda.isEmpty
            ? 'Descreva com cuidado o que está visível na imagem.'
            : legenda,
      );
      if (!mounted) return;
      final textoResposta = resposta.trim().isEmpty
          ? explicacaoSemAnalise('A visão não devolveu texto para esta imagem.')
          : resposta.trim();
      conversa.adicionar(
          MensagemConversa(autor: 'assistant', texto: textoResposta));
      unawaited(_persistir());
      if (!mounted) return;
      setState(() => enviando = false);
      unawaited(_falar(textoResposta));
    } catch (e) {
      if (!mounted) return;
      final falha = explicacaoSemAnalise(e.toString());
      conversa.adicionar(MensagemConversa(autor: 'assistant', texto: falha));
      unawaited(_persistir());
      if (!mounted) return;
      setState(() => enviando = false);
      unawaited(_falar(falha));
    }
  }

  /// Insere no histórico a pergunta e até três cartões do palco (Fase 6).
  /// A tela do palco continua abrindo em seguida; falha aqui não a impede.
  Future<void> _inserirCartoesDoPalco(
      PedidoPalco pedido, String texto) async {
    if (!pedidoEntraNoChat(pedido)) return;
    try {
      final itens = await PalcoService().buscar(pedido);
      final cartoes = cartoesDoPalco(itens);
      if (cartoes.isEmpty) return;
      final frase = fraseDosCartoes(cartoes, tipo: pedido.tipo);
      conversa.adicionar(MensagemConversa(
        autor: 'assistant',
        texto: frase,
        blocos: <BlocoConversa>[BlocoTexto(frase), ...cartoes],
      ));
      await _persistir();
      if (mounted) setState(() {});
    } catch (_) {
      // A tela do palco explica o motivo; o histórico fica sem cartões.
    }
  }

  Future<void> _abrirCartao(BlocoCartao cartao) async {
    try {
      final abriu = await launchUrl(Uri.parse(cartao.url),
          mode: LaunchMode.externalApplication);
      if (!abriu && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Não foi possível abrir o link agora.')));
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Não foi possível abrir o link agora.')));
    }
  }

  /// Laço de agente (bloco 7B): planejar → agir → observar → corrigir.
  ///
  /// Ativado só para objetivo de várias etapas. O provedor só decide o próximo
  /// passo; quem executa é o executor único (7A). Sem provedor, o laço bloqueia
  /// com aviso honesto e não inventa passo.
  Future<void> _executarLacoDeAgente(String texto,
      {AiProvider? provedor}) async {
    ParadaDeEmergencia.limpar();
    AiProvider? escolhido = provedor ?? provedorAtivo;
    if (escolhido == null) {
      try {
        escolhido = await service.firstConfiguredProvider();
      } catch (_) {
        escolhido = null;
      }
    }
    if (!mounted) return;
    final quem = escolhido;
    composer.clear();
    unawaited(store?.limparRascunho());
    _registrarPedido(texto);
    conversa.adicionar(MensagemConversa(autor: 'user', texto: texto));
    unawaited(_persistir());
    HumorNucleoControle.definirPensando(true);
    setState(() {
      enviando = true;
      erro = null;
      aviso = null;
      parcial = '';
    });
    final agente = AgenteService(
      responder: quem == null
          ? null
          : (mensagens) => service.complete(quem.id, mensagens),
    );
    final resultado = await agente.executar(texto);
    HumorNucleoControle.definirPensando(false);
    // Bloco 7C ligado à conversa: o laço vira plano guardado com os recibos de
    // cada passo, para consultar depois ("meus planos") e retomar ao abrir.
    // Falha ao gravar não apaga o recibo nem a resposta da conversa.
    final planoDoLaco = planoDeResultadoDoAgente(ResultadoDoLaco(
      estado: resultado.estado,
      concluido: resultado.concluido,
      mensagem: resultado.mensagem,
    ));
    if (planoDoLaco != null) {
      try {
        await (await PlanosStore.abrir()).salvar(planoDoLaco);
      } catch (_) {
        // Sem armazenamento, a conversa ainda mostra o resultado real.
      }
    }
    if (!mounted) return;
    _concluirLocal(
      texto,
      ok: resultado.concluido,
      mensagemRecebida: resultado.mensagem,
      acao: 'laço de agente '
          '(${resultado.acoes} ${resultado.acoes == 1 ? 'passo' : 'passos'})',
      registrarPedido: false,
      recibo: resultado.reciboFinal,
    );
  }

  /// Busca web (7D): baixa fontes públicas pelo serviço com proteção SSRF,
  /// responde só com os trechos recebidos e põe um cartão com link por fonte.
  /// Falha de rede ou fonte vazia nega com recibo de falha — nunca inventa.
  Future<void> _responderBuscaWeb(String texto, String consulta) async {
    if (!mounted) return;
    composer.clear();
    unawaited(store?.limparRascunho());
    _registrarPedido(texto);
    conversa.adicionar(MensagemConversa(autor: 'user', texto: texto));
    unawaited(_persistir());
    HumorNucleoControle.definirPensando(true);
    var ok = false;
    var mensagem = '';
    var cartoes = <BlocoConversa>[];
    try {
      final fontes = await WebBuscaService().buscar(consulta);
      mensagem = montarResumoComFontes(consulta, fontes);
      ok = fontes.isNotEmpty && mensagem.trim().isNotEmpty;
      cartoes = [
        for (final fonte in fontes.take(3))
          BlocoCartao(
            tipoPalco: TipoPalco.noticia,
            titulo: fonte.titulo,
            url: fonte.url,
            fonte: fonte.fonte.isEmpty ? 'web' : fonte.fonte,
            resumo: fonte.trecho,
            textoAlternativo: '${fonte.titulo} — ${fonte.url}',
          ),
      ];
    } on WebBuscaException catch (erro) {
      mensagem = erro.message;
    } catch (_) {
      mensagem =
          'Não consegui buscar na web agora. Confira a conexão e tente de novo.';
    }
    HumorNucleoControle.definirPensando(false);
    if (!mounted) return;
    _concluirLocal(
      texto,
      ok: ok,
      mensagemRecebida: mensagem,
      acao: 'busca web: $consulta',
      registrarPedido: false,
      blocos: cartoes.isEmpty ? null : cartoes,
    );
  }

  /// Sandbox de código (7E): o celular não roda código. Sem PC pareado com
  /// credencial de controle, a resposta é o modo restrito (nada rodou aqui).
  /// Com o PC pareado, o pedido é delegado e a resposta traz a saída real.
  Future<void> _responderSandboxDeCodigo(
      String texto, PedidoSandbox pedido) async {
    if (!mounted) return;
    composer.clear();
    unawaited(store?.limparRascunho());
    _registrarPedido(texto);
    conversa.adicionar(MensagemConversa(autor: 'user', texto: texto));
    unawaited(_persistir());
    HumorNucleoControle.definirPensando(true);
    ResultadoSandbox resultado;
    try {
      resultado = await SandboxCodigoService.delegarDoAparelho(pedido);
    } catch (_) {
      resultado = ResultadoSandbox.falhou(
        'Não consegui delegar o código ao PC agora. Nada rodou aqui.',
        linguagem: pedido.linguagem.id,
      );
    }
    HumorNucleoControle.definirPensando(false);
    if (!mounted) return;
    final mensagem = resultado.ok
        ? 'No PC pareado (${pedido.linguagem.nome}):\n${resultado.evidencia}'
        : resultado.erro;
    _concluirLocal(
      texto,
      ok: resultado.ok,
      mensagemRecebida: mensagem,
      acao: 'sandbox de código (${pedido.linguagem.nome})',
      registrarPedido: false,
    );
  }

  Future<void> _enviarInicialSeConfigurado() async {
    if (enviouInicial || !mounted) return;
    enviouInicial = true;
    if (widget.initialCommand.trim().isEmpty) return;
    // Comandos locais não precisam de provedor; _enviar decide isso antes de pedir a chave.
    await _enviar();
  }

  Future<void> _enviar({AiProvider? provedor}) async {
    final texto = composer.text.trim();
    if ((texto.isEmpty && _anexos.isEmpty) || enviando) return;
    if (_anexos.isNotEmpty) {
      await _enviarComAnexos(texto, List<BlocoImagem>.of(_anexos));
      return;
    }
    // Modo ULTRON: “modo Ultron”, “Ultron, assuma”, “volta JARVIS”. Vem antes
    // de qualquer comando e não apaga a conversa — só troca tom, cor e voz.
    final troca = TrocaDePersona();
    final plano = troca.ler(texto);
    if (plano != null) {
      // O takeover é um evento: cor de quem assume, fases e botão de pular.
      // Só depois da tela a persona muda — sair por engano não troca o modo.
      await Navigator.of(context).push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => TakeoverPage(plano: plano),
      ));
      if (!mounted) return;
      troca.concluir();
      unawaited(const PersonaService().gravar(plano.para));
      // Fase 6: conjunto de ativação do modo novo, com rearme do detector.
      unawaited(HotwordModoService().aplicar(persona: plano.para));
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: plano.linha,
        acao: 'modo ${plano.para.curto.toLowerCase()}',
      );
      return;
    }
    // Negação e correção (Fase 2, item 5): “não, cancela”, “de novo” e
    // “errado, era pra Ana” têm leitura própria e não vão para o provedor.
    // Frases que são comando de verdade (“cancela a música”, “toca de novo”)
    // ficam de fora pela porta segura de `lerCorrecaoDaConversa`.
    if (_tratarCorrecao(texto)) return;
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
    // Planos guardados (7C ligado à conversa): “meus planos” responde no
    // aparelho, com o estado real de cada plano, sem provedor.
    if (pedidoDeListarPlanos(texto)) {
      List<PlanoPersistente> guardados = const [];
      try {
        guardados = (await PlanosStore.abrir()).listar();
      } catch (_) {
        guardados = const [];
      }
      _concluirLocal(
        texto,
        ok: true,
        mensagemRecebida: respostaDosPlanos(guardados),
        acao: 'listar planos guardados',
      );
      return;
    }
    // Busca web com citação (7D): “pesquisa X” e “pesquisa X e me resume”
    // respondem com trecho e link de cada fonte, sem provedor. Vem antes do
    // laço para a busca de uma etapa não virar plano de várias ações.
    final consultaWeb = consultaDeBuscaWeb(texto);
    if (consultaWeb != null) {
      await _responderBuscaWeb(texto, consultaWeb);
      return;
    }
    // Sandbox de código (7E): “executa no sandbox: <código>”. O celular não
    // roda código; sem PC pareado responde no modo restrito, com o PC delega.
    final pedidoSandbox = pedidoDeSandboxNoTexto(texto);
    if (pedidoSandbox != null) {
      await _responderSandboxDeCodigo(texto, pedidoSandbox);
      return;
    }
    // Bloco 7B: objetivo de várias etapas usa o laço de agente (planejar →
    // agir → observar → corrigir). Vem antes das rotas simples para o pedido
    // composto não ser tratado como uma ação só.
    if (objetivoMultiEtapa(texto)) {
      await _executarLacoDeAgente(texto, provedor: provedor);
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
      _registrarPedido(texto);
      conversa.adicionar(MensagemConversa(autor: 'user', texto: texto));
      unawaited(_persistir());
      unawaited(_inserirCartoesDoPalco(palco, texto));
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
        recibo: tarefa.recibo,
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
    // Pedido de tela: ler e rolar executam direto; tocar só depois do “sim”.
    final decisao = ConversaDeTela.decidir(texto, pendente: _telaPendente);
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
    // Resposta nova: a fala em fluxo recomeça do zero.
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
    final estilo = estiloDoTurno(
      _personalidade,
      texto,
      recentes: _angulosRecentes,
      semente: conversa.mensagens.length,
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
        // A persona em vigor entra antes do estilo: o ULTRON responde curto,
        // sem "senhor" e sem bajulação; o JARVIS mantém a elegância de sempre.
        // O humor seco do ULTRON vem da ideologia dele e não substitui o dado.
        personalidade:
            '${PersonaAtiva.atual.diretivaCompleta}\n'
            '${HumorDoUltron.blocoDePrompt(PersonaAtiva.atual)}\n'
            '${estilo.prompt}',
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
  ///
  /// Bloco 7F: depois de guardar a troca, tenta extrair fatos automáticos do
  /// que a pessoa disse (nunca da resposta da IA) e, quando já há trocas
  /// suficientes desde o último resumo, grava o resumo da sessão. Falha em
  /// qualquer um dos passos não apaga a troca nem derruba a conversa.
  Future<void> _guardarNaMemoria(String pergunta, String resposta) async {
    try {
      await (await _memoriaConversa)
          .registrar(pergunta: pergunta, resposta: resposta);
    } catch (_) {
      // Memória indisponível não pode derrubar a resposta já dada.
    }
    try {
      await memoria?.aprenderDaConversa(
          pergunta: pergunta, resposta: resposta);
    } catch (_) {
      // Sem cofre: os fatos ficam para a próxima troca.
    }
    try {
      final trocas = (await _memoriaConversa).listar();
      await memoria?.guardarResumoDeSessao(trocas);
    } catch (_) {
      // Resumo de sessão é opcional; a conversa segue igual.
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
    ReciboFerramenta? recibo,
    List<BlocoConversa>? blocos,
  }) {
    unawaited(_fala.parar());
    if (registrarPedido) _registrarPedido(texto);
    _sequenciaComandos++;
    final bloqueado = _sequenciaComandos > 5;
    final mensagem = bloqueado
        ? 'Limite de cinco comandos seguidos atingido. Faça uma pergunta ou peça outra coisa para continuar.'
        : mensagemRecebida;
    // Bloco 7A: sem recibo, o JARVIS não diz "feito". Sucesso só com resultado;
    // falha, limite de comandos e texto vazio geram recibo de falha.
    final chamada = ChamadaFerramenta(ferramenta: acao, textoOriginal: texto);
    final deuCerto = ok && !bloqueado && mensagem.trim().isNotEmpty;
    final reciboFinal = deuCerto
        ? (recibo != null && recibo.ok
            ? recibo
            : reciboDeSucesso(chamada, evidencia: mensagem))
        : (recibo != null && !recibo.ok && !bloqueado
            ? recibo
            : reciboDeFalha(
                chamada,
                motivo: mensagem.trim().isEmpty
                    ? 'a ação não teve resultado'
                    : mensagem,
              ));
    _recibos.adicionar(reciboFinal);
    conversa.adicionar(MensagemConversa(
      autor: 'assistant',
      texto: mensagem,
      blocos: blocos ?? const [],
    ));
    composer.clear();
    unawaited(store?.limparRascunho());
    setState(() {
      enviando = false;
      erro = null;
      aviso = null;
      parcial = '';
    });
    unawaited(_falar(mensagem));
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

  /// Trata negação, repetição e correção de destino; devolve `true` quando
  /// a frase foi uma correção e não deve seguir para os comandos ou a IA.
  bool _tratarCorrecao(String texto) {
    final correcao =
        lerCorrecaoDaConversa(texto, temPendente: _confirmacaoTela != null);
    if (correcao == null) return false;
    if (correcao.acao == AcaoDaCorrecao.cancelarPendente) {
      _cancelarToque();
      return true;
    }
    // Repetir, corrigir ou avisar que não há nada pendente é assunto novo:
    // uma pergunta antiga esperando “sim” não sobrevive.
    _confirmacaoTela = null;
    _pedidoPendente = '';
    String? ultima;
    if (correcao.acao == AcaoDaCorrecao.repetirResposta) {
      for (final mensagem in conversa.mensagens.reversed) {
        if (mensagem.autor == 'assistant' && mensagem.texto.trim().isNotEmpty) {
          ultima = mensagem.texto;
          break;
        }
      }
    }
    final frase = correcao.frase(ultimaResposta: ultima);
    final acao = switch (correcao.acao) {
      AcaoDaCorrecao.repetirResposta => 'repetir a última resposta',
      AcaoDaCorrecao.corrigirDestino => 'correção de destino: ${correcao.alvo}',
      _ => 'negação sem pendência',
    };
    _concluirLocal(
      texto,
      ok: correcao.acao == AcaoDaCorrecao.repetirResposta && ultima != null,
      mensagemRecebida: frase,
      acao: acao,
    );
    return true;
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
    // Modo confiante: em app conhecido, toque de navegação sai sem a pergunta.
    final modo = ModoConfiante(ligado: _confianteLigado);
    if (modo.decidir(tela: vista, alvo: comando.alvo) ==
        DecisaoDoToque.executar) {
      await _executarConfiavel(texto, comando, vista, modo);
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
    conversa.adicionar(MensagemConversa(
        autor: 'assistant', texto: confirmacao.pergunta));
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

  /// Toca sem perguntar, relê a tela e relata o que viu.
  ///
  /// O “sim” encurtado não encurta a conferência: a impressão da tela antes e
  /// depois decide se o relato pode dizer que deu certo. Leitura impossível
  /// depois do toque também conta como "não vi o efeito".
  Future<void> _executarConfiavel(
    String pedido,
    TocarNaTela comando,
    TelaVista antes,
    ModoConfiante modo,
  ) async {
    final resultado = await _tela.executar(comando);
    var mudou = false;
    if (resultado.ok) {
      final (depois, _) = await _tela.lerVista();
      mudou = depois != null && depois.impressao != antes.impressao;
    }
    if (!mounted) return;
    _concluirLocal(
      pedido,
      ok: resultado.ok && mudou,
      mensagemRecebida: resultado.ok
          ? modo.relato(
              alvo: comando.alvo, pacote: antes.pacote, mudou: mudou)
          : resultado.mensagem,
      acao: '${comando.resumo} (modo confiante)',
    );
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
    // Bloco 7B: a mesma parada vale para o laço de agente em andamento.
    ParadaDeEmergencia.parar();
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

  Future<void> _falar(String texto, {bool avisar = false}) async {
    if (!vozAtiva || !mounted) return;
    HumorNucleoControle.iniciarFala();
    try {
      final falou = await _fala.falar(texto);
      if (falou) await _guardarContinuidade(texto);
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

  /// Guarda o resto quando o plano de fala recortou a resposta.
  ///
  /// A tela de segundo plano mostra “continuar de onde parou”. Falha de
  /// armazenamento não muda a conversa: o texto inteiro continua na tela.
  Future<void> _guardarContinuidade(String texto) async {
    final pendente = ContinuidadeDaResposta.deFala(
        texto: texto, falado: _fala.ultimoFalado);
    if (pendente == null) return;
    try {
      await ContinuidadeRespostaStore().guardar(pendente);
    } catch (_) {
      // Sem armazenamento local: nada é guardado e nada quebra.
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
    final primeira = !_falouEmFluxo;
    _falouEmFluxo = true;
    _fala.preparar(frase);
    final geracao = _geracaoFala;
    _filaFala = _filaFala.then((_) async {
      if (!mounted || !vozAtiva || geracao != _geracaoFala) return;
      await _falarFrase(frase, primeira: primeira);
    });
  }

  /// Fala uma frase do fluxo sem cortar a anterior: a voz externa espera o
  /// MP3 terminar e a local entra na fila do sintetizador.
  Future<void> _falarFrase(String texto, {bool primeira = false}) async {
    if (!vozAtiva || !mounted) return;
    HumorNucleoControle.iniciarFala();
    try {
      await _fala.falarEmFluxo(texto,
          prazo: primeira ? const Duration(milliseconds: 2500) : null);
    } finally {
      HumorNucleoControle.terminarFala();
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
            '${m.doUsuario ? 'Você' : TextosDaConversa.atual.autorAssistente}: '
            '${m.texto}')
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

  @override
  void dispose() {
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
      body: Column(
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
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 10),
                      Text(TextosDaConversa.atual.processando,
                          style: const TextStyle(fontSize: 11)),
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CompositorAnexo(
                    anexos: _anexos,
                    consentimento: _consentimentoVisao,
                    enviando: enviando,
                    onPedirConsentimento: _pedirConsentimentoVisao,
                    onChanged: (lista) {
                      final ids = lista.map((b) => b.idLocal).toSet();
                      _bytesDeAnexo.removeWhere((id, _) => !ids.contains(id));
                      setState(() => _anexos = List.unmodifiable(lista));
                    },
                    onBytes: (bloco, bytes) =>
                        _bytesDeAnexo[bloco.idLocal] = bytes,
                    escolher: (camera) => visao.escolherImagemPadrao(camera
                        ? visao.OrigemImagem.camera
                        : visao.OrigemImagem.galeria),
                    preparar: (bytes, nome, camera) async {
                      final pronto = await _anexoService.prepararAnexo(
                        bytes,
                        nome: nome,
                        origem: camera
                            ? OrigemImagem.camera
                            : OrigemImagem.galeria,
                      );
                      return (
                        bloco: pronto.bloco,
                        bytesEnvio: pronto.bytesEnvio
                      );
                    },
                  ),
                  Row(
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
                        hintText: TextosDaConversa.atual.placeholder,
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
                ],
              ),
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
        const Icon(Icons.science_outlined, color: cyan, size: 20),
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
                style: const TextStyle(color: muted, fontSize: 10)),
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
            if (mensagem.temImagem || mensagem.temCartao) ...[
              BlocosDaMensagem(
                blocos: mensagem.blocos,
                aoAbrirCartao: _abrirCartao,
              ),
              const SizedBox(height: 4),
            ],
            if (texto.isNotEmpty)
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
                      onPressed: () => _copiar(texto),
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
