/// Base de conhecimento de programação — Dart puro.
library;

class ConceitoProgramacao {
  const ConceitoProgramacao({
    required this.id,
    required this.termo,
    required this.resumo,
    required this.detalhe,
    this.tags = const <String>[],
  });
  final String id;
  final String termo;
  final String resumo;
  final String detalhe;
  final List<String> tags;
  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'termo': termo,
        'resumo': resumo,
        'detalhe': detalhe,
        'tags': tags,
      };
}

const conceitosProgramacaoBase = <ConceitoProgramacao>[
  ConceitoProgramacao(id: 'variavel', termo: 'variavel', resumo: 'Nome que guarda um valor na memoria.', detalhe: 'Em JavaScript use let/const; em Python apenas atribua. Evite var global.', tags: <String>['basico', 'memoria']),
  ConceitoProgramacao(id: 'funcao', termo: 'funcao', resumo: 'Bloco reutilizavel de codigo.', detalhe: 'Recebe parametros, retorna valor. Funcoes puras facilitam teste.', tags: <String>['basico', 'reuso']),
  ConceitoProgramacao(id: 'loop', termo: 'laco (loop)', resumo: 'Repete um bloco enquanto a condicao for verdadeira.', detalhe: 'for, while, do-while. Cuidado com loop infinito.', tags: <String>['controle', 'repeticao']),
  ConceitoProgramacao(id: 'condicional', termo: 'condicional', resumo: 'Executa codigo conforme uma condicao.', detalhe: 'if/else, switch, operador ternario.', tags: <String>['controle']),
  ConceitoProgramacao(id: 'array', termo: 'array / lista', resumo: 'Colecao ordenada de valores.', detalhe: 'Acesso por indice; metodos map/filter/reduce (JS) ou list comprehensions (Python).', tags: <String>['estrutura', 'colecao']),
  ConceitoProgramacao(id: 'objeto', termo: 'objeto / dicionario', resumo: 'Colecao de pares chave-valor.', detalhe: 'Objeto em JS, dict em Python. Util para modelar entidades.', tags: <String>['estrutura', 'colecao']),
  ConceitoProgramacao(id: 'classe', termo: 'classe / POO', resumo: 'Molde para criar objetos com estado e comportamento.', detalhe: 'Encapsulamento, heranca, polimorfismo. Prefira composicao a heranca profunda.', tags: <String>['poo', 'design']),
  ConceitoProgramacao(id: 'async', termo: 'assincrono', resumo: 'Codigo que nao bloqueia a execucao.', detalhe: 'Promises/async-await (JS), asyncio (Python). Trate erros com try/catch.', tags: <String>['concorrencia']),
  ConceitoProgramacao(id: 'api', termo: 'API', resumo: 'Interface para comunicacao entre sistemas.', detalhe: 'REST, GraphQL. Use verbos HTTP e codigos de status corretos.', tags: <String>['rede', 'integracao']),
  ConceitoProgramacao(id: 'teste', termo: 'teste automatizado', resumo: 'Codigo que verifica outro codigo.', detalhe: 'Unitario, integracao, ponta a ponta. Teste o comportamento, nao a implementacao.', tags: <String>['qualidade']),
  ConceitoProgramacao(id: 'git', termo: 'Git / versionamento', resumo: 'Controle de versoes do codigo.', detalhe: 'Commit pequeno e descritivo; branch por funcionalidade.', tags: <String>['ferramenta']),
  ConceitoProgramacao(id: 'padrao', termo: 'padrao de projeto', resumo: 'Solucao reutilizavel para problema recorrente.', detalhe: 'Singleton, Factory, Observer, Strategy. Use quando o problema pedir, nao por habito.', tags: <String>['design']),
];

String _normalizarProgramacao(String t) {
  // remove acentos basicos
  var s = t.trim().toLowerCase();
  const acentos = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const sem = 'aaaaaeeeeiiiiooooouuuucn';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = acentos.indexOf(ch);
    if (i >= 0) {
      buf.write(sem[i]);
    } else {
      buf.write(ch);
    }
  }
  return buf.toString();
}

Map<String, Object?> buscarProgramacaoBase(Object? termo) {
  final t = _normalizarProgramacao(termo?.toString() ?? '');
  if (t.isEmpty) return <String, Object?>{'ok': false, 'erro': 'Informe o conceito a buscar.'};
  final achados = conceitosProgramacaoBase.where((c) {
    return _normalizarProgramacao(c.termo).contains(t) ||
        _normalizarProgramacao(c.id).contains(t) ||
        c.tags.any((tag) => _normalizarProgramacao(tag).contains(t)) ||
        _normalizarProgramacao(c.resumo).contains(t);
  }).toList();
  if (achados.isEmpty) {
    return <String, Object?>{
      'ok': false,
      'erro': 'Conceito nao encontrado na base. Tente: ${conceitosProgramacaoBase.map((c) => c.termo).join(', ')}.',
    };
  }
  return <String, Object?>{'ok': true, 'termo': termo, 'resultados': achados.map((c) => c.paraMapa()).toList(), 'total': achados.length};
}

Map<String, Object?> explicarProgramacaoBase(Object? termo) {
  final r = buscarProgramacaoBase(termo);
  if (r['ok'] != true) return r;
  final res = r['resultados'] as List;
  final c = res.first as Map<String, Object?>;
  return <String, Object?>{
    'ok': true,
    'id': c['id'],
    'termo': c['termo'],
    'resumo': c['resumo'],
    'detalhe': c['detalhe'],
    'tags': c['tags'],
    'promptSugerido': 'Explique o conceito de programacao "${c['termo']}" de forma didatica, com exemplo pratico em JavaScript e Python.',
  };
}

List<Map<String, Object?>> listarProgramacaoBase() {
  return conceitosProgramacaoBase.map((c) => <String, Object?>{'id': c.id, 'termo': c.termo, 'resumo': c.resumo}).toList();
}

List<ConceitoProgramacao> porTagProgramacaoBase(Object? tag) {
  final t = _normalizarProgramacao(tag?.toString() ?? '');
  return conceitosProgramacaoBase.where((c) => c.tags.any((g) => _normalizarProgramacao(g) == t)).toList();
}
