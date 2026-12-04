import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/acessibilidade.dart';
import 'package:jarvis_nova/core/autopilot.dart';
import 'package:jarvis_nova/services/autopilot_store.dart';

/// Loja de mentira: não toca no aparelho e registra o que foi gravado.
class LojaFalsa implements PreferenciasAutopilot {
  LojaFalsa([this.valor = nivelAutopilotPadrao]);

  NivelAutopilot valor;
  final gravados = <NivelAutopilot>[];

  @override
  Future<NivelAutopilot> nivel() async => valor;

  @override
  Future<NivelAutopilot> definir(NivelAutopilot novo) async {
    valor = novo;
    gravados.add(novo);
    return novo;
  }
}

void main() {
  setUp(AutopilotConfig.reiniciarParaTeste);

  test('o contrato do Autopilot está são', () {
    expect(problemasDoAutopilot(), isEmpty);
  });

  test('valor ausente ou desconhecido cai no padrão conservador', () {
    expect(nivelAutopilotDe(null), NivelAutopilot.perguntar);
    expect(nivelAutopilotDe(''), NivelAutopilot.perguntar);
    expect(nivelAutopilotDe('qualquer coisa'), NivelAutopilot.perguntar);
    expect(nivelAutopilotPadrao, NivelAutopilot.perguntar);
  });

  test('"contar" e o nome do enum apontam para o mesmo nível', () {
    expect(nivelAutopilotDe('contar'), NivelAutopilot.executarEContar);
    expect(nivelAutopilotDe('executarEContar'), NivelAutopilot.executarEContar);
    expect(nivelAutopilotDe('executar_e_contar'),
        NivelAutopilot.executarEContar);
    expect(nivelAutopilotDe('silencioso'), NivelAutopilot.silencioso);
    expect(nivelAutopilotDe('silencio'), NivelAutopilot.silencioso);
  });

  test('cada nível sabe se executa, se conta e se fala', () {
    expect(NivelAutopilot.perguntar.executaSozinho, isFalse);
    expect(NivelAutopilot.perguntar.id, 'perguntar');

    expect(NivelAutopilot.executarEContar.executaSozinho, isTrue);
    expect(NivelAutopilot.executarEContar.contaResultado, isTrue);
    expect(NivelAutopilot.executarEContar.falaResultado, isTrue);
    expect(NivelAutopilot.executarEContar.id, 'contar');

    expect(NivelAutopilot.silencioso.executaSozinho, isTrue);
    expect(NivelAutopilot.silencioso.contaResultado, isFalse);
    expect(NivelAutopilot.silencioso.falaResultado, isFalse);
  });

  test('no nível Perguntar todo toque espera o "sim"', () {
    final decisao = decidirToque(
        nivel: NivelAutopilot.perguntar, alvo: 'Enviar');
    expect(decisao.executa, isFalse);
    expect(decisao.motivo, isNotEmpty);
  });

  test('Executar e contar e Silencioso tocam na hora', () {
    for (final nivel in const [
      NivelAutopilot.executarEContar,
      NivelAutopilot.silencioso,
    ]) {
      final decisao = decidirToque(nivel: nivel, alvo: 'Enviar');
      expect(decisao.executa, isTrue, reason: 'nível ${nivel.id}');
      expect(decisao.motivo, isEmpty);
    }
  });

  test('ação sensível pede o "sim" em qualquer nível', () {
    for (final nivel in NivelAutopilot.values) {
      for (final alvo in const [
        'Apagar',
        'Excluir conversa',
        'Desinstalar',
        'Comprar',
        'Transferir',
        'Marcar todas como lidas',
      ]) {
        expect(decidirToque(nivel: nivel, alvo: alvo).executa, isFalse,
            reason: '$alvo no nível ${nivel.id}');
      }
    }
  });

  test('"Enviar" e "Ligar" nunca são tratados como ação sensível', () {
    expect(ehAcaoSensivel('Enviar'), isFalse);
    expect(ehAcaoSensivel('Ligar'), isFalse);
    expect(ehAcaoSensivel(''), isFalse);
    expect(ehAcaoSensivel('apagar'), isTrue);
    expect(ehAcaoSensivel('Apague esta conversa'), isTrue);
  });

  test('a frase de execução não duplica ponto nem inventa resultado', () {
    expect(fraseDeExecucao('tocar em Enviar'), 'Feito: tocar em Enviar.');
    expect(fraseDeExecucao('tocar em Enviar.'), 'Feito: tocar em Enviar.');
    expect(fraseDeExecucao('   '), 'Feito.');
  });

  test('a conversa de tela respeita o nível do Autopilot', () {
    expect(ConversaDeTela.decidir('tocar em Enviar'), isA<PedirConfirmacao>());
    expect(
      ConversaDeTela.decidir('tocar em Enviar',
          nivel: NivelAutopilot.executarEContar),
      isA<ExecutarNaTela>(),
    );
    expect(
      ConversaDeTela.decidir('tocar em Enviar', nivel: NivelAutopilot.silencioso),
      isA<ExecutarNaTela>(),
    );
    expect(
      ConversaDeTela.decidir('tocar em Apagar conversa',
          nivel: NivelAutopilot.silencioso),
      isA<PedirConfirmacao>(),
    );
  });

  test('o "sim" pendente continua executando, mesmo no nível Perguntar', () {
    const pendente = TocarNaTela('Enviar');
    expect(ConversaDeTela.decidir('tocar em Enviar', pendente: pendente),
        isA<PedirConfirmacao>());
    expect(ConversaDeTela.decidir('sim', pendente: pendente),
        isA<ExecutarNaTela>());
    expect(ConversaDeTela.decidir('não', pendente: pendente),
        isA<CancelarNaTela>());
  });

  test('ler e rolar não dependem do nível', () {
    for (final nivel in NivelAutopilot.values) {
      expect(ConversaDeTela.decidir('ler a tela', nivel: nivel),
          isA<ExecutarNaTela>());
      expect(ConversaDeTela.decidir('rolar para baixo', nivel: nivel),
          isA<ExecutarNaTela>());
    }
  });

  test('a configuração guarda, lê e mantém o nível em memória', () async {
    final loja = LojaFalsa();
    expect(AutopilotConfig.carregado, isFalse);

    await AutopilotConfig.carregar(loja: loja);
    expect(AutopilotConfig.carregado, isTrue);
    expect(AutopilotConfig.nivel, NivelAutopilot.perguntar);

    await AutopilotConfig.definir(NivelAutopilot.executarEContar, loja: loja);
    expect(loja.gravados, [NivelAutopilot.executarEContar]);
    expect(AutopilotConfig.nivel, NivelAutopilot.executarEContar);

    // Um arranque novo lê o que ficou gravado.
    AutopilotConfig.reiniciarParaTeste();
    await AutopilotConfig.carregar(loja: loja);
    expect(AutopilotConfig.nivel, NivelAutopilot.executarEContar);
  });
}
