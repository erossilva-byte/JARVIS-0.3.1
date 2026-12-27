/// Lembretes condicionais — Dart puro.
///
/// Espelho do `lembretes_condicionais.js` da raiz: um lembrete condicional só
/// avisa quando a condição informada se cumpre (hora do dia, dia da semana,
/// bateria abaixo de um limite ou SSID conectado), respeitando a janela de
/// repetição e pedindo o toque do usuário para executar. Nada roda sozinho.
library;

const tiposCondicaoLembrete = <String>['sempre', 'hora', 'dia', 'bateria', 'rede'];
const limiteLembretesCondicionais = 100;
const janelaPadraoLembreteMs = 60 * 60 * 1000;
const avisoPadraoLembrete = 'Toque para ver';

final _idLembreteRe = RegExp(r'^[A-Za-z0-9_.:-]{1,80}$');

class _ErroLembrete implements Exception {
  _ErroLembrete(this.mensagem, this.codigo);
  final String mensagem;
  final String codigo;
  @override
  String toString() => mensagem;
}

int? _tempoDeLembrete(Object? valor) {
  if (valor == null) return null;
  if (valor is DateTime) return valor.millisecondsSinceEpoch;
  if (valor is num) {
    if (!valor.isFinite || valor < 0) return null;
    return valor.round();
  }
  if (valor is String && valor.trim().isNotEmpty) {
    final ms = int.tryParse(valor.trim());
    if (ms != null) return ms < 0 ? null : ms;
    final dt = DateTime.tryParse(valor.trim());
    return dt?.millisecondsSinceEpoch;
  }
  return null;
}

int? _horaParaMinutos(String? txt) {
  final s = (txt ?? '').trim();
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s);
  if (m == null) return null;
  final h = int.tryParse(m.group(1)!);
  final mi = int.tryParse(m.group(2)!);
  if (h == null || mi == null) return null;
  if (h < 0 || h > 23 || mi < 0 || mi > 59) return null;
  return h * 60 + mi;
}

int _minutosDoDia(DateTime d) => d.hour * 60 + d.minute;
int _diaDaSemana(DateTime d) => d.weekday; // 1=seg..7=dom (Dart)

class CondicaoLembrete {
  const CondicaoLembrete._(this.tipo, this.de, this.ate, this.dias, this.abaixoDe, this.ssid);

  const CondicaoLembrete.sempre() : this._('sempre', null, null, null, null, null);
  const CondicaoLembrete.hora(int de, int ate) : this._('hora', de, ate, null, null, null);
  const CondicaoLembrete.dia(List<int> dias) : this._('dia', null, null, dias, null, null);
  const CondicaoLembrete.bateria(num abaixoDe) : this._('bateria', null, null, null, abaixoDe, null);
  const CondicaoLembrete.rede(String ssid) : this._('rede', null, null, null, null, ssid);

  final String tipo;
  final int? de;
  final int? ate;
  final List<int>? dias;
  final num? abaixoDe;
  final String? ssid;

  Map<String, Object?> paraMapa() {
    if (tipo == 'sempre') return <String, Object?>{'tipo': 'sempre'};
    if (tipo == 'hora') return <String, Object?>{'tipo': 'hora', 'de': de, 'ate': ate};
    if (tipo == 'dia') return <String, Object?>{'tipo': 'dia', 'dias': dias};
    if (tipo == 'bateria') return <String, Object?>{'tipo': 'bateria', 'abaixoDe': abaixoDe};
    if (tipo == 'rede') return <String, Object?>{'tipo': 'rede', 'ssid': ssid};
    return <String, Object?>{'tipo': tipo};
  }
}

class LembreteCondicional {
  const LembreteCondicional({
    required this.id,
    required this.texto,
    required this.condicao,
    this.ativa = true,
    this.ultimaEm,
    this.criadaEm,
    this.janelaMs = janelaPadraoLembreteMs,
    this.aviso = avisoPadraoLembrete,
  });

  final String id;
  final String texto;
  final CondicaoLembrete condicao;
  final bool ativa;
  final DateTime? ultimaEm;
  final DateTime? criadaEm;
  final int janelaMs;
  final String aviso;

  LembreteCondicional copiarCom({DateTime? ultimaEm}) => LembreteCondicional(
        id: id,
        texto: texto,
        condicao: condicao,
        ativa: ativa,
        ultimaEm: ultimaEm ?? this.ultimaEm,
        criadaEm: criadaEm,
        janelaMs: janelaMs,
        aviso: aviso,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'texto': texto,
        'condicao': condicao.paraMapa(),
        'ativa': ativa,
        'ultimaEm': ultimaEm?.millisecondsSinceEpoch,
        'criadaEm': criadaEm?.millisecondsSinceEpoch,
        'janelaMs': janelaMs,
        'aviso': aviso,
      };
}

class ResultadoLembretes {
  const ResultadoLembretes({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.lembretes,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final List<LembreteCondicional> lembretes;
}

class EventoLembrete {
  const EventoLembrete({
    required this.lembreteId,
    required this.texto,
    required this.aviso,
  });

  final String lembreteId;
  final String texto;
  final String aviso;

  bool get executarAutomaticamente => false;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'lembreteId': lembreteId,
        'texto': texto,
        'aviso': aviso,
        'executarAutomaticamente': false,
      };
}

class ResultadoAvaliacaoLembretes {
  const ResultadoAvaliacaoLembretes({
    required this.ok,
    required this.codigo,
    required this.erro,
    this.agora,
    required this.eventos,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final DateTime? agora;
  final List<EventoLembrete> eventos;
}

CondicaoLembrete _validarCondicao(Object? c) {
  if (c is! Map) throw _ErroLembrete('condicao inválida.', 'condicao');
  final m = Map<String, Object?>.from(c);
  final tipo = m['tipo'];
  if (tipo is! String || !tiposCondicaoLembrete.contains(tipo)) {
    throw _ErroLembrete('tipo de condição inválido: $tipo', 'condicao');
  }
  if (tipo == 'sempre') return const CondicaoLembrete.sempre();
  if (tipo == 'hora') {
    final de = _horaParaMinutos(m['de']?.toString());
    final ate = _horaParaMinutos(m['ate']?.toString());
    if (de == null || ate == null) throw _ErroLembrete('hora inválida: use HH:MM.', 'condicao');
    return CondicaoLembrete.hora(de, ate);
  }
  if (tipo == 'dia') {
    final dias = m['dias'];
    if (dias is! List || dias.isEmpty) throw _ErroLembrete('dias inválidos.', 'condicao');
    final set = <int>[];
    for (final d in dias) {
      if (d is! int || d < 1 || d > 7) throw _ErroLembrete('dia inválido: $d', 'condicao');
      if (!set.contains(d)) set.add(d);
    }
    return CondicaoLembrete.dia(set);
  }
  if (tipo == 'bateria') {
    final lim = m['abaixoDe'];
    if (lim is! num || lim < 0 || lim > 100) throw _ErroLembrete('abaixoDe inválido (0–100).', 'condicao');
    return CondicaoLembrete.bateria(lim);
  }
  if (tipo == 'rede') {
    final ssid = (m['ssid'] ?? '').toString().trim();
    if (ssid.isEmpty || ssid.length > 64) throw _ErroLembrete('ssid inválido.', 'condicao');
    return CondicaoLembrete.rede(ssid);
  }
  throw _ErroLembrete('condição não suportada.', 'condicao');
}

LembreteCondicional _normalizarLembrete(Object? bruto, int indice, Set<String> vistos) {
  if (bruto is! Map) throw _ErroLembrete('Lembrete[$indice] inválido.', 'lembrete');
  final m = Map<String, Object?>.from(bruto);
  final id = (m['id'] ?? '').toString().trim();
  if (!_idLembreteRe.hasMatch(id)) throw _ErroLembrete('lembrete[$indice].id inválido.', 'lembrete');
  if (!vistos.add(id)) throw _ErroLembrete('Lembrete repetido: $id', 'repetido');
  final texto = (m['texto'] ?? '').toString().trim();
  if (texto.isEmpty || texto.length > 300) throw _ErroLembrete('lembrete[$indice].texto inválido.', 'lembrete');
  final condicao = _validarCondicao(m['condicao']);
  var ativa = true;
  if (m['ativa'] != null) {
    if (m['ativa'] is! bool) throw _ErroLembrete('lembrete[$indice].ativa inválido.', 'lembrete');
    ativa = m['ativa'] as bool;
  }
  DateTime? ultimaEm;
  if (m['ultimaEm'] != null) {
    final ms = _tempoDeLembrete(m['ultimaEm']);
    if (ms == null) throw _ErroLembrete('lembrete[$indice].ultimaEm inválido.', 'lembrete');
    ultimaEm = DateTime.fromMillisecondsSinceEpoch(ms);
  }
  DateTime? criadaEm;
  if (m['criadaEm'] != null) {
    final ms = _tempoDeLembrete(m['criadaEm']);
    if (ms == null) throw _ErroLembrete('lembrete[$indice].criadaEm inválido.', 'lembrete');
    criadaEm = DateTime.fromMillisecondsSinceEpoch(ms);
  }
  var janelaMs = janelaPadraoLembreteMs;
  if (m['janelaMs'] != null) {
    if (m['janelaMs'] is! num) throw _ErroLembrete('lembrete[$indice].janelaMs inválido.', 'lembrete');
    final n = (m['janelaMs'] as num).toDouble();
    if (!n.isFinite || n < 0) throw _ErroLembrete('lembrete[$indice].janelaMs inválido.', 'lembrete');
    janelaMs = n.round();
  }
  var aviso = avisoPadraoLembrete;
  if (m['aviso'] != null) {
    aviso = m['aviso'].toString().trim();
    if (aviso.isEmpty) aviso = avisoPadraoLembrete;
    if (aviso.length > 120) throw _ErroLembrete('lembrete[$indice].aviso muito longo.', 'lembrete');
  }
  return LembreteCondicional(
    id: id,
    texto: texto,
    condicao: condicao,
    ativa: ativa,
    ultimaEm: ultimaEm,
    criadaEm: criadaEm,
    janelaMs: janelaMs,
    aviso: aviso,
  );
}

ResultadoLembretes validarLembretesCondicionais(Object? bruto) {
  try {
    final lista = bruto is List
        ? bruto
        : (bruto is Map ? bruto['lembretes'] : null);
    if (lista is! List) throw _ErroLembrete('Lembretes inválidos: esperado lista.', 'lembrete');
    if (lista.length > limiteLembretesCondicionais) {
      throw _ErroLembrete('Passou de $limiteLembretesCondicionais lembretes.', 'limite');
    }
    final vistos = <String>{};
    final out = <LembreteCondicional>[];
    for (var i = 0; i < lista.length; i++) {
      out.add(_normalizarLembrete(lista[i], i, vistos));
    }
    return ResultadoLembretes(ok: true, codigo: '', erro: '', lembretes: out);
  } on _ErroLembrete catch (e) {
    return ResultadoLembretes(ok: false, codigo: e.codigo, erro: e.mensagem, lembretes: const <LembreteCondicional>[]);
  } catch (e) {
    return ResultadoLembretes(ok: false, codigo: 'lembrete', erro: e.toString(), lembretes: const <LembreteCondicional>[]);
  }
}

bool condicaoCumpridaLembrete(LembreteCondicional lembrete, {DateTime? agora, int? bateria, String? ssid}) {
  final c = lembrete.condicao;
  if (c.tipo == 'sempre') return true;
  if (c.tipo == 'hora') {
    if (agora == null) return false;
    final min = _minutosDoDia(agora);
    final de = c.de!, ate = c.ate!;
    if (de <= ate) return min >= de && min <= ate;
    return min >= de || min <= ate;
  }
  if (c.tipo == 'dia') {
    if (agora == null) return false;
    return c.dias!.contains(_diaDaSemana(agora));
  }
  if (c.tipo == 'bateria') {
    if (bateria == null) return false;
    return bateria < c.abaixoDe!;
  }
  if (c.tipo == 'rede') {
    final s = (ssid ?? '').trim().toLowerCase();
    if (s.isEmpty) return false;
    return s == c.ssid!.trim().toLowerCase();
  }
  return false;
}

ResultadoAvaliacaoLembretes avaliarLembretesCondicionais(
  List<LembreteCondicional> lembretes, {
  DateTime? agora,
  int? bateria,
  String? ssid,
}) {
  try {
    final quando = agora ?? DateTime.now();
    final eventos = <EventoLembrete>[];
    for (final l in lembretes) {
      if (!l.ativa) continue;
      if (!condicaoCumpridaLembrete(l, agora: quando, bateria: bateria, ssid: ssid)) continue;
      if (l.ultimaEm != null) {
        final decorrido = quando.difference(l.ultimaEm!).inMilliseconds;
        if (decorrido < l.janelaMs) continue;
      }
      eventos.add(EventoLembrete(lembreteId: l.id, texto: l.texto, aviso: l.aviso));
    }
    return ResultadoAvaliacaoLembretes(ok: true, codigo: '', erro: '', agora: quando, eventos: eventos);
  } catch (e) {
    return ResultadoAvaliacaoLembretes(ok: false, codigo: 'lembrete', erro: e.toString(), agora: null, eventos: const <EventoLembrete>[]);
  }
}

List<LembreteCondicional> marcarDisparadoLembrete(
  List<LembreteCondicional> lembretes,
  String id,
  DateTime quando,
) {
  final alvo = id.trim();
  return lembretes
      .map((l) => l.id == alvo ? l.copiarCom(ultimaEm: quando) : l)
      .toList();
}

String textoDoAvisoLembrete(EventoLembrete evento) {
  if (evento.lembreteId.isEmpty) return '';
  final partes = <String>['Lembrete: ${evento.texto}'];
  if (evento.aviso.isNotEmpty) partes.add(evento.aviso);
  return '${partes.join(' — ')}.';
}
