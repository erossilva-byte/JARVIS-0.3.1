/// Lições por app na automação de tela — Dart puro.
///
/// Espelho do `licoes_app.js` da raiz: guarda, por app (`pacote` Android), o
/// caminho de toques que já deu **resultado provado na tela**. Regras:
///  - só grava quando quem chama confirma `provado: true`; sem prova, nada entra;
///  - apps de banco, pagamento e senha ficam bloqueados: não gravam nem são
///    sugeridos na leitura;
///  - não guarda campo nem texto secreto (senha, token, PIN, CVV, cartão, CPF);
///    cada passo aceita só `tipo`, `alvo` e `confirmacao` (o texto que precisa
///    aparecer na tela antes de confirmar);
///  - a busca é pela mesma descrição (sem acento/caixa) ou por descrição muito
///    parecida; o plano devolve `conferirNaTela: true` e
///    `executarAutomaticamente: false`;
///  - listas recebidas nunca são modificadas; o teto padrão é 50 lições.
library;

import 'dart:convert';

const maxLicoesApp = 50;
const maxPassosLicaoApp = 12;
const limiteAlvoLicaoApp = 80;
const limiteObjetivoLicaoApp = 200;
const maxVezesLicaoApp = 9999;
const tiposPassoLicaoApp = <String>['clicar', 'tocar', 'esperar'];

final _pacoteRe = RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$');
final _sensivelRe = RegExp(
    r'(senha|passcode|token|chave\s*(?:api|de\s*api)?|cart[aã]o|cpf|cnpj|conta\s*banc|ag[eê]ncia|pix|biometria|cvv|pin\b|cripto)',
    caseSensitive: false);
final _controlaRe = RegExp(r'[\u0000-\u001f\u007f]');

const _pacotesBloqueados = <String>[
  'com.nu.production', 'com.itau', 'br.com.bradesco', 'com.santander',
  'br.com.caixa', 'com.picpay', 'com.mercadopago', 'com.paypal',
  'com.lastpass', 'com.onepassword', 'com.x8bit.bitwarden',
  'com.google.android.apps.authenticator2', 'com.microsoft.authenticator',
  'com.authy', 'com.pagseguro', 'br.com.bb', 'com.bradescoseguros',
];

const _palavrasBloqueadas = <String>[
  'banco', 'bancos', 'bank', 'banking', 'nubank', 'nu bank', 'itau', 'bradesco',
  'santander', 'caixa economica', 'picpay', 'mercado pago', 'mercadopago',
  'pagseguro', 'paypal', 'pix', 'stone', 'infinitepay', 'senha', 'senhas',
  'password', 'passwords', 'gerenciador de senhas', 'cofre', 'keystore',
  'autenticador', 'authenticator', '1password', 'bitwarden', 'lastpass',
  'totp', 'cvv', 'cartao de credito', 'cartao de debito',
];

class _ErroLicao implements Exception {
  _ErroLicao(this.mensagem, this.codigo);
  final String mensagem;
  final String codigo;
  @override
  String toString() => mensagem;
}

String _semAcento(String? texto) {
  var s = (texto ?? '').toLowerCase();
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

String _chaveObjetivo(String? texto) => _semAcento(texto)
    .replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

List<String> _tokens(String? texto) =>
    _chaveObjetivo(texto).split(' ').where((p) => p.length >= 3).toList();

String _hashLicao(String txt) {
  var h = 5381;
  for (final c in txt.codeUnits) {
    h = (((h << 5) + h) + c) & 0x7fffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

String _normalizarPacote(Object? pacote) {
  final p = pacote is String ? pacote.trim().toLowerCase() : '';
  return _pacoteRe.hasMatch(p) && p.length <= 150 ? p : '';
}

bool pacoteAppValido(Object? pacote) => _normalizarPacote(pacote).isNotEmpty;

/// App de banco, pagamento ou senha?
bool appSensivelApp(Object? pacote) {
  final normalizado = _normalizarPacote(pacote);
  final p = normalizado.isNotEmpty
      ? normalizado
      : (pacote is String ? pacote.trim().toLowerCase() : '');
  if (p.isEmpty) return false;
  for (final bloqueado in _pacotesBloqueados) {
    if (p == bloqueado || p.startsWith('$bloqueado.')) return true;
  }
  final n = _semAcento(p).replaceAll(RegExp(r'[._]+'), ' ');
  for (final palavra in _palavrasBloqueadas) {
    if (n.contains(palavra)) return true;
  }
  return false;
}

class PassoLicaoApp {
  const PassoLicaoApp({this.tipo = 'clicar', required this.alvo, this.confirmacao = ''});

  final String tipo;
  final String alvo;

  /// Texto/estado que precisa aparecer na tela antes de confirmar o passo.
  final String confirmacao;

  Map<String, Object?> paraMapa() =>
      <String, Object?>{'tipo': tipo, 'alvo': alvo, 'confirmacao': confirmacao};
}

class LicaoApp {
  const LicaoApp({
    required this.id,
    required this.pacote,
    required this.objetivo,
    required this.chave,
    required this.passos,
    required this.vezes,
    required this.criadaEm,
    required this.ultimaEm,
  });

  final String id;
  final String pacote;
  final String objetivo;
  final String chave;
  final List<PassoLicaoApp> passos;
  final int vezes;
  final DateTime criadaEm;
  final DateTime ultimaEm;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'pacote': pacote,
        'objetivo': objetivo,
        'chave': chave,
        'passos': passos.map((p) => p.paraMapa()).toList(),
        'vezes': vezes,
        'criadaEm': criadaEm.millisecondsSinceEpoch,
        'ultimaEm': ultimaEm.millisecondsSinceEpoch,
      };
}

class ResultadoLicaoApp {
  const ResultadoLicaoApp({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.licoes,
    this.licao,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final List<LicaoApp> licoes;
  final LicaoApp? licao;
}

class PlanoToqueApp {
  const PlanoToqueApp({
    required this.ok,
    required this.licao,
    required this.passos,
    required this.aviso,
  });

  final bool ok;
  final LicaoApp? licao;
  final List<PassoLicaoApp> passos;
  final String aviso;

  bool get conferirNaTela => true;
  bool get executarAutomaticamente => false;
}

String _textoLimpo(Object? valor, String rotulo, int maximo, {int minimo = 1}) {
  if (valor is! String) throw _ErroLicao('$rotulo deve ser texto.', 'licao');
  final t = valor.trim();
  if (t.length < minimo) throw _ErroLicao('$rotulo está vazio.', 'licao');
  if (t.length > maximo) {
    throw _ErroLicao('$rotulo passou de $maximo caracteres.', 'limite');
  }
  if (_controlaRe.hasMatch(t)) {
    throw _ErroLicao('$rotulo contém caractere de controle.', 'licao');
  }
  if (_sensivelRe.hasMatch(t)) {
    throw _ErroLicao('$rotulo parece conter dado secreto; não guardo isso em lição.', 'sensivel');
  }
  return t;
}

PassoLicaoApp _normalizarPasso(Object? bruto, int indice) {
  if (bruto is! Map) throw _ErroLicao('passos[$indice] inválido.', 'licao');
  final m = Map<String, Object?>.from(bruto);
  for (final chave in m.keys) {
    if (!const ['tipo', 'alvo', 'confirmacao'].contains(chave)) {
      throw _ErroLicao('Campo desconhecido em passos[$indice]: “$chave”.', 'campo');
    }
  }
  final tipo = m['tipo'] == null ? 'clicar' : m['tipo'].toString().trim().toLowerCase();
  if (!tiposPassoLicaoApp.contains(tipo)) {
    throw _ErroLicao('passos[$indice].tipo inválido: use ${tiposPassoLicaoApp.join(', ')}.', 'licao');
  }
  final alvo = _textoLimpo(m['alvo'], 'passos[$indice].alvo', limiteAlvoLicaoApp);
  var confirmacao = '';
  if (m['confirmacao'] != null) {
    confirmacao =
        _textoLimpo(m['confirmacao'], 'passos[$indice].confirmacao', limiteAlvoLicaoApp);
  }
  return PassoLicaoApp(tipo: tipo, alvo: alvo, confirmacao: confirmacao);
}

LicaoApp _clonarLicaoApp(LicaoApp l) => LicaoApp(
      id: l.id,
      pacote: l.pacote,
      objetivo: l.objetivo,
      chave: l.chave,
      passos: l.passos
          .map((p) => PassoLicaoApp(tipo: p.tipo, alvo: p.alvo, confirmacao: p.confirmacao))
          .toList(),
      vezes: l.vezes,
      criadaEm: l.criadaEm,
      ultimaEm: l.ultimaEm,
    );

ResultadoLicaoApp _falhaLicao(String codigo, String erro, List<LicaoApp> base) =>
    ResultadoLicaoApp(
        ok: false, codigo: codigo, erro: erro, licoes: List<LicaoApp>.of(base));

/// Registra (ou reforça) uma lição provada.
ResultadoLicaoApp registrarLicaoApp(
  List<LicaoApp> licoes, {
  required Object? pacote,
  required Object? objetivo,
  required Object? passos,
  required bool provado,
  DateTime? agora,
  int maximo = maxLicoesApp,
}) {
  try {
    if (!provado) {
      throw _ErroLicao('Só guardo a lição depois de resultado provado na tela.', 'nao-provado');
    }
    final lim = maximo < 1 ? maxLicoesApp : (maximo > 200 ? 200 : maximo);
    final p = _normalizarPacote(pacote);
    if (p.isEmpty) throw _ErroLicao('Pacote do app inválido: use com.exemplo.app.', 'pacote');
    if (appSensivelApp(p)) {
      throw _ErroLicao('Não guardo lição de banco, pagamento ou senha.', 'app-sensivel');
    }
    final obj = _textoLimpo(objetivo, 'objetivo', limiteObjetivoLicaoApp, minimo: 3);
    final chave = _chaveObjetivo(obj);
    if (chave.isEmpty) throw _ErroLicao('Objetivo inválido.', 'licao');
    if (passos is! List || passos.isEmpty) {
      throw _ErroLicao('A lição precisa de pelo menos um passo.', 'passos');
    }
    if (passos.length > maxPassosLicaoApp) {
      throw _ErroLicao('Passou de $maxPassosLicaoApp passos.', 'limite');
    }
    final passosNorm = <PassoLicaoApp>[];
    for (var i = 0; i < passos.length; i++) {
      passosNorm.add(_normalizarPasso(passos[i], i));
    }
    final quando = agora ?? DateTime.now();
    var nova = licoes.map(_clonarLicaoApp).toList();
    final id = 'licao-${_hashLicao('$p|$chave')}';
    final achou = nova.indexWhere((l) => l.pacote == p && l.chave == chave);
    LicaoApp licao;
    if (achou >= 0) {
      final atual = nova[achou];
      licao = LicaoApp(
        id: atual.id,
        pacote: atual.pacote,
        objetivo: obj,
        chave: chave,
        passos: passosNorm,
        vezes: atual.vezes + 1 > maxVezesLicaoApp ? maxVezesLicaoApp : atual.vezes + 1,
        criadaEm: atual.criadaEm,
        ultimaEm: quando,
      );
      nova[achou] = licao;
    } else {
      licao = LicaoApp(
        id: id,
        pacote: p,
        objetivo: obj,
        chave: chave,
        passos: passosNorm,
        vezes: 1,
        criadaEm: quando,
        ultimaEm: quando,
      );
      nova.add(licao);
    }
    if (nova.length > lim) {
      nova.sort((a, b) => b.ultimaEm.compareTo(a.ultimaEm));
      nova = nova.sublist(0, lim);
    }
    return ResultadoLicaoApp(
      ok: true,
      codigo: '',
      erro: '',
      licoes: nova.map(_clonarLicaoApp).toList(),
      licao: _clonarLicaoApp(licao),
    );
  } on _ErroLicao catch (e) {
    return _falhaLicao(e.codigo, e.mensagem, licoes);
  } catch (e) {
    return _falhaLicao('licao', e.toString(), licoes);
  }
}

double _semelhancaObjetivo(String a, String b) {
  final ta = _tokens(a);
  final tb = _tokens(b);
  if (ta.isEmpty || tb.isEmpty) return 0;
  final uniao = <String>{...ta, ...tb};
  final inter = ta.where((t) => tb.contains(t)).toSet();
  return inter.length / uniao.length;
}

/// Busca lição do app pelo objetivo (mesma chave ou palavras muito parecidas).
LicaoApp? buscarLicaoApp(List<LicaoApp> licoes, Object? pacote, Object? objetivo) {
  final p = _normalizarPacote(pacote);
  if (p.isEmpty || appSensivelApp(p)) return null;
  final chave = _chaveObjetivo(objetivo is String ? objetivo : '');
  if (chave.isEmpty) return null;
  LicaoApp? melhor;
  var melhorScore = 0.0;
  for (final licao in licoes) {
    if (licao.pacote != p) continue;
    if (licao.chave == chave) {
      melhor = licao;
      melhorScore = 1;
      break;
    }
    final s = _semelhancaObjetivo(licao.objetivo, objetivo is String ? objetivo : '');
    if (s >= 0.6 && s > melhorScore) {
      melhor = licao;
      melhorScore = s;
    }
  }
  return melhor == null ? null : _clonarLicaoApp(melhor);
}

/// Plano de toque para o executor: nunca é automático.
PlanoToqueApp planoTocarApp(List<LicaoApp> licoes, Object? pacote, Object? objetivo) {
  final licao = buscarLicaoApp(licoes, pacote, objetivo);
  return PlanoToqueApp(
    ok: true,
    licao: licao,
    passos: licao == null
        ? const <PassoLicaoApp>[]
        : licao.passos
            .map((p) => PassoLicaoApp(tipo: p.tipo, alvo: p.alvo, confirmacao: p.confirmacao))
            .toList(),
    aviso: licao != null
        ? 'Confira o texto/estado na tela antes de confirmar cada passo.'
        : 'Nenhuma lição provada para este app e objetivo.',
  );
}

List<LicaoApp> removerLicaoApp(List<LicaoApp> licoes, Object? pacote, Object? objetivo) {
  final p = _normalizarPacote(pacote);
  final chave = _chaveObjetivo(objetivo is String ? objetivo : '');
  if (p.isEmpty || chave.isEmpty) return licoes.map(_clonarLicaoApp).toList();
  return licoes.where((l) => !(l.pacote == p && l.chave == chave)).map(_clonarLicaoApp).toList();
}

List<LicaoApp> listarLicoesDoApp(List<LicaoApp> licoes, Object? pacote) {
  final p = _normalizarPacote(pacote);
  if (p.isEmpty || appSensivelApp(p)) return const <LicaoApp>[];
  final lista = licoes.where((l) => l.pacote == p).map(_clonarLicaoApp).toList()
    ..sort((a, b) => b.ultimaEm.compareTo(a.ultimaEm));
  return lista;
}

/// Resultado de ler ou mesclar lições salvas (nunca lança).
class ResultadoLicoesApp {
  const ResultadoLicoesApp({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.licoes,
    this.ignoradas = 0,
    this.duplicadas = 0,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final List<LicaoApp> licoes;

  /// Itens descartados por estarem inválidos, em app bloqueado ou com segredo.
  final int ignoradas;

  /// Itens válidos que repetiam pacote+objetivo e foram unidos ao mais recente.
  final int duplicadas;
}

int _limiteSalvo(int maximo) =>
    maximo < 1 ? maxLicoesApp : (maximo > 200 ? 200 : maximo);

DateTime? _tempoLicaoSalvo(Object? valor) {
  if (valor is DateTime) return valor;
  if (valor is num && valor.isFinite) {
    final ms = valor.round();
    return ms >= 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
  }
  if (valor is String && valor.trim().isNotEmpty) {
    final txt = valor.trim();
    final ms = int.tryParse(txt);
    if (ms != null) {
      return ms >= 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
    }
    return DateTime.tryParse(txt);
  }
  return null;
}

LicaoApp _normalizarLicaoSalva(Object? bruto) {
  if (bruto is LicaoApp) bruto = bruto.paraMapa();
  if (bruto is! Map) throw _ErroLicao('Lição inválida.', 'licao');
  final pacote = _normalizarPacote(bruto['pacote']);
  if (pacote.isEmpty) {
    throw _ErroLicao('Pacote do app inválido: use com.exemplo.app.', 'pacote');
  }
  if (appSensivelApp(pacote)) {
    throw _ErroLicao('Não guardo lição de banco, pagamento ou senha.', 'app-sensivel');
  }
  final objetivo =
      _textoLimpo(bruto['objetivo'], 'objetivo', limiteObjetivoLicaoApp, minimo: 3);
  final chave = _chaveObjetivo(objetivo);
  if (chave.isEmpty) throw _ErroLicao('Objetivo inválido.', 'licao');
  final passosBrutos = bruto['passos'];
  if (passosBrutos is! List || passosBrutos.isEmpty) {
    throw _ErroLicao('A lição precisa de pelo menos um passo.', 'passos');
  }
  if (passosBrutos.length > maxPassosLicaoApp) {
    throw _ErroLicao(
        'Passou de $maxPassosLicaoApp passos.', 'limite');
  }
  final passos = <PassoLicaoApp>[];
  for (var i = 0; i < passosBrutos.length; i++) {
    passos.add(_normalizarPasso(passosBrutos[i], i));
  }
  var criada = _tempoLicaoSalvo(bruto['criadaEm']);
  var ultima = _tempoLicaoSalvo(bruto['ultimaEm']);
  criada ??= ultima ?? DateTime.fromMillisecondsSinceEpoch(0);
  ultima ??= criada;
  var vezes = 1;
  final v = bruto['vezes'];
  if (v is num && v.isFinite) {
    vezes = v.round();
  } else if (v is String) {
    vezes = int.tryParse(v.trim()) ?? 1;
  }
  vezes = vezes.clamp(1, maxVezesLicaoApp).toInt();
  return LicaoApp(
    id: 'licao-${_hashLicao('$pacote|$chave')}',
    pacote: pacote,
    objetivo: objetivo,
    chave: chave,
    passos: passos,
    vezes: vezes,
    criadaEm: criada,
    ultimaEm: ultima,
  );
}

LicaoApp _comLicaoMesclada(LicaoApp base, int vezes, DateTime criada) => LicaoApp(
      id: base.id,
      pacote: base.pacote,
      objetivo: base.objetivo,
      chave: base.chave,
      passos: base.passos
          .map((p) => PassoLicaoApp(
              tipo: p.tipo, alvo: p.alvo, confirmacao: p.confirmacao))
          .toList(),
      vezes: vezes,
      criadaEm: criada,
      ultimaEm: base.ultimaEm,
    );

class _ListaLicoesSalvas {
  const _ListaLicoesSalvas(this.licoes, this.ignoradas, this.duplicadas);
  final List<LicaoApp> licoes;
  final int ignoradas;
  final int duplicadas;
}

_ListaLicoesSalvas _normalizarListaSalva(Object? lista, int maximo) {
  if (lista is! List) {
    return const _ListaLicoesSalvas(<LicaoApp>[], 0, 0);
  }
  final lim = _limiteSalvo(maximo);
  final saida = <LicaoApp>[];
  final vistos = <String, int>{};
  var ignoradas = 0;
  var duplicadas = 0;
  for (final bruta in lista) {
    LicaoApp l;
    try {
      l = _normalizarLicaoSalva(bruta);
    } catch (_) {
      ignoradas++;
      continue;
    }
    final k = '${l.pacote}|${l.chave}';
    final idx = vistos[k];
    if (idx == null) {
      vistos[k] = saida.length;
      saida.add(l);
      continue;
    }
    duplicadas++;
    final atual = saida[idx];
    final vezes =
        (atual.vezes > l.vezes ? atual.vezes : l.vezes).clamp(1, maxVezesLicaoApp).toInt();
    final criada = atual.criadaEm.isBefore(l.criadaEm) ? atual.criadaEm : l.criadaEm;
    if (!l.ultimaEm.isBefore(atual.ultimaEm)) {
      saida[idx] = _comLicaoMesclada(l, vezes, criada);
    } else {
      saida[idx] = _comLicaoMesclada(atual, vezes, criada);
    }
  }
  var resultado = saida;
  if (resultado.length > lim) {
    final copia = List<LicaoApp>.of(resultado)
      ..sort((a, b) => b.ultimaEm.compareTo(a.ultimaEm));
    resultado = copia.sublist(0, lim);
  }
  return _ListaLicoesSalvas(resultado, ignoradas, duplicadas);
}

/// Serializa as lições válidas para texto JSON. Nunca lança: lição inválida,
/// de app bloqueado ou com segredo fica de fora; entrada inválida vira `[]`.
String serializarLicoesApp(Object? licoes, {int maximo = maxLicoesApp}) {
  Object? lista = licoes;
  if (lista is ResultadoLicaoApp) {
    lista = lista.licoes;
  } else if (lista is ResultadoLicoesApp) {
    lista = lista.licoes;
  } else if (lista is Map && lista['licoes'] is List) {
    lista = lista['licoes'];
  }
  if (lista is! List) return '[]';
  final n = _normalizarListaSalva(lista, maximo);
  return jsonEncode(n.licoes.map((l) => l.paraMapa()).toList());
}

/// Lê lições salvas em JSON (ou lista). Tolera vazio/nulo e itens inválidos:
/// devolve `ResultadoLicoesApp`. Nunca lança.
ResultadoLicoesApp carregarLicoesApp(Object? bruto,
    {int maximo = maxLicoesApp}) {
  ResultadoLicoesApp vazio() => const ResultadoLicoesApp(
      ok: true, codigo: '', erro: '', licoes: <LicaoApp>[]);
  ResultadoLicoesApp falha(String codigo, String erro) => ResultadoLicoesApp(
      ok: false, codigo: codigo, erro: erro, licoes: const <LicaoApp>[]);
  if (bruto == null) return vazio();
  Object? lista = bruto;
  if (lista is String) {
    final txt = lista.trim();
    if (txt.isEmpty) return vazio();
    try {
      lista = jsonDecode(txt);
    } catch (_) {
      return falha('json', 'JSON inválido nas lições salvas.');
    }
  }
  if (lista is ResultadoLicoesApp) lista = lista.licoes;
  if (lista is Map && lista['licoes'] is List) lista = lista['licoes'];
  if (lista is! List) {
    return falha('formato', 'Esperado uma lista de lições.');
  }
  final n = _normalizarListaSalva(lista, maximo);
  return ResultadoLicoesApp(
    ok: true,
    codigo: '',
    erro: '',
    licoes: n.licoes,
    ignoradas: n.ignoradas,
    duplicadas: n.duplicadas,
  );
}

/// Junta duas listas de lições (por exemplo, de dois aparelhos). Mesmo
/// pacote+objetivo vira uma lição: passos da mais recente, maior `vezes` e
/// menor `criadaEm`; o teto vale no fim. No empate de `ultimaEm` com passos
/// diferentes, o local fica (ou o remoto, com `preferirRemotoEmEmpate: true`).
/// As entradas nunca são modificadas.
ResultadoLicoesApp mesclarLicoesApp(Object? a, Object? b,
    {int maximo = maxLicoesApp, bool preferirRemotoEmEmpate = false}) {
  if (a is! List || b is! List) {
    return const ResultadoLicoesApp(
      ok: false,
      codigo: 'licoes',
      erro: 'Lições inválidas: esperado duas listas.',
      licoes: <LicaoApp>[],
    );
  }
  final na = _normalizarListaSalva(a, 200);
  final nb = _normalizarListaSalva(b, 200);
  final lim = _limiteSalvo(maximo);
  final saida = <LicaoApp>[];
  final vistos = <String, int>{};
  var duplicadas = 0;
  void juntar(LicaoApp l) {
    final k = '${l.pacote}|${l.chave}';
    final idx = vistos[k];
    if (idx == null) {
      vistos[k] = saida.length;
      saida.add(l);
      return;
    }
    duplicadas++;
    final atual = saida[idx];
    final vezes =
        (atual.vezes > l.vezes ? atual.vezes : l.vezes).clamp(1, maxVezesLicaoApp).toInt();
    final criada = atual.criadaEm.isBefore(l.criadaEm) ? atual.criadaEm : l.criadaEm;
    final remotoVence = l.ultimaEm.isAfter(atual.ultimaEm) ||
        (!l.ultimaEm.isBefore(atual.ultimaEm) && preferirRemotoEmEmpate);
    if (remotoVence) {
      saida[idx] = _comLicaoMesclada(l, vezes, criada);
    } else {
      saida[idx] = _comLicaoMesclada(atual, vezes, criada);
    }
  }

  for (final l in na.licoes) {
    juntar(l);
  }
  for (final l in nb.licoes) {
    juntar(l);
  }
  var resultado = saida;
  if (resultado.length > lim) {
    final copia = List<LicaoApp>.of(resultado)
      ..sort((x, y) => y.ultimaEm.compareTo(x.ultimaEm));
    resultado = copia.sublist(0, lim);
  }
  return ResultadoLicoesApp(
    ok: true,
    codigo: '',
    erro: '',
    licoes: resultado,
    ignoradas: na.ignoradas + nb.ignoradas,
    duplicadas: duplicadas,
  );
}
