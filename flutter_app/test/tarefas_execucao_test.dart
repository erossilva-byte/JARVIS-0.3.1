import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/modo_tatico.dart';
import 'package:jarvis_nova/core/pedido_app.dart';
import 'package:jarvis_nova/services/abrir_app.dart';
import 'package:jarvis_nova/services/aparelho_service.dart';
import 'package:jarvis_nova/services/tarefas_da_voz.dart';

/// Aparelho falso: devolve o que o teste manda, sem canal Android.
class _AparelhoFalso extends AparelhoService {
  _AparelhoFalso({
    this.ligarOk = true,
    this.envioOk = true,
    this.enviado = true,
    this.aberturaOk = true,
  });

  final bool ligarOk;
  final bool envioOk;
  final bool enviado;
  final bool aberturaOk;

  /// Situação do início da rota devolvida pelo Android falso (bloco 180).
  /// `null` simula Android antigo, que não manda o campo.
  String? situacaoDaRota = 'iniciado';

  final ligacoes = <String>[];
  final chipsUsados = <int?>[];
  final mensagens = <PedidoMensagem>[];
  final faixas = <PedidoSpotify>[];
  final aberturas = <PedidoAppAcao>[];

  /// Apps de música que o Android "vê" instalados (bloco 177).
  List<String> appsMusica = const ['com.spotify.music'];

  /// Pacotes que receberam a ordem de tocar.
  final plays = <String>[];

  /// O Android só encerra a chamada quando [encerrarOk] é verdadeiro.
  bool encerrarOk = true;
  int encerramentos = 0;

  /// Estado da sessão devolvido por [midiaAtual]; vazio não é estado lido.
  Map<String, Object?> estadoMidia = const {};

  /// Apelidos já ensinados no aparelho (Fase 2 corrige o destino com eles).
  Map<String, String> apelidosSalvos = const {};

  /// Motivo do envio assistido e número de tentativas (bloco 179).
  String? motivoDoEnvio;
  int tentativasDoEnvio = 1;

  /// Situação da faixa devolvida pelo Android falso (bloco 181).
  /// `null` simula o Android antigo, que não manda o campo.
  String? situacaoDaFaixa;

  /// O Android recusou o pedido de tocar a faixa (bloco 181).
  bool faixaOk = true;

  /// Situação da ligação devolvida pelo Android falso (bloco 182).
  /// `null` simula o Android antigo, que não manda o campo.
  String? situacaoDaLigacao;

  @override
  Future<Map<String, String>> apelidos() async => apelidosSalvos;

  @override
  Future<List<NotificacaoAparelho>> notificacoes({int limite = 30}) async =>
      const [];

  @override
  Future<List<AppMensagem>> appsDisponiveis() async => appsMensagem;

  @override
  Future<ResultadoAparelho> midiaAtual() async => ResultadoAparelho(
        ok: true,
        mensagem: 'Tocando "Tempo Perdido", do Legião Urbana.',
        detalhes: estadoMidia.isEmpty
            ? const {}
            : {'estado': estadoMidia},
      );

  @override
  Future<List<String>> appsDeMusicaInstalados() async => appsMusica;

  @override
  Future<ResultadoAparelho> encerrarLigacao() async {
    encerramentos++;
    return ResultadoAparelho(
      ok: encerrarOk,
      mensagem: encerrarOk
          ? 'Ligação encerrada. O Android confirmou que não há mais chamada ativa.'
          : 'Não há chamada ativa para encerrar.',
    );
  }

  @override
  Future<ResultadoAparelho> tocarMusica(String pacote) async {
    plays.add(pacote);
    return ResultadoAparelho(
      ok: true,
      mensagem: 'Abri o app e mandei tocar. Tocando "Tempo Perdido", no Spotify. '
          'O play foi confirmado pela sessão de mídia.',
    );
  }

  @override
  Future<ResultadoAparelho> spotify(PedidoSpotify pedido) async {
    faixas.add(pedido);
    if (pedido.acao == AcaoSpotify.tocar && situacaoDaFaixa != null) {
      return ResultadoAparelho(
        ok: situacaoDaFaixa == 'confirmada',
        mensagem: 'Tocando "${pedido.faixa}" no Spotify.',
        detalhes: {'situacao': situacaoDaFaixa},
      );
    }
    if (pedido.acao == AcaoSpotify.tocar && !faixaOk) {
      return const ResultadoAparelho(
        ok: false,
        mensagem: 'O Spotify não está instalado ou não aceitou o pedido.',
      );
    }
    return ResultadoAparelho(
      ok: true,
      mensagem: 'Tocando a playlist ${pedido.faixa} no Spotify.',
    );
  }

  @override
  Future<ResultadoAparelho> abrirComAcao(PedidoAppAcao pedido) async {
    aberturas.add(pedido);
    return ResultadoAparelho(
      ok: aberturaOk,
      mensagem: aberturaOk
          ? 'Abri o ${pedido.app.rotulo} em ${pedido.alvo}.'
          : 'O Android não aceitou abrir o ${pedido.app.rotulo}.',
      detalhes: aberturaOk && situacaoDaRota != null
          ? {'situacao': situacaoDaRota}
          : const {},
    );
  }

  @override
  Future<ResultadoAparelho> ligar(String destino, {int? chip}) async {
    ligacoes.add(destino);
    chipsUsados.add(chip);
    final situacao = situacaoDaLigacao;
    final ok = situacao == null ? ligarOk : situacao == 'discou';
    final mensagem = !ok && situacao == null
        ? 'Não achei o número de $destino nos contatos.'
        : ok
            ? (chip == null
                ? 'Discando para $destino.'
                : 'Pedi a ligação para $destino pelo chip $chip.')
            : (situacao == 'discador'
                ? 'Não liguei para $destino: a permissão de telefone foi '
                    'negada. Abri o discador com o número (11999998888); '
                    'toque em ligar para completar.'
                : 'O Android não discou $destino.');
    return ResultadoAparelho(
      ok: ok,
      mensagem: mensagem,
      detalhes: situacao == null ? const {} : {'situacao': situacao},
    );
  }

  @override
  Future<ResultadoAparelho> enviarMensagem(PedidoMensagem pedido) async {
    mensagens.add(pedido);
    return ResultadoAparelho(
      ok: envioOk,
      mensagem: envioOk
          ? (enviado
              ? 'Mensagem enviada para ${pedido.destino} no ${pedido.app.nome}, sem toque.'
              : 'Abri o ${pedido.app.nome} para ${pedido.destino} com o texto exato. '
                  'O app não aceitou o envio silencioso.')
          : 'O Android não deixou preparar a mensagem.',
      detalhes: {
        'enviado': enviado,
        if (motivoDoEnvio != null) 'motivo': motivoDoEnvio,
        if (tentativasDoEnvio != 1) 'tentativas': tentativasDoEnvio,
      },
    );
  }
}

void main() {
  test('ligação percorre preparar → alvo → abrir → efeito → relatar', () async {
    final aparelho = _AparelhoFalso();
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas.executar('liga para a Ana');

    expect(resultado, isNotNull);
    expect(resultado!.ok, isTrue);
    expect(aparelho.ligacoes, ['Ana']);
    expect(
      resultado.caminho,
      'preparar → achar o alvo → abrir → verificar o efeito → relatar',
      reason: 'a ligação não tem toque: o caminho não pode inventar essa etapa',
    );
  });

  test('liga pelo chip 2 e passa o chip ao Android', () async {
    final aparelho = _AparelhoFalso();
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas.executar('liga para a Ana no chip 2');

    expect(resultado!.ok, isTrue);
    expect(aparelho.ligacoes, ['Ana'],
        reason: 'a marca do chip não pode entrar no nome do contato');
    expect(aparelho.chipsUsados, [2]);
    expect(resultado.acao, 'ligar para Ana pelo chip 2');
  });

  test('chip 3 recusa sem discar em nenhum chip', () async {
    final aparelho = _AparelhoFalso();
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas.executar('liga para a Ana no chip 3');

    expect(resultado!.ok, isFalse);
    expect(resultado.mensagem, contains('só escolhe o chip 1'));
    expect(aparelho.ligacoes, isEmpty,
        reason: 'chip inexistente não cai no chip padrão');
    expect(resultado.acao, contains('recusada'));
  });

  test('ligação sem contato para na etapa certa e diz o motivo', () async {
    final aparelho = _AparelhoFalso(ligarOk: false);
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas.executar('liga para a Ana');

    expect(resultado!.ok, isFalse);
    // A falha para onde o caminho parou: o contato não foi encontrado, então
    // nenhuma etapa depois de "achar o alvo" pode aparecer como cumprida.
    expect(resultado.caminho, 'preparar → achar o alvo (parou)');
    expect(resultado.mensagem, contains('Não achei o número'));
  });

  test('mensagem enviada cumpre o caminho inteiro, com toque', () async {
    final aparelho = _AparelhoFalso();
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas
        .executar('manda mensagem para a Ana no WhatsApp dizendo chego às 9');

    expect(resultado!.ok, isTrue);
    expect(aparelho.mensagens, hasLength(1));
    expect(aparelho.mensagens.single.texto, 'chego às 9');
    expect(
      resultado.caminho,
      'preparar → abrir → achar o alvo → conferir → tocar → '
      'verificar o efeito → relatar',
    );
  });

  test('conversa aberta sem envio para antes do toque', () async {
    // O Android abriu a conversa e não confirmou o envio: `ok` é do Android,
    // mas o caminho não pode dizer que o efeito foi verificado.
    final aparelho = _AparelhoFalso(enviado: false);
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas
        .executar('manda mensagem para a Ana no WhatsApp dizendo chego às 9');

    expect(resultado!.caminho, 'preparar → abrir → achar o alvo → conferir → '
        'tocar (parou)');
    expect(resultado.caminho, isNot(contains('verificar o efeito')));
    expect(resultado.mensagem, isNotEmpty);
  });

  test('mensagem recusada para na abertura com o motivo do Android', () async {
    final aparelho = _AparelhoFalso(envioOk: false);
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas
        .executar('manda mensagem para a Ana no WhatsApp dizendo chego às 9');

    expect(resultado!.ok, isFalse);
    expect(resultado.caminho, contains('(parou)'));
    expect(resultado.mensagem, contains('não deixou preparar'));
  });

  test('o que está tocando lê a sessão, sem etapa de abrir', () async {
    final aparelho = _AparelhoFalso();
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas.executar('o que está tocando?');

    expect(resultado!.ok, isTrue);
    expect(resultado.caminho, 'preparar → conferir → verificar o efeito → relatar');
    expect(resultado.mensagem, contains('Tempo Perdido'));
  });

  test('playlist manda a ação ao player e confirma que ele aceitou', () async {
    final aparelho = _AparelhoFalso();
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas.executar('toca a playlist rock nacional');

    expect(resultado!.ok, isTrue);
    expect(aparelho.faixas, hasLength(1));
    expect(
      resultado.caminho,
      'preparar → achar o alvo → abrir → verificar o efeito → relatar',
    );
  });

  test('enfileirar é recusado sem nada tocar no player', () async {
    final aparelho = _AparelhoFalso();
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas.executar('enfileira Legião Urbana');

    expect(resultado!.ok, isFalse);
    expect(aparelho.faixas, isEmpty);
    expect(resultado.caminho, 'preparar (parou)');
    expect(resultado.mensagem, contains('fila'));
  });

  test('rota entrega o destino ao app de navegação', () async {
    final aparelho = _AparelhoFalso();
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas.executar('me leva até o mercado municipal');

    expect(resultado!.ok, isTrue);
    expect(aparelho.aberturas, hasLength(1));
    expect(
      resultado.caminho,
      'preparar → achar o alvo → abrir → tocar → verificar o efeito → relatar',
    );
  });

  group('início da rota (bloco 180)', () {
    test('rota com Iniciar tocado confirma a navegação', () async {
      final aparelho = _AparelhoFalso()..situacaoDaRota = 'iniciado';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('me leva até o mercado');

      expect(resultado!.ok, isTrue);
      expect(resultado.mensagem, contains('«Iniciar»'));
      expect(resultado.mensagem, contains('a navegação começou'));
      expect(
        resultado.caminho,
        'preparar → achar o alvo → abrir → tocar → verificar o efeito → relatar',
      );
    });

    test('rota já navegando vale sem tocar em Iniciar', () async {
      final aparelho = _AparelhoFalso()..situacaoDaRota = 'ja_navegando';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('me leva até o mercado');

      expect(resultado!.ok, isTrue);
      expect(resultado.mensagem, contains('já estava em andamento'));
    });

    test('rota sem botão Iniciar não afirma que começou', () async {
      final aparelho = _AparelhoFalso()..situacaoDaRota = 'sem_botao';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('me leva até o mercado');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('não achei o botão «Iniciar»'));
      expect(resultado.mensagem, contains('toque em «Iniciar»'));
      expect(resultado.caminho, 'preparar → achar o alvo → abrir → tocar (parou)');
    });

    test('rota com toque recusado diz que o app recusou', () async {
      final aparelho = _AparelhoFalso()..situacaoDaRota = 'recusado';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('me leva até o mercado');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('o app recusou o toque'));
      expect(resultado.caminho, 'preparar → achar o alvo → abrir → tocar (parou)');
    });

    test('rota com toque sem confirmação para em verificar o efeito', () async {
      final aparelho = _AparelhoFalso()..situacaoDaRota = 'sem_confirmacao';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('me leva até o mercado');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('a tela não confirmou'));
      expect(
        resultado.caminho,
        'preparar → achar o alvo → abrir → tocar → verificar o efeito (parou)',
      );
    });

    test('rota sem acessibilidade diz o que falta e não inventa sucesso', () async {
      final aparelho = _AparelhoFalso()..situacaoDaRota = 'sem_servico';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('me leva até o mercado');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('acessibilidade'));
      expect(resultado.mensagem, contains('não toquei em «Iniciar»'));
      expect(resultado.caminho, 'preparar → achar o alvo → abrir → tocar (parou)');
    });

    test('rota recusada pelo Android mantém a mensagem dele', () async {
      final aparelho = _AparelhoFalso(aberturaOk: false);
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('me leva até o mercado');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('não aceitou abrir'));
      expect(resultado.caminho, 'preparar → achar o alvo (parou)');
    });

    test('rota com Android antigo não afirma que começou', () async {
      final aparelho = _AparelhoFalso()..situacaoDaRota = null;
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('me leva até o mercado');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('não confirmou que a navegação começou'));
      expect(resultado.caminho, 'preparar → achar o alvo → abrir → tocar (parou)');
    });
  });

  test('abrir app na conversa percorre o caminho inteiro', () async {
    final aparelho = _AparelhoFalso();

    final resultado = await AbrirAppComAcao.executar(
      'abre o WhatsApp na conversa da Ana',
      aparelho: aparelho,
    );

    expect(resultado!.ok, isTrue);
    expect(aparelho.aberturas, hasLength(1));
    expect(
      resultado.caminho,
      'preparar → achar o alvo → abrir → verificar o efeito → relatar',
    );
  });

  test('abrir app recusado para no ponto certo e diz o motivo', () async {
    final aparelho = _AparelhoFalso(aberturaOk: false);

    final resultado = await AbrirAppComAcao.executar(
      'abre o WhatsApp na conversa da Ana',
      aparelho: aparelho,
    );

    expect(resultado!.ok, isFalse);
    expect(resultado.caminho, 'preparar → achar o alvo (parou)');
  });

  test('apelido ensinado corrige o nome dito antes de ligar', () async {
    final aparelho = _AparelhoFalso()..apelidosSalvos = {'bias': 'Bia'};
    final tarefas = TarefasDaVoz(aparelho: aparelho);
    await tarefas.carregarApelidos();

    final resultado = await tarefas.executar('liga para a Bias');

    expect(resultado!.ok, isTrue);
    expect(aparelho.ligacoes, ['Bia'],
        reason: 'o apelido «bias» deveria virar o nome salvo antes de discar');
  });

  test('apelido corrige o destinatário da mensagem', () async {
    final aparelho = _AparelhoFalso()..apelidosSalvos = {'bias': 'Bia'};
    final tarefas = TarefasDaVoz(aparelho: aparelho);
    await tarefas.carregarApelidos();

    await tarefas
        .executar('manda mensagem para a Bias no WhatsApp dizendo chego às 9');

    expect(aparelho.mensagens.single.destino, 'Bia');
  });

  test('frase fora do léxico com verbo e apelido vira pergunta, não IA',
      () async {
    final aparelho = _AparelhoFalso()..apelidosSalvos = {'bias': 'Bia'};
    final tarefas = TarefasDaVoz(aparelho: aparelho);
    await tarefas.carregarApelidos();

    final resultado = await tarefas.executar('chamei pra Bias');

    expect(resultado, isNotNull);
    expect(resultado!.mensagem, 'Quis dizer ligar para Bia?');
    expect(aparelho.ligacoes, isEmpty,
        reason: 'sugestão não pode discar sem confirmação');
  });

  test('texto que não é tarefa não ganha caminho inventado', () async {
    final aparelho = _AparelhoFalso();
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final resultado = await tarefas.executar('qual é a capital da França?');

    expect(resultado, isNull);
  });

  group('portão do modo tático', () {
    setUp(ModoTaticoAtivo.reiniciarParaTeste);
    tearDown(ModoTaticoAtivo.reiniciarParaTeste);

    test('Estudos recusa ligação sem tocar no Android', () async {
      ModoTaticoAtivo.definir(ModoTatico.estudos);
      final aparelho = _AparelhoFalso();
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('liga para a Bia');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('modo Estudos'));
      expect(resultado.mensagem, contains('modo Livre'));
      expect(aparelho.ligacoes, isEmpty,
          reason: 'o Android não pode receber o pedido');
      expect(resultado.caminho, isEmpty);
    });

    test('Engenharia recusa mensagem antes de abrir o app', () async {
      ModoTaticoAtivo.definir(ModoTatico.engenharia);
      final aparelho = _AparelhoFalso();
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas
          .executar('manda mensagem para a Bia no WhatsApp dizendo oi');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('Engenharia'));
      expect(aparelho.mensagens, isEmpty);
    });

    test('Engenharia recusa música; Casa libera', () async {
      ModoTaticoAtivo.definir(ModoTatico.engenharia);
      final aparelho = _AparelhoFalso();
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final recusou =
          await tarefas.executar('toca a playlist rock nacional');

      expect(recusou!.ok, isFalse);
      expect(recusou.mensagem, contains('música e áudio'));
      expect(aparelho.faixas, isEmpty);

      ModoTaticoAtivo.definir(ModoTatico.casa);
      final liberou =
          await tarefas.executar('toca a playlist rock nacional');

      expect(liberou!.ok, isTrue);
      expect(aparelho.faixas, hasLength(1));
    });

    test('Estudos recusa rota e núcleo', () async {
      ModoTaticoAtivo.definir(ModoTatico.estudos);
      final aparelho = _AparelhoFalso();
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final rota = await tarefas.executar('traça rota para o centro');
      expect(rota!.ok, isFalse);
      expect(rota.mensagem, contains('aparelho e tela'));
      expect(aparelho.aberturas, isEmpty);

      final nucleo = await tarefas.nucleo(true, 'ativa o núcleo');
      expect(nucleo.ok, isFalse);
      expect(nucleo.mensagem, contains('Estudos'));
    });
  });

  group('encerrar a ligação por voz (bloco 178)', () {
    setUp(() => ModoTaticoAtivo.definir(ModoTatico.livre));

    test('encerrar percorre preparar → conferir → abrir → efeito → relatar',
        () async {
      final aparelho = _AparelhoFalso();
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('desliga a ligação');

      expect(resultado, isNotNull);
      expect(resultado!.ok, isTrue);
      expect(aparelho.encerramentos, 1);
      expect(resultado.mensagem, contains('Ligação encerrada'));
      expect(
        resultado.caminho,
        'preparar → conferir → abrir → verificar o efeito → relatar',
        reason: 'encerrar não tem toque: o caminho não pode inventar essa etapa',
      );
    });

    test('sem chamada ativa nada é dado como encerrado', () async {
      final aparelho = _AparelhoFalso()..encerrarOk = false;
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('encerra a chamada');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('Não há chamada ativa'));
      expect(resultado.caminho, 'preparar → conferir (parou)',
          reason: 'sem chamada ativa o caminho para na conferência');
    });

    test('desliga a lanterna não encerra ligação', () async {
      final aparelho = _AparelhoFalso();
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('desliga a lanterna');

      expect(resultado, isNull,
          reason: 'lanterna é comando do aparelho, não ligação');
      expect(aparelho.encerramentos, 0);
    });
  });

  group('retentativa do envio (bloco 179)', () {
    setUp(() => ModoTaticoAtivo.definir(ModoTatico.livre));

    test('duas tentativas sem botão dizem o porquê e param no toque',
        () async {
      final aparelho = _AparelhoFalso(enviado: false)
        ..motivoDoEnvio = 'sem_botao'
        ..tentativasDoEnvio = 2;
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas
          .executar('manda mensagem para a Ana no WhatsApp dizendo chego às 9');

      expect(resultado, isNotNull);
      expect(resultado!.ok, isFalse,
          reason: 'sem confirmação de envio não pode ser sucesso');
      expect(aparelho.mensagens, hasLength(1),
          reason: 'as duas tentativas são do Android, na mesma conversa');
      expect(resultado.mensagem, contains('Tentei 2 vezes'));
      expect(resultado.mensagem, contains('botão Enviar'));
      expect(resultado.mensagem, contains('Ana'));
      expect(resultado.mensagem, contains('WhatsApp'));
      expect(resultado.caminho,
          'preparar → abrir → achar o alvo → conferir → tocar (parou)');
    });

    test('envio desligado relata o motivo e ensina a resolver', () async {
      final aparelho = _AparelhoFalso(enviado: false)
        ..motivoDoEnvio = 'desligado'
        ..tentativasDoEnvio = 1;
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas
          .executar('manda mensagem para a Ana no WhatsApp dizendo chego às 9');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, startsWith('Não enviei'));
      expect(resultado.mensagem, isNot(contains('Tentei 2 vezes')));
      expect(resultado.mensagem, contains('desligado'));
      expect(resultado.mensagem, contains('configurações de acessibilidade'));
      expect(resultado.caminho, contains('(parou)'));
    });

    test('toque recusado em duas tentativas relata a recusa', () async {
      final aparelho = _AparelhoFalso(enviado: false)
        ..motivoDoEnvio = 'recusado'
        ..tentativasDoEnvio = 2;
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas
          .executar('manda mensagem para a Ana no WhatsApp dizendo chego às 9');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('Tentei 2 vezes'));
      expect(resultado.mensagem, contains('recusou o toque'));
    });

    test('Android recusando a conversa não ganha frase de tentativa', () async {
      final aparelho = _AparelhoFalso(envioOk: false);
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas
          .executar('manda mensagem para a Ana no WhatsApp dizendo chego às 9');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('não deixou preparar'));
      expect(resultado.mensagem, isNot(contains('Tentei')));
    });
  });

  group('app de música e play (bloco 177)', () {
    setUp(() => ModoTaticoAtivo.definir(ModoTatico.livre));

    test('nada tocando: abre o app certo e dá play', () async {
      final aparelho = _AparelhoFalso()
        ..estadoMidia = const {'disponivel': false, 'tocando': false};
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('dá play');

      expect(resultado, isNotNull);
      expect(resultado!.ok, isTrue);
      expect(aparelho.plays, ['com.spotify.music'],
          reason: 'sem sessão, o app padrão instalado recebe o play');
      expect(aparelho.faixas, isEmpty,
          reason: 'dar play não pode virar busca de faixa');
      expect(
        resultado.caminho,
        'preparar → achar o alvo → abrir → verificar o efeito → relatar',
      );
    });

    test('continua com pausa lida pede play ao app que está aberto', () async {
      final aparelho = _AparelhoFalso()
        ..appsMusica = const ['com.spotify.music', 'deezer.android.app']
        ..estadoMidia = const {
          'disponivel': true,
          'tocando': false,
          'pacote': 'deezer.android.app',
          'titulo': 'Song 2',
        };
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('continua a música');

      expect(resultado!.ok, isTrue);
      expect(aparelho.plays, ['deezer.android.app'],
          reason: 'a sessão aberta vence o Spotify');
      expect(aparelho.faixas, isEmpty,
          reason: 'com pausa, o caminho é play, não o controle antigo');
    });

    test('toca no deezer abre o app citado', () async {
      final aparelho = _AparelhoFalso()
        ..appsMusica = const ['com.spotify.music', 'deezer.android.app']
        ..estadoMidia = const {'disponivel': false, 'tocando': false};
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('toca no deezer');

      expect(resultado!.ok, isTrue);
      expect(aparelho.plays, ['deezer.android.app']);
    });

    test('app citado não instalado recusa sem abrir nada', () async {
      final aparelho = _AparelhoFalso();
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('toca no deezer');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('Deezer'));
      expect(aparelho.plays, isEmpty,
          reason: 'nada pode ser aberto quando o app pedido não existe');
    });

    test('continua com sessão tocando vai ao player, não abre app', () async {
      final aparelho = _AparelhoFalso()
        ..estadoMidia = const {
          'disponivel': true,
          'tocando': true,
          'pacote': 'com.spotify.music',
          'titulo': 'Tempo Perdido',
        };
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('continua a música');

      expect(resultado!.ok, isTrue);
      expect(aparelho.plays, isEmpty);
      expect(aparelho.faixas, hasLength(1));
      expect(aparelho.faixas.first.acao, AcaoSpotify.continuar);
    });
  });

  group('faixa certa na busca (bloco 181)', () {
    test('faixa confirmada pela sessão termina o caminho', () async {
      final aparelho = _AparelhoFalso()..situacaoDaFaixa = 'confirmada';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado =
          await tarefas.executar('toca Tempo Perdido no Spotify');

      expect(resultado!.ok, isTrue);
      expect(resultado.mensagem, contains('Tocando "Tempo Perdido"'));
      expect(resultado.mensagem, contains('sessão de mídia confirmou'));
      expect(aparelho.faixas, hasLength(1));
      expect(aparelho.faixas.first.acao, AcaoSpotify.tocar);
      expect(
        resultado.caminho,
        'preparar → achar o alvo → abrir → tocar → verificar o efeito → relatar',
      );
    });

    test('toque no resultado sem confirmação para em verificar o efeito',
        () async {
      final aparelho = _AparelhoFalso()..situacaoDaFaixa = 'tocado';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado =
          await tarefas.executar('toca Tempo Perdido no Spotify');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('toquei no primeiro resultado'));
      expect(resultado.mensagem, contains('não confirmou'));
      expect(
        resultado.caminho,
        'preparar → achar o alvo → abrir → tocar → verificar o efeito (parou)',
      );
    });

    test('sem resultado na busca não diz que tocou', () async {
      final aparelho = _AparelhoFalso()..situacaoDaFaixa = 'sem_resultado';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado =
          await tarefas.executar('toca Tempo Perdido no Spotify');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('não achei'));
      expect(resultado.mensagem, isNot(contains('toquei')));
      expect(
        resultado.caminho,
        'preparar → achar o alvo → abrir → tocar (parou)',
      );
    });

    test('sem acessibilidade diz o que falta e não inventa sucesso',
        () async {
      final aparelho = _AparelhoFalso()..situacaoDaFaixa = 'sem_servico';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado =
          await tarefas.executar('toca Tempo Perdido no Spotify');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('acessibilidade'));
      expect(resultado.mensagem, contains('Autorize'));
      expect(resultado.caminho, 'preparar → achar o alvo → abrir → tocar (parou)');
    });

    test('toque recusado diz que o Spotify recusou', () async {
      final aparelho = _AparelhoFalso()..situacaoDaFaixa = 'recusado';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado =
          await tarefas.executar('toca Tempo Perdido no Spotify');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('recusou'));
      expect(resultado.caminho, 'preparar → achar o alvo → abrir → tocar (parou)');
    });

    test('Android antigo sem situação e ok verdadeiro continua confirmado',
        () async {
      final aparelho = _AparelhoFalso();
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado =
          await tarefas.executar('toca Tempo Perdido no Spotify');

      expect(resultado!.ok, isTrue);
      expect(resultado.caminho,
          'preparar → achar o alvo → abrir → tocar → verificar o efeito → relatar');
    });

    test('recusa do Android sem situação mantém a mensagem dele', () async {
      final aparelho = _AparelhoFalso()..faixaOk = false;
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado =
          await tarefas.executar('toca Tempo Perdido no Spotify');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('não está instalado'));
      expect(resultado.caminho, 'preparar → achar o alvo (parou)');
    });
  });

  group('ligação negada cai no discador (bloco 182)', () {
    test('permissão negada abre o discador sem fingir que ligou', () async {
      final aparelho = _AparelhoFalso()..situacaoDaLigacao = 'discador';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('liga para a Ana');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('não liguei para Ana'));
      expect(resultado.mensagem, contains('Abri o discador'));
      expect(resultado.mensagem, contains('Toque em ligar'));
      expect(resultado.mensagem, isNot(contains('Discando')));
      expect(
        resultado.caminho,
        'preparar → achar o alvo → abrir → verificar o efeito (parou)',
      );
    });

    test('permissão negada sem discador diz que não abriu', () async {
      final aparelho = _AparelhoFalso()..situacaoDaLigacao = 'sem_discador';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('liga para a Ana');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('não consegui abrir o discador'));
      expect(resultado.mensagem, contains('Autorize'));
      expect(resultado.caminho, 'preparar → achar o alvo (parou)');
    });

    test('ligação discou e confirma o caminho inteiro', () async {
      final aparelho = _AparelhoFalso()..situacaoDaLigacao = 'discou';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('liga para a Ana');

      expect(resultado!.ok, isTrue);
      expect(resultado.mensagem, 'Discando para Ana.');
      expect(
        resultado.caminho,
        'preparar → achar o alvo → abrir → verificar o efeito → relatar',
      );
    });

    test('ligação pelo chip 2 com permissão negada cai no discador',
        () async {
      final aparelho = _AparelhoFalso()..situacaoDaLigacao = 'discador';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('liga para a Ana no chip 2');

      expect(resultado!.ok, isFalse);
      expect(resultado.acao, 'ligar para Ana pelo chip 2');
      expect(resultado.mensagem, contains('não liguei para Ana'));
      expect(aparelho.chipsUsados, [2]);
    });

    test('recusa do chip mantém a mensagem do Android', () async {
      final aparelho = _AparelhoFalso()..situacaoDaLigacao = 'recusada';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('liga para a Ana');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, contains('O Android não discou Ana'));
      expect(resultado.caminho, 'preparar → achar o alvo (parou)');
    });

    test('Android antigo com ok verdadeiro continua ligando', () async {
      final aparelho = _AparelhoFalso();
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('liga para a Ana');

      expect(resultado!.ok, isTrue);
      expect(resultado.mensagem, 'Discando para Ana.');
    });
  });

  group('faixa no Deezer e no YouTube Music (bloco 196)', () {
    test('toca a faixa no Deezer e relata o app pedido', () async {
      final aparelho = _AparelhoFalso()..situacaoDaFaixa = 'confirmada';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado = await tarefas.executar('toca Bohemian Rhapsody no Deezer');

      expect(resultado!.ok, isTrue);
      expect(aparelho.faixas, hasLength(1));
      expect(aparelho.faixas.first.acao, AcaoSpotify.tocar);
      expect(aparelho.faixas.first.app?.id, 'deezer');
      expect(aparelho.faixas.first.pacote, 'deezer.android.app');
      expect(aparelho.faixas.first.faixa.toLowerCase(),
          'bohemian rhapsody',
          reason: 'o nome do app não entra na busca');
      expect(resultado.mensagem, contains('no Deezer'));
      expect(resultado.mensagem, isNot(contains('Spotify')));
    });

    test('toca a faixa no YouTube Music e relata o app pedido', () async {
      final aparelho = _AparelhoFalso()..situacaoDaFaixa = 'sem_resultado';
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final resultado =
          await tarefas.executar('toca Bohemian Rhapsody no YouTube Music');

      expect(resultado!.ok, isFalse);
      expect(aparelho.faixas.first.app?.id, 'youtube_music');
      expect(aparelho.faixas.first.pacote,
          'com.google.android.apps.youtube.music');
      expect(aparelho.faixas.first.faixa.toLowerCase(),
          'bohemian rhapsody');
      expect(resultado.mensagem, contains('YouTube Music'));
      expect(resultado.mensagem, contains('não achei'));
    });
  });

  group('parar tudo (bloco 197)', () {
    test('para tudo cala a fala, pausa a música e para a automação', () async {
      final aparelho = _AparelhoFalso()
        ..estadoMidia = const {'disponivel': true, 'tocando': true};
      var falou = 0;
      var automacao = 0;
      final tarefas = TarefasDaVoz(
        aparelho: aparelho,
        pararFala: () async {
          falou++;
          return true;
        },
        pararAutomacao: () async {
          automacao++;
          return true;
        },
      );

      final resultado = await tarefas.executar('para tudo');

      expect(resultado!.ok, isTrue);
      expect(resultado.acao, 'parar tudo');
      expect(resultado.mensagem, 'Tudo parado: fala, música, automação.');
      expect(falou, 1);
      expect(automacao, 1);
      expect(aparelho.faixas, hasLength(1));
      expect(aparelho.faixas.first.acao, AcaoSpotify.pausar);
    });

    test('para tudo com música parada não manda pausa ao player', () async {
      final aparelho = _AparelhoFalso()
        ..estadoMidia = const {'disponivel': true, 'tocando': false};
      final tarefas = TarefasDaVoz(
        aparelho: aparelho,
        pararFala: () async => true,
        pararAutomacao: () async => true,
      );

      final resultado = await tarefas.executar('para tudo');

      expect(resultado!.ok, isTrue);
      expect(resultado.mensagem, 'Tudo parado: fala, automação.');
      expect(aparelho.faixas, isEmpty,
          reason: 'nada tocando, nada é pausado');
    });

    test('falha em um alvo aparece no relato e zera o ok', () async {
      final aparelho = _AparelhoFalso()
        ..estadoMidia = const {'disponivel': true, 'tocando': true};
      final tarefas = TarefasDaVoz(
        aparelho: aparelho,
        pararFala: () async => true,
        pararAutomacao: () async => false,
      );

      final resultado = await tarefas.executar('para tudo');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem,
          'Parei fala, música; não consegui parar automação.');
    });

    test('“para a automação” não é “para tudo”', () async {
      final aparelho = _AparelhoFalso();
      var automacao = 0;
      final tarefas = TarefasDaVoz(
        aparelho: aparelho,
        pararFala: () async => true,
        pararAutomacao: () async {
          automacao++;
          return true;
        },
      );

      final resultado = await tarefas.executar('para a automação');

      expect(resultado, isNull,
          reason: 'a automação de tela é tratada pelo interpretador de tela');
      expect(automacao, 0);
    });
  });
}
