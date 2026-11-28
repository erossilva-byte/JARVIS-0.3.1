import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/acessibilidade.dart';
import 'package:jarvis_nova/core/confirmacao_tela.dart';
import 'package:jarvis_nova/core/tela_assistida.dart';

const telaDoWhatsApp = <ElementoDeTela>[
  ElementoDeTela(
      texto: 'Conversa com Ana', pacote: 'com.whatsapp', clicavel: true),
  ElementoDeTela(texto: 'Oi, tudo bem?', pacote: 'com.whatsapp'),
  ElementoDeTela(texto: 'campo de texto', pacote: 'com.whatsapp', campo: true),
  ElementoDeTela(texto: 'Enviar', pacote: 'com.whatsapp', clicavel: true),
  ElementoDeTela(texto: 'Enviar', pacote: 'com.whatsapp', clicavel: true),
  ElementoDeTela(texto: 'Anexar', pacote: 'com.whatsapp', clicavel: true),
];

void main() {
  group('visão da tela', () {
    test('organiza o que apareceu, sem repetir e sem campo como botão', () {
      final tela = TelaVista.deElementos(
          pacote: 'com.whatsapp', elementos: telaDoWhatsApp);

      expect(tela.titulo, 'Conversa com Ana');
      expect(tela.textos.where((t) => t == 'Enviar'), hasLength(1));
      expect(tela.quantidade, telaDoWhatsApp.length);
      expect(tela.protegida, isFalse);
      // O campo de texto entra na descrição, mas nunca como coisa a tocar.
      expect(tela.textos, contains('campo de texto'));
      expect(tela.acoes.map((a) => a.alvo), isNot(contains('campo de texto')));
      expect(tela.acoes.where((a) => a.alvo == 'Enviar'), hasLength(1));
    });

    test('a impressão é estável na mesma tela e muda quando ela muda', () {
      final impressao = impressaoDaTela(
          pacote: 'com.whatsapp', elementos: telaDoWhatsApp);
      expect(impressao, hasLength(8));
      expect(
          impressaoDaTela(
              pacote: 'com.whatsapp',
              elementos: List<ElementoDeTela>.of(telaDoWhatsApp)),
          impressao,
          reason: 'a mesma árvore precisa dar a mesma impressão');

      final comMensagemNova = [
        const ElementoDeTela(
            texto: 'Nova mensagem', pacote: 'com.whatsapp', clicavel: true),
        ...telaDoWhatsApp,
      ];
      expect(
          impressaoDaTela(
              pacote: 'com.whatsapp', elementos: comMensagemNova),
          isNot(impressao));
      expect(impressaoDaTela(pacote: 'com.instagram', elementos: telaDoWhatsApp),
          isNot(impressao));
    });

    test('tela protegida não inventa conteúdo e aponta para a visão', () {
      final vazia =
          TelaVista.deElementos(pacote: 'com.banco', elementos: const []);
      expect(vazia.protegida, isTrue);
      expect(resumoDaTelaVista(vazia), contains('Não encontrei texto legível'));
      expect(resumoDaTelaVista(vazia).toLowerCase(), contains('print'));
      expect(resumoDaTelaVista(vazia).toLowerCase(), contains('visão'));
    });

    test('propõe o que o pedido cita e respeita o limite', () {
      final tela = TelaVista.deElementos(
          pacote: 'com.whatsapp', elementos: telaDoWhatsApp);

      final anexar = acoesPropostas(tela, pedido: 'tocar em anexar');
      expect(anexar.first.alvo, 'Anexar');

      final semPedido = acoesPropostas(tela, limite: 2);
      expect(semPedido, hasLength(2));
      expect(propostaEmFrase(semPedido), contains('pergunto antes'));
    });

    test('avisa o risco de enviar, apagar e pagar, e não de navegar', () {
      expect(riscoDaAcao('Enviar'), contains('não dá para retirar'));
      expect(riscoDaAcao('Apagar'), contains('não volta'));
      expect(riscoDaAcao('Pagar'), contains('dinheiro'));
      expect(riscoDaAcao('Enviar agora'), isEmpty);
      expect(riscoDaAcao('Cancelar'), isEmpty);

      final acoes = TelaVista.deElementos(pacote: 'x', elementos: const [
        ElementoDeTela(texto: 'Enviar', clicavel: true),
        ElementoDeTela(texto: 'Voltar', clicavel: true),
      ]).acoes;
      expect(acoes.firstWhere((a) => a.alvo == 'Enviar').destrutiva, isTrue);
      expect(acoes.firstWhere((a) => a.alvo == 'Voltar').destrutiva, isFalse);
      expect(acoes.firstWhere((a) => a.alvo == 'Voltar').aviso, isEmpty);
    });
  });

  group('confirmação do toque', () {
    final momento = DateTime(2026, 11, 28, 20, 0, 0);

    ConfirmacaoDeToque pedido() => ConfirmacaoDeToque(
          alvo: 'Enviar',
          impressao: 'abc12345',
          pedido: 'tocar em Enviar',
          criadaEm: momento,
        );

    test('mesma tela e dentro do prazo pode tocar', () {
      expect(
          pedido().conferir(
              agora: momento.add(const Duration(seconds: 30)),
              impressaoAtual: 'abc12345'),
          SituacaoDaConfirmacao.podeExecutar);
    });

    test('passou de 90 segundos, precisa perguntar de novo', () {
      final situacao = pedido().conferir(
          agora: momento.add(const Duration(seconds: 91)),
          impressaoAtual: 'abc12345');
      expect(situacao, SituacaoDaConfirmacao.expirou);
      expect(motivoDaRecusa(situacao, alvo: 'Enviar'),
          contains('90 segundos'));
    });

    test('tela diferente não é tocada', () {
      final situacao = pedido().conferir(
          agora: momento.add(const Duration(seconds: 5)),
          impressaoAtual: 'ffff0000');
      expect(situacao, SituacaoDaConfirmacao.telaMudou);
      expect(motivoDaRecusa(situacao, alvo: 'Enviar'),
          contains('não é mais a mesma'));
    });

    test('sem conseguir reler, nada é tocado', () {
      final situacao = pedido().conferir(
          agora: momento.add(const Duration(seconds: 5)),
          impressaoAtual: null);
      expect(situacao, SituacaoDaConfirmacao.semLeitura);
      expect(motivoDaRecusa(situacao, alvo: 'Enviar'),
          contains('não tenho como garantir'));
    });

    test('sem leitura guardada, a confirmação não inventa comparação', () {
      final semImpressao = ConfirmacaoDeToque(
        alvo: 'Enviar',
        impressao: '',
        pedido: 'tocar em Enviar',
        criadaEm: momento,
      );
      expect(semImpressao.guardada, isFalse);
      expect(
          semImpressao.conferir(
              agora: momento.add(const Duration(seconds: 5)),
              impressaoAtual: null),
          SituacaoDaConfirmacao.podeExecutar);
    });

    test('a pergunta carrega o risco do alvo', () {
      expect(pedido().pergunta, contains('Posso tocar em "Enviar"'));
      expect(pedido().pergunta, contains('não dá para retirar'));
      final voltar = ConfirmacaoDeToque(
        alvo: 'Voltar',
        impressao: 'abc',
        pedido: 'tocar em Voltar',
        criadaEm: momento,
      );
      expect(voltar.pergunta, isNot(contains('não volta')));
    });
  });

  test('"o que posso tocar aqui" é pedido de leitura, não conversa', () {
    expect(InterpretadorTela.interpretar('o que posso tocar aqui'),
        isA<LerTela>());
    expect(InterpretadorTela.interpretar('o que tem aqui'), isA<LerTela>());
    expect(InterpretadorTela.interpretar('o que é isso aqui'), isNull);
    expect(InterpretadorTela.interpretar('como tocar violão'), isNull);
  });
}
