import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/conta_google.dart';
import 'package:jarvis_nova/core/palco.dart';
import 'package:jarvis_nova/services/abertura_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _maria = EmailImportante(
    id: 'm1',
    remetente: 'Maria',
    emailRemetente: 'maria@exemplo.com',
    assunto: 'Proposta');
const _joao = EmailImportante(
    id: 'j1',
    remetente: 'João',
    emailRemetente: 'joao@exemplo.com',
    assunto: 'Reunião');

final _noticias = [
  const ItemPalco(
      tipo: TipoPalco.noticia,
      titulo: 'Manchete um',
      url: 'https://exemplo.com/1',
      fonte: 'Portal'),
];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
      'primeira abertura mostra notícias, marca e-mails como vistos e não alarma',
      () async {
    var emails = [_maria, _joao];
    final servico = AberturaService(
      emails: () async => emails,
      conta: () async => 'eu@gmail.com',
      noticias: () async => _noticias,
      agora: () => DateTime(2026, 12, 25, 9),
    );
    final texto = await servico.boasVindas();
    expect(texto, contains('Notícias recentes agora'));
    expect(texto, contains('Manchete um'));
    expect(texto, contains('Portal'));
    expect(texto, isNot(contains('e-mail novo')),
        reason: 'primeira abertura não pode alarmar com e-mails antigos');

    // Mesmo dia, sem e-mail novo: nada de notícias de novo nem de e-mail.
    final igual = await servico.boasVindas();
    expect(igual, isEmpty);

    // Chega um e-mail novo no mesmo dia: só o alerta de e-mail.
    emails = [_maria, _joao, _outro()];
    final comNovo = await servico.boasVindas();
    expect(comNovo, contains('1 e-mail novo'));
    expect(comNovo, contains('Novo assunto'));
    expect(comNovo, isNot(contains('Notícias recentes')),
        reason: 'notícias já apareceram hoje');

    // Terceira abertura: o mesmo e-mail não alerta de novo.
    expect(await servico.boasVindas(), isEmpty);
  });

  test('notícias voltam no dia seguinte e falha de rede fica calada', () async {
    var falharNoticias = true;
    var chamadasNoticias = 0;
    final servico = AberturaService(
      noticias: () async {
        chamadasNoticias++;
        if (falharNoticias) throw Exception('sem rede');
        return _noticias;
      },
      agora: () => DateTime(2026, 12, 25, 9),
    );
    expect(await servico.boasVindas(), isEmpty);
    expect(chamadasNoticias, 1);

    // Falhou: tenta de novo na próxima abertura.
    falharNoticias = false;
    final segunda = await servico.boasVindas();
    expect(segunda, contains('Notícias recentes agora'));
    expect(await servico.boasVindas(), isEmpty);

    // Outro dia: notícias de novo.
    final outroDia = AberturaService(
      noticias: () async => _noticias,
      agora: () => DateTime(2026, 12, 26, 8),
    );
    expect(await outroDia.boasVindas(), contains('Manchete um'));
  });

  test('troca de conta Google não gera alarme falso de e-mails novos',
      () async {
    var conta = 'a@gmail.com';
    var emails = [_maria];
    final servico = AberturaService(
      emails: () async => emails,
      conta: () async => conta,
      agora: () => DateTime(2026, 12, 25, 9),
    );
    await servico.boasVindas(); // marca como visto

    conta = 'b@gmail.com';
    emails = [_joao];
    final trocada = await servico.boasVindas();
    expect(trocada, isNot(contains('e-mail novo')),
        reason: 'conta nova não pode alarmar com e-mails antigos');
    // E depois marca os da conta nova.
    expect(await servico.boasVindas(), isEmpty);

    // E-mail novo na conta nova alerta normalmente.
    emails = [_joao, _outro()];
    expect(await servico.boasVindas(), contains('1 e-mail novo'));
  });

  test('falha nos e-mails não impede as notícias nem gera alerta inventado',
      () async {
    final servico = AberturaService(
      emails: () async => throw Exception('sem rede'),
      noticias: () async => _noticias,
      agora: () => DateTime(2026, 12, 25, 9),
    );
    final texto = await servico.boasVindas();
    expect(texto, contains('Notícias recentes agora'));
    expect(texto, isNot(contains('e-mail novo')));
  });
}

EmailImportante _outro() => const EmailImportante(
    id: 'n1',
    remetente: 'Pedro',
    emailRemetente: 'pedro@exemplo.com',
    assunto: 'Novo assunto');
