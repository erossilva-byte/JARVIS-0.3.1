import 'package:jarvis_nova/core/regras_wifi.dart';

void main() {
  final agora = DateTime.utc(2026, 12, 27, 12);

  Map<String, Object?> regra([Map<String, Object?> extra = const {}]) =>
      <String, Object?>{
        'id': 'casa',
        'tipo': 'wifi',
        'ssid': 'Casa',
        'rotinaId': 12,
        'texto': '',
        'ativa': true,
        'ultimaEm': null,
        ...extra,
      };

  // 1. Validação.
  var v = validarRegrasWifi([regra()]);
  assert(v.ok && v.regras.length == 1);
  assert(v.regras[0].ssid == 'Casa' && v.regras[0].rotinaId == 12);
  assert(validarRegrasWifi({'regras': [regra()]}).ok);
  final padrao = validarRegrasWifi([
    {'id': 'x', 'ssid': 'Casa', 'texto': 'beber água'}
  ]).regras[0];
  assert(padrao.ativa && padrao.ssid == 'Casa');
  assert(validarRegrasWifi([regra({'ssid': '  Casa  '})]).regras[0].ssid == 'Casa');

  assert(validarRegrasWifi(null).ok == false);
  assert(validarRegrasWifi([1]).ok == false);
  assert(validarRegrasWifi([regra({'foo': 1})]).ok == false);
  assert(validarRegrasWifi([regra(), regra()]).codigo == 'repetida');
  assert(validarRegrasWifi([regra({'id': 'a b'})]).ok == false);
  assert(validarRegrasWifi([regra({'tipo': 'bluetooth'})]).codigo == 'tipo');
  assert(validarRegrasWifi([regra({'ssid': '   '})]).ok == false);
  assert(validarRegrasWifi([regra({'ssid': 'x' * 65})]).codigo == 'limite');
  assert(validarRegrasWifi([regra({'ssid': 'Ca\u0000sa'})]).ok == false);
  assert(validarRegrasWifi([regra({'rotinaId': null, 'texto': ''})]).ok == false);
  assert(validarRegrasWifi([regra({'rotinaId': 0})]).ok == false);
  assert(validarRegrasWifi([regra({'rotinaId': 1.5})]).ok == false);
  assert(
      validarRegrasWifi([
        regra({'rotinaId': null, 'texto': 'x' * 301})
      ]).codigo ==
          'limite');
  assert(validarRegrasWifi([regra({'ativa': 'sim'})]).ok == false);
  assert(validarRegrasWifi([regra({'ultimaEm': 'ontem'})]).ok == false);
  assert(
      validarRegrasWifi(List<Object?>.generate(
              101, (i) => regra({'id': 'r$i'})))
          .codigo ==
      'limite');

  // 2. SSID.
  assert(ssidIgualWifi(' Casa ', 'casa'));
  assert(ssidIgualWifi('Casa', 'Casa'));
  assert(!ssidIgualWifi('Casa', 'Casa Visitantes'));

  // 3. Transição.
  final regras = validarRegrasWifi([
    regra(),
    regra({'id': 'trabalho', 'ssid': 'Escritorio', 'rotinaId': null, 'texto': 'Bater o ponto'}),
    regra({'id': 'inativa', 'ssid': 'Casa', 'ativa': false, 'texto': 'não deve aparecer'}),
    regra({'id': 'outra', 'ssid': 'Outra', 'texto': 'não deve aparecer'}),
  ]).regras;

  var r = avaliarChegadaWifi(regras,
      ssidAnterior: 'Escritorio', ssidAtual: 'casa', agora: agora);
  assert(r.ok && r.motivo == 'chegada' && r.eventos.length == 1);
  assert(r.eventos[0].regraId == 'casa' && r.eventos[0].rotinaId == 12);
  assert(r.eventos[0].aviso == 'Toque para executar');
  assert(r.eventos[0].executarAutomaticamente == false);

  r = avaliarChegadaWifi(regras,
      ssidAnterior: '', ssidAtual: 'Escritorio', agora: agora);
  assert(r.motivo == 'chegada' && r.eventos.length == 1);
  assert(r.eventos[0].regraId == 'trabalho');

  r = avaliarChegadaWifi(regras,
      ssidAnterior: null, ssidAtual: 'Casa', agora: agora);
  assert(r.ok && r.motivo == 'primeira-leitura' && r.eventos.isEmpty);

  r = avaliarChegadaWifi(regras,
      ssidAnterior: 'casa', ssidAtual: 'Casa', agora: agora);
  assert(r.motivo == 'mesma-rede' && r.eventos.isEmpty);

  r = avaliarChegadaWifi(regras,
      ssidAnterior: 'Casa', ssidAtual: '', agora: agora);
  assert(r.motivo == 'sem-rede' && r.eventos.isEmpty);

  r = avaliarChegadaWifi(regras,
      ssidAnterior: 'Casa', ssidAtual: 'Desconhecido', agora: agora);
  assert(r.motivo == 'chegada' && r.eventos.isEmpty);

  final duas = validarRegrasWifi([
    regra({'id': 'a'}),
    regra({'id': 'b', 'ssid': 'casa'}),
    regra({'id': 'c'}),
  ]).regras;
  r = avaliarChegadaWifi(duas,
      ssidAnterior: 'X', ssidAtual: 'Casa', agora: agora);
  assert(r.eventos.map((e) => e.regraId).join(',') == 'a,b,c');

  // 4. Janela de repetição.
  final recente = validarRegrasWifi([
    regra({'ultimaEm': agora.subtract(const Duration(seconds: 30)).millisecondsSinceEpoch})
  ]).regras;
  r = avaliarChegadaWifi(recente,
      ssidAnterior: 'X', ssidAtual: 'Casa', agora: agora);
  assert(r.eventos.isEmpty);
  r = avaliarChegadaWifi(recente,
      ssidAnterior: 'X', ssidAtual: 'Casa', agora: agora, janelaMs: 0);
  assert(r.eventos.length == 1);
  final antiga = validarRegrasWifi([
    regra({'ultimaEm': agora.subtract(const Duration(seconds: 61)).millisecondsSinceEpoch})
  ]).regras;
  r = avaliarChegadaWifi(antiga,
      ssidAnterior: 'X', ssidAtual: 'Casa', agora: agora);
  assert(r.eventos.length == 1);
  r = avaliarChegadaWifi(regras, ssidAnterior: 'X', ssidAtual: 'Casa');
  assert(r.ok && r.motivo == 'chegada');

  // 5. Erros de estado.
  assert(avaliarChegadaWifi(regras,
          ssidAnterior: 'X', ssidAtual: 'Casa', agora: agora, janelaMs: -1)
      .codigo ==
      'opcoes');

  // 6. Marcar execução sem modificar a original.
  final original = List<RegraWifi>.unmodifiable([
    regra().toRegra(),
    regra({'id': 'trabalho', 'ssid': 'Escritorio', 'rotinaId': 9}).toRegra(),
  ]);
  final depois = marcarExecutadaWifi(original, 'casa', agora);
  assert(depois[0].ultimaEm == agora && depois[1].ultimaEm == null);
  assert(original[0].ultimaEm == null);
  assert(depois != original);
  assert(avaliarChegadaWifi(depois,
          ssidAnterior: 'X',
          ssidAtual: 'Casa',
          agora: agora.add(const Duration(seconds: 1)))
      .eventos
      .isEmpty);
  final igual = marcarExecutadaWifi(original, 'nao-existe', agora);
  assert(igual[0].ultimaEm == null && igual[1].ultimaEm == null);
  assert(marcarExecutadaWifi(const [], 'casa', agora).isEmpty);

  // 7. Texto do aviso.
  const evRotina = EventoChegadaWifi(regraId: 'casa', ssid: 'Casa', rotinaId: 12);
  const evTexto = EventoChegadaWifi(
      regraId: 'trabalho', ssid: 'Escritorio', texto: 'Bater o ponto');
  final t1 = textoDoAvisoWifi(evRotina);
  final t2 = textoDoAvisoWifi(evTexto);
  assert(t1.contains('Casa') && t1.contains('rotina 12'));
  assert(t2.contains('Escritorio') && t2.contains('Bater o ponto'));

  print('ok regras_wifi');
}

extension on Map<String, Object?> {
  RegraWifi toRegra() {
    final r = validarRegrasWifi([this]).regras.first;
    return r;
  }
}
