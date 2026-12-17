import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/entrada_audio.dart';
import 'package:jarvis_nova/services/entrada_audio_card.dart';
import 'package:jarvis_nova/services/entrada_audio_service.dart';
import 'package:material_ui/material_ui.dart';

const fone = EntradaDisponivel(
    tipo: EntradaDeAudio.fone, nome: 'Fone com fio');
const aparelho = EntradaDisponivel(
    tipo: EntradaDeAudio.aparelho, nome: 'Microfone do aparelho');

/// Ponte de mentira: responde o que o teste mandar, sem Android.
class GatewayFalso implements EntradaAudioGateway {
  GatewayFalso({
    this.disponiveis = const [aparelho, fone],
    this.preferida = RoteadorDeEntrada.automatico,
    this.falha = false,
  });

  List<EntradaDisponivel> disponiveis;
  String preferida;
  bool falha;
  int escolhas = 0;

  @override
  Future<MapaEntradaAudio?> ler() async {
    if (falha) return null;
    return MapaEntradaAudio(preferida: preferida, disponiveis: disponiveis);
  }

  @override
  Future<MapaEntradaAudio?> escolher(String tipo) async {
    if (falha) return null;
    escolhas++;
    preferida = tipo;
    return MapaEntradaAudio(preferida: preferida, disponiveis: disponiveis);
  }
}

Future<void> abrir(WidgetTester tester, EntradaAudioGateway gateway) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: EntradaAudioCard(gateway: gateway),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('automático aparece marcado e usa o fone', (tester) async {
    await abrir(tester, GatewayFalso());

    expect(find.byKey(const ValueKey('entrada-audio-card')), findsOneWidget);
    final auto = tester
        .widget<ChoiceChip>(find.byKey(const ValueKey('entrada-audio-auto')));
    expect(auto.selected, isTrue);
    expect(find.byKey(const ValueKey('entrada-audio-fone')), findsOneWidget);
    expect(find.textContaining('ouvindo pelo fone com fio'), findsOneWidget);
  });

  testWidgets('escolher o aparelho grava e muda o resumo', (tester) async {
    final gateway = GatewayFalso();
    await abrir(tester, gateway);

    await tester.tap(find.byKey(const ValueKey('entrada-audio-aparelho')));
    await tester.pumpAndSettle();

    expect(gateway.escolhas, 1);
    expect(gateway.preferida, 'aparelho');
    expect(find.textContaining('ouvindo pelo microfone do aparelho'),
        findsOneWidget);
    expect(find.textContaining('escolhido'), findsOneWidget);
  });

  testWidgets('escolha que sumiu volta ao automático e avisa', (tester) async {
    final gateway = GatewayFalso(
        disponiveis: const [aparelho], preferida: 'fone');
    await abrir(tester, gateway);

    expect(find.byKey(const ValueKey('entrada-audio-fone')), findsNothing);
    expect(find.textContaining('escolha indisponível'), findsOneWidget);
    expect(find.textContaining('microfone do aparelho'), findsOneWidget);
  });

  testWidgets('sem lista de entradas, o cartão diz e não finge microfone',
      (tester) async {
    await abrir(tester, GatewayFalso(disponiveis: const []));

    expect(find.byKey(const ValueKey('entrada-audio-vazio')), findsOneWidget);
    expect(find.textContaining('Nenhuma entrada'), findsOneWidget);
  });

  testWidgets('ponte indisponível mostra aviso em vez de travar', (tester) async {
    await abrir(tester, GatewayFalso(falha: true));

    expect(find.byKey(const ValueKey('entrada-audio-aviso')), findsOneWidget);
    expect(find.textContaining('não informou as entradas'), findsOneWidget);
  });
}
