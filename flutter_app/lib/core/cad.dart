// ignore_for_file: non_constant_identifier_names, prefer_if_null_operators, prefer_interpolation_to_compose_strings

import 'dart:convert';
import 'dart:math' as math;

const String FORMATO_CAD = 'CadSimu CAD';
const int VERSAO_CAD = 1;
const List<String> UNIDADES_CAD = <String>['mm', 'cm', 'm', 'pol'];
const int LIMITE_OBJETOS_CAD = 500;
const int LIMITE_ARQUIVOS_CAD = 40;
const int LIMITE_BYTES_CAD = 256 * 1024;
const String CHAVE_CAD = 'jv_cad_arquivos';
const int LIMITE_COMPONENTES_CAD = 200;
const int LIMITE_CONEXOES_CAD = 400;

const Map<String, dynamic> TIPOS_CAD = {
  'caixa': {'campos': ['dimensoes'], 'ajuda': 'dimensoes [largura, altura, profundidade]'},
  'esfera': {'campos': ['raio'], 'ajuda': 'raio'},
  'cilindro': {'campos': ['raio', 'altura'], 'ajuda': 'raio e altura'},
  'cone': {'campos': ['raio', 'altura'], 'ajuda': 'raio e altura'},
  'plano': {'campos': ['dimensoes'], 'ajuda': 'dimensoes [largura, profundidade]'},
};

const Map<String, Map<String, dynamic>> COMPONENTES_CAD = {
  'resistor': {'nome': 'Resistor', 'terminais': 2, 'unidade': 'Ω', 'valorObrigatorio': true},
  'capacitor': {'nome': 'Capacitor', 'terminais': 2, 'unidade': 'F'},
  'indutor': {'nome': 'Indutor', 'terminais': 2, 'unidade': 'H'},
  'fonte': {'nome': 'Fonte', 'terminais': 2, 'unidade': 'V', 'valorObrigatorio': true},
  'led': {'nome': 'LED', 'terminais': 2, 'unidade': 'V'},
  'diodo': {'nome': 'Diodo', 'terminais': 2, 'unidade': 'V'},
  'chave': {'nome': 'Chave', 'terminais': 2},
  'terra': {'nome': 'Terra', 'terminais': 1},
  'carga': {'nome': 'Carga', 'terminais': 2, 'unidade': 'Ω'},
  'motor': {'nome': 'Motor', 'terminais': 2, 'unidade': 'V'},
  'fusivel': {'nome': 'Fusível', 'terminais': 2, 'unidade': 'A'},
};

const Map<String, String> PREFIXO_NETLIST_CAD = {
  'resistor': 'R',
  'capacitor': 'C',
  'indutor': 'L',
  'fonte': 'V',
  'led': 'D',
  'diodo': 'D',
  'chave': 'S',
  'carga': 'R',
  'motor': 'M',
  'fusivel': 'F',
};

abstract class CadStore {
  String? getItem(String key);
  bool setItem(String key, String value);
}

class MemoriaCadStore implements CadStore {
  final Map<String, String> _dados = <String, String>{};
  @override
  String? getItem(String key) => _dados[key];
  @override
  bool setItem(String key, String value) {
    _dados[key] = value;
    return true;
  }
}

String limparCad(dynamic txt, int max) {
  var s = txt == null ? '' : txt.toString();
  s = s.replaceAll(RegExp(r'[\u0000-\u001f\u007f]'), ' ');
  s = s.replaceAll(RegExp(r'[<>]'), '');
  s = s.trim();
  if (s.length > max) s = s.substring(0, max);
  return s;
}

int bytesDeCad(dynamic txt) {
  var t = txt == null ? '' : txt.toString();
  return utf8.encode(t).length;
}

bool numeroValidoCad(dynamic n) {
  if (n is! num) return false;
  if (n is double && (n.isNaN || n.isInfinite)) return false;
  return n.abs() <= 1000000;
}

bool vetorCad(dynamic v, int tamanho) {
  if (v is! List) return false;
  if (v.length != tamanho) return false;
  for (final x in v) {
    if (!numeroValidoCad(x)) return false;
  }
  return true;
}

String nomeArquivoCad(dynamic nome) {
  var base = limparCad(nome, 80);
  base = base.replaceAll(RegExp(r'\.cad$', caseSensitive: false), '');
  base = base.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '-');
  base = base.replaceAll(RegExp(r'\.{2,}'), '-');
  base = base.replaceFirst(RegExp(r'^[.\-\s]+'), '');
  base = base.replaceAll(RegExp(r'\s+'), '-');
  if (base.isEmpty) base = 'modelo';
  return base + '.cad';
}

String slugCad(dynamic nome) => nomeArquivoCad(nome);

Map<String, dynamic> objetoPadraoCad(String tipo) {
  var t = TIPOS_CAD.containsKey(tipo) ? tipo : 'caixa';
  if (t == 'esfera') return {'tipo': 'esfera', 'nome': 'esfera', 'posicao': [0, 0, 0], 'raio': 10};
  if (t == 'cilindro') return {'tipo': 'cilindro', 'nome': 'cilindro', 'posicao': [0, 0, 0], 'raio': 5, 'altura': 20};
  if (t == 'cone') return {'tipo': 'cone', 'nome': 'cone', 'posicao': [0, 0, 0], 'raio': 5, 'altura': 20};
  if (t == 'plano') return {'tipo': 'plano', 'nome': 'plano', 'posicao': [0, 0, 0], 'dimensoes': [100, 100]};
  return {'tipo': 'caixa', 'nome': 'caixa', 'posicao': [0, 0, 0], 'dimensoes': [20, 20, 20]};
}

Map<String, dynamic> criarCad(Map<String, dynamic>? especificacao) {
  var e = especificacao ?? <String, dynamic>{};
  var unidades = UNIDADES_CAD.contains(e['unidades']) ? e['unidades'] : 'mm';
  List<dynamic> objetos;
  if (e['objetos'] is List) {
    objetos = List<dynamic>.from(e['objetos'] as List);
  } else {
    objetos = [objetoPadraoCad(e['tipo']?.toString() ?? 'caixa')];
  }
  if (objetos.isEmpty && e['circuito'] == null) {
    objetos = [objetoPadraoCad(e['tipo']?.toString() ?? 'caixa')];
  }
  var doc = <String, dynamic>{
    'formato': FORMATO_CAD,
    'versao': VERSAO_CAD,
    'nome': limparCad(e['nome'], 80).isEmpty ? 'modelo' : limparCad(e['nome'], 80),
    'unidades': unidades,
    'criado': DateTime.now().toIso8601String(),
    'objetos': objetos,
  };
  if (e['circuito'] != null) {
    final cv = validarCircuitoCad(e['circuito']);
    if (cv['ok'] == true && cv['vazio'] != true) {
      doc['circuito'] = e['circuito'];
    }
  }
  return doc;
}

String serializarCad(Map<String, dynamic>? doc) {
  var d = doc ?? criarCad({});
  return '${jsonEncode(d)}\n';
}

Map<String, dynamic> _erroCad(String msg) => {'ok': false, 'erro': msg};

String validarObjetoCad(dynamic o, int i) {
  if (o is! Map || o is List) return 'Objeto ${i + 1}: precisa ser um objeto.';
  final tipo = (o['tipo'] ?? '').toString().toLowerCase();
  if (!TIPOS_CAD.containsKey(tipo)) {
    return 'Objeto ${i + 1}: tipo "${o['tipo'] ?? '?'}" não existe. Use ${TIPOS_CAD.keys.join(', ')}.';
  }
  if (o['posicao'] != null && !vetorCad(o['posicao'], 3)) {
    return 'Objeto ${i + 1}: "posicao" precisa ter 3 números finitos.';
  }
  if (o['cor'] != null && !RegExp(r'^#[0-9a-f]{3,8}$', caseSensitive: false).hasMatch(o['cor'].toString())) {
    return 'Objeto ${i + 1}: "cor" precisa ser hexadecimal (#rrggbb).';
  }
  if (tipo == 'caixa' || tipo == 'plano') {
    final n = tipo == 'plano' ? 2 : 3;
    final dims = o['dimensoes'];
    if (!vetorCad(dims, n) || (dims as List).any((x) => (x as num) <= 0)) {
      return 'Objeto ${i + 1}: "$tipo" precisa de dimensoes com $n números maiores que zero.';
    }
  }
  if (tipo == 'esfera') {
    if (!numeroValidoCad(o['raio']) || (o['raio'] as num) <= 0) {
      return 'Objeto ${i + 1}: "esfera" precisa de raio maior que zero.';
    }
  }
  if (tipo == 'cilindro' || tipo == 'cone') {
    if (!numeroValidoCad(o['raio']) || (o['raio'] as num) <= 0) {
      return 'Objeto ${i + 1}: "$tipo" precisa de raio maior que zero.';
    }
    if (!numeroValidoCad(o['altura']) || (o['altura'] as num) <= 0) {
      return 'Objeto ${i + 1}: "$tipo" precisa de altura maior que zero.';
    }
  }
  return '';
}

Map<String, dynamic> parseCad(dynamic texto) {
  if (texto is! String || texto.trim().isEmpty) {
    return _erroCad('Arquivo vazio: cole o conteúdo de um .cad do CadSimu.');
  }
  dynamic bruto;
  try {
    bruto = jsonDecode(texto);
  } catch (e) {
    var detalhe = e.toString();
    return _erroCad('JSON inválido no .cad: ${detalhe.substring(0, detalhe.length > 120 ? 120 : detalhe.length)}. Verifique vírgulas e chaves.');
  }
  if (bruto is! Map || bruto is List) {
    return _erroCad('O .cad precisa ser um objeto JSON com "formato", "versao" e "objetos".');
  }
  final avisos = <String>[];
  if (bruto['formato'] != null && bruto['formato'].toString().toLowerCase() != FORMATO_CAD.toLowerCase()) {
    return _erroCad('Formato desconhecido ("${limparCad(bruto['formato'], 40)}"). Este arquivo não é do CadSimu.');
  }
  if (bruto['formato'] == null) avisos.add('sem o campo "formato"; assumindo $FORMATO_CAD');
  var versao = (bruto['versao'] is num) ? (bruto['versao'] as num).toDouble() : double.tryParse('${bruto['versao']}') ?? double.nan;
  if (bruto['versao'] != null && (!versao.isFinite || versao > VERSAO_CAD)) {
    return _erroCad('Versão ${limparCad(bruto['versao'], 12)} do .cad é mais nova que a suportada ($VERSAO_CAD). Atualize o aplicativo.');
  }
  if (bruto['objetos'] is! List || (bruto['objetos'] as List).isEmpty) {
    return _erroCad('O .cad não tem "objetos": nada para o CadSimu desenhar.');
  }
  final objs = bruto['objetos'] as List;
  if (objs.length > LIMITE_OBJETOS_CAD) {
    return _erroCad('O .cad tem ${objs.length} objetos; o limite é $LIMITE_OBJETOS_CAD.');
  }
  for (var i = 0; i < objs.length; i++) {
    final problema = validarObjetoCad(objs[i], i);
    if (problema.isNotEmpty) return _erroCad(problema);
    final o = objs[i] as Map;
    if (o['posicao'] == null) o['posicao'] = [0, 0, 0];
    o['tipo'] = o['tipo'].toString().toLowerCase();
    o['nome'] = limparCad(o['nome'] ?? '${o['tipo']} ${i + 1}', 60);
  }
  if (bruto['unidades'] != null && !UNIDADES_CAD.contains(bruto['unidades'].toString())) {
    avisos.add('unidade "${limparCad(bruto['unidades'], 10)}" não reconhecida; usando mm');
    bruto['unidades'] = 'mm';
  }
  if (bruto['unidades'] == null) bruto['unidades'] = 'mm';

  Map<String, dynamic>? circuito;
  if (bruto['circuito'] != null) {
    final cv = validarCircuitoCad(bruto['circuito']);
    if (cv['ok'] != true) return _erroCad('Circuito inválido: ${(cv['erros'] as List).first}');
    if (cv['vazio'] != true) {
      circuito = {'componentes': bruto['circuito']['componentes'], 'conexoes': bruto['circuito']['conexoes'] ?? []};
      avisos.addAll((cv['avisos'] as List).cast<String>());
    }
  }
  final doc = <String, dynamic>{
    'formato': FORMATO_CAD,
    'versao': (versao.isFinite && versao > 0) ? versao.toInt() : VERSAO_CAD,
    'nome': limparCad(bruto['nome'], 80).isEmpty ? 'modelo' : limparCad(bruto['nome'], 80),
    'unidades': bruto['unidades'],
    'objetos': objs,
  };
  if (circuito != null) doc['circuito'] = circuito;
  return {'ok': true, 'doc': doc, 'avisos': avisos};
}

Map<String, dynamic> caixaEnvolventeCad(Map<String, dynamic>? doc) {
  final d = doc ?? <String, dynamic>{};
  final objetos = (d['objetos'] is List) ? d['objetos'] as List : <dynamic>[];
  final min = [double.infinity, double.infinity, double.infinity];
  final max = [double.negativeInfinity, double.negativeInfinity, double.negativeInfinity];
  void acumular(List<dynamic> p, double dx, double dy, double dz) {
    final pos = (p.length == 3) ? p : [0, 0, 0];
    final meios = [dx / 2, dy / 2, dz / 2];
    for (var k = 0; k < 3; k++) {
      final meio = meios[k];
      final val = (pos[k] as num).toDouble();
      if (val - meio < min[k]) min[k] = val - meio;
      if (val + meio > max[k]) max[k] = val + meio;
    }
  }

  for (final o in objetos) {
    if (o is! Map) continue;
    final tipo = (o['tipo'] ?? '').toString();
    final pos = (o['posicao'] is List) ? o['posicao'] as List : [0, 0, 0];
    if (tipo == 'caixa') {
      final dims = o['dimensoes'] as List;
      acumular(pos, (dims[0] as num).toDouble(), (dims[1] as num).toDouble(), (dims[2] as num).toDouble());
    } else if (tipo == 'esfera') {
      final r = (o['raio'] as num).toDouble();
      acumular(pos, r * 2, r * 2, r * 2);
    } else if (tipo == 'cilindro' || tipo == 'cone') {
      final r = (o['raio'] as num).toDouble();
      final h = (o['altura'] as num).toDouble();
      acumular(pos, r * 2, h, r * 2);
    } else {
      final dims = (o['dimensoes'] is List) ? o['dimensoes'] as List : [0, 0];
      final dx = dims.isNotEmpty ? (dims[0] as num).toDouble() : 0.0;
      final dz = dims.length > 1 ? (dims[1] as num).toDouble() : 0.0;
      acumular(pos, dx, 0, dz);
    }
  }
  return {
    'min': min,
    'max': max,
    'tamanho': [max[0] - min[0], max[1] - min[1], max[2] - min[2]],
  };
}

String formatarCad(num n) {
  final v = (n.toDouble() * 100).round() / 100.0;
  return v.toString().replaceAll('.', ',');
}

Map<String, dynamic> analisarCad(dynamic texto) {
  final r = parseCad(texto);
  if (r['ok'] != true) return r;
  final doc = r['doc'] as Map<String, dynamic>;
  final contagem = <String, int>{};
  final objetos = doc['objetos'] as List;
  for (final o in objetos) {
    if (o is Map) {
      final t = (o['tipo'] ?? '').toString();
      contagem[t] = (contagem[t] ?? 0) + 1;
    }
  }
  final partes = contagem.keys.map((t) => '${contagem[t]} $t${contagem[t]! > 1 ? 's' : ''}').toList();
  final caixa = caixaEnvolventeCad(doc);
  final tam = caixa['tamanho'] as List;
  var resumo = 'Arquivo ${slugCad(doc['nome'])}: ${objetos.length}${objetos.length == 1 ? ' objeto' : ' objetos'}'
      ' (${partes.join(', ')}), unidades ${doc['unidades']}, caixa envolvente '
      '${formatarCad((tam[0] as num))} × ${formatarCad((tam[1] as num))} × ${formatarCad((tam[2] as num))} ${doc['unidades']}.';
  Map<String, dynamic>? circuito;
  if (doc['circuito'] != null) {
    circuito = validarCircuitoCad(doc['circuito']);
    final nomes = (circuito['componentes'] as List).map((c) => (c as Map)['id']).join(', ');
    resumo += ' Circuito: ${circuito['componentes'].length} componente(s) [$nomes], '
        '${circuito['conexoes']} conexão(ões), ${circuito['redes']} rede(s)'
        '${(circuito['erros'] as List).isNotEmpty ? ', ${(circuito['erros'] as List).length} erro(s)' : ''}.';
    if ((circuito['avisos'] as List).isNotEmpty) resumo += ' Avisos do circuito: ${(circuito['avisos'] as List).join('; ')}.';
    if ((circuito['erros'] as List).isNotEmpty) resumo += ' Erros do circuito: ${(circuito['erros'] as List).join('; ')}.';
  }
  return {
    'ok': true,
    'doc': doc,
    'avisos': r['avisos'],
    'contagem': contagem,
    'caixa': caixa,
    'circuito': circuito,
    'resumo': resumo + (((r['avisos'] as List).isNotEmpty) ? ' Avisos: ${(r['avisos'] as List).join('; ')}.' : ''),
  };
}

// Circuito
Map<String, dynamic> validarCircuitoCad(dynamic circ) {
  final erros = <String>[];
  final avisos = <String>[];
  final vazio = {'ok': true, 'vazio': true, 'erros': <String>[], 'avisos': <String>[], 'componentes': <dynamic>[], 'conexoes': 0, 'redes': 0, 'netlist': ''};
  if (circ == null) return Map<String, dynamic>.from(vazio);
  if (circ is! Map || circ is List) {
    return {'ok': false, 'vazio': false, 'erros': ['O campo "circuito" precisa ser um objeto com "componentes" e "conexoes".'], 'avisos': <String>[], 'componentes': <dynamic>[], 'conexoes': 0, 'redes': 0, 'netlist': ''};
  }
  final comps = circ['componentes'] is List ? circ['componentes'] as List : <dynamic>[];
  dynamic consRaw = circ['conexoes'];
  List<dynamic> cons;
  if (consRaw == null) {
    cons = <dynamic>[];
  } else if (consRaw is List) {
    cons = consRaw;
  } else {
    erros.add('"conexoes" precisa ser uma lista.');
    cons = <dynamic>[];
  }
  if (comps.isEmpty) erros.add('O circuito não tem "componentes": nada para montar.');
  if (comps.length > LIMITE_COMPONENTES_CAD) erros.add('O circuito tem ${comps.length} componentes; o limite é $LIMITE_COMPONENTES_CAD.');
  if (cons.length > LIMITE_CONEXOES_CAD) erros.add('O circuito tem ${cons.length} conexões; o limite é $LIMITE_CONEXOES_CAD.');

  final mapa = <String, Map<String, dynamic>>{};
  final lista = <Map<String, dynamic>>[];
  for (var i = 0; i < comps.length; i++) {
    final c = comps[i];
    if (c is! Map || c is List) {
      erros.add('Componente ${i + 1}: precisa ser um objeto.');
      continue;
    }
    final tipo = (c['tipo'] ?? '').toString().toLowerCase();
    if (!COMPONENTES_CAD.containsKey(tipo)) {
      erros.add('Componente ${i + 1}: tipo "${c['tipo'] ?? '?'}" não existe. Use ${COMPONENTES_CAD.keys.join(', ')}.');
      continue;
    }
    final id = limparCad(c['id'], 24).toUpperCase();
    if (!RegExp(r'^[A-Z][A-Z0-9_-]{0,23}$').hasMatch(id)) {
      erros.add('Componente ${i + 1}: "id" precisa começar com letra (ex.: R1, LED2).');
      continue;
    }
    if (mapa.containsKey(id)) {
      erros.add('Componente $id: id repetido.');
      continue;
    }
    final def = COMPONENTES_CAD[tipo]!;
    dynamic valorRaw = c['valor'];
    double? valor;
    if (valorRaw != null) {
      final nv = (valorRaw is num) ? valorRaw.toDouble() : double.tryParse('$valorRaw');
      if (nv == null || !nv.isFinite || nv < 0) {
        erros.add('Componente $id: "valor" precisa ser número finito e não negativo.');
        continue;
      }
      valor = nv;
    }
    if (def['valorObrigatorio'] == true && valor == null) {
      avisos.add('Componente $id (${def['nome']}): sem "valor"; a simulação não terá o que usar.');
    }
    if (c['x'] != null || c['y'] != null) {
      final px = (c['x'] is num) ? (c['x'] as num).toDouble() : double.tryParse('${c['x']}');
      final py = (c['y'] is num) ? (c['y'] as num).toDouble() : double.tryParse('${c['y']}');
      if (px == null || !px.isFinite || py == null || !py.isFinite) {
        erros.add('Componente $id: "x"/"y" precisam ser números finitos.');
        continue;
      }
    }
    final comp = <String, dynamic>{
      'id': id,
      'tipo': tipo,
      'nome': def['nome'],
      'terminais': def['terminais'],
      'valor': valor,
      'ligados': <String, bool>{},
    };
    mapa[id] = comp;
    lista.add(comp);
  }

  final pai = <String, String>{};
  String achar(String x) {
    if (!pai.containsKey(x)) pai[x] = x;
    // path compression iterative
    // find root
    var cur = x;
    final path = <String>[];
    while (pai[cur] != cur) {
      path.add(cur);
      cur = pai[cur]!;
    }
    for (final n in path) {
      pai[n] = cur;
    }
    return cur;
  }

  void unir(String a, String b) {
    final ra = achar(a), rb = achar(b);
    if (ra != rb) pai[rb] = ra;
  }

  String? no(dynamic valor, String onde) {
    if (valor is! String) {
      erros.add('$onde: terminal inválido "$valor". Use ID.terminal, como R1.1.');
      return null;
    }
    final t = valor.trim();
    if (!RegExp(r'^[A-Za-z][A-Za-z0-9_-]{0,23}\.[1-9]$').hasMatch(t)) {
      erros.add('$onde: terminal inválido "$valor". Use ID.terminal, como R1.1.');
      return null;
    }
    final partes = t.toUpperCase().split('.');
    final comp = mapa[partes[0]];
    if (comp == null) {
      erros.add('$onde: componente "${partes[0]}" não existe.');
      return null;
    }
    final tn = int.tryParse(partes[1]) ?? 0;
    if (tn < 1 || tn > (comp['terminais'] as int)) {
      erros.add('$onde: ${comp['id']} tem ${comp['terminais']} terminal(is); "$valor" não existe.');
      return null;
    }
    return '${comp['id']}.$tn';
  }

  final vistas = <String, bool>{};
  for (var i = 0; i < cons.length; i++) {
    final c = cons[i];
    dynamic de, para;
    if (c is List && c.length == 2) {
      de = c[0];
      para = c[1];
    } else if (c is Map) {
      de = c['de'];
      para = c['para'];
    }
    if (de == null || para == null) {
      erros.add('Conexão ${i + 1}: use { "de": "R1.1", "para": "V1.1" }.');
      continue;
    }
    final a = no(de, 'Conexão ${i + 1}');
    final b = no(para, 'Conexão ${i + 1}');
    if (a == null || b == null) continue;
    if (a == b) {
      erros.add('Conexão ${i + 1}: $a ligado nele mesmo.');
      continue;
    }
    final chave = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
    if (vistas.containsKey(chave)) {
      avisos.add('Conexão repetida entre $a e $b.');
      continue;
    }
    vistas[chave] = true;
    unir(a, b);
    final compA = mapa[a.split('.')[0]];
    final compB = mapa[b.split('.')[0]];
    (compA!['ligados'] as Map<String, bool>)[a] = true;
    (compB!['ligados'] as Map<String, bool>)[b] = true;
  }

  for (final comp in lista) {
    final ligados = comp['ligados'] as Map<String, bool>;
    if (ligados.isEmpty) avisos.add('Componente ${comp['id']} (${comp['nome']}) está solto: nenhum terminal ligado.');
  }

  final terras = lista.where((c) => c['tipo'] == 'terra').map((c) => '${c['id']}.1').toList();
  for (var k = 1; k < terras.length; k++) {
    unir(terras[0], terras[k]);
  }

  final numero = <String, String>{};
  var nRedes = 0;
  String numeroRede(String no_) {
    final raiz = achar(no_);
    if (terras.isNotEmpty && raiz == achar(terras[0])) return '0';
    if (!numero.containsKey(raiz)) {
      nRedes++;
      numero[raiz] = nRedes.toString();
    }
    return numero[raiz]!;
  }

  for (final comp in lista) {
    if (comp['tipo'] != 'fonte') continue;
    final r1 = achar('${comp['id']}.1');
    final r2 = achar('${comp['id']}.2');
    if (r1 == r2) erros.add('Fonte ${comp['id']} está em curto: os dois terminais caem na mesma rede.');
  }
  if (!lista.any((c) => c['tipo'] == 'fonte')) avisos.add('Circuito sem fonte: não há energia para simular.');

  for (final comp in lista) {
    if (comp['tipo'] != 'led') continue;
    final r1 = achar('${comp['id']}.1');
    final r2 = achar('${comp['id']}.2');
    final temResistor = lista.any((o) {
      if (o['tipo'] != 'resistor') return false;
      final a = achar('${o['id']}.1');
      final b = achar('${o['id']}.2');
      return (a == r1 && b == r2) || (a == r2 && b == r1);
    });
    if (!temResistor) avisos.add('LED ${comp['id']} sem resistor em série: no circuito real ele pode queimar.');
  }

  final linhas = <String>['* J.A.R.V.I.S. Nova — netlist do circuito', '* componentes: ${lista.length} · conexões: ${cons.length}'];
  for (final comp in lista) {
    if (comp['tipo'] == 'terra') continue;
    final pre = PREFIXO_NETLIST_CAD[comp['tipo']] ?? 'X';
    final sufixo = comp['id'].toString().replaceFirst(RegExp(r'^[A-Z]+'), '');
    final a = numeroRede('${comp['id']}.1');
    final b = (comp['terminais'] as int) > 1 ? numeroRede('${comp['id']}.2') : '0';
    final val = comp['valor'];
    linhas.add('$pre${sufixo.isEmpty ? comp['id'] : sufixo} $a $b${val == null ? '' : ' $val'}');
  }
  linhas.add('.end');

  return {
    'ok': erros.isEmpty,
    'vazio': false,
    'erros': erros,
    'avisos': avisos,
    'componentes': lista.map((c) => {'id': c['id'], 'tipo': c['tipo'], 'nome': c['nome'], 'valor': c['valor']}).toList(),
    'conexoes': cons.length,
    'redes': nRedes,
    'netlist': '${linhas.join('\n')}\n',
  };
}

Map<String, dynamic> simularCircuitoCad(dynamic circ) {
  final v = validarCircuitoCad(circ);
  if (v['ok'] != true) {
    return {'ok': false, 'erro': (v['erros'] as List).isNotEmpty ? (v['erros'] as List).first : 'circuito invalido', 'avisos': v['avisos']};
  }
  if (v['vazio'] == true) return {'ok': true, 'vazio': true, 'mensagem': 'circuito vazio; nada para simular.'};
  final comps = (v['componentes'] as List).cast<Map<String, dynamic>>();
  final fontes = comps.where((c) => c['tipo'] == 'fonte').toList();
  if (fontes.isEmpty) return {'ok': false, 'erro': 'sem fonte de tensao; nao ha energia para simular.', 'avisos': v['avisos']};
  final resistores = comps.where((c) => c['tipo'] == 'resistor' || c['tipo'] == 'carga' || c['tipo'] == 'fusivel').toList();
  final rTotal = resistores.fold<double>(0, (s, c) => s + ((c['valor'] as num?)?.toDouble() ?? 0));
  final tensao = (fontes[0]['valor'] as num?)?.toDouble() ?? 0;
  final corrente = rTotal > 0 ? tensao / rTotal : null;
  final avisos = List<String>.from(v['avisos'] as List)..add('Simulacao DC simplificada (serie equivalente); nao substitui analise real de circuitos (paralelos, reativos, transitorios).');
  return {
    'ok': true,
    'tensao': tensao,
    'resistenciaTotal': rTotal,
    'corrente': corrente,
    'componentes': comps.length,
    'conexoes': v['conexoes'],
    'redes': v['redes'],
    'avisos': avisos,
    'honestidade': 'Apenas malha serie equivalente; circuitos com ramos paralelos exigem analise nodal completa (nao implementada).',
  };
}

String netlistCad(Map<String, dynamic>? doc) {
  if (doc == null) return '';
  final v = validarCircuitoCad(doc['circuito']);
  return (v['netlist'] as String?) ?? '';
}

// Mesh
const int SEGMENTOS_CAD = 24;


List<double> _posicaoCad(dynamic o) {
  if (o is Map && o['posicao'] is List && (o['posicao'] as List).length == 3) {
    final p = o['posicao'] as List;
    return [ (p[0] as num).toDouble(), (p[1] as num).toDouble(), (p[2] as num).toDouble() ];
  }
  return [0.0, 0.0, 0.0];
}

Map<String, dynamic> malhaCad(Map<String, dynamic>? doc, {int? segmentos}) {
  final d = doc ?? <String, dynamic>{};
  final seg = (segmentos ?? SEGMENTOS_CAD).clamp(6, 64);
  final vertices = <double>[];
  final indices = <int>[];
  final objetos = (d['objetos'] is List) ? d['objetos'] as List : <dynamic>[];

  void addVertice(double x, double y, double z) {
    vertices.add(x); vertices.add(y); vertices.add(z);
  }
  void addTri(int a, int b, int c) {
    indices.add(a); indices.add(b); indices.add(c);
  }

  for (final o in objetos) {
    if (o is! Map) continue;
    final tipo = (o['tipo'] ?? '').toString();
    final p = _posicaoCad(o);
    if (tipo == 'caixa') {
      final dims = (o['dimensoes'] is List) ? o['dimensoes'] as List : [1.0, 1.0, 1.0];
      final dx = (dims[0] as num).toDouble() / 2;
      final dy = (dims[1] as num).toDouble() / 2;
      final dz = (dims[2] as num).toDouble() / 2;
      final base = vertices.length ~/ 3;
      // 8 corners
      final corners = [
        [p[0]-dx, p[1]-dy, p[2]-dz],
        [p[0]+dx, p[1]-dy, p[2]-dz],
        [p[0]+dx, p[1]+dy, p[2]-dz],
        [p[0]-dx, p[1]+dy, p[2]-dz],
        [p[0]-dx, p[1]-dy, p[2]+dz],
        [p[0]+dx, p[1]-dy, p[2]+dz],
        [p[0]+dx, p[1]+dy, p[2]+dz],
        [p[0]-dx, p[1]+dy, p[2]+dz],
      ];
      for (final c in corners) {
        addVertice(c[0], c[1], c[2]);
      }
      // faces
      const faces = [
        [0,1,2,3],[4,5,6,7],[0,1,5,4],[2,3,7,6],[0,3,7,4],[1,2,6,5]
      ];
      for (final f in faces) {
        addTri(base+f[0], base+f[1], base+f[2]);
        addTri(base+f[0], base+f[2], base+f[3]);
      }
    } else if (tipo == 'esfera') {
      final r = (o['raio'] is num) ? (o['raio'] as num).toDouble() : 1.0;
      final base = vertices.length ~/ 3;
      // sphere with seg rings
      final rings = seg;
      final slices = seg;
      for (var i = 0; i <= rings; i++) {
        final phi = math.pi * i / rings;
        for (var j = 0; j <= slices; j++) {
          final theta = 2 * math.pi * j / slices;
          final x = p[0] + r * math.sin(phi) * math.cos(theta);
          final y = p[1] + r * math.cos(phi);
          final z = p[2] + r * math.sin(phi) * math.sin(theta);
          addVertice(x, y, z);
        }
      }
      for (var i = 0; i < rings; i++) {
        for (var j = 0; j < slices; j++) {
          final a = base + i * (slices + 1) + j;
          final b = base + (i + 1) * (slices + 1) + j;
          addTri(a, b, a + 1);
          addTri(b, b + 1, a + 1);
        }
      }
    } else if (tipo == 'cilindro' || tipo == 'cone') {
      final r = (o['raio'] is num) ? (o['raio'] as num).toDouble() : 1.0;
      final h = (o['altura'] is num) ? (o['altura'] as num).toDouble() : 1.0;
      final base = vertices.length ~/ 3;
      final slices = seg;
      final y0 = p[1];
      final y1 = p[1] + h;
      final rTop = tipo == 'cone' ? 0.0 : r;
      // bottom ring
      for (var j = 0; j < slices; j++) {
        final theta = 2 * math.pi * j / slices;
        addVertice(p[0] + r * math.cos(theta), y0, p[2] + r * math.sin(theta));
      }
      // top ring
      for (var j = 0; j < slices; j++) {
        final theta = 2 * math.pi * j / slices;
        addVertice(p[0] + rTop * math.cos(theta), y1, p[2] + rTop * math.sin(theta));
      }
      // bottom center
      final bc = vertices.length ~/ 3;
      addVertice(p[0], y0, p[2]);
      // top center
      final tc = vertices.length ~/ 3;
      addVertice(p[0], y1, p[2]);
      // sides
      for (var j = 0; j < slices; j++) {
        final jn = (j + 1) % slices;
        addTri(base + j, base + slices + jn, base + slices + j);
        addTri(base + j, base + jn, base + slices + jn);
      }
      // bottom cap
      for (var j = 0; j < slices; j++) {
        final jn = (j + 1) % slices;
        addTri(bc, base + jn, base + j);
      }
      // top cap
      if (tipo != 'cone') {
        for (var j = 0; j < slices; j++) {
          final jn = (j + 1) % slices;
          addTri(tc, base + slices + j, base + slices + jn);
        }
      } else {
        for (var j = 0; j < slices; j++) {
          addTri(tc, base + slices + j, base + j);
        }
      }
    } else {
      // plano
      final dims = (o['dimensoes'] is List && (o['dimensoes'] as List).length >= 2) ? o['dimensoes'] as List : [1.0, 1.0];
      final dx = (dims[0] as num).toDouble() / 2;
      final dz = (dims[1] as num).toDouble() / 2;
      final base = vertices.length ~/ 3;
      addVertice(p[0]-dx, p[1], p[2]-dz);
      addVertice(p[0]+dx, p[1], p[2]-dz);
      addVertice(p[0]+dx, p[1], p[2]+dz);
      addVertice(p[0]-dx, p[1], p[2]+dz);
      addTri(base, base+1, base+2);
      addTri(base, base+2, base+3);
    }
  }

  return {'vertices': vertices, 'indices': indices, 'triangulos': indices.length ~/ 3};
}



Map<String, dynamic> volumeAreaCad(Map<String, dynamic> m) {
  final verts = (m['vertices'] as List).cast<num>();
  final idx = (m['indices'] as List).cast<num>();
  double area = 0, vol = 0;
  for (var i = 0; i < idx.length; i += 3) {
    final a = idx[i].toInt() * 3, b = idx[i+1].toInt() * 3, c = idx[i+2].toInt() * 3;
    final ax = verts[a].toDouble(), ay = verts[a+1].toDouble(), az = verts[a+2].toDouble();
    final bx = verts[b].toDouble(), by = verts[b+1].toDouble(), bz = verts[b+2].toDouble();
    final cx = verts[c].toDouble(), cy = verts[c+1].toDouble(), cz = verts[c+2].toDouble();
    // area
    final ux = bx - ax, uy = by - ay, uz = bz - az;
    final vx = cx - ax, vy = cy - ay, vz = cz - az;
    final nx = uy * vz - uz * vy;
    final ny = uz * vx - ux * vz;
    final nz = ux * vy - uy * vx;
    area += math.sqrt(nx*nx + ny*ny + nz*nz) / 2;
    // volume (signed tetrahedron)
    vol += (ax * (by * cz - bz * cy) - ay * (bx * cz - bz * cx) + az * (bx * cy - by * cx)) / 6;
  }
  return {'volume': vol.abs(), 'area': area};
}

bool manifoldCad(Map<String, dynamic> m) {
  final idx = (m['indices'] as List).cast<num>();
  final edges = <String, int>{};
  for (var i = 0; i < idx.length; i += 3) {
    final a = idx[i].toInt(), b = idx[i+1].toInt(), c = idx[i+2].toInt();
    final es = [[a,b],[b,c],[c,a]];
    for (final e in es) {
      final key = e[0] < e[1] ? '${e[0]}|${e[1]}' : '${e[1]}|${e[0]}';
      edges[key] = (edges[key] ?? 0) + 1;
    }
  }
  return edges.values.every((v) => v == 2);
}

// Storage IO (injected)
List<Map<String, dynamic>> lerListaCad(CadStore? store) {
  final s = store;
  if (s == null) return <Map<String, dynamic>>[];
  final bruto = s.getItem(CHAVE_CAD);
  if (bruto == null) return <Map<String, dynamic>>[];
  dynamic parsed;
  try { parsed = jsonDecode(bruto); } catch (_) { return <Map<String, dynamic>>[]; }
  if (parsed is! List) return <Map<String, dynamic>>[];
  return parsed
      .where((a) => a is Map && a['nome'] is String && a['texto'] is String)
      .cast<Map<String, dynamic>>()
      .take(LIMITE_ARQUIVOS_CAD)
      .toList();
}

bool gravarListaCad(CadStore? store, List<Map<String, dynamic>> lista) {
  final s = store;
  if (s == null) return false;
  try {
    return s.setItem(CHAVE_CAD, jsonEncode(lista.take(LIMITE_ARQUIVOS_CAD).toList()));
  } catch (_) {
    return false;
  }
}

Map<String, dynamic> salvarCad(CadStore? store, dynamic nome, dynamic conteudo) {
  final texto = (conteudo is String) ? conteudo : serializarCad(conteudo is Map<String, dynamic> ? conteudo : (conteudo as Map).cast<String, dynamic>());
  final r = parseCad(texto);
  if (r['ok'] != true) return r;
  final lista = lerListaCad(store).where((a) => a['nome'] != slugCad(nome)).toList();
  final bytes = bytesDeCad(texto);
  if (bytes > LIMITE_BYTES_CAD) {
    return _erroCad('O arquivo tem ${bytes ~/ 1024} kB; o limite é ${LIMITE_BYTES_CAD ~/ 1024} kB.');
  }
  lista.insert(0, {'nome': slugCad(nome), 'texto': texto, 'bytes': bytes, 'criado': DateTime.now().millisecondsSinceEpoch, 'atualizado': DateTime.now().millisecondsSinceEpoch});
  if (!gravarListaCad(store, lista)) return _erroCad('Sem espaço no armazenamento local para este arquivo.');
  return {'ok': true, 'nome': slugCad(nome), 'bytes': bytes, 'doc': r['doc']};
}

List<Map<String, dynamic>> listarCad(CadStore? store) {
  return lerListaCad(store).map((a) => {
        'nome': a['nome'],
        'bytes': a['bytes'] ?? bytesDeCad(a['texto']),
        'criado': a['criado'] ?? 0,
        'atualizado': a['atualizado'] ?? a['criado'] ?? 0,
      }).toList()
    ..sort((a, b) => (b['atualizado'] as int).compareTo(a['atualizado'] as int));
}

Map<String, dynamic> lerCad(CadStore? store, dynamic nome) {
  final alvo = lerListaCad(store).firstWhere((a) => a['nome'] == slugCad(nome), orElse: () => <String, dynamic>{});
  if (alvo.isEmpty) return _erroCad('Arquivo "${limparCad(nome, 60)}" não encontrado.');
  return {'ok': true, 'nome': alvo['nome'], 'texto': alvo['texto'], 'bytes': alvo['bytes'] ?? bytesDeCad(alvo['texto'])};
}

Map<String, dynamic> apagarCad(CadStore? store, dynamic nome) {
  final alvo = slugCad(nome);
  final lista = lerListaCad(store);
  final sobrou = lista.where((a) => a['nome'] != alvo).toList();
  if (sobrou.length == lista.length) return _erroCad('Arquivo "$alvo" não encontrado.');
  if (!gravarListaCad(store, sobrou)) return _erroCad('Não foi possível apagar agora.');
  return {'ok': true, 'restantes': sobrou.length};
}

Map<String, dynamic> apagarTudoCad(CadStore? store) {
  if (!gravarListaCad(store, <Map<String, dynamic>>[])) return _erroCad('Não foi possível limpar os arquivos agora.');
  return {'ok': true};
}

Map<String, dynamic> espacoCad(CadStore? store) {
  final lista = lerListaCad(store);
  final bytes = lista.fold<int>(0, (s, a) => s + ((a['bytes'] as num?)?.toInt() ?? bytesDeCad(a['texto'])));
  return {
    'arquivos': lista.length,
    'bytes': bytes,
    'limiteBytes': LIMITE_BYTES_CAD,
    'limiteArquivos': LIMITE_ARQUIVOS_CAD,
    'percentual': (bytes / LIMITE_BYTES_CAD * 100).round().clamp(0, 100),
  };
}

Map<String, dynamic> exemploCad({String? nome}) {
  final doc = criarCad({'nome': nome ?? 'exemplo', 'unidades': 'mm'});
  doc['objetos'] = [
    {'tipo': 'caixa', 'nome': 'base', 'posicao': [0, 0, 0], 'dimensoes': [100, 60, 10], 'cor': '#22d3ee'},
    {'tipo': 'cilindro', 'nome': 'pino', 'posicao': [0, 0, 20], 'raio': 6, 'altura': 30, 'cor': '#60a5fa'},
    {'tipo': 'esfera', 'nome': 'ponta', 'posicao': [0, 0, 40], 'raio': 8, 'cor': '#34d399'},
  ];
  return doc;
}
