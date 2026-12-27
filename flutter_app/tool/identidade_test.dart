// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/identidade.dart';

void main() {
  final store = MemoriaIdentidadeStore();

  // dataValida
  assert(dataValidaIdentidade('2020-02-29') == true);
  assert(dataValidaIdentidade('2021-02-29') == false);
  assert(dataValidaIdentidade('abc') == false);

  // idadeDetalhada from birthdate
  final dd = idadeDetalhadaIdentidade('2000-01-01', null, hojeMs: DateTime.utc(2024, 6, 15).millisecondsSinceEpoch);
  assert(dd != null && (dd['anos'] as int) >= 24);

  // idadeBase approx
  final dd2 = idadeDetalhadaIdentidade(null, {'idadeBase': 25, 'idadeEm': '2020-01-01'}, hojeMs: DateTime.utc(2024, 1, 1).millisecondsSinceEpoch);
  assert(dd2 != null && dd2['aproximada'] == true);

  // camposPersonalizados
  final cp = camposPersonalizadosIdentidade([{'rotulo': 'x', 'valor': 'y'}, {'rotulo': '', 'valor': 'z'}]);
  assert(cp.length == 1);

  // preparar + validar + salvar
  final sv = salvarIdentidade(store, {'nome': 'Maria', 'nascimento': '1990-05-10'}, relogioMs: 1000);
  assert(sv['ok'] == true, 'salvar');
  final p = sv['perfil'] as Map<String, dynamic>;
  assert(p['nome'] == 'Maria');
  assert(validarIdentidade(p).isEmpty);

  // listar/buscar/resolver
  assert(listarIdentidade(store).length == 1);
  assert(buscarIdentidade(store, 'mar').length == 1);
  final res = resolverIdentidade(store, 'maria');
  assert(res['tipo'] == 'exato');

  // consentir
  final cons = consentirIdentidade(store, p['id'], 'voz', null, relogioMs: 2000);
  assert(cons['ok'] == true);

  consentirIdentidade(store, p['id'], 'rosto', null, relogioMs: 2500);
  final rosto = definirRostoIdentidade(store, p['id'], {'dhash': '0123456789abcdef'}, relogioMs: 3000);
  assert(rosto['ok'] == true);

  // definirFoto validation
  final foto = definirFotoIdentidade(store, p['id'], 'data:image/png;base64,AAAA', relogioMs: 4000);
  assert(foto['ok'] == true);

  // revogar
  final rev = revogarConsentimentoIdentidade(store, p['id'], 'voz');
  assert(rev['ok'] == true);

  // remover
  assert(removerIdentidade(store, p['id'])['ok'] == true);
  assert(listarIdentidade(store).isEmpty);

  // descrever
  final p2 = prepararIdentidade({'nome': 'João'}, null, relogioMs: 5000);
  assert(descreverIdentidade(p2).contains('João'));

  // resumo
  final r = resumoIdentidade(store);
  assert(r['total'] == 0);

  // config
  final cfg = configIdentidade(store);
  assert(cfg['voz'] == true);
  final cfg2 = salvarConfigIdentidade(store, {'limiar': 0.9});
  assert((cfg2['limiar'] as num) <= 0.92);

  // avaliarAmostra
  final am = avaliarAmostraIdentidade({'qualidade': {'falaSeg': 0.5, 'snrDb': 5}}, null);
  assert(am['ok'] == false);
  assert((am['problemas'] as List).isNotEmpty);

  // normalizar
  assert(normalizarIdentidade('Café') == 'cafe');

  print('ok identidade');
}
