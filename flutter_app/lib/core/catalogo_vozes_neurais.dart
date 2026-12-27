/// Catálogo de vozes neurais multi-provedor — Dart puro.
///
/// Lista de vozes neurais de vários provedores (OpenJarvis, OpenUltron,
/// Fish Audio, sherpa-onnx, voz do aparelho, etc.) com validação, busca,
/// filtro, ordenação, mescla, revisão de integridade e serialização.
/// Não baixa nem instala nada: só decide e valida. Sem Flutter, sem rede.
library;

import 'dart:convert';

const provedoresConhecidosCatalogoVozes = <String>[
  'openjarvis', 'openultron', 'fish', 'sherpa', 'edge', 'aparelho', 'manual'
];
const maxVozesCatalogo = 200;
const maxNomeCatalogo = 80;
const maxIdCatalogo = 64;
const sexosValidosCatalogo = <String>['feminino', 'masculino', 'neutro', ''];

class VozNeuralCatalogo {
  const VozNeuralCatalogo({
    required this.id,
    required this.nome,
    required this.provedor,
    this.regiao = '',
    this.sexo = '',
    this.qualidade = 0,
    this.url = '',
    this.hash = '',
    this.tamanho = 0,
    this.instalada = false,
    this.verificado = false,
    this.origem = 'catalogo',
  });

  final String id;
  final String nome;
  final String provedor;
  final String regiao;
  final String sexo;
  final int qualidade;
  final String url;
  final String hash;
  final int tamanho;
  final bool instalada;
  final bool verificado;
  final String origem;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'provedor': provedor,
        'regiao': regiao,
        'sexo': sexo,
        'qualidade': qualidade,
        'url': url,
        'hash': hash,
        'tamanho': tamanho,
        'instalada': instalada,
        'verificado': verificado,
        'origem': origem,
      };
}

String _strCatalogo(Object? v) => v == null ? '' : v.toString().trim();

int _numCatalogo(Object? v) {
  if (v is num) return v.toInt();
  final n = num.tryParse(v?.toString() ?? '');
  return n == null ? 0 : n.toInt();
}

String _semAcentoCatalogo(String texto) {
  const mapa = <String, String>{
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c',
  };
  final baixo = texto.trim().toLowerCase();
  final saida = StringBuffer();
  for (final rune in baixo.runes) {
    final ch = String.fromCharCode(rune);
    saida.write(mapa[ch] ?? ch);
  }
  return saida.toString();
}

class ResultadoValidacaoVoz {
  const ResultadoValidacaoVoz({
    required this.ok,
    required this.erros,
    required this.voz,
  });
  final bool ok;
  final List<String> erros;
  final VozNeuralCatalogo? voz;
}

ResultadoValidacaoVoz validarVozCatalogo(Map<String, Object?> v) {
  final erros = <String>[];
  final id = _strCatalogo(v['id']);
  if (id.isEmpty) {
    erros.add('id vazio');
  } else if (id.length > maxIdCatalogo) {
    erros.add('id longo');
  }
  final nome = _strCatalogo(v['nome'] ?? v['name']);
  if (nome.isEmpty) {
    erros.add('nome vazio');
  } else if (nome.length > maxNomeCatalogo) {
    erros.add('nome longo');
  }
  final provedor = _strCatalogo(v['provedor'] ?? v['provider']).toLowerCase();
  if (provedor.isEmpty) {
    erros.add('provedor vazio');
  }
  final regiao = _strCatalogo(v['regiao'] ?? v['locale'] ?? v['idioma'] ?? v['region']);
  final sexoRaw = _strCatalogo(v['sexo'] ?? v['sex'] ?? v['gender']).toLowerCase();
  var sexo = '';
  if (sexoRaw.isNotEmpty) {
    if (!sexosValidosCatalogo.contains(sexoRaw)) {
      erros.add('sexo inválido');
    } else {
      sexo = sexoRaw;
    }
  }
  final qualidade = _numCatalogo(v['qualidade'] ?? v['quality']);
  if (qualidade < 0 || qualidade > 5) {
    erros.add('qualidade fora de 0 a 5');
  }
  final url = _strCatalogo(v['url'] ?? v['downloadUrl'] ?? v['link']);
  if (url.isNotEmpty) {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) erros.add('protocolo inválido');
    if (uri != null && (uri.userInfo.isNotEmpty)) erros.add('credenciais na url');
  }
  final hash = _strCatalogo(v['hash'] ?? v['sha256']).toLowerCase();
  if (hash.isNotEmpty && !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) erros.add('hash inválido');
  final tamanho = _numCatalogo(v['tamanho'] ?? v['size']);
  if (tamanho < 0) erros.add('tamanho negativo');
  final instalada = v['instalada'] == true || v['installed'] == true;
  final verificado = v['verificado'] == true || v['verified'] == true;
  final origem = _strCatalogo(v['origem'] ?? v['origin']);
  final voz = VozNeuralCatalogo(
    id: id,
    nome: nome,
    provedor: provedor,
    regiao: regiao,
    sexo: sexo,
    qualidade: qualidade.round().clamp(0, 5),
    url: url,
    hash: hash,
    tamanho: tamanho,
    instalada: instalada,
    verificado: verificado,
    origem: origem.isEmpty ? 'catalogo' : origem,
  );
  return ResultadoValidacaoVoz(
    ok: erros.isEmpty,
    erros: erros,
    voz: erros.isEmpty ? voz : null,
  );
}

class ResultadoValidacaoCatalogo {
  const ResultadoValidacaoCatalogo({
    required this.ok,
    required this.erros,
    required this.vozes,
  });
  final bool ok;
  final List<String> erros;
  final List<VozNeuralCatalogo> vozes;
}

ResultadoValidacaoCatalogo validarCatalogoVozes(List<Object?> lista) {
  final vozes = <VozNeuralCatalogo>[];
  final erros = <String>[];
  final vistos = <String>{};
  for (var i = 0; i < lista.length; i++) {
    final item = lista[i];
    final mapa = item is Map ? Map<String, Object?>.from(item) : <String, Object?>{};
    final r = validarVozCatalogo(mapa);
    if (!r.ok) {
      erros.add('voz ${mapa['id'] ?? mapa['nome'] ?? i}: ${r.erros.join(', ')}');
      continue;
    }
    final voz = r.voz!;
    if (vistos.contains(voz.id)) {
      erros.add('id duplicado: ${voz.id}');
      continue;
    }
    vistos.add(voz.id);
    vozes.add(voz);
  }
  if (vozes.length > maxVozesCatalogo) erros.add('acima do teto de $maxVozesCatalogo');
  final limitado = vozes.length > maxVozesCatalogo
      ? vozes.sublist(0, maxVozesCatalogo)
      : vozes;
  return ResultadoValidacaoCatalogo(ok: erros.isEmpty, erros: erros, vozes: limitado);
}

List<VozNeuralCatalogo> buscarCatalogoVozes(
  List<VozNeuralCatalogo> catalogo, String texto) {
  final q = _semAcentoCatalogo(texto);
  if (q.isEmpty) return List<VozNeuralCatalogo>.from(catalogo);
  return catalogo.where((v) {
    final alvo = _semAcentoCatalogo('${v.id} ${v.nome} ${v.provedor} ${v.regiao} ${v.sexo}');
    return alvo.contains(q);
  }).toList();
}

List<VozNeuralCatalogo> filtrarCatalogoVozes(
  List<VozNeuralCatalogo> catalogo, {
  String? provedor,
  String? idioma,
  String? sexo,
  bool? instaladas,
  int? qualidadeMinima,
  bool? verificadas,
}) {
  return catalogo.where((v) {
    if (provedor != null && provedor.trim().isNotEmpty) {
      if (v.provedor != provedor.trim().toLowerCase()) return false;
    }
    if (idioma != null && idioma.trim().isNotEmpty) {
      final idi = _semAcentoCatalogo(idioma).split('-').first;
      final vidi = _semAcentoCatalogo(v.regiao).split('-').first;
      if (vidi.isNotEmpty && vidi != idi) return false;
    }
    if (sexo != null && sexo.trim().isNotEmpty) {
      if (v.sexo != sexo.trim().toLowerCase()) return false;
    }
    if (instaladas == true && !v.instalada) return false;
    if (instaladas == false && v.instalada) return false;
    if (qualidadeMinima != null && v.qualidade < qualidadeMinima) return false;
    if (verificadas == true && !v.verificado) return false;
    return true;
  }).toList();
}

List<VozNeuralCatalogo> ordenarCatalogoVozes(
  List<VozNeuralCatalogo> catalogo, String criterio) {
  final vozes = List<VozNeuralCatalogo>.from(catalogo);
  final c = criterio.trim().toLowerCase();
  vozes.sort((a, b) {
    if (c == 'nome') return a.nome.compareTo(b.nome);
    if (c == 'provedor') return a.provedor.compareTo(b.provedor);
    if (c == 'regiao') return a.regiao.compareTo(b.regiao);
    if (b.qualidade != a.qualidade) return b.qualidade.compareTo(a.qualidade);
    if (b.instalada != a.instalada) return b.instalada ? 1 : -1;
    return a.id.compareTo(b.id);
  });
  return vozes;
}

List<VozNeuralCatalogo> mesclarCatalogosVozes(
  List<VozNeuralCatalogo> a,
  List<VozNeuralCatalogo> b, {
  int teto = maxVozesCatalogo,
}) {
  final limite = teto > 0 ? teto : maxVozesCatalogo;
  final mapa = <String, VozNeuralCatalogo>{};
  final ordem = <String>[];
  final todos = <VozNeuralCatalogo>[...a, ...b];
  for (final v in todos) {
    final r = validarVozCatalogo(v.paraMapa());
    if (!r.ok) continue;
    final voz = r.voz!;
    if (!mapa.containsKey(voz.id)) {
      mapa[voz.id] = voz;
      ordem.add(voz.id);
    } else {
      final atual = mapa[voz.id]!;
      final substituir = voz.qualidade > atual.qualidade ||
          (voz.qualidade == atual.qualidade && voz.instalada && !atual.instalada) ||
          (voz.qualidade == atual.qualidade &&
              voz.instalada == atual.instalada &&
              voz.verificado &&
              !atual.verificado);
      if (substituir) mapa[voz.id] = voz;
    }
  }
  final saida = ordem.map((id) => mapa[id]).whereType<VozNeuralCatalogo>().toList();
  return saida.length > limite ? saida.sublist(0, limite) : saida;
}

class RevisaoVozCatalogo {
  const RevisaoVozCatalogo({
    required this.ok,
    required this.verificado,
    required this.motivos,
  });
  final bool ok;
  final bool verificado;
  final List<String> motivos;
}

RevisaoVozCatalogo revisarVozCatalogo(
  VozNeuralCatalogo voz, {
  String? hashCalculado,
  int? tamanhoCalculado,
}) {
  final r = validarVozCatalogo(voz.paraMapa());
  if (!r.ok) {
    return RevisaoVozCatalogo(ok: false, verificado: false, motivos: r.erros);
  }
  final v = r.voz!;
  final motivos = <String>[];
  var verificado = false;
  final hashCalc = (hashCalculado ?? '').trim().toLowerCase();
  if (v.hash.isEmpty) {
    motivos.add('sem hash no catálogo: não há como verificar');
  } else if (hashCalc.isEmpty) {
    motivos.add('hash calculado não informado');
  } else if (hashCalc != v.hash) {
    motivos.add('hash diferente do catálogo');
  } else if (v.tamanho > 0 && tamanhoCalculado != null && tamanhoCalculado != v.tamanho) {
    motivos.add('tamanho diferente do catálogo');
  } else {
    verificado = true;
    motivos.add('hash e tamanho conferem');
  }
  return RevisaoVozCatalogo(ok: true, verificado: verificado, motivos: motivos);
}

String serializarCatalogoVozes(List<VozNeuralCatalogo> catalogo) {
  final vozes = catalogo.map((v) => v.paraMapa()).toList();
  return '{"versao":1,"vozes":${_jsonEncodeLista(vozes)}}';
}

// serialização simples via jsonEncode não disponível sem dart:convert import;
// usamos uma codificação manual mínima para manter puro. Na prática o chamador
// pode usar dart:convert; aqui garantimos string válida para mapas simples.
String _jsonEncodeLista(List<Map<String, Object?>> lista) {
  final partes = <String>[];
  for (final m in lista) {
    final campos = <String>[];
    m.forEach((k, val) {
      campos.add('"$k":${_jsonEncodeValor(val)}');
    });
    partes.add('{${campos.join(',')}}');
  }
  return '[${partes.join(',')}]';
}

String _jsonEncodeValor(Object? val) {
  if (val == null) return 'null';
  if (val is bool) return val ? 'true' : 'false';
  if (val is num) return val.toString();
  final s = val.toString();
  final esc = s
      .replaceAll('\\', '\\\\')
      .replaceAll('"', '\\"')
      .replaceAll('\n', '\\n')
      .replaceAll('\r', '\\r')
      .replaceAll('\t', '\\t');
  return '"$esc"';
}

List<VozNeuralCatalogo> carregarCatalogoVozes(String texto) {
  final lista = <Map<String, Object?>>[];
  try {
    final obj = jsonDecode(texto);
    final fonte = (obj is Map && obj['vozes'] is List) ? obj['vozes'] as List : (obj is List ? obj : null);
    if (fonte != null) {
      for (final item in fonte) {
        if (item is Map) {
          lista.add(Map<String, Object?>.from(item));
        }
      }
    }
  } catch (_) {
    return <VozNeuralCatalogo>[];
  }
  return validarCatalogoVozes(lista).vozes;
}

List<String> provedoresCatalogoVozes(List<VozNeuralCatalogo> catalogo) {
  final set = <String>{};
  for (final v in catalogo) {
    set.add(v.provedor);
  }
  final lista = set.toList()..sort();
  return lista;
}

List<VozNeuralCatalogo> vozesPorProvedorCatalogo(
  List<VozNeuralCatalogo> catalogo, String provedor) {
  final p = provedor.trim().toLowerCase();
  return catalogo.where((v) => v.provedor == p).toList();
}

class ContagemCatalogoVozes {
  const ContagemCatalogoVozes({
    required this.total,
    required this.instaladas,
    required this.verificadas,
    required this.porProvedor,
  });
  final int total;
  final int instaladas;
  final int verificadas;
  final Map<String, int> porProvedor;
}

ContagemCatalogoVozes contarCatalogoVozes(List<VozNeuralCatalogo> catalogo) {
  final porProvedor = <String, int>{};
  for (final v in catalogo) {
    porProvedor[v.provedor] = (porProvedor[v.provedor] ?? 0) + 1;
  }
  return ContagemCatalogoVozes(
    total: catalogo.length,
    instaladas: catalogo.where((v) => v.instalada).length,
    verificadas: catalogo.where((v) => v.verificado).length,
    porProvedor: porProvedor,
  );
}