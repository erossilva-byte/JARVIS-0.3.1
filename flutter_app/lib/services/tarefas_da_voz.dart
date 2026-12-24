import 'package:flutter/services.dart';

import '../core/acessibilidade.dart';
import '../core/aparelho.dart';
import '../core/encerrar_ligacao.dart';
import '../core/entendimento.dart';
import '../core/entrega_mensagem.dart';
import '../core/execucao.dart';
import '../core/ferramentas.dart';
import '../core/ferramentas_fase4.dart';
import '../core/ferramentas_fase5.dart';
import '../core/inicio_da_rota.dart';
import '../core/laco_agente.dart';
import '../core/ligacao_pelo_discador.dart';
import '../core/memoria_conversa.dart';
import '../core/midia_voz.dart';
import '../core/musica_do_aparelho.dart';
import '../core/pedido_app.dart';
import '../core/pedido_nucleo.dart';
import '../core/parar_tudo.dart';
import '../core/roteador.dart';
import '../core/portao_tatico.dart';
import '../core/retentativa_de_envio.dart';
import '../core/responder_notificacao.dart';
import '../core/rota_voz.dart';
import '../core/tocar_faixa.dart';
import '../nucleo/nucleo_controle.dart';
import 'acessibilidade_service.dart';
import 'aparelho_service.dart';
import 'fala_jarvis.dart';
import 'executor_ferramentas.dart';
import 'luz_da_casa_service.dart';
import 'memoria_conversa_store.dart';
import 'rotinas_service.dart';

/// Resultado de uma tarefa pedida por texto ou voz.
class ResultadoTarefa {
  const ResultadoTarefa({
    required this.ok,
    required this.mensagem,
    required this.acao,
    this.caminho = '',
    this.recibo,
  });

  final bool ok;
  final String mensagem;

  /// O que foi executado, em texto curto; vai para o histórico do aparelho.
  final String acao;

  /// Caminho cumprido pela máquina de estados (preparar → … → relatar), com o
  /// ponto de parada quando falhou. Vazio nas tarefas que não passam por ela.
  final String caminho;

  /// Recibo emitido pelo roteador único (bloco 7A); nulo nas tarefas que ainda
  /// não passam pelo executor de ferramentas.
  final ReciboFerramenta? recibo;
}

/// Executa no aparelho as tarefas que a voz pede antes de gastar provedor.
///
/// Cobre o que já existia em telas mas não era alcançável falando: pausar ou
/// retomar a música que está tocando, mandar mensagem, ligar e ativar o núcleo
/// flutuante. Abrir app, lanterna, volume e alarme continuam no
/// `ExecutorComandosAndroid`, que roda antes deste.
///
/// Nada aqui afirma sucesso sem a resposta do Android: quando o canal não
/// existe ou o sistema recusa, o texto diz o motivo e a conversa continua.
class TarefasDaVoz {
  TarefasDaVoz({
    AparelhoService? aparelho,
    Future<NucleoEstado> Function()? iniciarNucleo,
    Future<NucleoEstado> Function()? pararNucleo,
    RotinasService? rotinas,
    Future<MemoriaConversaStore> Function()? memoria,
    Map<String, String> apelidos = const {},
    LuzDaCasaService? luz,
    Future<bool> Function()? pararFala,
    Future<bool> Function()? pararAutomacao,
  })  : _aparelho = aparelho ?? AparelhoService(),
        _luz = luz ?? LuzDaCasaService(),
        _pararFala = pararFala ?? _pararFalaPadrao,
        _pararAutomacao = pararAutomacao ?? _pararAutomacaoPadrao,
        _apelidos = Map<String, String>.from(apelidos),
        _iniciarNucleo = iniciarNucleo ?? NucleoControle.iniciar,
        _pararNucleo = pararNucleo ?? NucleoControle.parar,
        _rotinas = rotinas,
        _abrirMemoria = memoria ?? MemoriaConversaStore.abrir;

  final AparelhoService _aparelho;
  final LuzDaCasaService _luz;

  /// Cala a fala (voz externa e local) e cancela a automação de tela (bloco 197).
  final Future<bool> Function() _pararFala;
  final Future<bool> Function() _pararAutomacao;

  static Future<bool> _pararFalaPadrao() async {
    try {
      await FalaJarvis().parar();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Sem consentimento de tela não há automação para cancelar: devolve verdadeiro
  /// sem chamar o Android. Com consentimento, devolve o que o serviço respondeu.
  static Future<bool> _pararAutomacaoPadrao() async {
    try {
      final tela = AcessibilidadeService();
      if (!await tela.consentido()) return true;
      final resposta = await tela.executar(const PararAutomacao());
      return resposta.ok;
    } catch (_) {
      return false;
    }
  }

  /// Apelidos já ensinados no aparelho, carregados por [carregarApelidos].
  ///
  /// O turno da conversa não espera o Android para responder: quem chama a
  /// leitura é quem tiver tempo (a tela, ao abrir). Sem esse mapa, a correção
  /// do nome e a sugestão simplesmente não acontecem.
  Map<String, String> _apelidos;
  final Future<NucleoEstado> Function() _iniciarNucleo;
  final Future<NucleoEstado> Function() _pararNucleo;
  RotinasService? _rotinas;
  final Future<MemoriaConversaStore> Function() _abrirMemoria;

  /// Criado só quando uma rotina é pedida, e já sabendo destas tarefas: sem
  /// isso o `RotinasService` criaria outro `TarefasDaVoz`, que criaria outro
  /// `RotinasService`, e a conversa nunca começaria.
  RotinasService get _servicoDeRotinas =>
      _rotinas ??= RotinasService(tarefas: this);

  /// Devolve `null` quando o texto não é uma tarefa desta classe.
  Future<ResultadoTarefa?> executar(String texto) async {
    final limpo = _semAcento(texto);
    if (limpo.isEmpty) return null;
    // Comandos do Android têm prioridade e são tratados antes; não os
    // reinterpretar aqui evita transformar "ligar a lanterna" em ligação.
    for (final termo in const [
      'lanterna',
      'volume',
      'alarme',
      'despertador',
      'nucleo',
    ]) {
      if (limpo.contains(termo)) return null;
    }
    // "Tocar em Enviar" é automação de tela, não música: a tela decide antes
    // e continua sendo quem pede o "sim". App de música citado fica de fora:
    // "toca no Deezer" é música, não toque na tela (bloco 177).
    final citouAppDeMusica = appDeMusicaCitado(texto) != null;
    if (!citouAppDeMusica &&
        (limpo.contains('tela') ||
            RegExp(r'\b(tocar|toca|toque|clicar|clica|clique)\s+(em|no|na|nos|nas)\b')
                .hasMatch(limpo))) {
      return null;
    }

    // Resposta pela notificação (RemoteInput): “responde a última dizendo
    // que…”. Tem prioridade sobre e-mail/mensagem porque não abre conversa
    // (bloco 204).
    final respostaNotificacao = interpretarRespostaNotificacao(texto);
    if (respostaNotificacao != null) {
      return _responderNotificacao(respostaNotificacao);
    }

    // Fase 5: resumo do dia, desligar aviso de e-mail e silenciar hoje.
    // A execução (FerramentasFase5Service) passa pelo ExecutorFerramentas, que
    // fecha com recibo de sucesso ou de falha.
    final comandoBriefing = interpretarComandoFase5(texto);
    if (comandoBriefing != null) {
      final resultado = await ExecutorFerramentas()
          .executar(rotaDaFerramenta5(comandoBriefing, textoOriginal: texto));
      return ResultadoTarefa(
        ok: resultado.ok,
        acao: comandoBriefing.descricao,
        mensagem: resultado.mensagem,
        recibo: resultado.recibo,
      );
    }

    // Fase 4: e-mail, agenda, tarefas e manchetes (Google + RSS).
    // Ações de risco voltam como pedido de confirmação, sem executar. A
    // execução (FerramentasFase4Service) passa pelo ExecutorFerramentas, que
    // fecha com recibo de sucesso, de falha ou pendente de confirmação.
    final comandoGoogle = interpretarComandoFase4(texto);
    if (comandoGoogle != null) {
      final resultado = await ExecutorFerramentas()
          .executar(rotaDaFerramenta4(comandoGoogle, textoOriginal: texto));
      return ResultadoTarefa(
        ok: resultado.ok,
        acao: comandoGoogle.descricao,
        mensagem: resultado.mensagem,
        recibo: resultado.recibo,
      );
    }

    // “Para tudo” cancela fala, pausa a música e interrompe a automação.
    if (pedidoDePararTudo(texto)) return _pararTudo();

    // Rotina e memória vêm antes de tudo: são respostas locais, sem provedor.
    final daMemoria = await _memoria(texto);
    if (daMemoria != null) return daMemoria;
    final daRotina = await _rotina(texto);
    if (daRotina != null) return daRotina;

    // Luz da casa vem antes de tudo: “liga a luz” não é lanterna nem música
    // até a pessoa escolher (bloco 174).
    final luz = await _luz.executarTexto(texto);
    if (luz != null) {
      return ResultadoTarefa(
        ok: luz.ok, acao: luz.acao, mensagem: luz.mensagem);
    }

    // Encerrar a chamada vem antes da música: “para a ligação” é desligar, e
    // “para a música” continua sendo pausar.
    final encerrar = interpretarEncerrarLigacao(texto);
    if (encerrar != null) {
      final bloqueio = PortaoTatico.daLigacao();
      if (bloqueio != null) return _recusado(bloqueio, encerrar.resumo);
      return _rodar(
        acao: encerrar.resumo,
        execucao: Execucao(
          PlanoDeExecucao.encerrarLigacao(),
          pedido: texto.trim(),
        ),
        chamada: _aparelho.encerrarLigacao,
        recusa: 'O Android não deixou encerrar a ligação.',
      );
    }

    final midia = interpretarMidia(texto);
    if (midia != null) {
      // Modo tático: música só nos modos que liberam o grupo mídia.
      final bloqueio = PortaoTatico.daMidia(midia.tipo);
      if (bloqueio != null) return _recusado(bloqueio, midia.resumo);
      return _midia(midia);
    }

    final rota = interpretarRota(texto);
    if (rota != null) {
      final bloqueio = PortaoTatico.daRota();
      if (bloqueio != null) return _recusado(bloqueio, rota.resumo);
      return _rota(rota, texto);
    }

    final musica = interpretarSpotify(texto);
    if (musica != null) {
      final bloqueio = PortaoTatico.daMusica();
      if (bloqueio != null) return _recusado(bloqueio, musica.resumo);
      // Item 4.4: “continuar” só chega ao player quando existe sessão. Sem
      // sessão, ou com pausa lida do Android, o caminho é abrir o app certo e
      // mandar play — e só relatar depois que a sessão confirmar.
      if (musica.acao == AcaoSpotify.continuar) {
        return _continuarMusica(musica, texto);
      }
      // Item 4.4: tocar a faixa certa — se a sessão não confirmar, o Android
      // toca no primeiro resultado da busca e confere de novo (bloco 181).
      if (musica.acao == AcaoSpotify.tocar) {
        return _tocarFaixa(musica, texto);
      }
      return _rodar(
        acao: musica.resumo,
        execucao: Execucao(
          PlanoDeExecucao.musica(acao: musica.resumo, alvo: musica.faixa),
          pedido: texto.trim(),
        ),
        chamada: () => _aparelho.spotify(musica),
        recusa: 'O Android não deixou controlar a música.',
      );
    }

    // Play sem faixa, inclusive nomeando o app: “toca no Deezer”, “dá play”.
    final retomada = interpretarRetomada(texto);
    if (retomada != null) {
      final bloqueio = PortaoTatico.daMusica();
      if (bloqueio != null) return _recusado(bloqueio, retomada.resumo);
      return _retomar(retomada, texto);
    }


    final mensagem = interpretarMensagem(texto);
    if (mensagem != null && mensagem.pronto) {
      return _mensagem(mensagem);
    }

    final ligacao = interpretarLigacao(texto);
    if (ligacao != null && !limpo.contains('musica')) {
      // Chip 3 ou desconhecido: nada é discado, nem no chip padrão.
      if (ligacao.invalido) {
        return ResultadoTarefa(
          ok: false,
          mensagem: ligacao.erro,
          acao: 'ligação recusada (chip)',
        );
      }
      final bloqueio = PortaoTatico.daLigacao();
      if (bloqueio != null) return _recusado(bloqueio, ligacao.resumo);
      // Ligação: o Android disca e completa a chamada; não há botão para o app
      // apertar, então o plano não inventa a etapa "tocar".
      final destino = _destinoCorrigido(ligacao.destino);
      final execucao = Execucao(
        PlanoDeExecucao.ligacao(destino: destino),
        pedido: texto.trim(),
      );
      return _ligar(ligacao, destino, execucao);
    }

    // Fase 2: quando nada casou mas há verbo de ação e um nome já ensinado,
    // perguntar é mais honesto (e mais barato) do que mandar para a IA.
    final sugestao = _sugestao(texto);
    if (sugestao != null) {
      return ResultadoTarefa(
        ok: true,
        acao: 'sugestão de pedido',
        mensagem: sugestao.frase,
      );
    }
    return null;
  }

  /// Lê os apelidos ensinados no aparelho, para corrigir nomes depois.
  ///
  /// Best-effort e fora do turno da fala: chamada que não responde não pode
  /// segurar a conversa.
  Future<void> carregarApelidos() async {
    try {
      _apelidos = await _aparelho.apelidos();
    } catch (_) {
      // Sem ponte (ou sem resposta): fica o que já se sabia.
    }
  }

  /// Corrige o destino dito com os apelidos já ensinados no aparelho.
  ///
  /// "Liga pra Bias" com o apelido "Bias" salvo vira "Bia". Sem apelidos, sem
  /// ponte ou sem certeza, devolve exatamente o que foi dito.
  String _destinoCorrigido(String dito) {
    if (_apelidos.isEmpty) return dito;
    return CasadorDeNomes.corrigirDestino(dito, apelidos: _apelidos);
  }

  /// Pergunta de confirmação quando o léxico não entendeu a frase.
  Sugestao? _sugestao(String texto) =>
      SugestaoDePedido.sugerir(texto, apelidos: _apelidos);

  /// Ativa ou desativa o núcleo flutuante pelo texto, com a resposta real.
  Future<ResultadoTarefa> nucleo(bool ativar, String texto) async {
    final acao = ativar ? 'ativar o núcleo flutuante' : 'desativar o núcleo';
    final bloqueio = PortaoTatico.doNucleo();
    if (bloqueio != null) return _recusado(bloqueio, acao);
    try {
      final estado = ativar ? await _iniciarNucleo() : await _pararNucleo();
      if (ativar) {
        if (estado.ativo) {
          return ResultadoTarefa(
            ok: true,
            acao: acao,
            mensagem:
                'Núcleo flutuante ativo. Ele fica por cima dos outros apps '
                'até você pedir para desativar.',
          );
        }
        final motivo = estado.motivo == 'sem_permissao'
            ? 'Falta autorizar “Exibir sobre outros apps” para o núcleo aparecer '
                'por cima dos outros aplicativos.'
            : 'O Android não abriu o núcleo flutuante.';
        return ResultadoTarefa(ok: false, acao: acao, mensagem: motivo);
      }
      return ResultadoTarefa(
        ok: !estado.ativo,
        acao: acao,
        mensagem: estado.ativo
            ? 'O núcleo continua na tela; o Android não confirmou a saída.'
            : 'Núcleo flutuante desativado.',
      );
    } on MissingPluginException {
      return ResultadoTarefa(
        ok: false,
        acao: acao,
        mensagem: 'O núcleo flutuante só existe no app Android instalado.',
      );
    } catch (_) {
      return ResultadoTarefa(
        ok: false,
        acao: acao,
        mensagem: 'Não foi possível falar com o núcleo flutuante agora.',
      );
    }
  }

  /// Rota: abre o app de navegação e confirma que a navegação começou.
  ///
  /// Item 4.5: o link abre o mapa, mas o app ainda pode parar no botão
  /// «Iniciar». Quem toca é o Android, pela acessibilidade; o núcleo lê a
  /// situação devolvida e só diz que deu certo quando a navegação começou.
  Future<ResultadoTarefa> _rota(RotaPedida rota, String texto) async {
    final execucao = Execucao(
      PlanoDeExecucao.rota(destino: rota.destino, app: rota.app.rotulo),
      pedido: texto.trim(),
    );
    execucao.concluir(Etapa.preparar);
    try {
      final resultado = await _aparelho.abrirComAcao(PedidoAppAcao(
        app: rota.app == AppDeRota.waze ? AppComAcao.waze : AppComAcao.maps,
        acao: TipoAcaoApp.navegar,
        alvo: rota.destino,
      ));
      final situacao = situacaoDoInicioDaRota(resultado);
      final confirmada = rotaConfirmada(situacao);
      _registrarEfeitoDaRota(execucao, resultado, situacao);
      return ResultadoTarefa(
        ok: confirmada,
        acao: rota.resumo,
        mensagem: relatarInicioDaRota(
          situacao: situacao,
          app: rota.app.rotulo,
          destino: rota.destino,
          recusa: resultado.mensagem,
        ),
        caminho: execucao.caminho,
      );
    } catch (erro) {
      final motivo = erro is AparelhoIndisponivel
          ? erro.mensagem
          : 'O Android não abriu o app de rota.';
      execucao.falharEm(motivo);
      return ResultadoTarefa(
        ok: false,
        acao: rota.resumo,
        mensagem: motivo,
        caminho: execucao.caminho,
      );
    }
  }

  /// Marca no plano da rota onde a navegação parou.
  ///
  /// Confirmada, o caminho termina. Sem confirmação, o caminho mostra o ponto
  /// certo: falha ao abrir quando o Android nem abriu o app; falha no toque
  /// quando o botão não apareceu, o serviço está desligado ou o toque foi
  /// recusado; e falha ao verificar o efeito quando o toque saiu sem confirmação.
  void _registrarEfeitoDaRota(
    Execucao execucao,
    ResultadoAparelho resultado,
    SituacaoDoInicioDaRota situacao,
  ) {
    if (rotaConfirmada(situacao)) {
      while (execucao.concluir()) {}
      return;
    }
    if (resultado.ok || situacao != SituacaoDoInicioDaRota.appNaoAbriu) {
      // O app abriu: cumpre achar o alvo e abrir antes de dizer onde parou.
      execucao.concluir(Etapa.acharAlvo);
      execucao.concluir(Etapa.abrir);
      if (situacao == SituacaoDoInicioDaRota.semConfirmacao) {
        execucao.concluir(Etapa.tocar);
        execucao.falharEm(explicacaoDoInicioDaRota(situacao));
        return;
      }
      execucao.falharEm(explicacaoDoInicioDaRota(situacao));
      return;
    }
    execucao.falharEm(resultado.mensagem.isEmpty
        ? 'o Android não abriu o app de rota'
        : resultado.mensagem);
  }

  /// Responde pela notificação respondível mais recente, sem abrir o app.
  ///
  /// O Android escolhe a notificação pelo pacote citado (ou a última de
  /// qualquer app, quando nenhum foi citado). Sem texto na frase, nada é
  /// enviado e a resposta pede o texto; recusa do Android vira a resposta dele.
  Future<ResultadoTarefa> _responderNotificacao(
      PedidoRespostaNotificacao pedido) async {
    const acao = 'responder a notificação';
    final bloqueio = PortaoTatico.daMensagem();
    if (bloqueio != null) return _recusado(bloqueio, acao);
    if (!pedido.pronto) {
      return const ResultadoTarefa(
        ok: false,
        acao: acao,
        mensagem: faltaTextoParaResponder,
      );
    }
    try {
      final resposta = await _aparelho.responderNotificacao(
        texto: pedido.texto,
        chave: '',
        pacote: pedido.pacote.isEmpty ? null : pedido.pacote,
      );
      return ResultadoTarefa(
        ok: resposta.ok,
        acao: pedido.resumo,
        mensagem: resposta.mensagem.isEmpty
            ? 'O Android não confirmou a resposta.'
            : resposta.mensagem,
      );
    } catch (erro) {
      final motivo = erro is AparelhoIndisponivel
          ? erro.mensagem
          : 'O Android não deixou responder a notificação.';
      return ResultadoTarefa(ok: false, acao: pedido.resumo, mensagem: motivo);
    }
  }

  /// Manda a mensagem pelo melhor caminho, e diz qual foi.
  ///
  /// Primeiro tenta responder pela própria notificação (RemoteInput), que sai
  /// sem abrir o app — só quando a notificação é daquele app **e** fala daquela
  /// pessoa. Sem essa notificação, abre a conversa com o texto pronto e tenta o
  /// envio pela acessibilidade; o que aconteceu vem do Android, não é suposto.
  Future<ResultadoTarefa> _mensagem(PedidoMensagem pedido) async {
    final bloqueio = PortaoTatico.daMensagem();
    if (bloqueio != null) return _recusado(bloqueio, pedido.resumo);
    final acao = 'mensagem por ${pedido.app.nome}';
    // Fase 2: o nome dito pode chegar torto; o apelido ensinado no aparelho
    // resolve ("Bias" → "Bia") antes de abrir qualquer conversa.
    final destino = _destinoCorrigido(pedido.destino);
    if (destino != pedido.destino) {
      pedido = PedidoMensagem(
        app: pedido.app,
        destino: destino,
        texto: pedido.texto,
      );
    }
    var entrega = const EntregaDeMensagem(
      canal: CanalEntrega.acessibilidade,
      motivo: 'Abro a conversa com o texto pronto.',
    );
    try {
      var notificacoes = const <NotificacaoAparelho>[];
      try {
        notificacoes = await _aparelho.notificacoes();
      } catch (_) {}
      var instalado = true;
      try {
        final apps = await _aparelho.appsDisponiveis();
        instalado = apps.any((a) => a.id == pedido.app.id);
      } catch (_) {}
      entrega = escolherEntrega(
        pacoteDoApp: pedido.app.pacote,
        destino: pedido.destino,
        notificacoes: notificacoes,
        appInstalado: instalado,
      );
    } catch (_) {}

    if (entrega.canal == CanalEntrega.nenhum) {
      final execucao = _planoDeMensagem(pedido, porNotificacao: false)
        ..falharEm(entrega.motivo, etapa: Etapa.preparar);
      return ResultadoTarefa(
        ok: false,
        acao: acao,
        mensagem: entrega.motivo,
        caminho: execucao.caminho,
      );
    }
    if (entrega.entregaSozinha) {
      try {
        final resposta = await _aparelho.responderNotificacao(
          texto: pedido.texto,
          chave: entrega.chave,
          pacote: pedido.app.pacote,
        );
        if (resposta.ok) {
          final execucao = _planoDeMensagem(pedido, porNotificacao: true);
          _registrarEfeito(execucao, resposta);
          return ResultadoTarefa(
            ok: true,
            acao: acao,
            mensagem: 'Mensagem enviada para ${pedido.destino} respondendo à '
                'notificação do ${pedido.app.nome}, sem abrir o app.',
            caminho: execucao.caminho,
          );
        }
      } catch (_) {}
    }
    // Sem notificação respondível: abre a conversa, confere o texto e toca em
    // Enviar quando o aparelho confirma que o texto saiu. O Android tenta até
    // duas vezes e devolve o motivo da falha; aqui o motivo vira a frase dita
    // ao usuário (bloco 179).
    final execucao = _planoDeMensagem(pedido, porNotificacao: false);
    execucao.concluir(Etapa.preparar);
    try {
      final resultado = await _aparelho.enviarMensagem(pedido);
      _registrarEfeito(execucao, resultado);
      final motivo = motivoDoEnvio(resultado);
      final enviou = motivo == MotivoDaFalhaNoEnvio.nenhum;
      final mensagem = enviou || motivo == MotivoDaFalhaNoEnvio.androidRecusou
          ? (resultado.mensagem.isEmpty
              ? 'O Android não deixou preparar a mensagem.'
              : resultado.mensagem)
          : relatarFalhaNoEnvio(
              app: pedido.app.nome,
              destino: pedido.destino,
              resultado: resultado,
            );
      return ResultadoTarefa(
        ok: resultado.ok && enviou,
        acao: acao,
        mensagem: mensagem,
        caminho: execucao.caminho,
      );
    } catch (erro) {
      final motivo = erro is AparelhoIndisponivel
          ? erro.mensagem
          : 'O Android não deixou preparar a mensagem.';
      execucao.falharEm(motivo);
      return ResultadoTarefa(
        ok: false,
        acao: acao,
        mensagem: motivo,
        caminho: execucao.caminho,
      );
    }
  }

  /// Plano da mensagem, com o pedido registrado para o histórico.
  Execucao _planoDeMensagem(PedidoMensagem pedido,
      {required bool porNotificacao}) {
    return Execucao(
      PlanoDeExecucao.mensagem(
        destino: pedido.destino,
        app: pedido.app.nome,
        porNotificacao: porNotificacao,
      ),
      pedido: pedido.resumo,
    );
  }

  /// Perguntas de memória e pedido de esquecer, respondidos sem provedor.
  Future<ResultadoTarefa?> _memoria(String texto) async {
    final pede = ehPerguntaDeMemoria(texto) ||
        ehPedidoDeEsquecimento(texto);
    if (!pede) return null;
    try {
      final loja = await _abrirMemoria();
      if (ehPedidoDeEsquecimento(texto)) {
        final quantas = await loja.esquecer(texto);
        return ResultadoTarefa(
          ok: true,
          acao: 'esquecer conversas',
          mensagem: confirmacaoDeEsquecimento(quantas),
        );
      }
      final resposta = respostaDeMemoria(loja.listar(), texto);
      if (resposta == null) return null;
      return ResultadoTarefa(
        ok: true,
        acao: 'lembrar conversa',
        mensagem: resposta,
      );
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Criar, listar, executar e apagar rotinas por voz.
  Future<ResultadoTarefa?> _rotina(String texto) async {
    final limpo = _semAcento(texto);
    if (!RegExp(r'\b(rotina|ritual)\b').hasMatch(limpo)) return null;
    try {
      if (RegExp(r'\b(quais|lista|listar|mostra|mostrar|tenho)\b')
          .hasMatch(limpo)) {
        return ResultadoTarefa(
          ok: true,
          acao: 'listar rotinas',
          mensagem: await _servicoDeRotinas.listarComoTexto(),
        );
      }
      if (RegExp(r'\b(apaga|apagar|remove|remover|exclui|excluir)\b')
          .hasMatch(limpo)) {
        final nome = _depoisDoMarcador(texto, RegExp(r'\b(rotina|ritual)\b'));
        final apagou = await _servicoDeRotinas.apagarPorNome(nome);
        return ResultadoTarefa(
          ok: apagou,
          acao: 'apagar rotina',
          mensagem: apagou
              ? 'Apaguei a rotina $nome e cancelei o alarme dela.'
              : 'Não achei nenhuma rotina com esse nome.',
        );
      }
      if (RegExp(r'\b(executa|executar|roda|rodar|comeca|comecar)\b')
          .hasMatch(limpo)) {
        final nome = _depoisDoMarcador(texto, RegExp(r'\b(rotina|ritual)\b'));
        final loja = await _servicoDeRotinas.store;
        final rotina = loja.porNome(nome);
        if (rotina == null) {
          return ResultadoTarefa(
            ok: false,
            acao: 'executar rotina',
            mensagem: 'Não achei nenhuma rotina com esse nome.',
          );
        }
        final feito = await _servicoDeRotinas.executarAgora(rotina);
        return ResultadoTarefa(
          ok: feito.ok,
          acao: 'executar rotina ${rotina.nome}',
          mensagem: feito.mensagem,
        );
      }
      final criada = await _servicoDeRotinas.criarPorVoz(texto);
      if (criada == null) {
        return ResultadoTarefa(
          ok: false,
          acao: 'criar rotina',
          mensagem: 'Para criar a rotina eu preciso do nome e do horário. '
              'Por exemplo: “cria uma rotina boa noite às 22h30 que fala boa '
              'noite e pausa a música”.',
        );
      }
      return ResultadoTarefa(
        ok: true,
        acao: 'criar rotina ${criada.nome}',
        mensagem: 'Rotina ${criada.nome} criada para as ${criada.horario}, '
            '${criada.quando}, com ${criada.passos.length} '
            '${criada.passos.length == 1 ? 'passo' : 'passos'}. O alarme '
            'toca mesmo com o app fechado; os passos rodam quando o app abrir '
            'ou quando você tocar no aviso.',
      );
    } catch (_) {
      return ResultadoTarefa(
        ok: false,
        acao: 'rotina',
        mensagem: 'Não consegui falar com o agendador do Android agora.',
      );
    }
  }

  /// Liga para o destino e só confirma quando o Android discou.
  ///
  /// Sem a permissão de telefone, o Android abre o discador e avisa que não
  /// ligou (item 4.2, bloco 182). A frase vem do núcleo; a mensagem do Android
  /// é mantida quando ele confirmou a ligação ou recusou com motivo próprio.
  Future<ResultadoTarefa> _ligar(
    PedidoLigacao ligacao,
    String destino,
    Execucao execucao,
  ) async {
    final acao = ligacao.chip == null
        ? 'ligar para $destino'
        : 'ligar para $destino pelo chip ${ligacao.chip}';
    execucao.concluir(Etapa.preparar);
    try {
      final resultado = await _aparelho.ligar(destino, chip: ligacao.chip);
      final situacao = situacaoDaLigacao(resultado);
      final confirmada = ligacaoConfirmada(situacao);
      _registrarEfeitoDaLigacao(execucao, resultado, situacao);
      return ResultadoTarefa(
        ok: confirmada,
        acao: acao,
        mensagem: relatarLigacao(
          situacao: situacao,
          destino: destino,
          mensagem: resultado.mensagem,
        ),
        caminho: execucao.caminho,
      );
    } catch (erro) {
      final motivo = erro is AparelhoIndisponivel
          ? erro.mensagem
          : 'O Android não deixou iniciar a ligação.';
      execucao.falharEm(motivo);
      return ResultadoTarefa(
        ok: false,
        acao: acao,
        mensagem: motivo,
        caminho: execucao.caminho,
      );
    }
  }

  /// Marca no plano da ligação onde ela parou.
  ///
  /// Discou: o caminho termina. Só o discador abriu: falha em verificar o
  /// efeito, porque a chamada não começou. Sem discador ou recusa do Android:
  /// falha em achar o alvo, porque nada foi aberto.
  void _registrarEfeitoDaLigacao(
    Execucao execucao,
    ResultadoAparelho resultado,
    SituacaoDaLigacao situacao,
  ) {
    if (ligacaoConfirmada(situacao)) {
      while (execucao.concluir()) {}
      return;
    }
    if (situacao == SituacaoDaLigacao.discador) {
      execucao.concluir(Etapa.acharAlvo);
      execucao.concluir(Etapa.abrir);
      execucao.falharEm(explicacaoDaLigacao(situacao));
      return;
    }
    if (situacao == SituacaoDaLigacao.recusaDoAndroid ||
        situacao == SituacaoDaLigacao.discadorIndisponivel) {
      execucao.falharEm(resultado.mensagem.isEmpty
          ? explicacaoDaLigacao(situacao)
          : resultado.mensagem);
      return;
    }
    execucao.falharEm(explicacaoDaLigacao(situacao));
  }

  /// Toca a faixa pedida e só confirma quando a sessão de mídia confere.
  ///
  /// `MEDIA_PLAY_FROM_SEARCH` é pedido, não garantia: quando o Android volta
  /// sem confirmar, a busca do Spotify pode ter aberto; o Android então toca
  /// no primeiro resultado que confere com o título e confere a sessão de
  /// novo (bloco 181). A frase vem do núcleo, com a situação que o Android
  /// devolveu.
  Future<ResultadoTarefa> _tocarFaixa(
      PedidoSpotify pedido, String texto) async {
    final execucao = Execucao(
      PlanoDeExecucao.musica(
        acao: pedido.resumo,
        alvo: pedido.faixa,
        tocar: true,
      ),
      pedido: texto.trim(),
    );
    execucao.concluir(Etapa.preparar);
    try {
      final resultado = await _aparelho.spotify(pedido);
      final situacao = situacaoDaFaixa(resultado);
      final confirmada = faixaConfirmada(situacao);
      _registrarEfeitoDaFaixa(execucao, resultado, situacao);
      return ResultadoTarefa(
        ok: confirmada,
        acao: pedido.resumo,
        mensagem: relatarFaixa(
          situacao: situacao,
          faixa: pedido.faixa,
          app: pedido.nomeDoApp,
          recusa: resultado.mensagem,
        ),
        caminho: execucao.caminho,
      );
    } catch (erro) {
      final motivo = erro is AparelhoIndisponivel
          ? erro.mensagem
          : 'O Android não deixou controlar a música.';
      execucao.falharEm(motivo);
      return ResultadoTarefa(
        ok: false,
        acao: pedido.resumo,
        mensagem: motivo,
        caminho: execucao.caminho,
      );
    }
  }

  /// Marca no plano da faixa onde o pedido parou.
  ///
  /// Confirmada, o caminho termina. Sem confirmação, o caminho mostra o ponto
  /// certo: falha ao verificar o efeito quando o toque no resultado saiu sem
  /// a sessão confirmar; falha no toque quando nada foi tocado; e falha em
  /// preparar quando o Android nem confirmou a faixa e não mandou situação.
  void _registrarEfeitoDaFaixa(
    Execucao execucao,
    ResultadoAparelho resultado,
    SituacaoDaFaixa situacao,
  ) {
    if (faixaConfirmada(situacao)) {
      while (execucao.concluir()) {}
      return;
    }
    if (resultado.ok || situacao != SituacaoDaFaixa.recusaDoAndroid) {
      execucao.concluir(Etapa.acharAlvo);
      execucao.concluir(Etapa.abrir);
      if (situacao == SituacaoDaFaixa.tocadaSemConfirmacao) {
        execucao.concluir(Etapa.tocar);
        execucao.falharEm(explicacaoDaFaixa(situacao));
        return;
      }
      execucao.falharEm(explicacaoDaFaixa(situacao));
      return;
    }
    execucao.falharEm(resultado.mensagem.isEmpty
        ? 'o Android não confirmou a faixa'
        : resultado.mensagem);
  }

  /// Continua a música — ou abre o app certo e dá play quando nada toca.
  ///
  /// A decisão usa o estado lido do Android: pausa e ausência de sessão pedem
  /// play; sem estado legível, o pedido de “continuar” segue como antes, para
  /// o Dart não inventar que nada está tocando.
  Future<ResultadoTarefa> _continuarMusica(
      PedidoSpotify pedido, String texto) async {
    final estado = await _estadoDaMusica();
    if (estado != null && estado.precisaPlay) {
      return _retomar(
        RetomadaDeMusica(app: appDeMusicaPorPacote(estado.pacote)),
        texto,
      );
    }
    return _rodar(
      acao: pedido.resumo,
      execucao: Execucao(
        PlanoDeExecucao.musica(acao: pedido.resumo, alvo: pedido.faixa),
        pedido: texto.trim(),
      ),
      chamada: () => _aparelho.spotify(pedido),
      recusa: 'O Android não deixou controlar a música.',
    );
  }

  /// Abre o app de música e manda play uma vez.
  ///
  /// O app vem do pedido, senão da sessão aberta, senão do primeiro instalado.
  /// Pedido explícito de app que não existe recusa: nada é trocado por outro.
  Future<ResultadoTarefa> _retomar(RetomadaDeMusica pedido, String texto) async {
    List<String> instalados;
    try {
      instalados = await _aparelho.appsDeMusicaInstalados();
    } on AparelhoIndisponivel catch (erro) {
      return ResultadoTarefa(
        ok: false, acao: pedido.resumo, mensagem: erro.mensagem);
    } catch (_) {
      return ResultadoTarefa(
        ok: false,
        acao: pedido.resumo,
        mensagem: 'Não consegui ver os apps de música instalados.',
      );
    }
    final escolha = escolherAppDeMusica(
      instalados: instalados,
      citado: pedido.app,
    );
    if (!escolha.escolhido) {
      return ResultadoTarefa(
          ok: false, acao: pedido.resumo, mensagem: escolha.recusa);
    }
    final app = escolha.app!;
    final acao = 'dar play no ${app.nome}';
    return _rodar(
      acao: acao,
      execucao: Execucao(
        PlanoDeExecucao.musica(acao: acao, alvo: ''),
        pedido: texto.trim(),
      ),
      chamada: () => _aparelho.tocarMusica(app.pacote),
      recusa: 'O Android não deixou dar play.',
    );
  }

  /// Cancela fala, música e automação uma vez só (bloco 197).
  ///
  /// A música só é pausada quando a sessão de mídia confirma que está tocando;
  /// sem estado legível nada é dito como pausado. A frase vem do núcleo e só
  /// relata sucesso do que realmente parou.
  Future<ResultadoTarefa> _pararTudo() async {
    // Bloco 7B: “para tudo” também aciona a parada de emergência do laço de
    // agente; se não houver laço rodando, a próxima execução limpa a marca.
    ParadaDeEmergencia.parar();
    final estado = await _estadoDaMusica();
    final musicaTocando = estado?.tocando == true;
    final plano = PlanoDoParar.de(musicaTocando: musicaTocando);
    var falaOk = false;
    var musicaOk = true;
    var automacaoOk = false;
    try {
      falaOk = await _pararFala();
    } catch (_) {
      falaOk = false;
    }
    if (musicaTocando) {
      try {
        final resposta =
            await _aparelho.spotify(const PedidoSpotify(AcaoSpotify.pausar));
        musicaOk = resposta.ok;
      } catch (_) {
        musicaOk = false;
      }
    }
    try {
      automacaoOk = await _pararAutomacao();
    } catch (_) {
      automacaoOk = false;
    }
    return ResultadoTarefa(
      ok: falaOk && musicaOk && automacaoOk,
      acao: 'parar tudo',
      mensagem: relatarPararTudo(
        plano,
        falaOk: falaOk,
        musicaOk: musicaOk,
        automacaoOk: automacaoOk,
      ),
    );
  }

  /// Estado da sessão lido do Android; `null` quando não deu para ler.
  Future<EstadoDaMusica?> _estadoDaMusica() async {
    try {
      final atual = await _aparelho.midiaAtual();
      return EstadoDaMusica.deMapa(atual.detalhes['estado']);
    } catch (_) {
      return null;
    }
  }

  /// O que está tocando, playlist e fila — o resto da música fica no Spotify.
  Future<ResultadoTarefa> _midia(PedidoDeMidia pedido) async {
    switch (pedido.tipo) {
      case TipoDeMidia.estado:
        // Só leitura: não manda nada ao player, então o plano não passa por
        // "abrir"; ele lê a sessão de mídia e confere o que veio.
        return _rodar(
          acao: pedido.resumo,
          execucao: _planoDeMidia(pedido, soLeitura: true),
          chamada: _aparelho.midiaAtual,
          recusa: 'O Android não informou o que está tocando.',
        );
      case TipoDeMidia.playlist:
        return _rodar(
          acao: pedido.resumo,
          execucao: _planoDeMidia(pedido),
          chamada: () => _aparelho.spotify(PedidoSpotify(AcaoSpotify.tocar,
              faixa: 'playlist ${pedido.alvo}')),
          recusa: 'O Spotify não abriu a playlist.',
        );
      case TipoDeMidia.enfileirar:
        final nome = pedido.alvo.isEmpty ? 'essa música' : '"${pedido.alvo}"';
        final execucao = _planoDeMidia(pedido)
          ..falharEm(
              'a fila do Spotify não é controlável por fora do app, '
              'então nada foi enfileirado',
              etapa: Etapa.preparar);
        return ResultadoTarefa(
          ok: false,
          acao: pedido.resumo,
          mensagem: 'O Android não deixa enfileirar música por fora do Spotify: '
              'a fila é só do app. Se quiser, diga “toca $nome” que eu coloco '
              'para tocar agora.',
          caminho: execucao.caminho,
        );
    }
  }

  /// Plano da música, com o pedido registrado para o histórico.
  Execucao _planoDeMidia(PedidoDeMidia pedido, {bool soLeitura = false}) {
    return Execucao(
      PlanoDeExecucao.musica(
        acao: pedido.resumo,
        alvo: pedido.alvo,
        soLeitura: soLeitura,
      ),
      pedido: pedido.resumo,
    );
  }

  /// Pedido de núcleo no texto, se houver.
  static bool? pedidoDeNucleo(String texto) => pedidoNucleo(texto);

  Future<ResultadoTarefa> _rodar({
    required String acao,
    required Future<ResultadoAparelho> Function() chamada,
    required String recusa,
    Execucao? execucao,
  }) async {
    execucao?.concluir(Etapa.preparar);
    try {
      final resultado = await chamada();
      _registrarEfeito(execucao, resultado);
      return ResultadoTarefa(
        ok: resultado.ok,
        acao: acao,
        mensagem: resultado.mensagem.isEmpty ? recusa : resultado.mensagem,
        caminho: execucao?.caminho ?? '',
      );
    } catch (erro) {
      final motivo = erro is AparelhoIndisponivel ? erro.mensagem : recusa;
      execucao?.falharEm(motivo);
      return ResultadoTarefa(
        ok: false,
        acao: acao,
        mensagem: motivo,
        caminho: execucao?.caminho ?? '',
      );
    }
  }

  /// Recusa do modo tático: nada foi pedido ao Android, e a frase diz por quê.
  ResultadoTarefa _recusado(String motivo, String acao) =>
      ResultadoTarefa(ok: false, acao: acao, mensagem: motivo);

  /// Marca no plano o que o Android confirmou — e o que ele **não** confirmou.
  ///
  /// A regra da Fase 1 é esta: só se cumpre `verificarEfeito` com o efeito
  /// observado. Quando o app de mensagem abre a conversa mas não envia
  /// (`enviado: false`), o caminho para antes do toque e a execução falha com o
  /// motivo — em vez de dizer que a mensagem saiu.
  void _registrarEfeito(Execucao? execucao, ResultadoAparelho resultado) {
    if (execucao == null) return;
    final pendencia = _pendenciaDoResultado(resultado);
    if (resultado.ok && pendencia == null) {
      while (execucao.concluir()) {}
      return;
    }
    if (resultado.ok) {
      // Abriu/preparou, mas o efeito não existe: para antes do toque.
      while (execucao.atual != null &&
          execucao.atual != Etapa.tocar &&
          execucao.atual != Etapa.verificarEfeito) {
        if (!execucao.concluir()) break;
      }
      execucao.falharEm(pendencia ?? 'o efeito não foi confirmado');
      return;
    }
    execucao.falharEm(
        resultado.mensagem.isEmpty ? 'o Android não concluiu a ação' : resultado.mensagem);
  }

  /// `null` quando o efeito está confirmado; senão, o que faltou.
  String? _pendenciaDoResultado(ResultadoAparelho resultado) {
    if (resultado.detalhes['enviado'] == false) {
      return 'o app abriu a conversa, mas o Android não confirmou o envio';
    }
    return null;
  }

  /// Texto depois de “rotina”, sem artigo e sem pontuação.
  static String _depoisDoMarcador(String texto, RegExp marcador) {
    final achado = marcador.firstMatch(_semAcento(texto));
    if (achado == null) return '';
    final resto = texto.substring(
        achado.end > texto.length ? texto.length : achado.end);
    return resto
        .replaceFirst(RegExp(r'^\s*(a|o|as|os)\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'^\s*[,.;:!?]+\s*'), '')
        .replaceAll(RegExp(r'[\s.!?,;]+$'), '')
        .trim();
  }

  static String _semAcento(String texto) {
    const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
    const para = 'aaaaaeeeeiiiiooooouuuuc';
    final saida = StringBuffer();
    for (final rune in texto.toLowerCase().runes) {
      final caractere = String.fromCharCode(rune);
      final indice = de.indexOf(caractere);
      saida.write(indice < 0 ? caractere : para[indice]);
    }
    return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
