// ignore_for_file: curly_braces_in_flow_control_structures, prefer_if_null_operators, prefer_interpolation_to_compose_strings
/// Aplicação e conciliação do payload `jarvis-sync/1` — Dart puro.
///
/// Espelho do `sync_aplicar.js` da raiz: recebe o payload já verificado (ou as
/// listas do pacote) e concilia notas de memória e rotinas com o estado local.
/// Nada é apagado.
///
/// Regras:
/// - nota só no remoto entra; nota só no local fica;
/// - mesma nota com mesmo conteúdo: nada muda;
/// - mesma nota com conteúdo diferente: vence a `atualizadaEm` (ou `atualizado`)
///   mais recente;
/// - empate com conteúdo diferente: conflito; o local fica. Com
///   `preferirRemotoEmEmpate: true`, o remoto vence no empate;
/// - rotina: igual nos dois lados adota a maior `ultimaEm`; diferente escolhe
///   pela maior `ultimaEm`; empate vira conflito e o local fica.
library;

import 'dart:convert';

import 'licoes_app.dart';

const protocoloSyncAplicar = 'jarvis-sync/1';
const versaoSyncAplicar = 1;
const maxLicoesSyncAplicar = 200;

Map<String, Object?>? _comoMapa(Object? valor) {
  if (valor is! Map) return null;
  final saida = <String, Object?>{};
  for (final entrada in valor.entries) {
    saida[entrada.key.toString()] = entrada.value;
  }
  return saida;
}

Object? _clonarValor(Object? valor) {
  if (valor is Map) {
    final saida = <String, Object?>{};
    for (final entrada in valor.entries) {
      saida[entrada.key.toString()] = _clonarValor(entrada.value);
    }
    return saida;
  }
  if (valor is List) return valor.map(_clonarValor).toList();
  return valor;
}

Map<String, Object?> _clonarMapa(Map<String, Object?> mapa) =>
    (_clonarValor(mapa) as Map<String, Object?>?) ?? <String, Object?>{};

String _texto(Object? valor) => valor == null ? '' : valor.toString();

num _numero(Object? valor, [num padrao = 0]) {
  if (valor is num) {
    if (!valor.isFinite) return padrao;
    return valor == valor.truncate() ? valor.toInt() : valor;
  }
  if (valor is String) {
    final n = num.tryParse(valor.trim());
    if (n == null || !n.isFinite) return padrao;
    return n == n.truncate() ? n.toInt() : n;
  }
  return padrao;
}

int _tempoDe(Object? valor) {
  if (valor == null || valor == '') return 0;
  if (valor is num) return valor.isFinite && valor > 0 ? valor.round() : 0;
  if (valor is String && valor.trim().isNotEmpty) {
    final ms = DateTime.tryParse(valor.trim())?.millisecondsSinceEpoch;
    return (ms != null && ms > 0) ? ms : 0;
  }
  return 0;
}

int _tempoDaNota(Map<String, Object?> nota) {
  for (final campo in const ['atualizadaEm', 'atualizado', 'atualizada', 'atualizadoEm']) {
    if (nota[campo] != null) {
      final ms = _tempoDe(nota[campo]);
      if (ms > 0) return ms;
    }
  }
  return 0;
}

int _tempoDaRotina(Map<String, Object?> rotina) =>
    rotina['ultimaEm'] == null ? 0 : _tempoDe(rotina['ultimaEm']);

Map<String, Object?> _mapaOrdenado(Map<String, Object?> valor) {
  final chaves = valor.keys.toList()..sort();
  final saida = <String, Object?>{};
  for (final chave in chaves) {
    final v = valor[chave];
    if (v is Map) {
      final m = _comoMapa(v);
      saida[chave] = m == null ? v : _mapaOrdenado(m);
    } else {
      saida[chave] = v;
    }
  }
  return saida;
}

String _conteudoDaNota(Map<String, Object?> nota) {
  final extras = _comoMapa(nota['extras']) ?? <String, Object?>{};
  final tags = nota['tags'] is List
      ? (nota['tags'] as List).map(_texto).toList()
      : <String>[];
  return jsonEncode(<String, Object?>{
    'titulo': _texto(nota['titulo']),
    'texto': _texto(nota['texto']),
    'tema': _texto(nota['tema'] ?? '').isEmpty ? 'contextos' : _texto(nota['tema']),
    'tags': tags,
    'importancia': _numero(nota['importancia'], 1),
    // O caminho é metadado de cada aparelho (SAF, pasta do PC): não é conteúdo.
    'extras': _mapaOrdenado(extras),
  });
}

Map<String, Object?> conteudoDaNotaSync(Map<String, Object?> nota) =>
    jsonDecode(_conteudoDaNota(nota)) as Map<String, Object?>;

String _conteudoDaRotina(Map<String, Object?> rotina) {
  final dias = rotina['dias'] is List
      ? (rotina['dias'] as List).map((d) => _numero(d)).toList()
      : <num>[];
  dias.sort((a, b) => a.compareTo(b));
  final passos = rotina['passos'] is List
      ? (rotina['passos'] as List).map((p) {
          final m = _comoMapa(p) ?? <String, Object?>{};
          return <String, Object?>{'tipo': _texto(m['tipo']), 'texto': _texto(m['texto'])};
        }).toList()
      : <Map<String, Object?>>[];
  return jsonEncode(<String, Object?>{
    'nome': _texto(rotina['nome']),
    'hora': _numero(rotina['hora']),
    'minuto': _numero(rotina['minuto']),
    'dias': dias,
    'passos': passos,
    'ativa': rotina['ativa'] != false,
  });
}

({List<Map<String, Object?>> itens, Map<String, int> contagem, List<Map<String, Object?>> conflitos})
    _conciliarNotas(
  List<Map<String, Object?>> locais,
  List<Map<String, Object?>> remotas, {
  bool preferirRemotoEmEmpate = false,
}) {
  final remotaPorId = <String, Map<String, Object?>>{};
  for (final n in remotas) {
    remotaPorId[_texto(n['id'])] = n;
  }
  final usadas = <String>{};
  final conflitos = <Map<String, Object?>>[];
  final contagem = <String, int>{
    'adicionadas': 0, 'atualizadas': 0, 'mantidas': 0, 'iguais': 0, 'conflitos': 0,
  };
  final saida = <Map<String, Object?>>[];
  for (final local in locais) {
    final id = _texto(local['id']);
    final remota = remotaPorId[id];
    if (remota == null) {
      contagem['mantidas'] = contagem['mantidas']! + 1;
      saida.add(_clonarMapa(local));
      continue;
    }
    usadas.add(id);
    if (_conteudoDaNota(local) == _conteudoDaNota(remota)) {
      contagem['iguais'] = contagem['iguais']! + 1;
      saida.add(_clonarMapa(local));
      continue;
    }
    final tLocal = _tempoDaNota(local);
    final tRemoto = _tempoDaNota(remota);
    if (tRemoto > tLocal || (tRemoto == tLocal && preferirRemotoEmEmpate)) {
      contagem['atualizadas'] = contagem['atualizadas']! + 1;
      saida.add(_clonarMapa(remota));
      continue;
    }
    if (tLocal > tRemoto) {
      contagem['mantidas'] = contagem['mantidas']! + 1;
      saida.add(_clonarMapa(local));
      continue;
    }
    contagem['conflitos'] = contagem['conflitos']! + 1;
    conflitos.add(<String, Object?>{
      'tipo': 'nota',
      'id': id,
      'titulo': _texto(local['titulo'] ?? remota['titulo']),
      'motivo': 'mesma data de atualização com conteúdo diferente; versão local preservada',
    });
    saida.add(_clonarMapa(local));
  }
  for (final remota in remotas) {
    if (usadas.contains(_texto(remota['id']))) continue;
    contagem['adicionadas'] = contagem['adicionadas']! + 1;
    saida.add(_clonarMapa(remota));
  }
  return (itens: saida, contagem: contagem, conflitos: conflitos);
}

({List<Map<String, Object?>> itens, Map<String, int> contagem, List<Map<String, Object?>> conflitos})
    _conciliarRotinas(
  List<Map<String, Object?>> locais,
  List<Map<String, Object?>> remotas, {
  bool preferirRemotoEmEmpate = false,
}) {
  final remotaPorId = <int, Map<String, Object?>>{};
  for (final r in remotas) {
    remotaPorId[_numero(r['id']).toInt()] = r;
  }
  final usadas = <int>{};
  final conflitos = <Map<String, Object?>>[];
  final contagem = <String, int>{
    'adicionadas': 0, 'atualizadas': 0, 'mantidas': 0, 'iguais': 0, 'conflitos': 0,
  };
  final saida = <Map<String, Object?>>[];
  for (final local in locais) {
    final id = _numero(local['id']).toInt();
    final remota = remotaPorId[id];
    if (remota == null) {
      contagem['mantidas'] = contagem['mantidas']! + 1;
      saida.add(_clonarMapa(local));
      continue;
    }
    usadas.add(id);
    final igual = _conteudoDaRotina(local) == _conteudoDaRotina(remota);
    final tLocal = _tempoDaRotina(local);
    final tRemoto = _tempoDaRotina(remota);
    if (igual) {
      final copia = _clonarMapa(local);
      final maior = tLocal > tRemoto ? tLocal : tRemoto;
      if (maior > 0 && _tempoDaRotina(copia) < maior) {
        copia['ultimaEm'] = maior;
        contagem['atualizadas'] = contagem['atualizadas']! + 1;
      } else {
        contagem['iguais'] = contagem['iguais']! + 1;
      }
      saida.add(copia);
      continue;
    }
    if (tRemoto > tLocal || (tRemoto == tLocal && preferirRemotoEmEmpate)) {
      contagem['atualizadas'] = contagem['atualizadas']! + 1;
      saida.add(_clonarMapa(remota));
      continue;
    }
    if (tLocal > tRemoto) {
      contagem['mantidas'] = contagem['mantidas']! + 1;
      saida.add(_clonarMapa(local));
      continue;
    }
    contagem['conflitos'] = contagem['conflitos']! + 1;
    conflitos.add(<String, Object?>{
      'tipo': 'rotina',
      'id': id,
      'nome': _texto(local['nome'] ?? remota['nome']),
      'motivo': 'mesma última execução com conteúdo diferente; versão local preservada',
    });
    saida.add(_clonarMapa(local));
  }
  for (final remota in remotas) {
    if (usadas.contains(_numero(remota['id']).toInt())) continue;
    contagem['adicionadas'] = contagem['adicionadas']! + 1;
    saida.add(_clonarMapa(remota));
  }
  return (itens: saida, contagem: contagem, conflitos: conflitos);
}

List<Map<String, Object?>> _licoesValidas(Object? valor, String rotulo) {
  if (valor == null) return <Map<String, Object?>>[];
  if (valor is! List) throw ArgumentError('$rotulo deve ser lista.');
  if (valor.length > maxLicoesSyncAplicar) {
    throw ArgumentError('$rotulo passou de $maxLicoesSyncAplicar lições.');
  }
  final r = carregarLicoesApp(valor, maximo: maxLicoesSyncAplicar);
  if (!r.ok) throw ArgumentError(r.erro.isEmpty ? '$rotulo inválidas.' : r.erro);
  if (r.ignoradas > 0 || r.duplicadas > 0) {
    throw ArgumentError('$rotulo contém lição inválida ou repetida.');
  }
  return r.licoes.map((l) => l.paraMapa()).toList();
}

String _conteudoDaLicao(Map<String, Object?> licao) {
  final passos = licao['passos'] is List
      ? (licao['passos'] as List).map((p) {
          final m = _comoMapa(p) ?? <String, Object?>{};
          return <String, Object?>{
            'tipo': _texto(m['tipo']),
            'alvo': _texto(m['alvo']),
            'confirmacao': _texto(m['confirmacao']),
          };
        }).toList()
      : <Map<String, Object?>>[];
  return jsonEncode(<String, Object?>{
    'objetivo': _texto(licao['objetivo']),
    'passos': passos,
  });
}

String _chaveLicao(Map<String, Object?> licao) =>
    '${_texto(licao['pacote'])}|${_texto(licao['chave'])}';

({
  List<Map<String, Object?>> itens,
  Map<String, int> contagem,
  List<Map<String, Object?>> conflitos,
}) _conciliarLicoes(
  List<Map<String, Object?>> locais,
  List<Map<String, Object?>> remotas, {
  bool preferirRemotoEmEmpate = false,
}) {
  final resultado = mesclarLicoesApp(locais, remotas,
      maximo: maxLicoesSyncAplicar,
      preferirRemotoEmEmpate: preferirRemotoEmEmpate);
  if (!resultado.ok) {
    throw ArgumentError(resultado.erro.isEmpty
        ? 'Não consegui mesclar as lições.'
        : resultado.erro);
  }
  final localPorChave = <String, Map<String, Object?>>{};
  final remotaPorChave = <String, Map<String, Object?>>{};
  for (final l in locais) {
    localPorChave[_chaveLicao(l)] = l;
  }
  for (final l in remotas) {
    remotaPorChave[_chaveLicao(l)] = l;
  }
  final conflitos = <Map<String, Object?>>[];
  final contagem = <String, int>{
    'adicionadas': 0,
    'atualizadas': 0,
    'mantidas': 0,
    'iguais': 0,
    'conflitos': 0,
  };
  for (final l in resultado.licoes) {
    final lMapa = l.paraMapa();
    final chave = _chaveLicao(lMapa);
    final local = localPorChave[chave];
    final remota = remotaPorChave[chave];
    if (local == null) {
      contagem['adicionadas'] = contagem['adicionadas']! + 1;
      continue;
    }
    if (remota == null) {
      contagem['mantidas'] = contagem['mantidas']! + 1;
      continue;
    }
    var conflito = false;
    if (_conteudoDaLicao(local) != _conteudoDaLicao(remota) &&
        _tempoDe(local['ultimaEm']) == _tempoDe(remota['ultimaEm'])) {
      if (!preferirRemotoEmEmpate) {
        conflito = true;
        contagem['conflitos'] = contagem['conflitos']! + 1;
        conflitos.add(<String, Object?>{
          'tipo': 'licao',
          'id': lMapa['id'],
          'titulo': _texto(lMapa['objetivo'] ?? local['objetivo']),
          'motivo':
              'mesma última vez com passos diferentes; versão local preservada',
        });
      }
    }
    if (conflito) continue;
    if (jsonEncode(_mapaOrdenado(lMapa)) == jsonEncode(_mapaOrdenado(local))) {
      contagem['iguais'] = contagem['iguais']! + 1;
    } else {
      contagem['atualizadas'] = contagem['atualizadas']! + 1;
    }
  }
  return (itens: resultado.licoes.map((l) => l.paraMapa()).toList(), contagem: contagem, conflitos: conflitos);
}

List<Map<String, Object?>> _listaValida(
  Object? valor,
  String rotulo,
  Object Function(Map<String, Object?> item, String base) idDe,
) {
  if (valor == null) return <Map<String, Object?>>[];
  if (valor is! List) throw ArgumentError('$rotulo deve ser lista.');
  final vistos = <String>{};
  final saida = <Map<String, Object?>>[];
  for (var i = 0; i < valor.length; i++) {
    final mapa = _comoMapa(valor[i]);
    if (mapa == null) throw ArgumentError('$rotulo[$i] inválido.');
    final id = idDe(mapa, '$rotulo[$i]');
    final chave = id.toString();
    if (!vistos.add(chave)) throw ArgumentError('$rotulo repetida(o) no pacote: $chave.');
    saida.add(mapa);
  }
  return saida;
}

String _idTexto(Object? valor, String rotulo) {
  if (valor is! String || valor.trim().isEmpty) throw ArgumentError('$rotulo sem id válido.');
  return valor.trim();
}

int _idNumero(Object? valor, String rotulo) {
  if (valor is! int || valor < 1) throw ArgumentError('$rotulo com id inválido.');
  return valor;
}

({
  bool ok,
  String codigo,
  String erro,
  List<Map<String, Object?>> memoria,
  List<Map<String, Object?>> rotinas,
  List<Map<String, Object?>> licoes,
  Map<String, Object?>? resumo,
  List<Map<String, Object?>> conflitos,
  bool alterou,
}) _falha(String codigo, String erro) => (
      ok: false,
      codigo: codigo,
      erro: erro,
      memoria: <Map<String, Object?>>[],
      rotinas: <Map<String, Object?>>[],
      licoes: <Map<String, Object?>>[],
      resumo: null,
      conflitos: <Map<String, Object?>>[],
      alterou: false,
    );

/// Concilia o payload (já verificado) com o estado local.
///
/// `local` e `payload` usam o formato do pacote (`memoria` e `rotinas`).
/// Devolve também `resumo`, `conflitos` e `alterou` (se há algo a gravar).
({
  bool ok,
  String codigo,
  String erro,
  List<Map<String, Object?>> memoria,
  List<Map<String, Object?>> rotinas,
  List<Map<String, Object?>> licoes,
  Map<String, Object?>? resumo,
  List<Map<String, Object?>> conflitos,
  bool alterou,
}) aplicarPayloadSync(
  Map<String, Object?> local,
  Map<String, Object?> payload, {
  bool preferirRemotoEmEmpate = false,
}) {
  try {
    final locaisMemoria = _listaValida(
      local['memoria'], 'memoria', (item, r) => _idTexto(item['id'], r));
    final locaisRotinas = _listaValida(
      local['rotinas'], 'rotinas', (item, r) => _idNumero(item['id'], r));
    final protocolo = payload['protocolo'];
    if (protocolo != protocoloSyncAplicar) {
      throw ArgumentError('Protocolo de sincronização desconhecido: use $protocoloSyncAplicar.');
    }
    if (payload['versao'] != versaoSyncAplicar) {
      throw ArgumentError('Versão de sincronização não suportada: use $versaoSyncAplicar.');
    }
    final remotasMemoria = _listaValida(
      payload['memoria'], 'memoria', (item, r) => _idTexto(item['id'], r));
    final remotasRotinas = _listaValida(
      payload['rotinas'], 'rotinas', (item, r) => _idNumero(item['id'], r));
    final locaisLicoes = _licoesValidas(local['licoes'], 'licoes locais');
    final remotasLicoes = _licoesValidas(payload['licoes'], 'licoes');

    final notas = _conciliarNotas(locaisMemoria, remotasMemoria,
        preferirRemotoEmEmpate: preferirRemotoEmEmpate);
    final rotinas = _conciliarRotinas(locaisRotinas, remotasRotinas,
        preferirRemotoEmEmpate: preferirRemotoEmEmpate);
    final licoes = _conciliarLicoes(locaisLicoes, remotasLicoes,
        preferirRemotoEmEmpate: preferirRemotoEmEmpate);
    final conflitos = <Map<String, Object?>>[
      ...notas.conflitos,
      ...rotinas.conflitos,
      ...licoes.conflitos
    ];
    final alterou = (notas.contagem['adicionadas']! +
            notas.contagem['atualizadas']! +
            rotinas.contagem['adicionadas']! +
            rotinas.contagem['atualizadas']! +
            licoes.contagem['adicionadas']! +
            licoes.contagem['atualizadas']!) >
        0;
    return (
      ok: true,
      codigo: '',
      erro: '',
      memoria: notas.itens,
      rotinas: rotinas.itens,
      licoes: licoes.itens,
      resumo: <String, Object?>{
        'memoria': notas.contagem,
        'rotinas': rotinas.contagem,
        'licoes': licoes.contagem,
        'conflitos': conflitos.length,
      },
      conflitos: conflitos,
      alterou: alterou,
    );
  } catch (e) {
    final texto = e.toString();
    final codigo = texto.contains('Protocolo de sincronização')
        ? 'protocolo'
        : (texto.contains('Versão de sincronização') ? 'versao' : 'payload');
    return _falha(codigo, texto);
  }
}
