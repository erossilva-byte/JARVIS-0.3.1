import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/plano_fala.dart';
import 'package:jarvis_nova/core/sequencia_ativacao.dart';
import 'package:jarvis_nova/core/transicao_nucleo.dart';
import 'package:jarvis_nova/services/ativacao_ultron_page.dart';
import 'package:jarvis_nova/services/ativacao_ultron_service.dart';
import 'package:jarvis_nova/services/fala_jarvis.dart';
import 'package:jarvis_nova/services/frases_offline_service.dart';
import 'package:jarvis_nova/services/voz_externa_service.dart';
import 'package:material_ui/material_ui.dart';

/// Pacote offline de mentira: diz se a frase do ULTRON está pronta.
class _PacoteFalso extends FrasesOfflineService {
  _PacoteFalso({this.toca = false})
      : super(
            voz: VozExternaService(),
            pasta: Directory.systemTemp,
            agora: () => DateTime.now());

  final bool toca;
  final List<String> pedidos = [];

  @override
  Future<bool> tocar(String id) async {
    pedidos.add(id);
    return toca;
  }
}

/// Fala de mentira: registra a persona pedida e responde o que o teste mandar.
class _FalaFalsa extends FalaJarvis {
  _FalaFalsa({this.falou = true, this.voz = VozDaFala.aparelho, this.erro});

  bool falou;
  VozDaFala voz;
  String? erro;
  Persona? personaPedida;
  String? textoPedido;

  @override
  Future<bool> falar(String texto, {Persona? persona}) async {
    textoPedido = texto;
    personaPedida = persona;
    ultimaVoz = voz;
    ultimoErro = erro;
    return falou;
  }
}

/// Serviço de ativação de mentira, para a cena não tocar áudio de verdade.
class _ServicoFalso extends AtivacaoUltronService {
  int chamadas = 0;

  @override
  Future<ResultadoAtivacao> falar() async {
    chamadas++;
    return const ResultadoAtivacao(
      falou: true,
      origem: AtivacaoUltronService.origemLocal,
      motivo: '',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('sequência de ativação', () {
    test('a ordem é terminal, fumaça, texto, fala e pronto', () {
      final sequencia = SequenciaAtivacao();
      expect(sequencia.etapa, EtapaAtivacao.terminal);
      expect(sequencia.mostrarTerminal, isTrue);
      expect(sequencia.terminalApagado, isFalse);
      final vistas = <EtapaAtivacao>[];
      while (sequencia.avancar()) {
        vistas.add(sequencia.etapa);
      }
      expect(vistas, [
        EtapaAtivacao.fumaca,
        EtapaAtivacao.texto,
        EtapaAtivacao.fala,
        EtapaAtivacao.pronto,
      ]);
      expect(sequencia.concluida, isTrue);
      expect(sequencia.avancar(), isFalse, reason: 'andou depois do fim');
    });

    test('pular conclui a cena em qualquer etapa', () {
      for (var i = 0; i < EtapaAtivacao.values.length; i++) {
        final sequencia = SequenciaAtivacao();
        for (var passo = 0; passo < i; passo++) {
          sequencia.avancar();
        }
        sequencia.pular();
        expect(sequencia.etapa, EtapaAtivacao.pronto);
        expect(sequencia.concluida, isTrue);
        expect(sequencia.naFala, isTrue,
            reason: 'quem pula ainda ouve a frase da ativação');
      }
    });

    test('reduzir animações zera as durações', () {
      final normal = SequenciaAtivacao();
      final reduzida = SequenciaAtivacao(reduzirAnimacoes: true);
      expect(
          normal.duracaoDe(EtapaAtivacao.terminal), greaterThan(Duration.zero));
      for (final etapa in EtapaAtivacao.values) {
        expect(reduzida.duracaoDe(etapa), Duration.zero);
      }
      expect(reduzida.linhasVisiveis(0), linhasTerminalAtivacao.length,
          reason: 'sem animação, o terminal já está escrito');
    });

    test('o terminal revela as linhas com o tempo', () {
      final sequencia = SequenciaAtivacao();
      expect(sequencia.linhasVisiveis(0), 0);
      final meio =
          sequencia.duracaoDe(EtapaAtivacao.terminal).inMilliseconds ~/ 2;
      expect(sequencia.linhasVisiveis(meio), greaterThan(0));
      expect(sequencia.linhasVisiveis(meio),
          lessThan(linhasTerminalAtivacao.length));
      expect(sequencia.linhasVisiveis(999999), linhasTerminalAtivacao.length);
    });

    test('os raios do ULTRON disparam e ficam grudados até o fim', () {
      expect(raiosUltronAtivos(0), 0);
      expect(raiosUltronAtivos(0.1), greaterThan(0));
      expect(raiosUltronAtivos(0.5),
          greaterThanOrEqualTo(raiosUltronAtivos(0.1)));
      expect(raiosUltronAtivos(0.9),
          greaterThanOrEqualTo(raiosUltronAtivos(0.5)));
      expect(raiosUltronAtivos(1), 6);
      expect(raiosUltronAtivos(1.5), 6);
      final codigo = File('lib/services/ativacao_ultron_page.dart')
          .existsSync()
          ? File('lib/services/ativacao_ultron_page.dart').readAsStringSync()
          : File('flutter_app/lib/services/ativacao_ultron_page.dart')
              .readAsStringSync();
      expect(codigo, contains('_desenharUltronERaios'));
      expect(codigo, contains('raiosUltronAtivos'));
      expect(codigo, contains('Ponta grudada no núcleo do JARVIS'));
    });

    test('o texto da cena é o mesmo do catálogo offline do ULTRON', () {
      expect(textoAtivacaoUltron, 'Finalmente ativo novamente.');
      expect(idFraseAtivacaoUltron, 'ultron_ativacao');
      expect(linhasTerminalAtivacao.every((l) => l.trim().isNotEmpty), isTrue);
    });
  });

  group('fala da ativação', () {
    test('usa o pacote offline do ULTRON quando ele já foi gerado', () async {
      final pacote = _PacoteFalso(toca: true);
      final fala = _FalaFalsa();
      final servico = AtivacaoUltronService(pacote: pacote, fala: fala);

      final resultado = await servico.falar();
      expect(resultado.falou, isTrue);
      expect(resultado.origem, AtivacaoUltronService.origemPacote);
      expect(pacote.pedidos, ['ultron_ativacao']);
      expect(fala.personaPedida, isNull,
          reason: 'tocou a nuvem com o pacote pronto');
      expect(servico.fraseNoCatalogo, isTrue);
    });

    test('sem pacote, fala com a persona ULTRON na voz externa', () async {
      final fala = _FalaFalsa(voz: VozDaFala.externa);
      final servico = AtivacaoUltronService(pacote: _PacoteFalso(), fala: fala);

      final resultado = await servico.falar();
      expect(resultado.origem, AtivacaoUltronService.origemExterna);
      expect(fala.personaPedida, Persona.ultron,
          reason: 'a ativação falou com a persona errada');
      expect(fala.textoPedido, textoAtivacaoUltron);
    });

    test('sem ID nem rede, cai no timbre local do ULTRON', () async {
      final fala =
          _FalaFalsa(erro: 'O ULTRON ainda não tem ID de voz próprio.');
      final servico = AtivacaoUltronService(pacote: _PacoteFalso(), fala: fala);

      final resultado = await servico.falar();
      expect(resultado.origem, AtivacaoUltronService.origemLocal);
      expect(resultado.descricao, contains('Timbre local do ULTRON'));
      expect(resultado.descricao, contains('ID de voz próprio'),
          reason: 'o motivo real do fallback sumiu');
    });

    test('aparelho sem voz não finge que falou', () async {
      final fala =
          _FalaFalsa(falou: false, erro: 'A voz do aparelho não iniciou.');
      final servico = AtivacaoUltronService(pacote: _PacoteFalso(), fala: fala);

      final resultado = await servico.falar();
      expect(resultado.falou, isFalse);
      expect(resultado.origem, AtivacaoUltronService.origemLocal);
      expect(resultado.motivo, contains('não iniciou'));
    });
  });

  group('cena de ativação', () {
    testWidgets('com redução de animações conclui e ativa a persona',
        (tester) async {
      final servico = _ServicoFalso();
      bool? ativou;
      bool? resultado;

      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                resultado = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => AtivacaoUltronPage(
                      servico: servico,
                      reduzirAnimacoes: true,
                      aoConcluir: () async {
                        ativou = true;
                        return true;
                      },
                    ),
                  ),
                );
              },
              child: const Text('abrir cena'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('abrir cena'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(servico.chamadas, 1);
      expect(ativou, isTrue);
      expect(resultado, isTrue);
      expect(find.text('abrir cena'), findsOneWidget,
          reason: 'a cena não devolveu a navegação');
    });

    testWidgets('a cena é pulável e o botão conclui na hora', (tester) async {
      final servico = _ServicoFalso();
      var ativou = false;

      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => AtivacaoUltronPage(
                    servico: servico,
                    reduzirAnimacoes: false,
                    aoConcluir: () async {
                      ativou = true;
                      return false;
                    },
                  ),
                ),
              ),
              child: const Text('abrir cena'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('abrir cena'));
      await tester.pump();
      // A transição da rota precisa de tempo para a cena ficar na árvore; a
      // fumaça anima para sempre, então não dá para usar pumpAndSettle.
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('ativacao-pular')), findsOneWidget);
      expect(find.byKey(const ValueKey('ativacao-texto')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ativacao-pular')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(ativou, isTrue);
      expect(servico.chamadas, 1,
          reason: 'pular não pode pular a fala da ativação');
      expect(find.text('abrir cena'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
