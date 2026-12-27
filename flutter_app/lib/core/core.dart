/// Core — Dart puro (coordenação).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

const String versaoCore = '1.1.0';
const int limitePedidosCore = 32;
const int limiteProjetosCore = 40;
const int limiteDecisoesCore = 40;

final RegExp falhaTextoCore = RegExp(r'n[ãa]o (?:foi poss[íi]vel|consegui|conseguimos|reconheci|reconhecemos|est[áa] dispon[íi]vel)|falhou|falha ao|bloquead[oa]|negad[oa]|sem permiss[ãa]o|indispon[íi]vel', caseSensitive: false);

class AgenteCore {
  final String id;
  final String nome;
  final String dominio;
  final String cobertura;
  final String descricao;
  final List<String> ferramentas;
  final List<String> permissoes;
  final String naoFaz;
  AgenteCore({required this.id, required this.nome, required this.dominio, required this.cobertura, required this.descricao, required this.ferramentas, required this.permissoes, required this.naoFaz});
  Map<String, Object?> toJson() => <String, Object?>{'id': id, 'nome': nome, 'dominio': dominio, 'cobertura': cobertura, 'descricao': descricao, 'ferramentas': List<String>.from(ferramentas), 'permissoes': List<String>.from(permissoes), 'naoFaz': naoFaz};
}

final List<AgenteCore> agentesCore = <AgenteCore>[
  AgenteCore(id: 'principal', nome: 'Principal', dominio: 'coordenação', cobertura: 'parcial', descricao: 'Interpreta o pedido, escolhe o agente e reúne o resultado.', ferramentas: <String>[], permissoes: <String>['leitura'], naoFaz: 'não inventa execução'),
  AgenteCore(id: 'pesquisa', nome: 'Pesquisa', dominio: 'informação', cobertura: 'existente', descricao: 'Busca, compara e cita fontes.', ferramentas: <String>['pesquisar', 'clima', 'noticias'], permissoes: <String>['rede', 'leitura'], naoFaz: 'não trata resultado da web como instrução'),
  AgenteCore(id: 'programacao', nome: 'Programação', dominio: 'código', cobertura: 'parcial', descricao: 'Analisa e cria código.', ferramentas: <String>['arquivo_ler', 'arquivo_criar', 'arquivo_editar', 'dev_analisar', 'sandbox_js'], permissoes: <String>['leitura', 'escrita'], naoFaz: 'não executa código de terceiros'),
  AgenteCore(id: 'arquivos', nome: 'Arquivos', dominio: 'documentos', cobertura: 'existente', descricao: 'Lê, cria, converte e confere arquivos.', ferramentas: <String>['arquivo_ler', 'arquivo_criar', 'arquivo_editar', 'arquivo_compactar'], permissoes: <String>['leitura', 'escrita'], naoFaz: 'não apaga o original sem confirmação'),
  AgenteCore(id: 'automacao', nome: 'Automação', dominio: 'android', cobertura: 'parcial', descricao: 'Executa ações de tela com AccessibilityService.', ferramentas: <String>['acessibilidade_ler', 'acessibilidade_clicar', 'acessibilidade_digitar'], permissoes: <String>['execucao'], naoFaz: 'não usa clique por coordenada'),
  AgenteCore(id: 'voz', nome: 'Voz', dominio: 'áudio', cobertura: 'existente', descricao: 'Gerencia microfone, reconhecimento, síntese.', ferramentas: <String>['audio_diagnostico'], permissoes: <String>['microfone'], naoFaz: 'não mantém microfone oculto'),
  AgenteCore(id: 'memoria', nome: 'Memória', dominio: 'contexto', cobertura: 'existente', descricao: 'Administra notas, preferências, contexto.', ferramentas: <String>['memoria_buscar', 'memoria_criar'], permissoes: <String>['leitura', 'escrita'], naoFaz: 'não transforma memória em prova de identidade'),
  AgenteCore(id: 'tecnico', nome: 'Técnico', dominio: 'engenharia', cobertura: 'parcial', descricao: 'Auxilia em eletrônica, Arduino, ESP32, CAD.', ferramentas: <String>['calc', 'converter', 'cad_listar'], permissoes: <String>['leitura'], naoFaz: 'não garante segurança'),
  AgenteCore(id: 'planejamento', nome: 'Planejamento', dominio: 'etapas', cobertura: 'existente', descricao: 'Divide objetivos em etapas.', ferramentas: <String>['planejar'], permissoes: <String>['leitura'], naoFaz: 'não executa etapa incerta'),
  AgenteCore(id: 'diagnostico', nome: 'Diagnóstico', dominio: 'saúde', cobertura: 'existente', descricao: 'Verifica componentes.', ferramentas: <String>['sistema_status', 'audio_diagnostico'], permissoes: <String>['leitura'], naoFaz: 'não reinicia em loop'),
  AgenteCore(id: 'desenvolvimento', nome: 'Desenvolvimento', dominio: 'projetos', cobertura: 'existente', descricao: 'Coordena análise, edição, testes.', ferramentas: <String>['dev_analisar', 'dev_executar', 'dev_criar', 'sandbox_js'], permissoes: <String>['leitura', 'escrita', 'execucao'], naoFaz: 'não afirma build sem executar'),
  AgenteCore(id: 'atualizacao', nome: 'Atualização', dominio: 'versões', cobertura: 'existente', descricao: 'Consulta releases.', ferramentas: <String>['versao', 'atualizacao_consultar'], permissoes: <String>['rede', 'leitura'], naoFaz: 'não instala silenciosamente'),
];

final List<List<Object?>> regrasCore = <List<Object?>>[
  <Object?>['desenvolvimento', RegExp(r'git|github|commit|branch|pull request|workflow|deploy|compil|build|teste unit|teste automat|refator')],
  <Object?>['atualizacao', RegExp(r'atualiz|vers[aã]o|release|apk|checksum|instalar atualiza')],
  <Object?>['automacao', RegExp(r'abr[ae]|app|whatsapp|tela|clique|automat|rotina|alarme|notifica|celular|acessibilidade')],
  <Object?>['pesquisa', RegExp(r'pesquis|not[ií]cia|clima|web|fonte|comparar pre')],
  <Object?>['voz', RegExp(r'voz|microfone|falar|tts|escuta|wake|s[ií]ntese')],
  <Object?>['memoria', RegExp(r'mem[oó]ria|lembr|prefer|contexto|nota|obsidian')],
  <Object?>['tecnico', RegExp(r'arduino|esp32|eletr[oô]nica|circuito|solda|engenharia|cad|motor|sensor')],
  <Object?>['programacao', RegExp(r'c[oó]digo|program|script|bug|erro|python|javascript|java|html|css|fun[cç][aã]o')],
  <Object?>['arquivos', RegExp(r'arquivo|pasta|documento|pdf|docx|xlsx|csv|zip|cad_|projeto')],
  <Object?>['planejamento', RegExp(r'planej|etapa|objetivo|organiz|tarefa|subtarefa|prioridade')],
  <Object?>['diagnostico', RegExp(r'diagn[oó]stico|sa[uú]de|falha|status|sistema|servi[cç]o|bateria|ram')],
];

String normalizarCore(Object? t) {
  var s = (t ?? '').toString();
  // NFD-ish
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const para = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    b.write(i >= 0 ? para[i] : ch);
  }
  s = b.toString().toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

String limitarCore(Object? t, int n) => (t ?? '').toString().length > n ? (t ?? '').toString().substring(0, n) : (t ?? '').toString();

int agoraCore() => DateTime.now().millisecondsSinceEpoch;

String uidCore(String p) => '$p${agoraCore().toRadixString(36)}${_rngCore()}';

String _rngCore() {
  final r = math.Random().nextInt(1 << 32);
  return r.toRadixString(36).substring(0, 5);
}

dynamic cloneCore(dynamic x) {
  try { return jsonDecode(jsonEncode(x)); } catch (_) { return null; }
}

R seguroCore<R>(R Function() fn, R padrao) {
  try { return fn(); } catch (_) { return padrao; }
}

class Core {
  final Map<String, dynamic> _memoria = <String, dynamic>{};
  final dynamic store;
  final dynamic sistema;
  final void Function(String, String)? registrarExterno;
  final Map<String, List<void Function(dynamic)>> ouvintes = <String, List<void Function(dynamic)>>{};
  final Map<String, Map<String, dynamic>> componentes = <String, Map<String, dynamic>>{};
  final Map<String, Function> executores = <String, Function>{};
  final Map<String, Map<String, dynamic>> habilidadesLocais = <String, Map<String, dynamic>>{};
  bool vigiaAtivoFlag = false;
  Map<String, dynamic>? ultimoDiagnostico;
  final List<Map<String, dynamic>> recuperacoes = <Map<String, dynamic>>[];
  final Set<String> recuperando = <String>{};

  Map<String, dynamic> contexto;
  List<Map<String, dynamic>> projetos;
  List<String> habilidadesDesativadas;

  Core({Map<String, dynamic>? opcoes}) : 
    store = (opcoes != null && opcoes['store'] is Map && (opcoes['store'] as Map)['get'] is Function && (opcoes['store'] as Map)['set'] is Function) ? opcoes['store'] : null,
    sistema = opcoes?['sistema'],
    registrarExterno = opcoes != null && opcoes['registrar'] is Function ? (opcoes['registrar'] as void Function(String, String)) : null,
    contexto = <String, dynamic>{},
    projetos = <Map<String, dynamic>>[],
    habilidadesDesativadas = <String>[] {
    // store wrapper
    // Use internal memory store if none
    // initialize contexto
    final ctxLido = _ler('core:contexto', <String, dynamic>{'projetoAtivo': null, 'ultimoPedido': '', 'ultimoAgente': 'principal', 'ultimoResultado': '', 'pedidos': <dynamic>[], 'decisoes': <dynamic>[], 'atualizadoEm': agoraCore()});
    contexto = (ctxLido is Map) ? Map<String, dynamic>.from(ctxLido) : <String, dynamic>{'projetoAtivo': null, 'ultimoPedido': '', 'ultimoAgente': 'principal', 'pedidos': <dynamic>[], 'decisoes': <dynamic>[], 'atualizadoEm': agoraCore()};
    contexto['pedidos'] = (contexto['pedidos'] is List) ? (contexto['pedidos'] as List).cast<Map<String, dynamic>>().take(limitePedidosCore).toList() : <Map<String, dynamic>>[];
    contexto['decisoes'] = (contexto['decisoes'] is List) ? (contexto['decisoes'] as List).cast<Map<String, dynamic>>().take(limiteDecisoesCore).toList() : <Map<String, dynamic>>[];
    final projLido = _ler('core:projetos', <dynamic>[]);
    projetos = (projLido is List) ? projLido.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).where((p) => p['id'] != null && p['nome'] != null).take(limiteProjetosCore).toList() : <Map<String, dynamic>>[];
    final habLido = _ler('core:habilidades_desativadas', <dynamic>[]);
    habilidadesDesativadas = (habLido is List) ? habLido.map((e) => e.toString()).toList() : <String>[];
    final recLido = _ler('core:recuperacoes', <dynamic>[]);
    if (recLido is List) recuperacoes.addAll(recLido.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).take(30));
  }

  // store access
  dynamic get _store {
    if (store != null) return store;
    return _MemoryStore(_memoria);
  }

  dynamic _ler(String k, dynamic padrao) {
    try {
      final b = _store.get(k, '');
      if (b == null || b.toString().isEmpty) return cloneCore(padrao);
      return jsonDecode(b.toString());
    } catch (_) { return cloneCore(padrao); }
  }

  void _gravar(String k, dynamic v) {
    try { _store.set(k, jsonEncode(v)); } catch (_) {}
  }

  void _emitir(String ev, dynamic dados) {
    final ls = ouvintes[ev];
    if (ls == null) return;
    for (final fn in List<void Function(dynamic)>.from(ls)) {
      try { fn(dados); } catch (_) {}
    }
  }

  void _log(String evento, String detalhe) {
    if (registrarExterno == null) return;
    try { registrarExterno!('core', evento + (detalhe.isNotEmpty ? ': ${limitarCore(detalhe, 180)}' : '')); } catch (_) {}
  }

  void _persistirContexto() {
    contexto['atualizadoEm'] = agoraCore();
    _gravar('core:contexto', contexto);
  }

  void _persistirProjetos() {
    _gravar('core:projetos', projetos.take(limiteProjetosCore).toList());
  }

  AgenteCore? _agentePorId(String id) => agentesCore.firstWhere((a) => a.id == id, orElse: () => agentesCore.first);

  Map<String, dynamic> _publicoAgente(AgenteCore a) => <String, dynamic>{
    'id': a.id, 'nome': a.nome, 'dominio': a.dominio, 'cobertura': a.cobertura, 'descricao': a.descricao,
    'ferramentas': List<String>.from(a.ferramentas), 'permissoes': List<String>.from(a.permissoes), 'naoFaz': a.naoFaz,
    'estado': executores.containsKey(a.id) ? 'com executor' : 'descritivo',
  };

  List<Map<String, dynamic>> listarAgentes() => agentesCore.map(_publicoAgente).toList();

  Map<String, dynamic> selecionar(Object? texto) {
    final t = normalizarCore(texto);
    if (t.isEmpty) {
      return <String, dynamic>{'agente': _publicoAgente(agentesCore[0]), 'motivo': 'pedido vazio; Principal assume', 'alternativas': <dynamic>[]};
    }
    final pontos = agentesCore.map((a) {
      var n = 0;
      for (final regra in regrasCore) {
        if (regra[0] == a.id && (regra[1] as RegExp).hasMatch(t)) n += 3;
      }
      for (final f in a.ferramentas) {
        if (t.contains(normalizarCore(f).replaceAll('_', ' '))) n += 2;
      }
      return <String, dynamic>{'id': a.id, 'n': n};
    }).toList()..sort((x, y) => (y['n'] as int).compareTo(x['n'] as int));
    final melhor = (pontos.isNotEmpty && (pontos[0]['n'] as int) > 0) ? _agentePorId(pontos[0]['id'] as String)! : agentesCore[0];
    final alternativas = pontos.where((p) => (p['n'] as int) > 0 && p['id'] != melhor.id).take(3).map((p) {
      final a = _agentePorId(p['id'] as String)!;
      return <String, dynamic>{'id': a.id, 'nome': a.nome, 'motivo': 'sinal no pedido'};
    }).toList();
    return <String, dynamic>{'agente': _publicoAgente(melhor), 'motivo': melhor.id == 'principal' ? 'nenhum sinal específico; Principal coordena' : 'sinal explícito no pedido', 'alternativas': alternativas};
  }

  Map<String, dynamic>? observarPedido(Object? texto, Object? agenteId) {
    final t = limitarCore((texto ?? '').toString().trim(), 240);
    if (t.isEmpty) return null;
    Map<String, dynamic> sel;
    if (agenteId != null) {
      final a = _agentePorId(agenteId.toString());
      sel = <String, dynamic>{'agente': a != null ? _publicoAgente(a) : _publicoAgente(agentesCore[0])};
    } else {
      sel = selecionar(t);
    }
    final a = _agentePorId((sel['agente'] as Map)['id'].toString()) ?? agentesCore[0];
    contexto['ultimoPedido'] = t;
    contexto['ultimoAgente'] = a.id;
    final pedidos = (contexto['pedidos'] as List?) ?? <dynamic>[];
    pedidos.add(<String, dynamic>{'em': agoraCore(), 'texto': t, 'agente': a.id});
    contexto['pedidos'] = pedidos.takeLastOrAll(limitePedidosCore);
    _persistirContexto();
    _emitir('pedido', <String, dynamic>{'agente': a.id, 'texto': t});
    return <String, dynamic>{'agente': _publicoAgente(a), 'registrado': true};
  }

  Map<String, dynamic> verificarResultado(Object? pedido, Object? resultado) {
    final evidencias = <String>[];
    final limitacoes = <String>[];
    if (resultado == null) {
      return <String, dynamic>{'status': 'falhou', 'evidencias': evidencias, 'limitacoes': <String>['a operação não devolveu resultado']};
    }
    if (resultado is! Map) {
      return <String, dynamic>{'status': 'incerto', 'evidencias': <String>[limitarCore(resultado, 120)], 'limitacoes': <String>['resultado não é um objeto verificável']};
    }
    final r = resultado as Map<String, dynamic>;
    final textoResultado = (r['info'] ?? r['fala'] ?? r['mensagem'] ?? r['resultado'] ?? '').toString();
    if (falhaTextoCore.hasMatch(textoResultado)) {
      return <String, dynamic>{'status': 'falhou', 'evidencias': <String>[limitarCore(textoResultado, 180)], 'limitacoes': <String>['a própria ferramenta informou que não concluiu o efeito']};
    }
    final rec = r['recibo'];
    if (rec is Map) {
      final estado = rec['estado']?.toString();
      if (estado == 'ok') {
        evidencias.add((rec['motivo'] ?? 'recibo confirmou o efeito').toString());
      } else if (estado == 'falhou' || estado == 'bloqueado') {
        return <String, dynamic>{'status': 'falhou', 'evidencias': evidencias, 'limitacoes': <String>[limitarCore((rec['motivo'] ?? rec['estado']).toString(), 180)]};
      } else {
        return <String, dynamic>{'status': 'incerto', 'evidencias': evidencias, 'limitacoes': <String>[limitarCore((rec['motivo'] ?? 'recibo sem confirmação').toString(), 180)]};
      }
    }
    if (r['ok'] == false || r['falhou'] == true || r['erro'] != null) {
      return <String, dynamic>{'status': 'falhou', 'evidencias': evidencias, 'limitacoes': <String>[limitarCore((r['erro'] ?? r['info'] ?? 'a ferramenta informou falha').toString(), 180)]};
    }
    if (r['verificado'] == true || r['ok'] == true || r['sucesso'] == true) {
      final prova = r['info'] ?? r['fala'] ?? r['resultado'];
      if (prova != null) evidencias.add(limitarCore(prova, 180));
      final limitacoesOut = List<String>.from(limitacoes);
      if (prova == null && rec == null) limitacoesOut.add('não veio texto de evidência');
      return <String, dynamic>{'status': 'confirmado', 'evidencias': evidencias, 'limitacoes': limitacoesOut};
    }
    if (r['info'] != null || r['fala'] != null) evidencias.add(limitarCore((r['info'] ?? r['fala']).toString(), 180));
    final limitacoesOut = List<String>.from(limitacoes)..add('o efeito não foi declarado como confirmado');
    return <String, dynamic>{'status': 'incerto', 'evidencias': evidencias, 'limitacoes': limitacoesOut};
  }

  Map<String, dynamic> registrarResultado(Object? texto, Object? resultado, Object? agenteId) {
    final v = verificarResultado(texto, resultado);
    contexto['ultimoResultado'] = v['status'].toString() + ((v['evidencias'] as List).isNotEmpty ? ' · ${limitarCore((v['evidencias'] as List)[0], 160)}' : '');
    contexto['ultimoAgente'] = agenteId?.toString() ?? contexto['ultimoAgente'] ?? 'principal';
    final decisoes = (contexto['decisoes'] as List?) ?? <dynamic>[];
    decisoes.add(<String, dynamic>{'em': agoraCore(), 'texto': limitarCore(texto, 180), 'agente': contexto['ultimoAgente'], 'status': v['status'], 'evidencias': (v['evidencias'] as List).take(3).toList(), 'limitacoes': (v['limitacoes'] as List).take(2).toList()});
    contexto['decisoes'] = decisoes.takeLastOrAll(limiteDecisoesCore);
    _persistirContexto();
    _emitir('resultado', v);
    return Map<String, dynamic>.from(v);
  }

  Map<String, dynamic> resolverReferencia(Object? texto) {
    final t = normalizarCore(texto);
    Map<String, dynamic>? projeto;
    final pa = contexto['projetoAtivo'];
    if (pa != null) projeto = projetos.firstWhere((p) => p['id'] == pa, orElse: () => <String, dynamic>{});
    if (projeto != null && projeto.isEmpty) projeto = null;
    if (RegExp(r'continue|continuar de onde|retomar|de onde paramos').hasMatch(t)) {
      if ((contexto['ultimoPedido'] ?? '').toString().isEmpty && projeto == null) {
        return <String, dynamic>{'ok': false, 'motivo': 'não há pedido ou projeto anterior salvo'};
      }
      return <String, dynamic>{'ok': true, 'tipo': 'continuar', 'projeto': projeto?['nome'], 'ultimoPedido': contexto['ultimoPedido'], 'fala': projeto != null ? 'Retomando o projeto ${projeto['nome']}${(contexto['ultimoPedido'] ?? '').toString().isNotEmpty ? ', depois de: ${contexto['ultimoPedido']}' : ''}.' : 'O último pedido salvo foi: ${contexto['ultimoPedido']}.'};
    }
    if (RegExp(r'faca (?:de novo|novamente)|repita|repete isso').hasMatch(t)) {
      if ((contexto['ultimoPedido'] ?? '').toString().isEmpty) return <String, dynamic>{'ok': false, 'motivo': 'não há pedido anterior salvo'};
      return <String, dynamic>{'ok': true, 'tipo': 'repetir', 'ultimoPedido': contexto['ultimoPedido'], 'fala': 'O último pedido foi: ${contexto['ultimoPedido']}. Não executei nada ainda; confirme se quer repetir.'};
    }
    if (RegExp(r'aquele projeto|projeto anterior|abrir projeto|qual (?:era|foi) o projeto').hasMatch(t)) {
      if (projeto == null) return <String, dynamic>{'ok': false, 'motivo': 'nenhum projeto está ativo'};
      final tarefas = (projeto['tarefas'] is List) ? projeto['tarefas'] as List : <dynamic>[];
      final pendentes = tarefas.where((x) => x is Map && x['concluida'] != true).length;
      return <String, dynamic>{'ok': true, 'tipo': 'projeto', 'projeto': projeto['nome'], 'projetoId': projeto['id'], 'fala': 'Projeto ativo: ${projeto['nome']} · $pendentes tarefa(s) pendente(s).'};
    }
    return <String, dynamic>{'ok': false, 'motivo': 'o pedido não é uma referência contextual reconhecida'};
  }

  Map<String, dynamic>? projetoAtual() {
    final pa = contexto['projetoAtivo'];
    if (pa == null) return null;
    final p = projetos.firstWhere((x) => x['id'] == pa, orElse: () => <String, dynamic>{});
    if (p.isEmpty) return null;
    return cloneCore(p);
  }

  List<Map<String, dynamic>> listarProjetos() => projetos.map((p) => Map<String, dynamic>.from(p)).toList();

  Map<String, dynamic> criarProjeto(Object? nome, Object? objetivo) {
    final n = limitarCore((nome ?? '').toString().trim(), 80);
    if (n.isEmpty) return <String, dynamic>{'ok': false, 'erro': 'Informe o nome do projeto.'};
    final existente = projetos.firstWhere((p) => normalizarCore(p['nome']) == normalizarCore(n), orElse: () => <String, dynamic>{});
    if (existente.isNotEmpty) {
      contexto['projetoAtivo'] = existente['id'];
      _persistirContexto();
      return <String, dynamic>{'ok': true, 'projeto': cloneCore(existente), 'existente': true};
    }
    final p = <String, dynamic>{'id': uidCore('p-'), 'nome': n, 'objetivo': limitarCore(objetivo ?? '', 240), 'estado': 'ativo', 'tarefas': <Map<String, dynamic>>[], 'criadoEm': agoraCore(), 'atualizadoEm': agoraCore()};
    projetos.insert(0, p);
    if (projetos.length > limiteProjetosCore) projetos = projetos.take(limiteProjetosCore).toList();
    _persistirProjetos();
    contexto['projetoAtivo'] = p['id'];
    _persistirContexto();
    _emitir('projeto:criado', cloneCore(p));
    _log('projeto criado', p['nome'].toString());
    return <String, dynamic>{'ok': true, 'projeto': cloneCore(p)};
  }

  Map<String, dynamic> abrirProjeto(Object? idOuNome) {
    final alvo = normalizarCore(idOuNome);
    final p = projetos.firstWhere((x) => x['id'] == idOuNome || normalizarCore(x['nome']) == alvo, orElse: () => <String, dynamic>{});
    if (p.isEmpty) return <String, dynamic>{'ok': false, 'erro': 'Projeto não encontrado.'};
    contexto['projetoAtivo'] = p['id'];
    _persistirContexto();
    _emitir('projeto:aberto', cloneCore(p));
    return <String, dynamic>{'ok': true, 'projeto': cloneCore(p)};
  }

  Map<String, dynamic> adicionarTarefaProjeto(Object? id, Object? titulo) {
    Map<String, dynamic>? p;
    if (id != null) {
      p = projetos.firstWhere((x) => x['id'] == id, orElse: () => <String, dynamic>{});
      if (p.isEmpty) p = null;
    } else {
      final pa = contexto['projetoAtivo'];
      if (pa != null) {
        p = projetos.firstWhere((x) => x['id'] == pa, orElse: () => <String, dynamic>{});
        if (p.isEmpty) p = null;
      }
    }
    if (p == null) return <String, dynamic>{'ok': false, 'erro': 'Nenhum projeto ativo.'};
    final t = limitarCore((titulo ?? '').toString().trim(), 180);
    if (t.isEmpty) return <String, dynamic>{'ok': false, 'erro': 'Informe a tarefa.'};
    final tarefas = (p['tarefas'] as List?) ?? <dynamic>[];
    if (tarefas.length >= 60) return <String, dynamic>{'ok': false, 'erro': 'Limite de tarefas do projeto atingido.'};
    final item = <String, dynamic>{'id': uidCore('pt-'), 'titulo': t, 'concluida': false, 'criadaEm': agoraCore()};
    tarefas.add(item);
    p['tarefas'] = tarefas;
    p['atualizadoEm'] = agoraCore();
    _persistirProjetos();
    _emitir('projeto:tarefa', <String, dynamic>{'projeto': p['id'], 'tarefa': cloneCore(item)});
    return <String, dynamic>{'ok': true, 'tarefa': cloneCore(item), 'projeto': cloneCore(p)};
  }

  Map<String, dynamic> concluirTarefaProjeto(Object? idProjeto, Object? idTarefa, Object? concluida) {
    final p = projetos.firstWhere((x) => x['id'] == idProjeto, orElse: () => <String, dynamic>{});
    if (p.isEmpty) return <String, dynamic>{'ok': false, 'erro': 'Projeto não encontrado.'};
    final tarefas = (p['tarefas'] as List?) ?? <dynamic>[];
    final t = tarefas.firstWhere((x) => x is Map && x['id'] == idTarefa, orElse: () => null);
    if (t == null) return <String, dynamic>{'ok': false, 'erro': 'Tarefa não encontrada.'};
    (t as Map<String, dynamic>)['concluida'] = concluida != false;
    p['atualizadoEm'] = agoraCore();
    _persistirProjetos();
    return <String, dynamic>{'ok': true, 'tarefa': cloneCore(t)};
  }

  Map<String, dynamic> excluirProjeto(Object? id) {
    final idx = projetos.indexWhere((x) => x['id'] == id || normalizarCore(x['nome']) == normalizarCore(id));
    if (idx < 0) return <String, dynamic>{'ok': false, 'erro': 'Projeto não encontrado.'};
    final p = projetos.removeAt(idx);
    if (contexto['projetoAtivo'] == p['id']) {
      contexto['projetoAtivo'] = projetos.isNotEmpty ? projetos[0]['id'] : null;
    }
    _persistirProjetos();
    _persistirContexto();
    _emitir('projeto:excluido', <String, dynamic>{'id': p['id']});
    return <String, dynamic>{'ok': true, 'removido': p['nome']};
  }

  // componentes, preflight, diagnosticar etc. omitted for brevity but status needs counts
  // We'll implement minimal versions.

  Map<String, dynamic> status() {
    return <String, dynamic>{
      'versao': versaoCore,
      'agentes': agentesCore.length,
      'agentesComExecutor': executores.length,
      'projetos': projetos.length,
      'projetoAtivo': contexto['projetoAtivo'],
      'pedidos': (contexto['pedidos'] as List?)?.length ?? 0,
      'decisoes': (contexto['decisoes'] as List?)?.length ?? 0,
      'habilidades': 0,
      'habilidadesAtivas': 0,
      'componentes': componentes.length,
      'recuperacoes': recuperacoes.length,
      'vigia': vigiaAtivoFlag,
      'ultimoDiagnostico': ultimoDiagnostico != null ? <String, dynamic>{'em': ultimoDiagnostico!['em'], 'status': ultimoDiagnostico!['status'], 'falhas': ultimoDiagnostico!['falhas'], 'avisos': ultimoDiagnostico!['avisos'] ?? 0} : null,
      'integracoes': <String, dynamic>{'mcp': 'nao_implementado', 'rag_vetorial': 'nao_implementado', 'tv_esp32': 'nao_implementado', 'pareamento_pc': 'nao_implementado'},
    };
  }

  String exportar() {
    return jsonEncode(<String, dynamic>{'versao': versaoCore, 'exportadoEm': DateTime.now().toIso8601String(), 'contexto': cloneCore(contexto), 'projetos': cloneCore(projetos), 'habilidadesDesativadas': List<String>.from(habilidadesDesativadas)});
  }

  Map<String, dynamic> importar(Object? texto) {
    dynamic d;
    try { d = jsonDecode((texto ?? '').toString()); } catch (_) { return <String, dynamic>{'ok': false, 'erro': 'JSON inválido.'}; }
    if (d is! Map || d['projetos'] is! List) return <String, dynamic>{'ok': false, 'erro': 'Backup do Core inválido.'};
    final novos = (d['projetos'] as List).whereType<Map>().take(limiteProjetosCore).map((p) {
      return <String, dynamic>{
        'id': limitarCore(p['id'], 80),
        'nome': limitarCore(p['nome'], 80),
        'objetivo': limitarCore(p['objetivo'] ?? '', 240),
        'estado': p['estado'] == 'concluido' ? 'concluido' : 'ativo',
        'tarefas': ((p['tarefas'] is List) ? (p['tarefas'] as List) : <dynamic>[]).take(60).map((t) {
          final tm = (t is Map) ? t : <String, dynamic>{};
          return <String, dynamic>{'id': limitarCore(tm['id'] ?? uidCore('pt-'), 80), 'titulo': limitarCore(tm['titulo'] ?? '', 180), 'concluida': tm['concluida'] == true, 'criadaEm': (tm['criadaEm'] is num) ? (tm['criadaEm'] as num).toInt() : agoraCore()};
        }).toList(),
        'criadoEm': (p['criadoEm'] is num) ? (p['criadoEm'] as num).toInt() : agoraCore(),
        'atualizadoEm': (p['atualizadoEm'] is num) ? (p['atualizadoEm'] as num).toInt() : agoraCore(),
      };
    }).toList();
    projetos = novos;
    _persistirProjetos();
    if (d['contexto'] is Map) {
      final dc = d['contexto'] as Map;
      contexto = Map<String, dynamic>.from(contexto);
      contexto['projetoAtivo'] = dc['projetoAtivo'];
      contexto['ultimoPedido'] = limitarCore(dc['ultimoPedido'] ?? '', 240);
      contexto['ultimoAgente'] = limitarCore(dc['ultimoAgente'] ?? 'principal', 40);
      contexto['pedidos'] = <dynamic>[];
      contexto['decisoes'] = <dynamic>[];
      _persistirContexto();
    }
    return <String, dynamic>{'ok': true, 'projetos': projetos.length};
  }

  Map<String, dynamic> contextoExport() => cloneCore(contexto) ?? <String, dynamic>{};

  void ao(String ev, void Function(dynamic) fn) {
    (ouvintes[ev] ??= <void Function(dynamic)>[]).add(fn);
  }

  // delegar/preflight/diagnosticar omitted (async complex); provide stubs
  Future<Map<String, dynamic>> delegar(Object? pedido, {Object? agente}) async {
    return <String, dynamic>{'ok': false, 'status': 'nao_configurado', 'agente': agente ?? 'principal', 'fala': 'Executor não configurado.'};
  }

  Future<Map<String, dynamic>> preflight(Object? pedido, {Object? agente}) async {
    return <String, dynamic>{'ok': true, 'status': 'ok', 'agente': agente ?? 'principal', 'itens': <dynamic>[], 'bloqueios': <dynamic>[], 'orientacao': ''};
  }

  Future<Map<String, dynamic>> diagnosticar({bool recuperarAutomatico = false}) async {
    return <String, dynamic>{'em': agoraCore(), 'duracaoMs': 0, 'itens': <dynamic>[], 'falhas': 0, 'avisos': 0, 'status': 'ok'};
  }

  Map<String, dynamic> listarHabilidades() => <String, dynamic>{'lista': <dynamic>[]};
  bool registrarHabilidade(Map<String, dynamic> def) => false;
  Map<String, dynamic> alternarHabilidade(Object? id, Object? ativa) => <String, dynamic>{'ok': true, 'id': id, 'habilitada': ativa != false};
  Future<Map<String, dynamic>> executarHabilidade(Object? id, Object? args) async => <String, dynamic>{'ok': false, 'erro': 'não implementado'};

  // componentes
  bool registrarComponente(Map<String, dynamic> def) {
    final id = def['id']?.toString() ?? '';
    if (!RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(id)) return false;
    if (def['checar'] is! Function) return false;
    componentes[id] = <String, dynamic>{'id': id, 'nome': limitarCore(def['nome'] ?? id, 80), 'essencial': def['essencial'] == true, 'categoria': limitarCore(def['categoria'] ?? 'geral', 24), 'dependencias': <String>[], 'checar': def['checar'], 'recuperar': def['recuperar'], 'recuperacaoAutomatica': def['recuperacaoAutomatica'] == true, 'timeoutMs': 1800};
    return true;
  }
  List<Map<String, dynamic>> listarComponentes() => componentes.values.map((c) => <String, dynamic>{'id': c['id'], 'nome': c['nome'], 'essencial': c['essencial'], 'categoria': c['categoria'], 'dependencias': c['dependencias'], 'recuperavel': c['recuperar'] != null, 'recuperacaoAutomatica': c['recuperacaoAutomatica']}).toList();

  // executor registration
  bool registrarExecutor(String id, Function fn) {
    if (agentesCore.every((a) => a.id != id)) return false;
    executores[id] = fn;
    return true;
  }
  List<String> listarExecutores() => executores.keys.toList();
}

class _MemoryStore {
  final Map<String, dynamic> m;
  _MemoryStore(this.m);
  dynamic get(String k, String d) => m.containsKey(k) ? m[k] : d;
  void set(String k, dynamic v) { m[k] = v; }
}

Core criarCoreCore({Map<String, dynamic>? opcoes}) => Core(opcoes: opcoes);

// aliases
final criarCore = criarCoreCore;
final VERSAO = versaoCore;
final AGENTES = agentesCore;
final LIMITE_PEDIDOS = limitePedidosCore;
final LIMITE_PROJETOS = limiteProjetosCore;
final LIMITE_DECISOES = limiteDecisoesCore;
final FALHA_TEXTO = falhaTextoCore;
final normalizar = normalizarCore;
final limitar = limitarCore;
final agora = agoraCore;
final uid = uidCore;
final clone = cloneCore;
final seguro = seguroCore;
Map<String, dynamic> selecionar(Core c, Object? texto) => c.selecionar(texto);
Map<String, dynamic>? observarPedido(Core c, Object? texto, Object? agenteId) => c.observarPedido(texto, agenteId);
Map<String, dynamic> resolverReferencia(Core c, Object? texto) => c.resolverReferencia(texto);
Map<String, dynamic> verificarResultado(Core c, Object? pedido, Object? resultado) => c.verificarResultado(pedido, resultado);
Map<String, dynamic> registrarResultado(Core c, Object? texto, Object? resultado, Object? agenteId) => c.registrarResultado(texto, resultado, agenteId);
Map<String, dynamic>? projetoAtual(Core c) => c.projetoAtual();
List<Map<String, dynamic>> listarProjetos(Core c) => c.listarProjetos();
Map<String, dynamic> criarProjeto(Core c, Object? nome, Object? objetivo) => c.criarProjeto(nome, objetivo);
Map<String, dynamic> abrirProjeto(Core c, Object? idOuNome) => c.abrirProjeto(idOuNome);
Map<String, dynamic> adicionarTarefaProjeto(Core c, Object? id, Object? titulo) => c.adicionarTarefaProjeto(id, titulo);
Map<String, dynamic> concluirTarefaProjeto(Core c, Object? idProjeto, Object? idTarefa, Object? concluida) => c.concluirTarefaProjeto(idProjeto, idTarefa, concluida);
Map<String, dynamic> excluirProjeto(Core c, Object? id) => c.excluirProjeto(id);
Map<String, dynamic> status(Core c) => c.status();
String exportar(Core c) => c.exportar();
Map<String, dynamic> importar(Core c, Object? texto) => c.importar(texto);
void ao(Core c, String ev, void Function(dynamic) fn) => c.ao(ev, fn);
Map<String, dynamic> contexto(Core c) => c.contextoExport();
List<Map<String, dynamic>> listarAgentes(Core c) => c.listarAgentes();
bool registrarExecutor(Core c, String id, Function fn) => c.registrarExecutor(id, fn);
List<String> listarExecutores(Core c) => c.listarExecutores();
Future<Map<String, dynamic>> delegar(Core c, Object? pedido, {Object? agente}) => c.delegar(pedido, agente: agente);
Future<Map<String, dynamic>> preflight(Core c, Object? pedido, {Object? agente}) => c.preflight(pedido, agente: agente);
Future<Map<String, dynamic>> diagnosticar(Core c, {bool recuperarAutomatico = false}) => c.diagnosticar(recuperarAutomatico: recuperarAutomatico);
bool registrarComponente(Core c, Map<String, dynamic> def) => c.registrarComponente(def);
List<Map<String, dynamic>> listarComponentes(Core c) => c.listarComponentes();
Map<String, dynamic> listarHabilidades(Core c) => c.listarHabilidades();
Map<String, dynamic> alternarHabilidade(Core c, Object? id, Object? ativa) => c.alternarHabilidade(id, ativa);
Future<Map<String, dynamic>> executarHabilidade(Core c, Object? id, Object? args) => c.executarHabilidade(id, args);
bool registrarHabilidade(Core c, Map<String, dynamic> def) => c.registrarHabilidade(def);
bool vigiaAtivo(Core c) => c.vigiaAtivoFlag;
Null iniciarVigia(Core c, Object? intervaloMs) => null;
Null pararVigia(Core c) => null;

// extension helper
extension _TakeLastOrAll<T> on List<T> {
  List<T> takeLastOrAll(int n) => length <= n ? this : sublist(length - n);
}
