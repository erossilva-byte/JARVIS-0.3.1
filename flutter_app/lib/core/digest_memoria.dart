/// Digest noturno de memória — Dart puro.
///
/// Espelho do `digest_memoria.js` da raiz: olha as trocas de conversa do dia e
/// devolve até 5 fatos declarados pela pessoa para revisão. Nada é gravado na
/// memória aqui: quem aceita ou recusa é a tela (ou o sistema de sugestões).
///
/// Regras:
///  - só entram trocas dentro da janela do dia (`inicio` até `agora`);
///  - o fato sai só da fala do usuário (`pergunta`); pergunta com `?`, ordem e
///    dado sensível são ignorados;
///  - textos repetidos (sem acento/caixa) contam uma vez;
///  - no máximo 5 fatos, em ordem de horário da conversa.
library;

import 'memoria.dart';
import 'memoria_conversa.dart';

const maxFatosDigest = 5;
const textoMaxDigest = 220;

final _sensivelRe = RegExp(
    r'(senha|passcode|token|chave\s*(?:api|de\s*api)?|cart[aã]o|cpf|cnpj|conta\s*banc|ag[eê]ncia|pix|biometria|cripto)',
    caseSensitive: false);

final _padroesDigest = <RegExp>[
  RegExp(r'^(?:eu\s+)?(gosto\s+(?:muito\s+)?de\s+.{3,160})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(n[aã]o\s+gosto\s+de\s+.{3,160})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(prefiro\s+.{3,160})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(moro\s+em\s+.{2,120})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(trabalho\s+(?:com|em|como)\s+.{2,140})$', caseSensitive: false),
  RegExp(
      r'^(?:meu|minha)\s+(nome|apelido|anivers[aá]rio|cidade|profiss[aã]o|time|cor favorita|comida favorita|m[uú]sica favorita)\s+(?:e|é|:)\s*(.{2,120})$',
      caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(estudo\s+.{2,120})$', caseSensitive: false),
  RegExp(
      r'^(?:eu\s+)?(tenho\s+(?:um|uma)\s+(?:filho|filha|cachorro|gato|carro|moto|casa|apartamento|empresa|projeto)\b.{0,100})$',
      caseSensitive: false),
];

final _jarvisPrefixoRe = RegExp(
    r'^(?:jarvis|jarves|jervis|jarbis|jarvi)\b[\s,]*',
    caseSensitive: false);

String _limparDigest(String? txt) {
  var s = (txt ?? '')
      .replaceAll(RegExp(r'[<>]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'[.!?;:]+$'), '');
  return s.length > textoMaxDigest ? s.substring(0, textoMaxDigest) : s;
}

String _normalizarDigest(String? txt) {
  var s = (txt ?? '').toLowerCase();
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in s.runes) {
    final c = String.fromCharCode(rune);
    final i = de.indexOf(c);
    saida.write(i < 0 ? c : para[i]);
  }
  s = saida.toString();
  return s.replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _hashChaveDigest(String txt) {
  var h = 5381;
  for (final c in txt.codeUnits) {
    h = (((h << 5) + h) + c) & 0x7fffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

/// Extrai fatos declarados em primeira pessoa. Devolve lista (0 ou 1 item).
List<String> extrairFatosMemoria(String texto) {
  if (texto.contains('?')) return const [];
  var t = _limparDigest(texto).replaceFirst(_jarvisPrefixoRe, '').trim();
  if (t.length < 6) return const [];
  if (_sensivelRe.hasMatch(t)) return const [];
  for (final padrao in _padroesDigest) {
    final m = padrao.firstMatch(t);
    if (m == null) continue;
    var fato = '';
    if (m.groupCount >= 2 && m.group(1) != null && m.group(2) != null) {
      fato = '${m.group(1)} é ${m.group(2)}';
    } else {
      fato = m.group(1) ?? '';
    }
    fato = _limparDigest(fato);
    if (fato.length < 4 || _sensivelRe.hasMatch(fato)) return const [];
    return <String>[fato];
  }
  return const [];
}

class FatoDigest {
  const FatoDigest({
    required this.id,
    required this.texto,
    required this.chave,
    required this.em,
    this.origem = 'conversa',
  });

  final String id;
  final String texto;
  final String chave;
  final DateTime em;
  final String origem;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'texto': texto,
        'chave': chave,
        'em': em.millisecondsSinceEpoch,
        'origem': origem,
      };
}

class DigestMemoria {
  const DigestMemoria({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.dia,
    this.inicio,
    this.fim,
    this.analisadas = 0,
    this.ignoradas = 0,
    this.fatos = const <FatoDigest>[],
    this.resumo = '',
  });

  final bool ok;
  final String codigo;
  final String erro;
  final String dia;
  final DateTime? inicio;
  final DateTime? fim;
  final int analisadas;
  final int ignoradas;
  final List<FatoDigest> fatos;
  final String resumo;
}

String _dois(int n) => n.toString().padLeft(2, '0');

/// Monta o digest do dia a partir das trocas de conversa.
DigestMemoria montarDigestDoDia(
  List<TrocaDeConversa> trocas, {
  DateTime? agora,
  DateTime? inicio,
  int limite = maxFatosDigest,
}) {
  final fim = agora ?? DateTime.now();
  final fimMs = fim.millisecondsSinceEpoch;
  final inicioMs = inicio?.millisecondsSinceEpoch ??
      DateTime(fim.year, fim.month, fim.day).millisecondsSinceEpoch;
  if (inicioMs > fimMs) {
    return const DigestMemoria(
        ok: false, codigo: 'opcoes', erro: 'inicio não pode ficar depois de agora.', dia: '');
  }
  var lim = limite < 1 ? maxFatosDigest : limite;
  if (lim > maxFatosDigest) lim = maxFatosDigest;

  final ordenadas = <({TrocaDeConversa troca, int indice})>[];
  for (var i = 0; i < trocas.length; i++) {
    final ms = trocas[i].em.millisecondsSinceEpoch;
    if (ms < inicioMs || ms > fimMs) continue;
    ordenadas.add((troca: trocas[i], indice: i));
  }
  ordenadas.sort((a, b) {
    final porTempo = a.troca.em.millisecondsSinceEpoch
        .compareTo(b.troca.em.millisecondsSinceEpoch);
    return porTempo != 0 ? porTempo : a.indice.compareTo(b.indice);
  });

  final vistos = <String>{};
  final fatos = <FatoDigest>[];
  var analisadas = 0;
  var ignoradas = 0;
  for (final item in ordenadas) {
    final texto = item.troca.pergunta;
    if (texto.trim().isEmpty) {
      ignoradas++;
      continue;
    }
    analisadas++;
    final achados = extrairFatosMemoria(texto);
    if (achados.isEmpty) {
      ignoradas++;
      continue;
    }
    for (final achado in achados) {
      if (fatos.length >= lim) break;
      final chave = _normalizarDigest(achado);
      if (chave.isEmpty || !vistos.add(chave)) continue;
      fatos.add(FatoDigest(
        id: 'dg-${_hashChaveDigest(chave)}',
        texto: achado,
        chave: chave,
        em: item.troca.em,
      ));
    }
  }
  final local = DateTime.fromMillisecondsSinceEpoch(fimMs);
  final dia = '${local.year}-${_dois(local.month)}-${_dois(local.day)}';
  final resumo = fatos.isNotEmpty
      ? 'Digest de $dia: ${fatos.length} fato(s) para revisar. Nada foi gravado na memória.'
      : 'Digest de $dia: nenhum fato novo para revisar.';
  return DigestMemoria(
    ok: true,
    codigo: '',
    erro: '',
    dia: dia,
    inicio: DateTime.fromMillisecondsSinceEpoch(inicioMs),
    fim: DateTime.fromMillisecondsSinceEpoch(fimMs),
    analisadas: analisadas,
    ignoradas: ignoradas,
    fatos: fatos,
    resumo: resumo,
  );
}

/// Texto numerado para a tela de revisão; vazio quando não há fatos.
String textoDoDigest(DigestMemoria digest) {
  if (!digest.ok || digest.fatos.isEmpty) return '';
  final linhas = <String>['Fatos de ${digest.dia} para revisar:'];
  for (var i = 0; i < digest.fatos.length; i++) {
    linhas.add('${i + 1}. ${digest.fatos[i].texto}');
  }
  linhas.add('Nada foi gravado na memória: aceite ou recuse cada fato.');
  return linhas.join('\n');
}

// ---------------------------------------------------------------------------
// Aceitar / recusar fatos do digest — puro, não grava nada no cofre.
// ---------------------------------------------------------------------------

/// Temas do cofre aceitos pelos dois lados (PC e celular).
const temasNotaDigest = <String>['contextos', 'preferencias', 'projetos', 'rotinas'];

/// Tema do cofre para um fato, pelos temas comuns ao PC e ao celular.
String temaDoFato(String? texto) => temaDoFatoTexto(texto);

/// Resultado de aceitar ou recusar um fato do digest.
class DecisaoDigest {
  const DecisaoDigest({
    required this.ok,
    required this.codigo,
    required this.erro,
    this.acao = '',
    this.fato,
    this.nota,
    this.fatosRestantes = const <FatoDigest>[],
    this.digestRestante,
    this.motivo = '',
  });

  final bool ok;
  final String codigo;
  final String erro;

  /// `aceitar` ou `recusar`.
  final String acao;
  final FatoDigest? fato;

  /// Nota pronta para `MemoriaStore.salvar`; só existe em `aceitar`.
  final NotaMemoria? nota;
  final List<FatoDigest> fatosRestantes;
  final DigestMemoria? digestRestante;
  final String motivo;
}

DecisaoDigest _falhaDecisaoDigest(String codigo, String mensagem) => DecisaoDigest(
      ok: false,
      codigo: codigo,
      erro: mensagem,
      motivo: mensagem,
    );

/// Aceita ou recusa um fato do digest. Puro: o digest original não muda e
/// nada é gravado no cofre.
///
/// [alvo] pode ser o id do fato (`"dg-..."`) ou o índice (0 em diante).
/// [agora] define a data da nota (padrão: agora); [importancia] fica entre 0 e
/// 3 (padrão: 1). Devolve a nota pronta em `nota` quando a ação é `aceitar`.
DecisaoDigest decidirFatoDoDigest(
  DigestMemoria? digest,
  String acao,
  Object? alvo, {
  DateTime? agora,
  int? importancia,
}) {
  if (digest == null || !digest.ok) {
    return _falhaDecisaoDigest('digest', 'Digest inválido ou indisponível.');
  }
  var acaoNorm = _normalizarDigest(acao);
  if (acaoNorm == 'aceito' || acaoNorm == 'guardar' || acaoNorm == 'aprovar') {
    acaoNorm = 'aceitar';
  }
  if (acaoNorm == 'recusado' || acaoNorm == 'dispensar' || acaoNorm == 'ignorar') {
    acaoNorm = 'recusar';
  }
  if (acaoNorm != 'aceitar' && acaoNorm != 'recusar') {
    return _falhaDecisaoDigest('acao', 'Decisão inválida: use aceitar ou recusar.');
  }
  var idx = -1;
  if (alvo is int) {
    if (alvo >= 0 && alvo < digest.fatos.length) idx = alvo;
  } else if (alvo is String) {
    final idAlvo = alvo.trim();
    if (idAlvo.isNotEmpty) {
      for (var i = 0; i < digest.fatos.length; i++) {
        if (digest.fatos[i].id == idAlvo) {
          idx = i;
          break;
        }
      }
    }
  }
  if (idx < 0) return _falhaDecisaoDigest('nao-encontrado', 'Fato não encontrado no digest.');
  final fato = digest.fatos[idx];
  NotaMemoria? nota;
  if (acaoNorm == 'aceitar') {
    final texto = _limparDigest(fato.texto);
    if (texto.isEmpty || texto.length < 4) {
      return _falhaDecisaoDigest('fato', 'Fato vazio ou curto demais para virar nota.');
    }
    if (_sensivelRe.hasMatch(texto)) {
      return _falhaDecisaoDigest('sensivel', 'Fato com dado sensível: não vou guardar na memória.');
    }
    final tema = temaDoFatoTexto(texto);
    final imp = (importancia ?? 1).clamp(0, 3).toInt();
    final agoraData = (agora ?? DateTime.now());
    final baseChave = fato.chave.isNotEmpty ? fato.chave : _normalizarDigest(texto);
    final idNota = 'mem-${_hashChaveDigest(baseChave)}';
    final titulo = texto.length > 80 ? texto.substring(0, 80) : texto;
    nota = NotaMemoria(
      id: idNota,
      titulo: titulo,
      texto: texto,
      tema: tema,
      tags: <String>['digest', tema],
      importancia: imp,
      criadaEm: agoraData,
      atualizadaEm: agoraData,
    );
  }
  final restantes = <FatoDigest>[];
  for (var j = 0; j < digest.fatos.length; j++) {
    if (j != idx) restantes.add(digest.fatos[j]);
  }
  final resumo = restantes.isNotEmpty
      ? 'Digest de ${digest.dia}: ${restantes.length} fato(s) para revisar. Nada foi gravado na memória.'
      : 'Digest de ${digest.dia}: nenhum fato novo para revisar.';
  final digestRestante = DigestMemoria(
    ok: digest.ok,
    codigo: digest.codigo,
    erro: digest.erro,
    dia: digest.dia,
    inicio: digest.inicio,
    fim: digest.fim,
    analisadas: digest.analisadas,
    ignoradas: digest.ignoradas,
    fatos: restantes,
    resumo: resumo,
  );
  return DecisaoDigest(
    ok: true,
    codigo: '',
    erro: '',
    acao: acaoNorm,
    fato: fato,
    nota: nota,
    fatosRestantes: restantes,
    digestRestante: digestRestante,
    motivo: acaoNorm == 'aceitar'
        ? 'Fato aceito: pronto para gravar no cofre (nada foi gravado aqui).'
        : 'Fato recusado: não será guardado na memória.',
  );
}

/// Tema do fato já limpo (evita normalizar duas vezes).
String temaDoFatoTexto(String? textoLimpo) {
  final t = _normalizarDigest(textoLimpo);
  if (RegExp(r'(^| )gosto |nao gosto|prefiro|preferencia').hasMatch(t)) {
    return 'preferencias';
  }
  if (RegExp(r'projeto|empresa').hasMatch(t)) return 'projetos';
  if (RegExp(r'rotina|todos os dias|sempre ').hasMatch(t)) return 'rotinas';
  return 'contextos';
}

DecisaoDigest aceitarFatoDoDigest(
  DigestMemoria? digest,
  Object? alvo, {
  DateTime? agora,
  int? importancia,
}) =>
    decidirFatoDoDigest(digest, 'aceitar', alvo,
        agora: agora, importancia: importancia);

DecisaoDigest recusarFatoDoDigest(DigestMemoria? digest, Object? alvo) =>
    decidirFatoDoDigest(digest, 'recusar', alvo);

// ---------------------------------------------------------------------------
// Agendamento do digest noturno — puro.
// ---------------------------------------------------------------------------

const horaInicioDigest = 22;
const horaFimDigest = 6;

bool mesmoDiaDigest(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool naJanelaDigest(DateTime agora, {int? horaInicio, int? horaFim}) {
  final hi = (horaInicio ?? horaInicioDigest).clamp(0, 23);
  final hf = (horaFim ?? horaFimDigest).clamp(0, 23);
  final h = agora.hour;
  if (hi < hf) return h >= hi && h < hf;
  if (hi > hf) return h >= hi || h < hf;
  return h == hi;
}

class ResultadoAgendamentoDigest {
  const ResultadoAgendamentoDigest({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.rodar,
    required this.motivo,
    this.agora,
    this.ultimaExecucao,
    required this.naJanela,
    required this.mesmoDia,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final bool rodar;
  final String motivo;
  final DateTime? agora;
  final DateTime? ultimaExecucao;
  final bool naJanela;
  final bool mesmoDia;
}

ResultadoAgendamentoDigest deveRodarDigest(
  DateTime? agora, {
  DateTime? ultimaExecucao,
  int? horaInicio,
  int? horaFim,
}) {
  try {
    final agoraDt = agora ?? DateTime.now();
    final janela = naJanelaDigest(agoraDt, horaInicio: horaInicio, horaFim: horaFim);
    final mesmo = ultimaExecucao == null ? false : mesmoDiaDigest(agoraDt, ultimaExecucao);
    var rodar = false;
    var motivo = '';
    if (!janela) {
      motivo = 'fora-da-janela';
    } else if (ultimaExecucao == null) {
      rodar = true;
      motivo = 'primeira-execucao';
    } else if (mesmo) {
      motivo = 'ja-rodou-hoje';
    } else {
      rodar = true;
      motivo = 'janela-e-novo-dia';
    }
    return ResultadoAgendamentoDigest(
      ok: true,
      codigo: '',
      erro: '',
      rodar: rodar,
      motivo: motivo,
      agora: agoraDt,
      ultimaExecucao: ultimaExecucao,
      naJanela: janela,
      mesmoDia: mesmo,
    );
  } catch (e) {
    return ResultadoAgendamentoDigest(
      ok: false,
      codigo: 'digest',
      erro: e.toString(),
      rodar: false,
      motivo: '',
      agora: null,
      ultimaExecucao: null,
      naJanela: false,
      mesmoDia: false,
    );
  }
}
