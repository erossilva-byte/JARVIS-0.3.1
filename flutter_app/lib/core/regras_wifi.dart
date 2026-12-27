/// Regras por chegada em Wi-Fi (e lembretes condicionais) — Dart puro.
///
/// Espelho do `regras_wifi.js` da raiz: valida as regras, detecta a chegada
/// comparando o SSID anterior com o atual e devolve um aviso "toque para
/// executar". Nada roda sozinho e nada usa permissão de localização: o SSID
/// conectado já chega pela camada de plataforma; a execução fica com quem
/// recebe o aviso.
///
/// Regras:
///  - SSID é comparado sem diferenciar caixa e sem espaços nas pontas;
///  - só dispara na transição (SSID anterior diferente do atual); chegar de
///    "sem rede" para o Wi-Fi da regra conta como chegada;
///  - primeira leitura (SSID anterior desconhecido) não dispara;
///  - SSID atual vazio (sem Wi-Fi) não dispara nada;
///  - janela de repetição (60 s por padrão) usa `ultimaEm` da regra;
///  - `marcarExecutada` devolve lista nova, sem modificar a recebida;
///  - o aviso nunca executa a rotina: quem executa é o toque do usuário.
library;

const tipoRegraWifi = 'wifi';
const limiteRegrasWifi = 100;
const janelaPadraoRegrasWifiMs = 60 * 1000;
const avisoPadraoRegrasWifi = 'Toque para executar';

final _idRe = RegExp(r'^[A-Za-z0-9_.:-]{1,80}$');
final _controlaRe = RegExp(r'[\u0000-\u001f\u007f]');
const _camposRegra = <String>[
  'id', 'tipo', 'ssid', 'rotinaId', 'texto', 'ativa', 'ultimaEm', 'criadaEm'
];

class _ErroRegra implements Exception {
  _ErroRegra(this.mensagem, this.codigo);
  final String mensagem;
  final String codigo;
  @override
  String toString() => mensagem;
}

/// Uma regra de chegada em Wi-Fi.
class RegraWifi {
  const RegraWifi({
    required this.id,
    required this.ssid,
    this.rotinaId,
    this.texto = '',
    this.ativa = true,
    this.ultimaEm,
    this.criadaEm,
  });

  final String id;
  final String ssid;
  final int? rotinaId;
  final String texto;
  final bool ativa;
  final DateTime? ultimaEm;
  final DateTime? criadaEm;

  RegraWifi copiarCom({DateTime? ultimaEm}) => RegraWifi(
        id: id,
        ssid: ssid,
        rotinaId: rotinaId,
        texto: texto,
        ativa: ativa,
        ultimaEm: ultimaEm ?? this.ultimaEm,
        criadaEm: criadaEm,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'tipo': tipoRegraWifi,
        'ssid': ssid,
        'rotinaId': rotinaId,
        'texto': texto,
        'ativa': ativa,
        'ultimaEm': ultimaEm?.millisecondsSinceEpoch,
        'criadaEm': criadaEm?.millisecondsSinceEpoch,
      };
}

class ResultadoRegrasWifi {
  const ResultadoRegrasWifi({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.regras,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final List<RegraWifi> regras;
}

DateTime? _tempoDe(Object? valor) {
  if (valor == null) return null;
  if (valor is DateTime) return valor;
  if (valor is num) {
    if (!valor.isFinite || valor < 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(valor.round());
  }
  if (valor is String && valor.trim().isNotEmpty) {
    final ms = int.tryParse(valor.trim());
    if (ms != null) return ms < 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms);
    return DateTime.tryParse(valor.trim());
  }
  return null;
}

RegraWifi _normalizarRegra(Object? bruto, int indice, Set<String> vistos) {
  if (bruto is! Map) throw _ErroRegra('Regra[$indice] inválida.', 'regra');
  final m = Map<String, Object?>.from(bruto);
  for (final chave in m.keys) {
    if (!_camposRegra.contains(chave)) {
      throw _ErroRegra('Campo desconhecido em regra[$indice]: “$chave”.', 'regra');
    }
  }
  final id = m['id'] is String ? (m['id'] as String).trim() : '';
  if (!_idRe.hasMatch(id)) throw _ErroRegra('regra[$indice].id inválido.', 'regra');
  if (!vistos.add(id)) throw _ErroRegra('Regra repetida: $id.', 'repetida');
  if (m['tipo'] != null && m['tipo'] != tipoRegraWifi) {
    throw _ErroRegra('regra[$indice].tipo inválido: use "$tipoRegraWifi".', 'tipo');
  }
  final ssid = m['ssid'] is String ? (m['ssid'] as String).trim() : '';
  if (ssid.isEmpty) throw _ErroRegra('regra[$indice].ssid não pode ficar vazio.', 'regra');
  if (ssid.length > 64) throw _ErroRegra('regra[$indice].ssid passou de 64 caracteres.', 'limite');
  if (_controlaRe.hasMatch(ssid)) {
    throw _ErroRegra('regra[$indice].ssid contém caractere de controle.', 'regra');
  }

  int? rotinaId;
  if (m['rotinaId'] != null) {
    final r = m['rotinaId'];
    if (r is! int || r < 1) throw _ErroRegra('regra[$indice].rotinaId inválido.', 'regra');
    rotinaId = r;
  }
  var texto = '';
  if (m['texto'] != null) {
    if (m['texto'] is! String) throw _ErroRegra('regra[$indice].texto deve ser texto.', 'regra');
    texto = (m['texto'] as String).trim();
    if (texto.length > 300) {
      throw _ErroRegra('regra[$indice].texto passou de 300 caracteres.', 'limite');
    }
    if (_controlaRe.hasMatch(texto)) {
      throw _ErroRegra('regra[$indice].texto contém caractere de controle.', 'regra');
    }
  }
  if (rotinaId == null && texto.isEmpty) {
    throw _ErroRegra('regra[$indice] precisa de rotinaId ou de texto para avisar.', 'regra');
  }
  var ativa = true;
  if (m['ativa'] != null) {
    if (m['ativa'] is! bool) {
      throw _ErroRegra('regra[$indice].ativa deve ser verdadeiro ou falso.', 'regra');
    }
    ativa = m['ativa'] as bool;
  }
  DateTime? ultimaEm;
  if (m['ultimaEm'] != null) {
    ultimaEm = _tempoDe(m['ultimaEm']);
    if (ultimaEm == null) throw _ErroRegra('regra[$indice].ultimaEm inválido.', 'regra');
  }
  DateTime? criadaEm;
  if (m['criadaEm'] != null) {
    criadaEm = _tempoDe(m['criadaEm']);
    if (criadaEm == null) throw _ErroRegra('regra[$indice].criadaEm inválido.', 'regra');
  }
  return RegraWifi(
    id: id,
    ssid: ssid,
    rotinaId: rotinaId,
    texto: texto,
    ativa: ativa,
    ultimaEm: ultimaEm,
    criadaEm: criadaEm,
  );
}

/// Valida a lista de regras (ou `{ regras: [...] }`). Nunca lança.
ResultadoRegrasWifi validarRegrasWifi(Object? bruto) {
  try {
    final lista = bruto is List ? bruto : (bruto is Map ? bruto['regras'] : null);
    if (lista is! List) throw _ErroRegra('Regras inválidas: esperado lista.', 'regra');
    if (lista.length > limiteRegrasWifi) {
      throw _ErroRegra('Passou de $limiteRegrasWifi regras.', 'limite');
    }
    final vistos = <String>{};
    final regras = <RegraWifi>[];
    for (var i = 0; i < lista.length; i++) {
      regras.add(_normalizarRegra(lista[i], i, vistos));
    }
    return ResultadoRegrasWifi(ok: true, codigo: '', erro: '', regras: regras);
  } on _ErroRegra catch (e) {
    return ResultadoRegrasWifi(ok: false, codigo: e.codigo, erro: e.mensagem, regras: const <RegraWifi>[]);
  } catch (e) {
    return ResultadoRegrasWifi(ok: false, codigo: 'regra', erro: e.toString(), regras: const <RegraWifi>[]);
  }
}

bool ssidIgualWifi(Object? a, Object? b) =>
    (a ?? '').toString().trim().toLowerCase() == (b ?? '').toString().trim().toLowerCase();

class EventoChegadaWifi {
  const EventoChegadaWifi({
    required this.regraId,
    required this.ssid,
    this.rotinaId,
    this.texto = '',
    this.aviso = avisoPadraoRegrasWifi,
  });

  final String regraId;
  final String ssid;
  final int? rotinaId;
  final String texto;
  final String aviso;

  /// Sempre falso: o aviso pede o toque do usuário.
  bool get executarAutomaticamente => false;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'regraId': regraId,
        'rotinaId': rotinaId,
        'texto': texto,
        'ssid': ssid,
        'aviso': aviso,
        'executarAutomaticamente': false,
      };
}

class ResultadoChegadaWifi {
  const ResultadoChegadaWifi({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.motivo,
    required this.ssid,
    required this.eventos,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final String motivo;
  final String ssid;
  final List<EventoChegadaWifi> eventos;
}

/// Avalia uma mudança de Wi-Fi.
///
/// `ssidAnterior` nulo = primeira leitura (desconhecido) e não dispara;
/// `ssidAtual` vazio = sem Wi-Fi.
ResultadoChegadaWifi avaliarChegadaWifi(
  List<RegraWifi> regras, {
  required String? ssidAnterior,
  required String ssidAtual,
  DateTime? agora,
  int janelaMs = janelaPadraoRegrasWifiMs,
}) {
  try {
    if (janelaMs < 0) throw _ErroRegra('janelaMs inválido.', 'opcoes');
    final quando = agora ?? DateTime.now();
    final atual = ssidAtual.trim();
    if (atual.isEmpty) {
      return const ResultadoChegadaWifi(
          ok: true, codigo: '', erro: '', motivo: 'sem-rede', ssid: '', eventos: <EventoChegadaWifi>[]);
    }
    if (ssidAnterior == null) {
      return ResultadoChegadaWifi(
          ok: true, codigo: '', erro: '', motivo: 'primeira-leitura', ssid: atual, eventos: const <EventoChegadaWifi>[]);
    }
    final anterior = ssidAnterior.trim();
    if (anterior.isNotEmpty && ssidIgualWifi(anterior, atual)) {
      return ResultadoChegadaWifi(
          ok: true, codigo: '', erro: '', motivo: 'mesma-rede', ssid: atual, eventos: const <EventoChegadaWifi>[]);
    }
    final eventos = <EventoChegadaWifi>[];
    for (final regra in regras) {
      if (!regra.ativa || !ssidIgualWifi(regra.ssid, atual)) continue;
      final ultima = regra.ultimaEm;
      if (ultima != null && quando.difference(ultima).inMilliseconds < janelaMs) continue;
      eventos.add(EventoChegadaWifi(
        regraId: regra.id,
        ssid: atual,
        rotinaId: regra.rotinaId,
        texto: regra.texto,
        aviso: avisoPadraoRegrasWifi,
      ));
    }
    return ResultadoChegadaWifi(
        ok: true, codigo: '', erro: '', motivo: 'chegada', ssid: atual, eventos: eventos);
  } on _ErroRegra catch (e) {
    return ResultadoChegadaWifi(
        ok: false, codigo: e.codigo, erro: e.mensagem, motivo: '', ssid: '', eventos: const <EventoChegadaWifi>[]);
  }
}

/// Texto do aviso para a notificação “tocar para executar”.
String textoDoAvisoWifi(EventoChegadaWifi evento) {
  final partes = <String>['Chegou em "${evento.ssid}"'];
  if (evento.rotinaId != null) {
    partes.add('toque para executar a rotina ${evento.rotinaId}');
  } else {
    partes.add('toque para ver: ${evento.texto}');
  }
  return '${partes.join(': ')}.';
}

/// Devolve lista nova com `ultimaEm` atualizado na regra indicada (sem modificar a original).
List<RegraWifi> marcarExecutadaWifi(List<RegraWifi> regras, String id, DateTime quando) {
  final alvo = id.trim();
  return regras
      .map((regra) => regra.id == alvo ? regra.copiarCom(ultimaEm: quando) : regra)
      .toList();
}
