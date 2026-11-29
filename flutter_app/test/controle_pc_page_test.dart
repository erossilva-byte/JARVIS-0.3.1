import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/controle_pc.dart';
import 'package:jarvis_nova/core/pareamento.dart';
import 'package:jarvis_nova/services/controle_pc_page.dart';
import 'package:jarvis_nova/services/controle_pc_service.dart';
import 'package:material_ui/material_ui.dart';

const _impressao =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
const _token = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

RegistroPareamento _registro({bool comControle = true}) => RegistroPareamento(
      dispositivo: 'PC da sala',
      ip: '192.168.0.10',
      porta: 47600,
      token: _token,
      criadoEm: DateTime.utc(2026, 11, 29),
      controle:
          comControle ? const CredencialDeControle(porta: 47601, token: _token, certificado: _impressao) : null,
    );

/// Serviço de tela em memória: nenhuma rede, nenhuma espera.
class _ServicoFalso extends ControlePcService {
  _ServicoFalso(this.resposta)
      : super(
          host: '192.168.0.10',
          credencial: const CredencialDeControle(porta: 47601, token: _token, certificado: _impressao),
        );

  final RespostaDeControle resposta;
  final List<String> pedidos = [];

  @override
  Future<RespostaDeControle> executar(
    AcaoDoPc acao, {
    String argumento = '',
    void Function()? aoAguardar,
  }) async {
    pedidos.add('${acao.chave}:$argumento');
    if (resposta.pendente) aoAguardar?.call();
    return resposta;
  }
}

Future<void> _abrir(WidgetTester tester, Widget tela) async {
  await tester.pumpWidget(MaterialApp(home: tela));
  await tester.pumpAndSettle();
}

/// Rola até o botão antes de tocar: a tela é maior que o viewport do teste.
Future<void> _tocar(WidgetTester tester, Key chave) async {
  final alvo = find.byKey(chave);
  await tester.ensureVisible(alvo);
  await tester.pumpAndSettle();
  await tester.tap(alvo);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sem pareamento explica o que falta, sem botão de ação',
      (tester) async {
    await _abrir(
      tester,
      ControlePcPage(registro: null, carregarRegistro: () async => null),
    );

    expect(find.byKey(const ValueKey('controle-pc-sem-pareamento')), findsOneWidget);
    expect(find.byKey(const ValueKey('controle-pc-abrir-pareamento')), findsOneWidget);
    expect(find.byKey(const ValueKey('controle-pc-acao-desligar')), findsNothing);
  });

  testWidgets('pareamento só de leitura pede parear de novo', (tester) async {
    await _abrir(
      tester,
      ControlePcPage(
        registro: _registro(comControle: false),
        carregarRegistro: () async => _registro(comControle: false),
      ),
    );

    expect(find.byKey(const ValueKey('controle-pc-sem-credencial')), findsOneWidget);
    expect(find.byKey(const ValueKey('controle-pc-acao-midia')), findsNothing);
  });

  testWidgets('ação de mídia chega ao serviço e mostra o resultado',
      (tester) async {
    final servico = _ServicoFalso(const RespostaDeControle(
      estado: EstadoDoControle.executado,
      resultado: 'mídia: tocar no PC',
    ));
    await _abrir(
      tester,
      ControlePcPage(
        registro: _registro(),
        servico: servico,
        carregarRegistro: () async => _registro(),
      ),
    );

    expect(find.byKey(const ValueKey('controle-pc-estado')), findsOneWidget);
    await _tocar(tester, const ValueKey('controle-pc-arg-midia-tocar'));

    expect(servico.pedidos, ['midia:tocar']);
    expect(find.byKey(const ValueKey('controle-pc-resultado')), findsOneWidget);
    expect(find.text('mídia: tocar no PC'), findsOneWidget);
  });

  testWidgets('ação perigosa só vai depois de confirmar na tela', (tester) async {
    final servico = _ServicoFalso(const RespostaDeControle(
      estado: EstadoDoControle.executado,
      resultado: 'PC desligando',
    ));
    await _abrir(
      tester,
      ControlePcPage(
        registro: _registro(),
        servico: servico,
        carregarRegistro: () async => _registro(),
      ),
    );

    await _tocar(tester, const ValueKey('controle-pc-acao-desligar'));
    expect(find.byKey(const ValueKey('controle-pc-confirmar-desligar')), findsOneWidget);
    expect(servico.pedidos, isEmpty, reason: 'pediu ao PC antes da confirmação');

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(servico.pedidos, isEmpty);

    await _tocar(tester, const ValueKey('controle-pc-acao-desligar'));
    await tester.tap(find.byKey(const ValueKey('controle-pc-confirmar-desligar')));
    await tester.pumpAndSettle();

    expect(servico.pedidos, ['desligar:']);
    expect(find.text('PC desligando'), findsOneWidget);
  });

  testWidgets('pedido pendente avisa que o PC vai pedir confirmação',
      (tester) async {
    final servico = _ServicoFalso(const RespostaDeControle(
      estado: EstadoDoControle.aguardando,
      id: 'x',
    ));
    await _abrir(
      tester,
      ControlePcPage(
        registro: _registro(),
        servico: servico,
        carregarRegistro: () async => _registro(),
      ),
    );

    await _tocar(tester, const ValueKey('controle-pc-acao-bloquear_tela'));

    expect(find.byKey(const ValueKey('controle-pc-pendente')), findsOneWidget);
    expect(find.textContaining('aceite'), findsWidgets);
  });

  testWidgets('os limites ficam escritos na tela', (tester) async {
    await _abrir(
      tester,
      ControlePcPage(
        registro: _registro(),
        servico: _ServicoFalso(const RespostaDeControle(
            estado: EstadoDoControle.executado, resultado: 'ok')),
        carregarRegistro: () async => _registro(),
      ),
    );

    expect(find.byKey(const ValueKey('controle-pc-limites')), findsOneWidget);
    expect(find.textContaining('lista fechada'), findsWidgets);
    expect(find.textContaining('HTTPS'), findsWidgets);
  });
}
