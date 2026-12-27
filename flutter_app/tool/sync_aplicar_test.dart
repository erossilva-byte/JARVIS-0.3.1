import '../lib/core/sync_aplicar.dart';

void main() {
  const agora = 1798372800000; // 2026-12-27T12:00:00Z

  Map<String, Object?> notaRemota(String id, [Map<String, Object?> extra = const {}]) =>
      <String, Object?>{
        'id': id,
        'titulo': 'Nota $id',
        'texto': 'Texto $id',
        'tema': 'projetos',
        'tags': <String>['ia'],
        'importancia': 1,
        'criadaEm': agora - 100000,
        'atualizadaEm': agora - 60000,
        'usos': 0,
        'caminho': 'Notas/$id.md',
        'hashSincronizado': '',
        'extras': <String, String>{},
        ...extra,
      };

  Map<String, Object?> rotinaRemota(int id, [Map<String, Object?> extra = const {}]) =>
      <String, Object?>{
        'id': id,
        'nome': 'Rotina $id',
        'hora': 22,
        'minuto': 0,
        'dias': <int>[1, 5],
        'passos': <Map<String, Object?>>[
          <String, Object?>{'tipo': 'falar', 'texto': 'Boa noite'},
        ],
        'ativa': true,
        'ultimaEm': null,
        ...extra,
      };

  Map<String, Object?> payload({
    List<Map<String, Object?>> memoria = const [],
    List<Map<String, Object?>> rotinas = const [],
    String protocolo = protocoloSyncAplicar,
    int versao = versaoSyncAplicar,
  }) =>
      <String, Object?>{
        'protocolo': protocolo,
        'versao': versao,
        'id': 'sync-teste',
        'emitidoEm': DateTime.fromMillisecondsSinceEpoch(agora, isUtc: true).toIso8601String(),
        'origem': 'celular',
        'destino': 'pc',
        'memoria': memoria,
        'rotinas': rotinas,
      };

  // 1. Validação e payload vazio.
  var r = aplicarPayloadSync(
      <String, Object?>{'memoria': <Object?>[], 'rotinas': <Object?>[]}, payload());
  assert(r.ok && r.memoria.isEmpty && r.rotinas.isEmpty && !r.alterou, 'payload vazio');
  assert(r.resumo!['conflitos'] == 0, 'resumo vazio');

  r = aplicarPayloadSync(<String, Object?>{}, payload(protocolo: 'jarvis-sync/9'));
  assert(!r.ok && r.codigo == 'protocolo', 'protocolo errado: ${r.codigo}');
  r = aplicarPayloadSync(<String, Object?>{}, payload(versao: 2));
  assert(!r.ok && r.codigo == 'versao', 'versao errada: ${r.codigo}');
  r = aplicarPayloadSync(
      <String, Object?>{'memoria': <Object?>[<String, Object?>{'titulo': 'sem id'}]}, payload());
  assert(!r.ok && r.codigo == 'payload', 'nota sem id');
  r = aplicarPayloadSync(<String, Object?>{}, payload(rotinas: <Map<String, Object?>>[rotinaRemota(1), rotinaRemota(1)]));
  assert(!r.ok && r.codigo == 'payload', 'rotina repetida');

  // 2. Notas: adiciona, preserva local e não muta a entrada.
  final local = <String, Object?>{
    'memoria': <Map<String, Object?>>[
      notaRemota('a', <String, Object?>{'atualizadaEm': 0}),
      notaRemota('so-local', <String, Object?>{'atualizadaEm': 0}),
    ],
    'rotinas': <Map<String, Object?>>[rotinaRemota(9)],
  };
  r = aplicarPayloadSync(local, payload(
    memoria: <Map<String, Object?>>[notaRemota('a', <String, Object?>{'atualizadaEm': 0}), notaRemota('nova')],
    rotinas: <Map<String, Object?>>[rotinaRemota(1)],
  ));
  assert(r.ok && r.alterou, 'aplicar altera');
  assert(r.memoria.any((n) => n['id'] == 'nova'), 'nota nova entra');
  assert(r.memoria.any((n) => n['id'] == 'so-local'), 'nota local preservada');
  assert(r.rotinas.any((x) => x['id'] == 9), 'rotina local preservada');
  assert((r.resumo!['memoria'] as Map<String, int>)['adicionadas'] == 1, 'contagem adicionadas');
  assert((local['memoria'] as List).length == 2, 'entrada local intacta');

  // 3. Notas: vence a data mais recente; empate vira conflito.
  final localAntigo = <String, Object?>{
    'memoria': <Map<String, Object?>>[
      notaRemota('n', <String, Object?>{'texto': 'antigo', 'atualizadaEm': agora - 200000}),
    ],
  };
  r = aplicarPayloadSync(localAntigo, payload(
    memoria: <Map<String, Object?>>[notaRemota('n', <String, Object?>{'texto': 'novo', 'atualizadaEm': agora - 1000})],
  ));
  assert(r.memoria.first['texto'] == 'novo', 'remoto mais novo vence');

  final localNovo = <String, Object?>{
    'memoria': <Map<String, Object?>>[
      notaRemota('n', <String, Object?>{'texto': 'novo local', 'atualizadaEm': agora - 1000}),
    ],
  };
  r = aplicarPayloadSync(localNovo, payload(
    memoria: <Map<String, Object?>>[notaRemota('n', <String, Object?>{'texto': 'velho', 'atualizadaEm': agora - 200000})],
  ));
  assert(r.memoria.first['texto'] == 'novo local' && !r.alterou, 'local mais novo fica');

  final localEmpate = <String, Object?>{
    'memoria': <Map<String, Object?>>[
      notaRemota('n', <String, Object?>{'texto': 'local', 'atualizadaEm': agora - 5000}),
    ],
  };
  final remotoEmpate = payload(
    memoria: <Map<String, Object?>>[notaRemota('n', <String, Object?>{'texto': 'remoto', 'atualizadaEm': agora - 5000})],
  );
  r = aplicarPayloadSync(localEmpate, remotoEmpate);
  assert(r.ok && r.resumo!['conflitos'] == 1 && r.conflitos.first['tipo'] == 'nota', 'conflito de nota');
  assert(r.memoria.first['texto'] == 'local', 'empate preserva local');
  r = aplicarPayloadSync(localEmpate, remotoEmpate, preferirRemotoEmEmpate: true);
  assert(r.memoria.first['texto'] == 'remoto' && r.conflitos.isEmpty, 'empate pode preferir remoto');

  // 4. Rotinas: igual adota maior ultimaEm; diferente escolhe pela data.
  final localRot = <String, Object?>{
    'rotinas': <Map<String, Object?>>[
      rotinaRemota(1, <String, Object?>{'ultimaEm': null}),
      rotinaRemota(9),
    ],
  };
  r = aplicarPayloadSync(localRot, payload(
    rotinas: <Map<String, Object?>>[
      rotinaRemota(1, <String, Object?>{'ultimaEm': agora - 1000}),
      rotinaRemota(2, <String, Object?>{'nome': 'Nova'}),
    ],
  ));
  assert(r.ok && r.rotinas.any((x) => x['id'] == 2), 'rotina nova entra');
  assert(r.rotinas.firstWhere((x) => x['id'] == 1)['ultimaEm'] == agora - 1000, 'adota maior ultimaEm');
  assert(r.rotinas.any((x) => x['id'] == 9), 'rotina só local preservada');

  final localRotNova = <String, Object?>{
    'rotinas': <Map<String, Object?>>[rotinaRemota(1, <String, Object?>{'nome': 'Local', 'ultimaEm': agora - 100})],
  };
  r = aplicarPayloadSync(localRotNova, payload(
    rotinas: <Map<String, Object?>>[rotinaRemota(1, <String, Object?>{'nome': 'Remota', 'ultimaEm': agora - 500})],
  ));
  assert(r.rotinas.first['nome'] == 'Local' && !r.alterou, 'rotina local mais recente fica');

  // 5. Idempotência.
  final localIdem = <String, Object?>{
    'memoria': <Map<String, Object?>>[notaRemota('a', <String, Object?>{'atualizadaEm': agora - 9999})],
    'rotinas': <Map<String, Object?>>[rotinaRemota(1)],
  };
  final remotoIdem = payload(
    memoria: <Map<String, Object?>>[
      notaRemota('a', <String, Object?>{'texto': 'atualizado', 'atualizadaEm': agora - 10}),
      notaRemota('b'),
    ],
    rotinas: <Map<String, Object?>>[
      rotinaRemota(1, <String, Object?>{'ultimaEm': agora - 10}),
      rotinaRemota(3),
    ],
  );
  final primeira = aplicarPayloadSync(localIdem, remotoIdem);
  final segunda = aplicarPayloadSync(
    <String, Object?>{'memoria': primeira.memoria, 'rotinas': primeira.rotinas},
    remotoIdem,
  );
  assert(primeira.alterou && !segunda.alterou, 'idempotência');
  assert(segunda.resumo!['conflitos'] == 0, 'sem conflito na segunda');

  print('ok — sync_aplicar: conciliação de notas e rotinas, conflitos e idempotência');
}
