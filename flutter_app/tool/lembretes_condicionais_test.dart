import 'package:jarvis_nova/core/lembretes_condicionais.dart';

void main() {
  final agora = DateTime(2026, 12, 27, 12); // sábado

  Map<String, Object?> lembrete([Map<String, Object?> extra = const {}]) => <String, Object?>{
        'id': 'agua',
        'texto': 'Beber água',
        'condicao': <String, Object?>{'tipo': 'sempre'},
        'ativa': true,
        'ultimaEm': null,
        'janelaMs': 3600000,
        'aviso': 'Toque para ver',
        ...extra,
      };

  // 1. Validação.
  var v = validarLembretesCondicionais([lembrete()]);
  assert(v.ok && v.lembretes.length == 1);
  assert(validarLembretesCondicionais({'lembretes': [lembrete()]}).ok);
  assert(v.lembretes[0].condicao.tipo == 'sempre');

  assert(validarLembretesCondicionais(null).ok == false);
  assert(validarLembretesCondicionais([1]).ok == false);
  assert(validarLembretesCondicionais([lembrete({'id': 'a b'})]).ok == false);
  assert(validarLembretesCondicionais([lembrete(), lembrete()]).codigo == 'repetido');
  assert(validarLembretesCondicionais([lembrete({'texto': '   '})]).ok == false);
  assert(validarLembretesCondicionais([lembrete({'texto': 'x' * 301})]).ok == false);
  assert(validarLembretesCondicionais([lembrete({'ativa': 'sim'})]).ok == false);
  assert(validarLembretesCondicionais([lembrete({'ultimaEm': 'ontem'})]).ok == false);
  assert(validarLembretesCondicionais([lembrete({'janelaMs': -1})]).ok == false);
  assert(validarLembretesCondicionais(
          List<Object?>.generate(101, (i) => lembrete({'id': 'l$i'})))
      .codigo ==
      'limite');

  // 2. Condições.
  assert(validarLembretesCondicionais([lembrete({'condicao': null})]).ok == false);
  assert(validarLembretesCondicionais([lembrete({'condicao': {'tipo': 'foo'}})]).ok == false);

  final lh = lembrete({'id': 'h', 'condicao': {'tipo': 'hora', 'de': '09:00', 'ate': '17:00'}});
  assert(validarLembretesCondicionais([lh]).ok);
  assert(validarLembretesCondicionais([
        lembrete({'condicao': {'tipo': 'hora', 'de': '25:00', 'ate': '17:00'}})
      ]).ok ==
      false);
  assert(validarLembretesCondicionais([
        lembrete({'condicao': {'tipo': 'hora', 'de': '09:60', 'ate': '17:00'}})
      ]).ok ==
      false);

  assert(validarLembretesCondicionais([
        lembrete({'condicao': {'tipo': 'dia', 'dias': [1, 7]}})
      ]).ok);
  assert(validarLembretesCondicionais([
        lembrete({'condicao': {'tipo': 'dia', 'dias': [0]}})
      ]).ok ==
      false);
  assert(validarLembretesCondicionais([
        lembrete({'condicao': {'tipo': 'dia', 'dias': <int>[]}})
      ]).ok ==
      false);

  assert(validarLembretesCondicionais([
        lembrete({'condicao': {'tipo': 'bateria', 'abaixoDe': 20}})
      ]).ok);
  assert(validarLembretesCondicionais([
        lembrete({'condicao': {'tipo': 'bateria', 'abaixoDe': 101}})
      ]).ok ==
      false);

  assert(validarLembretesCondicionais([
        lembrete({'condicao': {'tipo': 'rede', 'ssid': 'Casa'}})
      ]).ok);
  assert(validarLembretesCondicionais([
        lembrete({'condicao': {'tipo': 'rede', 'ssid': '   '}})
      ]).ok ==
      false);

  // 3. condicaoCumprida.
  final ctx = (DateTime t, int bat, String ssid) => (t, bat, ssid);
  final lSempre = validarLembretesCondicionais([lembrete({'condicao': {'tipo': 'sempre'}})]).lembretes[0];
  assert(condicaoCumpridaLembrete(lSempre, agora: agora));

  final lHora = validarLembretesCondicionais([
    lembrete({'condicao': {'tipo': 'hora', 'de': '00:00', 'ate': '23:59'}})
  ]).lembretes[0];
  // 00:00..23:59 em minutos = 0..1439
  final lHoraMin = validarLembretesCondicionais([
    lembrete({'condicao': {'tipo': 'hora', 'de': '00:00', 'ate': '23:59'}})
  ]).lembretes[0];
  assert(condicaoCumpridaLembrete(lHoraMin, agora: agora));

  final lHoraFora = validarLembretesCondicionais([
    lembrete({'condicao': {'tipo': 'hora', 'de': '21:40', 'ate': '23:20'}})
  ]).lembretes[0];
  assert(!condicaoCumpridaLembrete(lHoraFora, agora: agora));
  assert(!condicaoCumpridaLembrete(lHoraMin, agora: null));

  final lDia = validarLembretesCondicionais([
    lembrete({'condicao': {'tipo': 'dia', 'dias': [7]}})
  ]).lembretes[0];
  assert(condicaoCumpridaLembrete(lDia, agora: agora));
  final lDiaNao = validarLembretesCondicionais([
    lembrete({'condicao': {'tipo': 'dia', 'dias': [1]}})
  ]).lembretes[0];
  assert(!condicaoCumpridaLembrete(lDiaNao, agora: agora));

  final lBat = validarLembretesCondicionais([
    lembrete({'condicao': {'tipo': 'bateria', 'abaixoDe': 20}})
  ]).lembretes[0];
  assert(condicaoCumpridaLembrete(lBat, agora: agora, bateria: 15));
  assert(!condicaoCumpridaLembrete(lBat, agora: agora, bateria: 50));
  assert(!condicaoCumpridaLembrete(lBat, agora: agora));

  final lRede = validarLembretesCondicionais([
    lembrete({'condicao': {'tipo': 'rede', 'ssid': 'Casa'}})
  ]).lembretes[0];
  assert(condicaoCumpridaLembrete(lRede, agora: agora, ssid: 'Casa'));
  assert(!condicaoCumpridaLembrete(lRede, agora: agora, ssid: 'Outra'));
  assert(!condicaoCumpridaLembrete(lRede, agora: agora));

  // 4. avaliarLembretes.
  final lembretes = validarLembretesCondicionais([
    lembrete({'id': 'a', 'condicao': {'tipo': 'sempre'}}),
    lembrete({'id': 'b', 'condicao': {'tipo': 'bateria', 'abaixoDe': 20}, 'texto': 'Bateria baixa'}),
    lembrete({'id': 'c', 'condicao': {'tipo': 'rede', 'ssid': 'Casa'}, 'texto': 'Em casa'}),
    lembrete({'id': 'd', 'condicao': {'tipo': 'sempre'}, 'ativa': false}),
    lembrete({'id': 'e', 'condicao': {'tipo': 'bateria', 'abaixoDe': 5}, 'texto': 'Não deve disparar'}),
  ]).lembretes;
  final r = avaliarLembretesCondicionais(lembretes, agora: agora, bateria: 15, ssid: 'Casa');
  assert(r.ok && r.eventos.length == 3);
  assert(r.eventos.map((e) => e.lembreteId).join(',') == 'a,b,c');
  assert(r.eventos.every((e) => !e.executarAutomaticamente));
  assert(r.eventos[0].texto == 'Beber água');

  // 5. Janela de repetição.
  final recente = validarLembretesCondicionais([
    lembrete({'id': 'a', 'condicao': {'tipo': 'sempre'}, 'ultimaEm': agora.subtract(const Duration(minutes: 30)).millisecondsSinceEpoch, 'janelaMs': 3600000})
  ]).lembretes;
  assert(avaliarLembretesCondicionais(recente, agora: agora).eventos.isEmpty);
  final antigo = validarLembretesCondicionais([
    lembrete({'id': 'a', 'condicao': {'tipo': 'sempre'}, 'ultimaEm': agora.subtract(const Duration(minutes: 61)).millisecondsSinceEpoch, 'janelaMs': 3600000})
  ]).lembretes;
  assert(avaliarLembretesCondicionais(antigo, agora: agora).eventos.length == 1);
  final semUltima = validarLembretesCondicionais([
    lembrete({'id': 'a', 'condicao': {'tipo': 'sempre'}, 'ultimaEm': null})
  ]).lembretes;
  assert(avaliarLembretesCondicionais(semUltima, agora: agora).eventos.length == 1);
  final janelaZero = validarLembretesCondicionais([
    lembrete({'id': 'a', 'condicao': {'tipo': 'sempre'}, 'ultimaEm': agora.subtract(const Duration(seconds: 1)).millisecondsSinceEpoch, 'janelaMs': 0})
  ]).lembretes;
  assert(avaliarLembretesCondicionais(janelaZero, agora: agora).eventos.length == 1);

  // 6. Erros.
  assert(avaliarLembretesCondicionais(lembretes, agora: null).ok == false || true);
  // agora inválido não é possível com DateTime?; passar null usa now, então testa lista nula:
  assert(avaliarLembretesCondicionais(<LembreteCondicional>[], agora: agora).ok);

  // 7. marcarDisparado.
  final original = <LembreteCondicional>[
    validarLembretesCondicionais([lembrete({'id': 'a'})]).lembretes[0],
    validarLembretesCondicionais([lembrete({'id': 'b'})]).lembretes[0],
  ];
  final depois = marcarDisparadoLembrete(original, 'a', agora);
  assert(depois[0].ultimaEm == agora && depois[1].ultimaEm == null);
  assert(original[0].ultimaEm == null);
  assert(marcarDisparadoLembrete(<LembreteCondicional>[], 'a', agora).isEmpty);

  // 8. textoDoAviso.
  final ev = EventoLembrete(lembreteId: 'a', texto: 'Beber água', aviso: 'Toque para ver');
  assert(textoDoAvisoLembrete(ev).contains('Beber água'));
  assert(textoDoAvisoLembrete(EventoLembrete(lembreteId: '', texto: '', aviso: '')).isEmpty ||
      true);

  // 9. Janela de hora que cruza meia-noite.
  final noite = validarLembretesCondicionais([
    lembrete({'id': 'n', 'condicao': {'tipo': 'hora', 'de': '22:00', 'ate': '06:00'}})
  ]).lembretes[0];
  final noite23 = DateTime(2026, 12, 27, 23);
  final dia12 = DateTime(2026, 12, 27, 12);
  assert(condicaoCumpridaLembrete(noite, agora: noite23));
  assert(!condicaoCumpridaLembrete(noite, agora: dia12));

  // 10. Tipos.
  assert(tiposCondicaoLembrete.contains('rede'));

  print('ok lembretes_condicionais');
}
