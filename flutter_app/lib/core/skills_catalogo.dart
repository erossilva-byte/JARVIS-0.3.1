/// Catálogo de skills (formato agentskills.io simplificado) — Dart puro.
///
/// Espelho do `skills_catalogo.js` da raiz: valida o JSON do catálogo, busca
/// por texto, confere SHA-256 e tamanho do Markdown baixado e prepara a
/// instalação. Quem baixa o catálogo e o Markdown é a camada de rede; aqui
/// nada é instalado sozinho.
///
/// Regras de segurança:
///  - o catálogo só lista entradas com `id`, `nome`, `url` http/https sem
///    usuário/senha, `hash` (SHA-256 de 64 hex) e `tamanho` em bytes;
///  - o Markdown só passa como verificado quando o SHA-256 e o tamanho batem
///    com os do catálogo; sem hash no catálogo, não há verificação;
///  - o conteúdo é texto (sem byte NUL/controle), com até 64 KB;
///  - a revisão devolve o resumo antes de instalar; a instalação só aceita a
///    entrada que está no catálogo e com o conteúdo conferido.
library;

import 'habilidades.dart';

import 'dart:convert';

import 'sync_pacote.dart' show sha256Hex;

const protocoloCatalogoSkills = 'jarvis-skills/1';
const limiteEntradasSkills = 200;
const limiteConteudoSkillBytes = 64 * 1024;
const limiteUrlSkill = 500;
const limiteNomeSkill = 120;
const limiteDescricaoSkill = 400;
const limiteTagsSkill = 10;
const limiteBuscaSkills = 20;

final _idRe = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$');
final _hexRe = RegExp(r'^[0-9a-f]{64}$');
final _urlRe = RegExp(r'^https?://[^\s/@?#]+(?::\d{1,5})?(?:[/?#][^\s]*)?$',
    caseSensitive: false);
final _urlBaseRe = RegExp(r'^https?://[^\s/@]+(?::\d{1,5})?(?:[/?#][^\s]*)?$',
    caseSensitive: false);
final _controlaRe = RegExp(r'[\u0000-\u001f\u007f]');

bool _controla(String texto) => _controlaRe.hasMatch(texto);

String _semAcento(String texto) {
  var s = texto.toLowerCase();
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in s.runes) {
    final c = String.fromCharCode(rune);
    final i = de.indexOf(c);
    saida.write(i < 0 ? c : para[i]);
  }
  s = saida.toString();
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool _urlValida(Object? url) {
  if (url is! String) return false;
  final t = url.trim();
  if (t.isEmpty || t.length > limiteUrlSkill || _controla(t) || RegExp(r'\s').hasMatch(t)) {
    return false;
  }
  if (t.contains('@')) return false; // sem usuário/senha na URL
  return _urlRe.hasMatch(t) || _urlBaseRe.hasMatch(t);
}

/// Entrada validada do catálogo.
class EntradaSkill {
  const EntradaSkill({
    required this.id,
    required this.nome,
    this.descricao = '',
    required this.url,
    required this.hash,
    required this.tamanho,
    this.tags = const <String>[],
  });

  final String id;
  final String nome;
  final String descricao;
  final String url;
  final String hash;
  final int tamanho;
  final List<String> tags;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'descricao': descricao,
        'url': url,
        'hash': hash,
        'tamanho': tamanho,
        'tags': List<String>.of(tags),
      };
}

class ResultadoCatalogo {
  const ResultadoCatalogo({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.entradas,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final List<EntradaSkill> entradas;

  static const vazio = ResultadoCatalogo(
      ok: false, codigo: 'catalogo', erro: '', entradas: <EntradaSkill>[]);
}

EntradaSkill _normalizarEntrada(
    Object? bruto, int indice, Set<String> vistos) {
  if (bruto is! Map) throw ArgumentError('skills[$indice] inválido.');
  final m = Map<String, Object?>.from(bruto);
  final id = m['id'] is String ? (m['id'] as String).trim() : '';
  if (!_idRe.hasMatch(id)) {
    throw ArgumentError(
        'skills[$indice].id inválido: use letras, números, ponto, hífen ou sublinhado (até 64).');
  }
  if (!vistos.add(id)) {
    throw _ErroCatalogo('Skill repetida no catálogo: $id.', 'repetida');
  }
  final nome = m['nome'] is String ? (m['nome'] as String).trim() : '';
  if (nome.isEmpty) throw ArgumentError('skills[$indice].nome não pode ficar vazio.');
  if (nome.length > limiteNomeSkill) {
    throw _ErroCatalogo('skills[$indice].nome passou de $limiteNomeSkill caracteres.', 'limite');
  }
  if (_controla(nome)) throw ArgumentError('skills[$indice].nome contém caractere de controle.');

  var descricao = '';
  if (m['descricao'] != null) {
    if (m['descricao'] is! String) throw ArgumentError('skills[$indice].descricao deve ser texto.');
    descricao = (m['descricao'] as String).trim();
    if (descricao.length > limiteDescricaoSkill) {
      throw _ErroCatalogo('skills[$indice].descricao passou de $limiteDescricaoSkill caracteres.', 'limite');
    }
    if (_controla(descricao)) throw ArgumentError('skills[$indice].descricao contém caractere de controle.');
  }

  if (!_urlValida(m['url'])) {
    throw ArgumentError('skills[$indice].url inválida: use http/https, sem usuário ou senha.');
  }

  final hash = m['hash'] is String ? (m['hash'] as String).trim().toLowerCase() : '';
  if (!_hexRe.hasMatch(hash)) {
    throw _ErroCatalogo(
        'skills[$indice].hash inválido: o catálogo precisa do SHA-256 (64 hex) em minúsculas.', 'hash');
  }

  final tamanho = m['tamanho'];
  if (tamanho is! int || tamanho < 1) {
    throw _ErroCatalogo('skills[$indice].tamanho inválido: informe os bytes do Markdown.', 'tamanho');
  }
  if (tamanho > limiteConteudoSkillBytes) {
    throw _ErroCatalogo('skills[$indice].tamanho passou de $limiteConteudoSkillBytes bytes.', 'limite');
  }

  final tags = <String>[];
  if (m['tags'] != null) {
    if (m['tags'] is! List) throw ArgumentError('skills[$indice].tags deve ser lista.');
    final lista = m['tags'] as List;
    if (lista.length > limiteTagsSkill) {
      throw _ErroCatalogo('skills[$indice].tags passou de $limiteTagsSkill itens.', 'limite');
    }
    for (final tag in lista) {
      if (tag is! String) throw ArgumentError('Cada tag deve ser texto.');
      final t = tag.trim();
      if (t.isEmpty) continue;
      if (t.length > 30) throw _ErroCatalogo('Tag passou de 30 caracteres.', 'limite');
      if (!tags.contains(t)) tags.add(t);
    }
  }

  return EntradaSkill(
    id: id,
    nome: nome,
    descricao: descricao,
    url: (m['url'] as String).trim(),
    hash: hash,
    tamanho: tamanho,
    tags: tags,
  );
}

class _ErroCatalogo implements Exception {
  _ErroCatalogo(this.mensagem, this.codigo);
  final String mensagem;
  final String codigo;
  @override
  String toString() => mensagem;
}

/// Valida o catálogo JSON (`{ protocolo, skills: [...] }`). Nunca lança.
ResultadoCatalogo validarCatalogoSkills(Object? bruto) {
  try {
    if (bruto is! Map) throw ArgumentError('Catálogo inválido: esperado objeto com "skills".');
    final m = Map<String, Object?>.from(bruto);
    final protocolo = m['protocolo'];
    if (protocolo != null && protocolo != protocoloCatalogoSkills) {
      throw _ErroCatalogo('Protocolo de catálogo desconhecido: use $protocoloCatalogoSkills.', 'protocolo');
    }
    final lista = m['skills'];
    if (lista is! List) throw ArgumentError('Catálogo sem lista "skills".');
    if (lista.length > limiteEntradasSkills) {
      throw _ErroCatalogo('Catálogo passou de $limiteEntradasSkills skills.', 'limite');
    }
    final vistos = <String>{};
    final entradas = <EntradaSkill>[];
    for (var i = 0; i < lista.length; i++) {
      entradas.add(_normalizarEntrada(lista[i], i, vistos));
    }
    return ResultadoCatalogo(ok: true, codigo: '', erro: '', entradas: entradas);
  } on _ErroCatalogo catch (e) {
    return ResultadoCatalogo(ok: false, codigo: e.codigo, erro: e.mensagem, entradas: const <EntradaSkill>[]);
  } catch (e) {
    return ResultadoCatalogo(ok: false, codigo: 'catalogo', erro: e.toString(), entradas: const <EntradaSkill>[]);
  }
}

int _pontuar(EntradaSkill entrada, String q) {
  final id = _semAcento(entrada.id);
  final nome = _semAcento(entrada.nome);
  final desc = _semAcento(entrada.descricao);
  final tags = entrada.tags.map(_semAcento).toList();
  if (id == q || nome == q) return 4;
  if (id.startsWith(q) || nome.startsWith(q)) return 3;
  if (nome.contains(q) || id.contains(q)) return 2;
  if (tags.any((t) => t.contains(q))) return 2;
  if (desc.contains(q)) return 1;
  return 0;
}

/// Busca por texto no catálogo (lista de entradas já validadas).
List<EntradaSkill> buscarNoCatalogo(
  List<EntradaSkill> entradas,
  String consulta, {
  int limite = limiteBuscaSkills,
}) {
  var lim = limite < 1 ? limiteBuscaSkills : limite;
  if (lim > 100) lim = 100;
  final q = _semAcento(consulta);
  if (q.isEmpty) {
    return entradas.length <= lim ? List<EntradaSkill>.of(entradas) : entradas.sublist(0, lim);
  }
  final achados = <({EntradaSkill entrada, int pontuacao, int indice})>[];
  for (var i = 0; i < entradas.length; i++) {
    final p = _pontuar(entradas[i], q);
    if (p > 0) achados.add((entrada: entradas[i], pontuacao: p, indice: i));
  }
  achados.sort((a, b) {
    final porPontos = b.pontuacao.compareTo(a.pontuacao);
    return porPontos != 0 ? porPontos : a.indice.compareTo(b.indice);
  });
  return achados.take(lim).map((x) => x.entrada).toList();
}

class ResultadoVerificacaoSkill {
  const ResultadoVerificacaoSkill({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.verificado,
    required this.hash,
    required this.tamanho,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final bool verificado;
  final String hash;
  final int tamanho;
}

ResultadoVerificacaoSkill _falhaVerificacao(String codigo, String erro,
        {String hash = '', int tamanho = 0}) =>
    ResultadoVerificacaoSkill(
        ok: false, codigo: codigo, erro: erro, verificado: false, hash: hash, tamanho: tamanho);

/// Confere o SHA-256 e o tamanho do Markdown contra a entrada do catálogo.
ResultadoVerificacaoSkill verificarConteudoSkill(Object? entrada, Object? conteudo) {
  if (entrada is! Map) {
    return _falhaVerificacao('entrada', 'Entrada do catálogo inválida.');
  }
  final hashEsperado =
      entrada['hash'] is String ? (entrada['hash'] as String).trim().toLowerCase() : '';
  if (!_hexRe.hasMatch(hashEsperado)) {
    return _falhaVerificacao(
        'sem-hash', 'A entrada do catálogo não tem SHA-256: não dá para confirmar a integridade.');
  }
  final tamanhoEsperado = entrada['tamanho'];
  if (tamanhoEsperado is! int || tamanhoEsperado < 1) {
    return _falhaVerificacao('sem-tamanho', 'A entrada do catálogo não tem tamanho em bytes.');
  }
  if (conteudo is! String) {
    return _falhaVerificacao('conteudo', 'O conteúdo baixado não é texto.');
  }
  if (_controla(conteudo.replaceAll(RegExp(r'[\n\r\t]'), ' '))) {
    return _falhaVerificacao('conteudo', 'O conteúdo baixado contém caractere de controle.');
  }
  final bytes = utf8.encode(conteudo);
  final tamanho = bytes.length;
  if (tamanho > limiteConteudoSkillBytes) {
    return _falhaVerificacao('limite', 'O conteúdo passou de $limiteConteudoSkillBytes bytes.',
        tamanho: tamanho);
  }
  if (tamanho != tamanhoEsperado) {
    return _falhaVerificacao(
        'tamanho', 'O tamanho do conteúdo não confere com o catálogo.', tamanho: tamanho);
  }
  final hash = sha256Hex(conteudo);
  if (hash != hashEsperado) {
    return _falhaVerificacao(
        'hash', 'O SHA-256 do conteúdo não confere com o catálogo.', hash: hash, tamanho: tamanho);
  }
  return ResultadoVerificacaoSkill(
      ok: true, codigo: '', erro: '', verificado: true, hash: hash, tamanho: tamanho);
}

/// Revisão antes de instalar: resumo da habilidade com o conteúdo conferido.
class RevisaoSkill {
  const RevisaoSkill({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.verificado,
    this.id = '',
    this.nome = '',
    this.descricao = '',
    this.url = '',
    this.hash = '',
    this.tamanho = 0,
    this.gatilhos = const <String>[],
    this.conteudo = '',
    this.origem = '',
  });

  final bool ok;
  final String codigo;
  final String erro;
  final bool verificado;
  final String id;
  final String nome;
  final String descricao;
  final String url;
  final String hash;
  final int tamanho;
  final List<String> gatilhos;
  final String conteudo;
  final String origem;

  static RevisaoSkill falha(String codigo, String erro, {String hash = '', int tamanho = 0}) =>
      RevisaoSkill(ok: false, codigo: codigo, erro: erro, verificado: false, hash: hash, tamanho: tamanho);
}

/// Revisão antes de instalar. `verificado` só é verdadeiro com hash e tamanho certos.
RevisaoSkill revisarHabilidadeSkill(Object? entrada, Object? conteudo) {
  if (entrada is! Map) return RevisaoSkill.falha('entrada', 'Entrada do catálogo inválida.');
  final v = verificarConteudoSkill(entrada, conteudo);
  if (!v.ok) return RevisaoSkill.falha(v.codigo, v.erro, hash: v.hash, tamanho: v.tamanho);
  final texto = conteudo is String ? conteudo : '';
  if (texto.trim().isEmpty) {
    return RevisaoSkill.falha('conteudo', 'O Markdown da habilidade está vazio.');
  }
  final id = (entrada['id'] ?? '').toString().trim();
  return RevisaoSkill(
    ok: true,
    codigo: '',
    erro: '',
    verificado: true,
    id: id,
    nome: (entrada['nome'] ?? '').toString().trim(),
    descricao: (entrada['descricao'] ?? '').toString().trim(),
    url: (entrada['url'] ?? '').toString().trim(),
    hash: v.hash,
    tamanho: v.tamanho,
    gatilhos: List<String>.of((entrada['tags'] is List)
        ? (entrada['tags'] as List).whereType<String>()
        : const <String>[]),
    conteudo: texto,
    origem: 'Skills/$id.md',
  );
}

/// Busca a entrada no catálogo e devolve a revisão; não grava nada.
RevisaoSkill instalarDoCatalogoSkill(Object? catalogoBruto, String id, Object? conteudo) {
  final alvo = id.trim();
  if (alvo.isEmpty) return RevisaoSkill.falha('id', 'Informe o id da skill no catálogo.');
  ResultadoCatalogo catalogo;
  if (catalogoBruto is ResultadoCatalogo && catalogoBruto.ok) {
    catalogo = catalogoBruto;
  } else if (catalogoBruto is Map &&
      catalogoBruto['ok'] == true &&
      catalogoBruto['entradas'] is List) {
    catalogo = ResultadoCatalogo(
      ok: true,
      codigo: '',
      erro: '',
      entradas: (catalogoBruto['entradas'] as List).whereType<EntradaSkill>().toList(),
    );
  } else {
    catalogo = validarCatalogoSkills(catalogoBruto);
  }
  if (!catalogo.ok) return RevisaoSkill.falha(catalogo.codigo, catalogo.erro);
  EntradaSkill? entrada;
  for (final item in catalogo.entradas) {
    if (item.id == alvo) entrada = item;
  }
  if (entrada == null) {
    return RevisaoSkill.falha('nao-encontrada', 'Skill não encontrada no catálogo: $alvo.');
  }
  return revisarHabilidadeSkill(entrada.paraMapa(), conteudo);
}

/// Texto curto do cartão de revisão.
String textoResumoRevisaoSkill(RevisaoSkill r) {
  if (!r.ok) {
    return 'Não instalada: ${r.erro.isEmpty ? 'conteúdo inválido' : r.erro}.';
  }
  final desc = r.descricao.isEmpty ? '' : ' — ${r.descricao}';
  return 'Habilidade "${r.nome}": SHA-256 confere (${r.tamanho} bytes). '
      'Pronta para instalar em ${r.origem}$desc.';
}

/// Caminho seguro da skill no cofre: `Skills/<id>.md` (null se o id for inválido).
String? caminhoArquivoSkill(String id) {
  final alvo = id.trim();
  if (!_idRe.hasMatch(alvo)) return null;
  return 'Skills/$alvo.md';
}

String _nomeChaveSkill(String nome) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in nome.trim().toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    final i = de.indexOf(c);
    saida.write(i < 0 ? c : para[i]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Converte uma revisão de catálogo já verificada em `Habilidade` pronta para
/// entrar no bloco de `habilidadesQueCasam`. Não grava nada em disco.
Habilidade? habilidadeDaRevisaoSkill(RevisaoSkill revisao) {
  if (!revisao.ok || !revisao.verificado) return null;
  final caminho = caminhoArquivoSkill(revisao.id);
  if (caminho == null || !caminhoDeHabilidade(caminho)) return null;
  return lerHabilidade(revisao.conteudo, origem: caminho);
}

/// Põe a habilidade nova (ou atualizada) na frente da lista, sem duplicar pelo
/// nome normalizado nem pelo caminho, e respeita o teto de habilidades.
List<Habilidade> mesclarHabilidadeNaLista(
    List<Habilidade> atuais, Habilidade nova) {
  final nome = _nomeChaveSkill(nova.nome);
  final origem = nova.origem.trim().replaceAll('\\', '/').toLowerCase();
  final filtradas = <Habilidade>[];
  for (final h in atuais) {
    final mesmoNome = _nomeChaveSkill(h.nome) == nome;
    final mesmaOrigem = origem.isNotEmpty &&
        h.origem.trim().replaceAll('\\', '/').toLowerCase() == origem;
    if (mesmoNome || mesmaOrigem) continue;
    filtradas.add(h);
  }
  final saida = <Habilidade>[nova, ...filtradas];
  return saida.length <= limiteHabilidades
      ? saida
      : saida.sublist(0, limiteHabilidades);
}

/// Resultado puro de instalar uma skill do catálogo: revisão, habilidade,
/// lista atualizada e nada gravado (quem chama decide salvar o Markdown).
class ResultadoInstalacaoSkill {
  const ResultadoInstalacaoSkill({
    required this.ok,
    required this.codigo,
    required this.erro,
    this.revisao,
    this.habilidade,
    this.habilidades = const <Habilidade>[],
  });

  final bool ok;
  final String codigo;
  final String erro;
  final RevisaoSkill? revisao;
  final Habilidade? habilidade;
  final List<Habilidade> habilidades;
}

/// Confere o catálogo e o conteúdo, monta a habilidade e a mescla na lista
/// atual (para `habilidadesQueCasam`). Não baixa nem escreve arquivo.
ResultadoInstalacaoSkill instalarHabilidadeDoCatalogoSkill(
  List<Habilidade> atuais,
  Object? catalogoBruto,
  String id,
  Object? conteudo,
) {
  final revisao = instalarDoCatalogoSkill(catalogoBruto, id, conteudo);
  if (!revisao.ok) {
    return ResultadoInstalacaoSkill(
      ok: false,
      codigo: revisao.codigo,
      erro: revisao.erro,
      revisao: revisao,
      habilidades: List<Habilidade>.of(atuais),
    );
  }
  if (!revisao.verificado) {
    return ResultadoInstalacaoSkill(
      ok: false,
      codigo: 'nao-verificada',
      erro: 'A habilidade não passou pela conferência de SHA-256 e tamanho.',
      revisao: revisao,
      habilidades: List<Habilidade>.of(atuais),
    );
  }
  final habilidade = habilidadeDaRevisaoSkill(revisao);
  if (habilidade == null) {
    return ResultadoInstalacaoSkill(
      ok: false,
      codigo: 'conteudo',
      erro: 'O Markdown não tem um passo a passo válido para virar habilidade.',
      revisao: revisao,
      habilidades: List<Habilidade>.of(atuais),
    );
  }
  return ResultadoInstalacaoSkill(
    ok: true,
    codigo: '',
    erro: '',
    revisao: revisao,
    habilidade: habilidade,
    habilidades: mesclarHabilidadeNaLista(atuais, habilidade),
  );
}

