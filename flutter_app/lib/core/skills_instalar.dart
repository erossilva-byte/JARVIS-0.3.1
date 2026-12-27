/// Instalação pura de skills do catálogo — Dart puro.
library;

import 'skills_catalogo.dart';
import 'sync_pacote.dart';

const int limiteInstrucoesSkillsInstalar = 2400;
const int limiteHabilidadesSkillsInstalar = 24;
final RegExp _idReSkillsInstalar = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$');

String? caminhoArquivoSkillSkillsInstalar(String id) {
  final alvo = id.trim();
  if (!_idReSkillsInstalar.hasMatch(alvo)) return null;
  return 'Skills/$alvo.md';
}

String _semAcentoSkillsInstalar(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const para = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  final buf = StringBuffer();
  for (final ch in texto.split('')) {
    final i = de.indexOf(ch);
    buf.write(i >= 0 ? para[i] : ch);
  }
  return buf.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _tituloDoCaminhoSkillsInstalar(String origem) {
  final partes = origem.split('/');
  final arquivo = partes.isNotEmpty ? partes.last : '';
  final limpo = arquivo.replaceAll(RegExp(r'\.md$', caseSensitive: false), '').replaceAll(RegExp(r'[-_]+'), ' ').trim();
  return limpo.isEmpty ? 'Habilidade' : limpo;
}

String _extraSkillsInstalar(Map<String, String> extras, List<String> chaves) {
  for (final k in chaves) {
    final v = extras[k];
    if (v != null && v.trim().isNotEmpty) return v.trim();
  }
  return '';
}

Map<String, Object?>? lerHabilidadeMarkdownSkillsInstalar(String conteudo, String origem) {
  if (conteudo.trim().isEmpty) return null;
  final linhas = conteudo.replaceAll('\r\n', '\n').split('\n');
  final extras = <String, String>{};
  var inicioCorpo = 0;
  if (linhas.isNotEmpty && linhas[0].trim() == '---') {
    var fim = -1;
    for (var i = 1; i < linhas.length; i++) {
      if (linhas[i].trim() == '---') { fim = i; break; }
    }
    if (fim > 0) {
      for (var j = 1; j < fim; j++) {
        final linha = linhas[j];
        final sep = linha.indexOf(':');
        if (sep <= 0) continue;
        final chave = linha.substring(0, sep).trim();
        var valor = linha.substring(sep + 1).trim();
        if (valor.startsWith('[') && valor.endsWith(']')) {
          valor = valor.substring(1, valor.length - 1);
        }
        if (chave.isNotEmpty) extras[chave] = valor;
      }
      inicioCorpo = fim + 1;
    }
  }
  final corpo = linhas.sublist(inicioCorpo).join('\n');
  var instrucoes = corpo.trim();
  if (instrucoes.isEmpty) return null;
  var titulo = _extraSkillsInstalar(extras, ['titulo', 'title', 'nome']);
  if (titulo.isEmpty) {
    for (final t in corpo.split('\n')) {
      final tt = t.trim();
      if (tt.startsWith('# ')) { titulo = tt.substring(2).trim(); break; }
    }
  }
  if (titulo.isEmpty) titulo = _tituloDoCaminhoSkillsInstalar(origem);
  var nome = _extraSkillsInstalar(extras, ['nome', 'titulo', 'title', 'name']);
  if (nome.isEmpty) nome = titulo;
  if (nome.trim().isEmpty) return null;
  final descricao = _extraSkillsInstalar(extras, ['descricao', 'description', 'resumo']);
  final gatilhos = <String>[];
  final bruto = _extraSkillsInstalar(extras, ['gatilhos', 'triggers', 'quando', 'para']);
  if (bruto.isNotEmpty) {
    for (final item in bruto.split(RegExp(r'[,;\n]'))) {
      var g = item.replaceAll(RegExp(r'^[-*+]\s*'), '').trim();
      if (g.isEmpty) continue;
      if (g.length > 60) g = g.substring(0, 60);
      if (gatilhos.length < 12) gatilhos.add(g);
    }
  }
  if (instrucoes.length > limiteInstrucoesSkillsInstalar) {
    instrucoes = '${instrucoes.substring(0, limiteInstrucoesSkillsInstalar).replaceAll(RegExp(r'\s+$'), '')}…';
  }
  return <String, Object?>{
    'nome': nome.trim(),
    'descricao': descricao,
    'gatilhos': gatilhos,
    'instrucoes': instrucoes,
    'origem': origem,
  };
}

List<Map<String, Object?>> mesclarHabilidadeSkillsInstalar(List<Map<String, Object?>> atuais, Map<String, Object?> nova) {
  if (nova['nome'] is! String || (nova['nome'] as String).trim().isEmpty) {
    return List<Map<String, Object?>>.from(atuais);
  }
  final nome = _semAcentoSkillsInstalar(nova['nome'] as String);
  final origem = (nova['origem'] ?? '').toString().trim().replaceAll('\\', '/').toLowerCase();
  final filtradas = <Map<String, Object?>>[];
  for (final h in atuais) {
    final hm = Map<String, Object?>.from(h);
    final mesmoNome = hm['nome'] is String && _semAcentoSkillsInstalar(hm['nome'] as String) == nome;
    final mesmaOrigem = origem.isNotEmpty && hm['origem'] is String && (hm['origem'] as String).trim().replaceAll('\\', '/').toLowerCase() == origem;
    if (mesmoNome || mesmaOrigem) continue;
    filtradas.add(hm);
  }
  return <Map<String, Object?>>[Map<String, Object?>.from(nova), ...filtradas].take(limiteHabilidadesSkillsInstalar).toList();
}

List<Map<String, Object?>> habilidadesQueCasamSkillsInstalar(List<Map<String, Object?>> habilidades, String pergunta, {int limite = 2}) {
  var lim = limite;
  if (!lim.isFinite || lim < 1) lim = 2;
  lim = lim.floor();
  final texto = _semAcentoSkillsInstalar(pergunta);
  if (texto.isEmpty || habilidades.isEmpty) return <Map<String, Object?>>[];
  final achadas = <Map<String, Object?>>[];
  for (final h in habilidades) {
    final hm = Map<String, Object?>.from(h);
    if (hm['nome'] is! String) continue;
    final gatilhos = hm['gatilhos'];
    var porGatilho = false;
    if (gatilhos is List) {
      for (final g in gatilhos) {
        final alvo = _semAcentoSkillsInstalar(g.toString());
        if (alvo.length >= 3 && texto.contains(alvo)) { porGatilho = true; break; }
      }
    }
    var porNome = false;
    for (final p in (hm['nome'] as String).split(RegExp(r'[^0-9A-Za-zÀ-ÿ]+'))) {
      final pn = _semAcentoSkillsInstalar(p);
      if (pn.length >= 4 && texto.contains(pn)) { porNome = true; break; }
    }
    if (porGatilho || porNome) {
      achadas.add(hm);
      if (achadas.length >= lim) break;
    }
  }
  return achadas;
}

Map<String, Object?> instalarHabilidadeDoCatalogoSkillsInstalar(
  Object? catalogoBruto,
  String id,
  String conteudo, {
  List<Map<String, Object?>>? atuais,
}) {
  Map<String, Object?> falha(String codigo, String erro, [Object? revisao]) {
    return <String, Object?>{'ok': false, 'codigo': codigo, 'erro': erro, 'revisao': revisao, 'habilidade': null, 'arquivo': null, 'registro': null};
  }

  RevisaoSkill revisao;
  try {
    revisao = instalarDoCatalogoSkill(catalogoBruto, id, conteudo);
  } catch (e) {
    return falha('catalogo', e.toString());
  }
  if (revisao.ok != true) {
    return falha(revisao.codigo.isEmpty ? 'catalogo' : revisao.codigo, revisao.erro.isEmpty ? 'Habilidade não passou na revisão.' : revisao.erro, <String, Object?>{'ok': revisao.ok});
  }
  if (revisao.verificado != true) {
    return falha('nao-verificada', 'A habilidade não passou pela conferência de SHA-256 e tamanho.', <String, Object?>{'ok': revisao.ok});
  }
  final caminho = caminhoArquivoSkillSkillsInstalar(revisao.id);
  if (caminho == null) return falha('id', 'Id da skill inválido para o caminho em Skills/.', <String, Object?>{'ok': revisao.ok});
  final habilidade = lerHabilidadeMarkdownSkillsInstalar(conteudo, caminho);
  if (habilidade == null) {
    return falha('conteudo', 'O Markdown não tem um passo a passo válido para virar habilidade.', <String, Object?>{'ok': revisao.ok});
  }
  final hash = sha256Hex(conteudo);
  if (revisao.hash.isNotEmpty && revisao.hash.toLowerCase() != hash) {
    return falha('hash', 'O SHA-256 recalculado não confere com a revisão.', <String, Object?>{'ok': revisao.ok});
  }
  final registro = <String, Object?>{
    'id': revisao.id,
    'nome': habilidade['nome'],
    'descricao': (habilidade['descricao'] ?? revisao.descricao),
    'hash': hash,
    'tamanho': revisao.tamanho,
    'origem': caminho,
    'verificado': true,
  };
  if (atuais != null) {
    registro['habilidades'] = mesclarHabilidadeSkillsInstalar(atuais, Map<String, Object?>.from(habilidade));
  }
  return <String, Object?>{
    'ok': true,
    'codigo': '',
    'erro': '',
    'revisao': <String, Object?>{'ok': revisao.ok, 'id': revisao.id, 'hash': revisao.hash, 'tamanho': revisao.tamanho},
    'habilidade': habilidade,
    'arquivo': <String, Object?>{'caminho': caminho, 'conteudo': conteudo},
    'registro': registro,
  };
}
