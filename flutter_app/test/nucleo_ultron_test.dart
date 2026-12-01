// Teste do desenho do núcleo: o ULTRON desenha outra geometria, a prévia
// segue a persona ativa e o econômico desenha menos — tudo comparando pixels
// de verdade, não só a tabela.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/nucleo_visual.dart';
import 'package:jarvis_nova/core/paleta.dart';
import 'package:jarvis_nova/hologram.dart';
import 'package:jarvis_nova/nucleo/nucleo_previa.dart';
import 'package:material_ui/material_ui.dart';

/// Desenha o painter num quadro de 160x160 e devolve os pixels.
Future<Uint8List> pixels(HologramPainter painter, {double lado = 160}) async {
  final gravador = ui.PictureRecorder();
  final canvas = Canvas(gravador);
  painter.paint(canvas, Size(lado, lado));
  final imagem =
      await gravador.endRecording().toImage(lado.toInt(), lado.toInt());
  final dados = await imagem.toByteData(format: ui.ImageByteFormat.rawRgba);
  imagem.dispose();
  return dados!.buffer.asUint8List();
}

/// Quantos pixels têm alguma tinta.
int acesos(Uint8List dados) {
  var total = 0;
  for (var i = 3; i < dados.length; i += 4) {
    if (dados[i] > 8) total++;
  }
  return total;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(PaletaAtual.reiniciarParaTeste);
  tearDown(PaletaAtual.reiniciarParaTeste);

  testWidgets('o ULTRON desenha outra geometria, não a esfera repintada',
      (tester) async {
    await tester.runAsync(() async {
      PaletaAtual.reiniciarParaTeste();
      final jarvis = await pixels(HologramPainter(.3, Offset.zero,
          fundo: false, estado: HologramEstado.espera));
      PaletaAtual.definir(TemaDoApp.ultron);
      final ultron = await pixels(HologramPainter(.3, Offset.zero,
          fundo: false, estado: HologramEstado.espera));

      expect(acesos(jarvis), greaterThan(200),
          reason: 'o desenho do JARVIS saiu vazio');
      expect(acesos(ultron), greaterThan(200),
          reason: 'o desenho do ULTRON saiu vazio');
      expect(ultron, isNot(equals(jarvis)),
          reason: 'o ULTRON está desenhando a mesma malha do JARVIS');
    });
  });

  testWidgets('o painter aceita o estilo explícito e ignora a paleta',
      (tester) async {
    await tester.runAsync(() async {
      PaletaAtual.reiniciarParaTeste();
      final casca = HologramPainter(.5, Offset.zero,
          fundo: false, estilo: EstiloNucleo.ultron);
      expect(casca.estiloEfetivo, EstiloNucleo.ultron);
      expect(desenhoDe(casca.estiloEfetivo).formato, FormatoNucleo.casca);

      final padrao = HologramPainter(.5, Offset.zero, fundo: false);
      expect(padrao.estiloEfetivo, EstiloNucleo.jarvis,
          reason: 'sem estilo explícito, o painter devia seguir a persona');
    });
  });

  testWidgets('o modo econômico do ULTRON desenha menos', (tester) async {
    await tester.runAsync(() async {
      PaletaAtual.definir(TemaDoApp.ultron);
      final normal = await pixels(HologramPainter(.8, Offset.zero,
          fundo: false, estado: HologramEstado.ouvindo));
      final economico = await pixels(HologramPainter(.8, Offset.zero,
          fundo: false, estado: HologramEstado.ouvindo, economico: true));

      expect(acesos(economico), lessThan(acesos(normal)),
          reason: 'o modo econômico do ULTRON não reduziu nada');
      expect(acesos(economico), greaterThan(120),
          reason: 'o modo econômico apagou o desenho');
    });
  });

  testWidgets('o clarão do ULTRON acende e apaga no relógio em segundos',
      (tester) async {
    await tester.runAsync(() async {
      PaletaAtual.definir(TemaDoApp.ultron);

      // Mesmo t nos dois: só o ciclo muda, então a diferença de tinta é o
      // clarão — giro, respiro e partículas dependem apenas de t.
      // 0,5 de 5,2 s = 2,6 s: começa um clarão.
      final pintorAceso = HologramPainter(.5, Offset.zero,
          fundo: false, ciclo: const Duration(milliseconds: 5200));
      final aceso = await pixels(pintorAceso);
      // 0,5 de 5,8 s = 2,9 s: o clarão já apagou (2,9 - 2,6 = 0,3 s > 0,22 s).
      final apagado = await pixels(HologramPainter(.5, Offset.zero,
          fundo: false, ciclo: const Duration(milliseconds: 5800)));
      expect(acesos(aceso), greaterThan(acesos(apagado)),
          reason: 'o clarão não acendeu em 2,6 s de relógio');

      // O clarão segue os segundos, não o t: outro ciclo, com o mesmo tempo de
      // relógio, está na mesma fase (0,13 de 20 s = 2,6 s).
      final outroCiclo = HologramPainter(.13, Offset.zero,
          fundo: false, ciclo: const Duration(seconds: 20));
      expect(outroCiclo.segundos, closeTo(2.6, .001));
      expect(faseDoClarao(outroCiclo.segundos),
          faseDoClarao(pintorAceso.segundos));
    });
  });

  testWidgets('o shouldRepaint compara o estilo que cada painter desenhou',
      (tester) async {
    PaletaAtual.reiniciarParaTeste();
    final antes = HologramPainter(.5, Offset.zero, fundo: false);
    expect(antes.estiloEfetivo, EstiloNucleo.jarvis);

    PaletaAtual.definir(TemaDoApp.ultron);
    final depois = HologramPainter(.5, Offset.zero, fundo: false);
    expect(depois.estiloEfetivo, EstiloNucleo.ultron);
    expect(depois.shouldRepaint(antes), isTrue,
        reason: 'trocar de persona não pediu redesenho');

    final igual = HologramPainter(.5, Offset.zero, fundo: false);
    expect(igual.shouldRepaint(depois), isFalse,
        reason: 'dois painters iguais não precisam redesenhar');
  });

  testWidgets('as marcas de humor da casca ficam fora da casca',
      (tester) async {
    await tester.runAsync(() async {
      PaletaAtual.reiniciarParaTeste();
      PaletaAtual.definir(TemaDoApp.ultron);

      // A faixa entre 1,05 e 1,30 raios é onde as ondas de escuta do ULTRON
      // passam — fora das pontas da casca (que terminam em 1,0).
      int tintaNaBanda(Uint8List dados, double lado) {
        const raio = .34;
        final centro = lado / 2;
        final dentro = raio * lado * 1.05;
        final fora = raio * lado * 1.30;
        var total = 0;
        for (var y = 0; y < lado.toInt(); y++) {
          for (var x = 0; x < lado.toInt(); x++) {
            final d =
                (Offset(x + .5, y + .5) - Offset(centro, centro)).distance;
            if (d < dentro || d > fora) continue;
            if (dados[(y * lado.toInt() + x) * 4 + 3] > 8) total++;
          }
        }
        return total;
      }

      final espera = await pixels(HologramPainter(.4, Offset.zero,
          fundo: false, estado: HologramEstado.espera));
      final ouvindo = await pixels(HologramPainter(.4, Offset.zero,
          fundo: false, estado: HologramEstado.ouvindo));

      expect(tintaNaBanda(ouvindo, 160), greaterThan(tintaNaBanda(espera, 160)),
          reason: 'as ondas de escuta do ULTRON não aparecem fora da casca');
      expect(tintaNaBanda(ouvindo, 160), greaterThan(150),
          reason: 'as marcas de humor do ULTRON não foram desenhadas');
    });
  });

  testWidgets('o JARVIS respira no app, como na janela flutuante',
      (tester) async {
    await tester.runAsync(() async {
      PaletaAtual.reiniciarParaTeste();
      // Dois instantes com respiro diferente (espera: 1,6 x 1,0 rad/s).
      final cedo = HologramPainter(.02, Offset.zero,
          fundo: false, ciclo: const Duration(seconds: 20));
      final tarde = HologramPainter(.15, Offset.zero,
          fundo: false, ciclo: const Duration(seconds: 20));
      expect(
          respiroDoNucleo(
              cedo.segundos, desenhoJarvis.para(HumorNucleoVisual.espera)),
          isNot(closeTo(
              respiroDoNucleo(
                  tarde.segundos, desenhoJarvis.para(HumorNucleoVisual.espera)),
              .01)));
      expect(await pixels(cedo), isNot(equals(await pixels(tarde))));
    });
  });

  testWidgets('a prévia mostra o desenho da persona ativa', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: NucleoPrevia()));

    HologramPainter painterDaPrevia() {
      final tela = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter)
          .whereType<HologramPainter>();
      return tela.first;
    }

    expect(painterDaPrevia().estiloEfetivo, EstiloNucleo.jarvis);

    PaletaAtual.definir(TemaDoApp.ultron);
    await tester.pump(const Duration(milliseconds: 120));

    expect(painterDaPrevia().estiloEfetivo, EstiloNucleo.ultron,
        reason: 'a prévia continuou com o desenho do JARVIS');
  });

  testWidgets('trocar de persona troca o desenho sem reiniciar',
      (tester) async {
    await tester.runAsync(() async {
      PaletaAtual.reiniciarParaTeste();
      final antes = await pixels(HologramPainter(.4, Offset.zero,
          fundo: false, estado: HologramEstado.falando));
      PaletaAtual.definir(TemaDoApp.ultron);
      final depois = await pixels(HologramPainter(.4, Offset.zero,
          fundo: false, estado: HologramEstado.falando));
      expect(depois, isNot(equals(antes)));
    });
  });
}
