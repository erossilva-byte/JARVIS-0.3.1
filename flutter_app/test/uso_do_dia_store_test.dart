import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/services/uso_do_dia_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('registrar grava e ler devolve o uso do dia', () async {
    SharedPreferences.setMockInitialValues({});
    final store = UsoDoDiaStore(relogio: () => DateTime(2026, 12, 16, 9));

    await store.registrar(entrada: 40, saida: 10);
    await store.registrar(entrada: 100, saida: 50);

    final uso = await store.ler();
    expect(uso.chamadas, 2);
    expect(uso.tokensTotal, 200);
    expect(uso.texto(), 'hoje: 2 respostas de IA · 200 tokens');
  });

  test('virou o dia, ler zera a contagem sem apagar às cegas', () async {
    SharedPreferences.setMockInitialValues({});
    var agora = DateTime(2026, 12, 16, 23, 50);
    final store = UsoDoDiaStore(relogio: () => agora);

    await store.registrar(entrada: 10, saida: 5);
    expect((await store.ler()).tokensTotal, 15);

    agora = DateTime(2026, 12, 17, 0, 5);
    final novo = await store.ler();
    expect(novo.dia, '2026-12-17');
    expect(novo.chamadas, 0);
    expect(novo.tokensTotal, 0);

    await store.registrar(entrada: 7, saida: 3, );
    final depois = await store.ler();
    expect(depois.chamadas, 1);
    expect(depois.tokensTotal, 10);
  });

  test('valor corrompido no armazenamento não lança e vira vazio', () async {
    SharedPreferences.setMockInitialValues({UsoDoDiaStore.chave: '{quebrado'});
    final store = UsoDoDiaStore(relogio: () => DateTime(2026, 12, 16, 9));

    final uso = await store.ler();
    expect(uso.vazio, isTrue);
    await store.registrar(entrada: 5, saida: 5);
    expect((await store.ler()).tokensTotal, 10);
  });
}
