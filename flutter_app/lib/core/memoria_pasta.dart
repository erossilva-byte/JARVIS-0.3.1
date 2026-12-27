/// Cofre em pasta no PC — Dart puro (partes sem fs).
library;

import 'memoria_regras.dart';

const int limiteArquivosMemoriaPasta = 400;
const int limiteConteudoMemoriaPasta = 200 * 1024;

String normalizarCaminhoMemoriaPasta(Object? caminho) {
  final s = (caminho ?? '').toString().replaceAll('\\', '/');
  return s.split('/').where((p) => p.isNotEmpty).join('/');
}

class ResolverMemoriaPasta {
  final String? raiz;
  final String? erro;
  ResolverMemoriaPasta.ok(this.raiz) : erro = null;
  ResolverMemoriaPasta.fail(this.erro) : raiz = null;
}

Map<String, Object?> resolverMemoriaPasta(String? raizCaminho, Object? caminhoRelativo) {
  final estadoRaiz = raizCaminho;
  if (estadoRaiz == null || estadoRaiz.isEmpty) {
    return <String, Object?>{'ok': false, 'erro': 'Nenhuma pasta escolhida ainda. Escolha a pasta do Obsidian primeiro.'};
  }
  final bruto = (caminhoRelativo ?? '').toString().replaceAll('\\', '/');
  if (bruto.startsWith('/') || RegExp(r'^[A-Za-z]:').hasMatch(bruto)) {
    return <String, Object?>{'ok': false, 'erro': 'Use o caminho da nota dentro da pasta escolhida, sem caminho absoluto.'};
  }
  final relativo = normalizarCaminhoMemoriaPasta(caminhoRelativo);
  if (relativo.isEmpty || relativo.split('/').any((p) => p == '..' || p == '.')) {
    return <String, Object?>{'ok': false, 'erro': 'Caminho de nota inválido.'};
  }
  if (!relativo.toLowerCase().endsWith('.md')) {
    return <String, Object?>{'ok': false, 'erro': 'Só notas .md entram no cofre.'};
  }
  // path traversal check: ensure resolved stays within root (string prefix)
  final absoluto = '$estadoRaiz/$relativo';
  final base = '$estadoRaiz/';
  if (!absoluto.startsWith(base)) {
    return <String, Object?>{'ok': false, 'erro': 'A nota tentou sair da pasta escolhida.'};
  }
  return <String, Object?>{'ok': true, 'absoluto': absoluto, 'relativo': relativo, 'raiz': estadoRaiz};
}

Map<String, Object?> sincronizarMemoriaPasta({
  required List<Map<String, Object?>> notasLocais,
  required List<Map<String, Object?>> notasPasta,
  required bool Function(String caminho, String conteudo) escreverNota,
}) {
  final plano = planejarSincronizacaoMemoriaRegras(notasLocais, notasPasta, agora: DateTime.now().millisecondsSinceEpoch);
  final falhas = <String>[];
  final porId = <String, Map<String, Object?>>{};
  for (final nota in notasLocais) {
    if (nota['id'] != null) porId[nota['id'].toString()] = Map<String, Object?>.from(nota);
  }
  for (final envio in (plano['envios'] as List)) {
    final e = envio as Map<String, Object?>;
    final caminho = (e['caminho'] ?? '').toString();
    final conteudo = (e['conteudo'] ?? '').toString();
    final ok = escreverNota(caminho, conteudo);
    if (!ok) { falhas.add('Não foi possível gravar $caminho'); continue; }
    final nota = e['nota'];
    if (nota is Map && nota['id'] != null) {
      final id = nota['id'].toString();
      porId[id] = Map<String, Object?>.from(nota)..['caminho'] = caminho..['hashSincronizado'] = hashConteudoMemoriaRegras((nota['texto'] ?? '').toString().trim());
    }
  }
  for (final recebida in (plano['recebidas'] as List)) {
    final r = recebida as Map<String, Object?>;
    final nota = r['nota'];
    if (nota is! Map) continue;
    final id = nota['id'];
    if (id == null) continue;
    final existente = porId[id.toString()];
    porId[id.toString()] = existente != null ? (Map<String, Object?>.from(existente)..addAll(Map<String, Object?>.from(nota))) : Map<String, Object?>.from(nota);
  }
  for (final nota in (plano['marcar'] as List)) {
    if (nota is! Map || nota['id'] == null) continue;
    final n = nota as Map<String, Object?>;
    final id = n['id'].toString();
    final caminho = (n['caminho'] ?? caminhoParaTituloMemoriaRegras(n['titulo'])).toString();
    porId[id] = Map<String, Object?>.from(n)..['caminho'] = caminho..['hashSincronizado'] = hashConteudoMemoriaRegras((n['texto'] ?? '').toString().trim());
  }
  final notas = porId.values.toList();
  return <String, Object?>{
    'ok': true,
    'notas': notas,
    'resumo': resumoPlanoMemoriaRegras(plano),
    'enviadas': (plano['envios'] as List).map((e) => (e as Map)['caminho']).toList(),
    'recebidas': (plano['recebidas'] as List).map((r) => (r as Map)['caminho']).toList(),
    'marcadas': (plano['marcar'] as List).map((n) => (n is Map ? (n['caminho'] ?? caminhoParaTituloMemoriaRegras(n['titulo'])) : '')).toList(),
    'conflitos': (plano['conflitos'] as List).map((c) {
      final cm = c as Map<String, Object?>;
      final local = cm['local'];
      final remoto = cm['remoto'];
      return <String, Object?>{
        'titulo': (local is Map ? local['titulo'] : (remoto is Map ? remoto['caminho'] : 'nota')) ?? 'nota',
        'caminho': (remoto is Map ? remoto['caminho'] : '') ?? '',
        'motivo': cm['motivo'],
      };
    }).toList(),
    'ausentes': (plano['ausentesNaPasta'] as List).map((n) => (n is Map ? n['titulo'] : '')).toList(),
    'caminhosDuplicados': List<String>.from((plano['caminhosDuplicados'] as List?) ?? const <String>[]),
    'iguais': plano['iguais'],
    'falhas': falhas,
  };
}
