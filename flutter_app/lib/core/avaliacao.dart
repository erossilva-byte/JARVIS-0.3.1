/// Avaliação de qualidade — Dart puro (IO injetado).
library;

import 'dart:convert';

const String chavePadraoAvaliacao = 'avaliacao_ia';
const int maxAmostrasPadraoAvaliacao = 200;

abstract class AvaliacaoArmazenamento {
  String get(String key, String fallback);
  bool set(String key, String value);
}

class MemoriaAvaliacaoArmazenamento implements AvaliacaoArmazenamento {
  final Map<String, String> _d = <String, String>{};
  @override
  String get(String key, String fallback) => _d[key] ?? fallback;
  @override
  bool set(String key, String value) { _d[key] = value; return true; }
}

String mascararAvaliacao(Object? texto) {
  var s = (texto ?? '').toString();
  s = s.replaceAll(RegExp(r'\b(gsk_|csk-|sk-|AIza)[A-Za-z0-9_-]{8,}'), '••••');
  s = s.replaceAll(RegExp(r'\bBearer\s+[A-Za-z0-9._-]{8,}', caseSensitive: false), 'Bearer ••••');
  return s;
}

String _limparComandoAvaliacao(Object? texto) {
  return mascararAvaliacao(texto).replaceAll(RegExp(r'\s+'), ' ').trim();
  // truncation handled by caller via substring
}

double? numeroOuNullAvaliacao(Object? v) {
  if (v == null || v == '') return null;
  final n = (v is num) ? v.toDouble() : double.tryParse(v.toString());
  if (n == null || !n.isFinite || n < 0) return null;
  return n;
}

String _truncarAvaliacao(String s, int n) => s.length <= n ? s : s.substring(0, n);

class Avaliacao {
  final AvaliacaoArmazenamento arm;
  final String chave;
  final int max;
  final int Function() agora;
  Avaliacao({AvaliacaoArmazenamento? armazenamento, String? chave, int? maxAmostras, int Function()? agora})
      : arm = armazenamento ?? MemoriaAvaliacaoArmazenamento(),
        chave = chave ?? chavePadraoAvaliacao,
        max = (maxAmostras == null) ? maxAmostrasPadraoAvaliacao : (maxAmostras.clamp(10, 1000)),
        agora = agora ?? (() => DateTime.now().millisecondsSinceEpoch);

  List<Map<String, Object?>> _carregar() {
    String bruto;
    try { bruto = arm.get(chave, '[]'); } catch (_) { return <Map<String, Object?>>[]; }
    Object? lista;
    try { lista = jsonDecode(bruto.isEmpty ? '[]' : bruto); } catch (_) { return <Map<String, Object?>>[]; }
    if (lista is! List) return <Map<String, Object?>>[];
    final filtered = lista.whereType<Map>().map((x) => Map<String, Object?>.from(x)).where((x) => x['comando'] is String).toList();
    return filtered.length > max ? filtered.sublist(filtered.length - max) : filtered;
  }

  bool _salvar(List<Map<String, Object?>> lista) {
    try {
      final toSave = lista.length > max ? lista.sublist(lista.length - max) : lista;
      arm.set(chave, jsonEncode(toSave));
      return true;
    } catch (_) { return false; }
  }

  Map<String, Object?> registrar(Object? amostra) {
    final a = (amostra is Map) ? Map<String, Object?>.from(amostra) : <String, Object?>{};
    var comando = _limparComandoAvaliacao(a['comando']);
    if (comando.length > 160) comando = comando.substring(0, 160);
    if (comando.isEmpty) return <String, Object?>{'ok': false, 'motivo': 'comando-vazio'};
    final item = <String, Object?>{
      't': (a['quando'] is num && (a['quando'] as num).isFinite) ? (a['quando'] as num).toInt() : agora(),
      'comando': mascararAvaliacao(comando),
      'provedor': _truncarAvaliacao(mascararAvaliacao(a['provedor'] ?? 'local').toString().trim(), 40),
      'rota': _truncarAvaliacao(mascararAvaliacao(a['rota'] ?? '').toString().trim(), 120),
      'motorVoz': _truncarAvaliacao(mascararAvaliacao(a['motorVoz'] ?? '').toString().trim(), 40),
      'sucesso': a['sucesso'] == true,
      'latenciaMs': numeroOuNullAvaliacao(a['latenciaMs']),
      'primeiraPalavraMs': numeroOuNullAvaliacao(a['primeiraPalavraMs']),
      'tokens': numeroOuNullAvaliacao(a['tokens']),
      'custoUsd': numeroOuNullAvaliacao(a['custoUsd']),
    };
    final lista = _carregar();
    lista.add(item);
    final trimmed = lista.length > max ? lista.sublist(lista.length - max) : lista;
    _salvar(trimmed);
    return <String, Object?>{'ok': true, 'item': item, 'total': trimmed.length};
  }

  Map<String, Object?> resumo() {
    final lista = _carregar();
    final total = lista.length;
    var acertos = 0;
    var somaLat = 0.0, nLat = 0;
    var somaPP = 0.0, nPP = 0;
    var somaTok = 0.0, nTok = 0;
    var somaCusto = 0.0, nCusto = 0;
    final porProvedor = <String, Map<String, int>>{};
    final porRota = <String, Map<String, int>>{};
    for (final x in lista) {
      if (x['sucesso'] == true) acertos++;
      final lat = x['latenciaMs'];
      if (lat is num) { somaLat += lat.toDouble(); nLat++; }
      final pp = x['primeiraPalavraMs'];
      if (pp is num) { somaPP += pp.toDouble(); nPP++; }
      final tok = x['tokens'];
      if (tok is num) { somaTok += tok.toDouble(); nTok++; }
      final custo = x['custoUsd'];
      if (custo is num) { somaCusto += custo.toDouble(); nCusto++; }
      final p = (x['provedor'] ?? 'local').toString();
      porProvedor.putIfAbsent(p, () => {'total': 0, 'acertos': 0});
      porProvedor[p]!['total'] = porProvedor[p]!['total']! + 1;
      if (x['sucesso'] == true) porProvedor[p]!['acertos'] = porProvedor[p]!['acertos']! + 1;
      final rota = (x['rota'] ?? '').toString();
      if (rota.isNotEmpty) {
        porRota.putIfAbsent(rota, () => {'total': 0, 'acertos': 0});
        porRota[rota]!['total'] = porRota[rota]!['total']! + 1;
        if (x['sucesso'] == true) porRota[rota]!['acertos'] = porRota[rota]!['acertos']! + 1;
      }
    }
    return <String, Object?>{
      'total': total,
      'acertos': acertos,
      'erros': total - acertos,
      'taxaAcertoPct': total > 0 ? ((acertos / total) * 1000).round() / 10 : null,
      'latenciaMediaMs': nLat > 0 ? (somaLat / nLat).round() : null,
      'primeiraPalavraMediaMs': nPP > 0 ? (somaPP / nPP).round() : null,
      'tokensTotal': nTok > 0 ? somaTok.toInt() : null,
      'custoTotalUsd': nCusto > 0 ? ((somaCusto * 1e6).round() / 1e6) : null,
      'porProvedor': porProvedor,
      'porRota': porRota,
      'ultima': total > 0 ? lista[total - 1]['t'] : null,
    };
  }

  String textoResumo() {
    final r = resumo();
    final total = r['total'] as int;
    if (total == 0) return 'Avaliação de qualidade: nenhuma chamada medida ainda. Faça uma pergunta para começar a medir.';
    final partes = <String>['Avaliação de qualidade:', '$total chamada(s),', '${r['acertos']} com sucesso (${(r['taxaAcertoPct'] as num?)?.toString().replaceAll('.', ',')}%).'];
    final lat = r['latenciaMediaMs'];
    partes.add(lat != null ? 'Latência média da resposta: $lat ms.' : 'Latência média: não informada.');
    final pp = r['primeiraPalavraMediaMs'];
    partes.add(pp != null ? 'Primeira palavra: $pp ms em média.' : 'Primeira palavra: não medida (só o streaming permite medir).');
    final tok = r['tokensTotal'];
    partes.add(tok != null ? 'Tokens informados: $tok.' : 'Tokens: nenhum provedor informou.');
    final custo = r['custoTotalUsd'];
    if (custo != null) partes.add('Custo informado: US\$ ${custo.toString().replaceAll('.', ',')}.');
    return partes.join(' ');
  }

  List<Map<String, Object?>> exportar() {
    return _carregar().map((x) => Map<String, Object?>.from(x)).toList();
  }

  Map<String, Object?> importar(Object? lista) {
    if (lista is! List) return <String, Object?>{'ok': false, 'aceitos': 0, 'recusados': 0};
    var aceitos = 0, recusados = 0;
    for (final x in lista.take(max)) {
      final r = registrar(x);
      if (r['ok'] == true) {
        aceitos++;
      } else {
        recusados++;
      }
    }
    return <String, Object?>{'ok': true, 'aceitos': aceitos, 'recusados': recusados};
  }

  Map<String, Object?> limpar() {
    final antes = _carregar().length;
    _salvar(<Map<String, Object?>>[]);
    return <String, Object?>{'ok': true, 'removidos': antes};
  }

  int get maxAmostras => max;
}

Avaliacao criarAvaliacaoAvaliacao({AvaliacaoArmazenamento? armazenamento, String? chave, int? maxAmostras, int Function()? agora}) =>
    Avaliacao(armazenamento: armazenamento, chave: chave, maxAmostras: maxAmostras, agora: agora);

