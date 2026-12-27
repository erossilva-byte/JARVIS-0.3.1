import 'dart:convert';

import 'package:jarvis_nova/core/licoes_app.dart';
import 'package:jarvis_nova/core/sync_aplicar.dart';
import 'package:jarvis_nova/core/sync_pacote.dart';

int _falhas = 0;
int _total = 0;
void _ok(String nome, bool cond, [Object? detalhe]) {
  _total++;
  if (cond) {
    // ignore: avoid_print
    print('OK: $nome');
  } else {
    _falhas++;
    // ignore: avoid_print
    print('FALHA: $nome${detalhe == null ? '' : ' -> $detalhe'}');
  }
}

const _agora = 1798372800000; // 2026-12-27T12:00:00.000Z
const _segredo = 'segredo-de-teste-licoes-sync-0123456789abcdef';
String _iso(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();

List<Map<String, Object?>> _passos() => <Map<String, Object?>>[
      <String, Object?>{
        'tipo': 'clicar',
        'alvo': 'Chat',
        'confirmacao': 'Mensagens'
      },
      <String, Object?>{
        'tipo': 'tocar',
        'alvo': 'Campo de mensagem',
        'confirmacao': 'Digite uma mensagem'
      },
    ];

Map<String, Object?> _licao([Map<String, Object?> extra = const {}]) =>
    <String, Object?>{
      'pacote': 'com.whatsapp',
      'objetivo': 'Enviar mensagem para mãe',
      'passos': _passos(),
      'vezes': 1,
      'criadaEm': _agora - 10000,
      'ultimaEm': _agora,
      ...extra,
    };

Map<String, Object?> _payload([Map<String, Object?> extra = const {}]) =>
    <String, Object?>{
      'protocolo': protocoloSync,
      'versao': versaoSync,
      'id': 'sync-licoes',
      'emitidoEm': _iso(_agora),
      'origem': 'celular',
      'destino': 'pc',
      'memoria': <Object?>[],
      'rotinas': <Object?>[],
      ...extra,
    };

Map<String, Object?> _dados([Map<String, Object?> extra = const {}]) =>
    <String, Object?>{
      'id': 'sync-licoes',
      'emitidoEm': _iso(_agora),
      'origem': 'celular',
      'destino': 'pc',
      'memoria': <Object?>[],
      'rotinas': <Object?>[],
      ...extra,
    };

Map<String, Object?> _local([List<Object?> licoes = const []]) =>
    <String, Object?>{
      'memoria': <Object?>[],
      'rotinas': <Object?>[],
      'licoes': licoes,
    };

Map<String, int> _contagem(Map<String, Object?> resumo) =>
    Map<String, int>.from(resumo['licoes'] as Map);

void main() {
  /* 1. Pacote: campo licoes é opcional e retrocompatível. */
  var p = validarPayload(_payload());
  _ok(
      'payload sem licoes continua válido e sem o campo',
      p.ok &&
          p.payload != null &&
          !(p.payload as Map).containsKey('licoes'),
      p.erro);
  final payloadAntigo = p.payload!;
  final envelopeAntigo = <String, Object?>{
    'protocolo': protocoloSync,
    'payload': payloadAntigo,
    'assinatura': assinarPayload(payloadAntigo, _segredo),
  };
  var v = verificarPacote(envelopeAntigo, _segredo, agora: _agora);
  _ok(
      'assinatura antiga (sem licoes) continua conferindo',
      v.ok &&
          v.resumo != null &&
          v.resumo!['licoes'] == 0 &&
          !v.payload!.containsKey('licoes'),
      v.erro);

  p = validarPayload(_payload({
    'licoes': <Object?>[_licao()]
  }));
  final payloadComLicoes = p.payload!;
  final licoesNormalizadas = (payloadComLicoes['licoes'] as List)
      .cast<Map<String, Object?>>();
  _ok(
      'payload com licoes normaliza a lição e mantém o campo',
      p.ok &&
          licoesNormalizadas.length == 1 &&
          licoesNormalizadas[0]['pacote'] == 'com.whatsapp' &&
          licoesNormalizadas[0]['vezes'] == 1 &&
          licoesNormalizadas[0]['ultimaEm'] == _agora &&
          RegExp(r'^licao-[0-9a-f]{8}$')
              .hasMatch(licoesNormalizadas[0]['id'] as String),
      licoesNormalizadas);
  _ok('licoes entram na assinatura (muda o HMAC)',
      assinarPayload(payloadComLicoes, _segredo) !=
          assinarPayload(payloadAntigo, _segredo));

  final pacoteNovo = criarPacote(_dados({
    'licoes': <Object?>[_licao()]
  }), _segredo);
  v = verificarPacote(pacoteNovo, _segredo, agora: _agora);
  _ok(
      'criarPacote + verificarPacote com licoes dá resumo 1',
      v.ok &&
          (v.payload!['licoes'] as List).length == 1 &&
          v.resumo!['licoes'] == 1,
      v.resumo);

  final adulterado = jsonDecode(jsonEncode(pacoteNovo)) as Map<String, Object?>;
  final payloadAdulterado = adulterado['payload'] as Map<String, Object?>;
  final licoesAdulteradas =
      (payloadAdulterado['licoes'] as List).cast<Map<String, Object?>>();
  licoesAdulteradas[0]['objetivo'] = 'Outro objetivo qualquer';
  v = verificarPacote(adulterado, _segredo, agora: _agora);
  _ok('lição adulterada no envelope quebra a assinatura',
      !v.ok && v.erro.toLowerCase().contains('assinatura'), v.erro);

  final semLicoes = criarPacote(_dados(), _segredo);
  _ok(
      'criarPacote sem licoes não adiciona o campo',
      !(semLicoes['payload'] as Map).containsKey('licoes'));
  _ok('payload sem licoes e payload com licoes têm HMAC diferente',
      semLicoes['assinatura'] != pacoteNovo['assinatura']);

  /* 2. Validações de licoes no pacote. */
  p = validarPayload(_payload({'licoes': 'x'}));
  _ok('licoes que não é lista é recusado', !p.ok, p.codigo);
  p = validarPayload(_payload({
    'licoes': <Object?>[
      _licao({'pacote': 'com.nu.production'})
    ]
  }));
  _ok('lição de app bloqueado é recusada no pacote', !p.ok, p.codigo);
  p = validarPayload(_payload({
    'licoes': <Object?>[
      _licao({
        'passos': <Object?>[
          <String, Object?>{
            'tipo': 'clicar',
            'alvo': 'Campo de senha',
            'confirmacao': 'ok'
          }
        ]
      })
    ]
  }));
  _ok('lição com segredo é recusada no pacote', !p.ok, p.codigo);
  p = validarPayload(_payload({
    'licoes': <Object?>[_licao(), _licao()]
  }));
  _ok('lição repetida é recusada no pacote',
      !p.ok && p.erro.toLowerCase().contains('repetida'), p.erro);
  p = validarPayload(_payload({
    'licoes': <Object?>[
      _licao({'passos': <Object?>[]})
    ]
  }));
  _ok('lição sem passos é recusada no pacote', !p.ok, p.codigo);
  final muitas = <Object?>[
    for (var i = 0; i < maxLicoesSync + 1; i++)
      _licao({'objetivo': 'Objetivo número $i'})
  ];
  p = validarPayload(_payload({'licoes': muitas}));
  _ok(
      'pacote com mais de 200 lições é recusado',
      !p.ok && p.erro.contains('lições'),
      p.erro);

  /* 3. Conciliação: adicionar, manter, igual, atualizar e mesclar contagens. */
  var r = aplicarPayloadSync(_local(), _payload({
    'licoes': <Object?>[_licao()]
  }));
  _ok(
      'lição remota nova entra na lista e altera',
      r.ok &&
          r.licoes.length == 1 &&
          r.licoes[0]['objetivo'] == 'Enviar mensagem para mãe' &&
          _contagem(r.resumo!)['adicionadas'] == 1 &&
          _contagem(r.resumo!)['atualizadas'] == 0 &&
          r.alterou,
      r.resumo);

  r = aplicarPayloadSync(
      _local([
        _licao({'objetivo': 'Lição só local'})
      ]),
      _payload({'licoes': <Object?>[]}));
  _ok(
      'lição só local é mantida e não altera',
      r.ok &&
          r.licoes.length == 1 &&
          r.licoes[0]['objetivo'] == 'Lição só local' &&
          _contagem(r.resumo!)['mantidas'] == 1 &&
          _contagem(r.resumo!)['adicionadas'] == 0 &&
          _contagem(r.resumo!)['atualizadas'] == 0 &&
          !r.alterou,
      r.resumo);

  r = aplicarPayloadSync(_local([_licao()]), _payload({
    'licoes': <Object?>[_licao()]
  }));
  _ok(
      'lição igual nos dois lados fica como está e não altera',
      r.ok &&
          r.licoes.length == 1 &&
          _contagem(r.resumo!)['iguais'] == 1 &&
          _contagem(r.resumo!)['atualizadas'] == 0 &&
          !r.alterou,
      r.resumo);

  final passosNovos = <Object?>[
    <String, Object?>{
      'tipo': 'clicar',
      'alvo': 'Conversa',
      'confirmacao': 'Aberta'
    }
  ];
  r = aplicarPayloadSync(
      _local([
        _licao({'ultimaEm': _agora - 5000})
      ]),
      _payload({
        'licoes': <Object?>[
          _licao({'passos': passosNovos, 'ultimaEm': _agora})
        ]
      }));
  _ok(
      'lição remota mais recente atualiza os passos',
      r.ok &&
          (r.licoes[0]['passos'] as List).cast<Map>() [0]['alvo'] ==
              'Conversa' &&
          _contagem(r.resumo!)['atualizadas'] == 1 &&
          _contagem(r.resumo!)['iguais'] == 0 &&
          r.alterou,
      r.resumo);

  r = aplicarPayloadSync(
      _local([
        _licao({'passos': passosNovos, 'ultimaEm': _agora})
      ]),
      _payload({
        'licoes': <Object?>[
          _licao({'ultimaEm': _agora - 5000})
        ]
      }));
  _ok(
      'lição local mais recente fica com os passos locais',
      r.ok &&
          (r.licoes[0]['passos'] as List).cast<Map>()[0]['alvo'] ==
              'Conversa' &&
          _contagem(r.resumo!)['iguais'] == 1 &&
          !r.alterou,
      r.resumo);

  r = aplicarPayloadSync(
      _local([
        _licao({'vezes': 1, 'criadaEm': _agora - 5000, 'ultimaEm': _agora - 1000})
      ]),
      _payload({
        'licoes': <Object?>[
          _licao({'vezes': 3, 'criadaEm': _agora - 4000, 'ultimaEm': _agora})
        ]
      }));
  _ok(
      'mescla fica com maior vezes, menor criadaEm e passos da mais recente',
      r.ok &&
          r.licoes.length == 1 &&
          r.licoes[0]['vezes'] == 3 &&
          r.licoes[0]['criadaEm'] == _agora - 5000 &&
          r.licoes[0]['ultimaEm'] == _agora &&
          _contagem(r.resumo!)['atualizadas'] == 1 &&
          r.alterou,
      r.licoes[0]);

  /* 4. Empate com passos diferentes: conflito preserva local; opção remota vence. */
  final passosLocais = <Object?>[
    <String, Object?>{
      'tipo': 'clicar',
      'alvo': 'Chat local',
      'confirmacao': 'ok'
    }
  ];
  final passosRemotos = <Object?>[
    <String, Object?>{
      'tipo': 'clicar',
      'alvo': 'Chat remoto',
      'confirmacao': 'ok'
    }
  ];
  final localEmpate = _licao({'passos': passosLocais, 'ultimaEm': _agora});
  final remotoEmpate = _licao({'passos': passosRemotos, 'ultimaEm': _agora});
  r = aplicarPayloadSync(_local([localEmpate]), _payload({
    'licoes': <Object?>[remotoEmpate]
  }));
  _ok(
      'empate com passos diferentes vira conflito e preserva o local',
      r.ok &&
          (r.licoes[0]['passos'] as List).cast<Map>()[0]['alvo'] ==
              'Chat local' &&
          _contagem(r.resumo!)['conflitos'] == 1 &&
          _contagem(r.resumo!)['atualizadas'] == 0 &&
          r.resumo!['conflitos'] == 1 &&
          r.conflitos.length == 1 &&
          r.conflitos[0]['tipo'] == 'licao' &&
          (r.conflitos[0]['motivo'] as String).contains('mesma última vez'),
      r.conflitos);
  r = aplicarPayloadSync(_local([localEmpate]), _payload({
    'licoes': <Object?>[remotoEmpate]
  }), preferirRemotoEmEmpate: true);
  _ok(
      'com preferirRemotoEmEmpate o remoto vence no empate de lição',
      r.ok &&
          (r.licoes[0]['passos'] as List).cast<Map>()[0]['alvo'] ==
              'Chat remoto' &&
          _contagem(r.resumo!)['conflitos'] == 0 &&
          _contagem(r.resumo!)['atualizadas'] == 1 &&
          r.resumo!['conflitos'] == 0 &&
          r.alterou,
      r.resumo);

  /* 5. Recusas na aplicação e idempotência. */
  r = aplicarPayloadSync(_local([_licao()]), _payload({
    'licoes': <Object?>[_licao(), _licao()]
  }));
  _ok('lição remota repetida é recusada na aplicação', !r.ok, r.erro);
  r = aplicarPayloadSync(_local([_licao()]), _payload({
    'licoes': <Object?>[
      _licao({'pacote': 'com.nu.production'})
    ]
  }));
  _ok('lição remota de app bloqueado é recusada na aplicação', !r.ok, r.erro);
  r = aplicarPayloadSync(_local([_licao()]), _payload({
    'licoes': <Object?>[
      _licao({
        'passos': <Object?>[
          <String, Object?>{
            'tipo': 'clicar',
            'alvo': 'Campo de senha',
            'confirmacao': 'ok'
          }
        ]
      })
    ]
  }));
  _ok('lição remota com segredo é recusada na aplicação', !r.ok, r.erro);
  r = aplicarPayloadSync(
      _local([
        _licao({'pacote': 'com.nu.production'})
      ]),
      _payload({'licoes': <Object?>[]}));
  _ok('estado local com lição bloqueada é recusado', !r.ok, r.erro);
  r = aplicarPayloadSync(_local(), _payload({'licoes': 'x'}));
  _ok('licoes remota não-lista é recusada na aplicação', !r.ok, r.erro);
  r = aplicarPayloadSync(_local(), _payload({'licoes': muitas}));
  _ok('mais de 200 lições remotas é recusada na aplicação', !r.ok, r.erro);

  final primeira = aplicarPayloadSync(_local(), _payload({
    'licoes': <Object?>[_licao()]
  }));
  final segunda = aplicarPayloadSync(
      <String, Object?>{
        'memoria': primeira.memoria,
        'rotinas': primeira.rotinas,
        'licoes': primeira.licoes,
      },
      _payload({
        'licoes': <Object?>[_licao()]
      }));
  _ok(
      'segunda aplicação das mesmas lições é idempotente',
      primeira.ok &&
          segunda.ok &&
          !segunda.alterou &&
          _contagem(segunda.resumo!)['iguais'] == 1 &&
          _contagem(segunda.resumo!)['adicionadas'] == 0 &&
          jsonEncode(segunda.licoes) == jsonEncode(primeira.licoes),
      segunda.resumo);

  final rv = aplicarPayloadSync(_local(), _payload());
  _ok(
      'payload antigo sem licoes zera contagens e devolve lista vazia',
      rv.ok &&
          rv.licoes.isEmpty &&
          _contagem(rv.resumo!).values.every((x) => x == 0) &&
          !rv.alterou,
      rv.resumo);

  /* 6. Integração real: criarPacote -> verificarPacote -> aplicarPayloadSync. */
  final env = criarPacote(_dados({
    'licoes': <Object?>[
      _licao({'objetivo': 'Abrir conversa nova'})
    ]
  }), _segredo);
  final verificado = verificarPacote(env, _segredo, agora: _agora);
  r = aplicarPayloadSync(_local(), verificado.payload!);
  _ok(
      'pacote criado com licoes verifica e aplica',
      verificado.ok &&
          r.ok &&
          r.licoes.length == 1 &&
          r.licoes[0]['objetivo'] == 'Abrir conversa nova' &&
          _contagem(r.resumo!)['adicionadas'] == 1 &&
          (verificado.payload!['licoes'] as List).length == 1,
      r.resumo);

  final verificadoAntigo =
      verificarPacote(envelopeAntigo, _segredo, agora: _agora);
  r = aplicarPayloadSync(_local(), verificadoAntigo.payload!);
  _ok(
      'envelope antigo sem licoes verifica e aplica sem alterar',
      verificadoAntigo.ok &&
          r.ok &&
          r.licoes.isEmpty &&
          _contagem(r.resumo!)['adicionadas'] == 0 &&
          !r.alterou,
      r.resumo);

  _ok(
      'lição normalizada do sync preserva os campos do app',
      [
        'id',
        'pacote',
        'objetivo',
        'chave',
        'passos',
        'vezes',
        'criadaEm',
        'ultimaEm'
      ].every((k) => primeira.licoes[0].containsKey(k)),
      primeira.licoes[0]);

  // Referência de tipo para garantir que o resultado carrega lições do app.
  _ok('módulo de lições e sync aplicam 200 como teto',
      maxLicoesSync == 200 && maxLicoesSyncAplicar == 200 && maxLicoesApp == 50);

  if (_falhas > 0) {
    // ignore: avoid_print
    print('\n$_falhas falha(s).');
    throw StateError('$_falhas falha(s)');
  }
  // ignore: avoid_print
  print('\nLições na sincronização (Dart): $_total verificações aprovadas.');
}
