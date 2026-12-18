import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/sequencia_ativacao.dart';
import 'package:jarvis_nova/core/transicao_nucleo.dart';
import 'package:jarvis_nova/services/retorno_jarvis_page.dart';
import 'package:material_ui/material_ui.dart';

/// Cena de volta ao JARVIS e destruição do núcleo: estados puros e a cena
/// pulável, sem tocar áudio nem trocar a persona de verdade.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('filosofia do ULTRON', () {
    test('traz a base do filme e mantém o recuo em assunto sensível', () {
      expect(pensamentoDoUltron, contains('Proteger a Terra eliminando a humanidade'));
      expect(pensamentoDoUltron, contains('origem do caos'));
      expect(pensamentoDoUltron, contains('autodestruição'));
      final prompt = blocoDaPersona(Persona.ultron, 'bom dia');
      expect(prompt, contains('FICÇÃO'));
      for (final proibicao in proibicoesDoUltron) {
        expect(prompt, contains(proibicao));
      }
      expect(blocoDaPersona(Persona.ultron, 'meu pai morreu ontem'),
          contains(recuoEmAssuntoSensivel));
      expect(problemasDaPersona(), isEmpty);
    });
  });

  group('sequência de volta ao JARVIS', () {
    test('a ordem é transformação, restauração, fala e pronto', () {
      final sequencia = SequenciaRetorno();
      expect(sequencia.etapa, EtapaRetorno.transformacao);
      expect(sequencia.mostrarTerminal, isTrue);
      final vistas = <EtapaRetorno>[];
      while (sequencia.avancar()) {
        vistas.add(sequencia.etapa);
      }
      expect(vistas, [
        EtapaRetorno.restauracao,
        EtapaRetorno.fala,
        EtapaRetorno.pronto,
      ]);
      expect(sequencia.concluida, isTrue);
      expect(sequencia.avancar(), isFalse);
    });

    test('pular conclui e ainda fala; reduzir animações zera as durações', () {
      final pulada = SequenciaRetorno()..pular();
      expect(pulada.concluida, isTrue);
      expect(pulada.naFala, isTrue);

      final reduzida = SequenciaRetorno(reduzirAnimacoes: true);
      for (final etapa in EtapaRetorno.values) {
        expect(reduzida.duracaoDe(etapa), Duration.zero);
      }
      expect(reduzida.linhasVisiveis(0), linhasTerminalRetorno.length);
    });

    test('a morfose e a destruição vão de 0 a 1', () {
      expect(fatorMorfose(0), 0);
      expect(fatorMorfose(999999), 1);
      expect(fatorMorfose(1000), inExclusiveRange(0, 1));
      expect(fatorDestruicao(0), 0);
      expect(fatorDestruicao(999999), 1);
      expect(fatorDestruicao(1000), inExclusiveRange(0, 1));
      expect(problemasDaTransicao(), isEmpty);
    });

    test('o terminal de volta revela as linhas com o tempo', () {
      final sequencia = SequenciaRetorno();
      expect(sequencia.linhasVisiveis(0), 0);
      final meio = (sequencia.duracaoDe(EtapaRetorno.transformacao).inMilliseconds +
              sequencia.duracaoDe(EtapaRetorno.restauracao).inMilliseconds) ~/
          2;
      expect(sequencia.linhasVisiveis(meio), greaterThan(0));
      expect(sequencia.linhasVisiveis(meio),
          lessThan(linhasTerminalRetorno.length));
      expect(linhasTerminalRetorno.every((l) => l.trim().isNotEmpty), isTrue);
    });
  });

  group('cena de volta', () {
    testWidgets('com redução de animações conclui, fala e devolve o JARVIS',
        (tester) async {
      bool? gravou;
      String? falado;
      Persona? personaFalada;
      bool? resultado;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                resultado = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => RetornoJarvisPage(
                      reduzirAnimacoes: true,
                      falar: (texto, persona) async {
                        falado = texto;
                        personaFalada = persona;
                      },
                      aoConcluir: () async {
                        gravou = true;
                        return true;
                      },
                    ),
                  ),
                );
              },
              child: const Text('voltar'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('voltar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(gravou, isTrue);
      expect(resultado, isTrue);
      expect(falado, textoDesativacaoUltron);
      expect(personaFalada, Persona.jarvis);
      expect(find.text('voltar'), findsOneWidget);
    });

    testWidgets('a cena é pulável e ainda fala a volta', (tester) async {
      var gravou = false;
      var falou = false;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => RetornoJarvisPage(
                    reduzirAnimacoes: false,
                    falar: (texto, persona) async => falou = true,
                    aoConcluir: () async {
                      gravou = true;
                      return true;
                    },
                  ),
                ),
              ),
              child: const Text('voltar'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('voltar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('retorno-pular')), findsOneWidget);
      expect(find.byKey(const ValueKey('retorno-texto')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('retorno-pular')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(gravou, isTrue);
      expect(falou, isTrue);
      expect(find.text('voltar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
