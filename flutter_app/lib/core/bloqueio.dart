/// Bloqueio — Dart puro (política do PIN e espera progressiva).
library;

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

const tamanhoMinBloqueio = 4;
const tamanhoMaxBloqueio = 8;
const tentativasAntesDeEsperaBloqueio = 5;
const esperaBaseSegBloqueio = 30;
const esperaMaxSegBloqueio = 900;
const iteracoesBloqueio = 120000;
const prefixoPinBloqueio = 'pin|';
const bytesSalBloqueio = 16;
const bytesHashBloqueio = 32;

const Map<String, String> mensagensBloqueio = <String, String>{
  'ok': 'PIN aceito.',
  'curto': 'O PIN precisa ter pelo menos 4 dígitos.',
  'longo': 'O PIN pode ter no máximo 8 dígitos.',
  'naoNumerico': 'O PIN aceita somente números.',
  'repetido': 'Não use o mesmo dígito repetido; isso é adivinhado em segundos.',
  'sequencia': 'Não use sequência de dígitos (1234, 9876); isso é adivinhado em segundos.',
  'comum': 'Esse PIN é um dos mais usados do mundo. Escolha outro.',
};

const Set<String> pinsComunsBloqueio = <String>{
  '1234', '4321', '1212', '2121', '1122', '2211', '0000', '1111', '2222',
  '3333', '4444', '5555', '6666', '7777', '8888', '9999', '1010', '0101',
  '1230', '0852', '1379', '2468', '1357', '2580', '1590', '2000', '2020',
  '6969', '101112', '123123', '112233', '654321', '111222', '147258',
};

String mensagemPoliticaBloqueio(String codigo) => mensagensBloqueio[codigo] ?? mensagensBloqueio['curto']!;

Map<String, Object?> avaliarPinBloqueio(Object? pin) {
  final limpo = (pin ?? '').toString().trim();
  String codigo = 'ok';
  if (limpo.isEmpty) {
    codigo = 'curto';
  } else if (!RegExp(r'^\d+$').hasMatch(limpo)) codigo = 'naoNumerico';
  else if (limpo.length < tamanhoMinBloqueio) codigo = 'curto';
  else if (limpo.length > tamanhoMaxBloqueio) codigo = 'longo';
  else {
    if (limpo.split('').toSet().length == 1) codigo = 'repetido';
  }
  if (codigo == 'ok') {
    var crescente = true;
    var decrescente = true;
    for (var j = 1; j < limpo.length; j++) {
      final anterior = int.parse(limpo[j - 1]);
      final atual = int.parse(limpo[j]);
      if (atual != anterior + 1) crescente = false;
      if (atual != anterior - 1) decrescente = false;
    }
    if (crescente || decrescente) {
      codigo = 'sequencia';
    } else if (pinsComunsBloqueio.contains(limpo)) codigo = 'comum';
  }
  return <String, Object?>{'ok': codigo == 'ok', 'codigo': codigo, 'mensagem': mensagemPoliticaBloqueio(codigo)};
}

int esperaDeBloqueiosBloqueio(int bloqueios) {
  final n = (bloqueios < 0 ? 0 : (bloqueios > 10 ? 10 : bloqueios));
  final v = esperaBaseSegBloqueio * (1 << n);
  return v > esperaMaxSegBloqueio ? esperaMaxSegBloqueio : v;
}

String formatarEsperaBloqueio(int segundos) {
  final s = segundos < 0 ? 0 : segundos;
  if (s == 0) return 'imediatamente';
  if (s < 60) return '$s s';
  final minutos = (s / 60).round();
  return minutos == 1 ? '1 minuto' : '$minutos minutos';
}

Map<String, Object?> configPadraoBloqueio() => <String, Object?>{
  'ativo': false,
  'tentativas': 0,
  'bloqueios': 0,
  'bloqueadoAte': 0,
  'esperaSeg': 0,
};

Map<String, Object?> normalizarConfigBloqueio(Map<String, Object?>? bruto) {
  final o = (bruto != null) ? bruto : <String, Object?>{};
  int inteiro(Object? v, int min, int max, int reserva) {
    final n = (v is num) ? v.toInt() : int.tryParse((v ?? '').toString());
    if (n == null || !n.isFinite) return reserva;
    if (n < min) return min;
    if (n > max) return max;
    return n;
  }

  final ate = (o['bloqueadoAte'] is num) ? (o['bloqueadoAte'] as num).toInt() : 0;
  return <String, Object?>{
    'ativo': o['ativo'] == true,
    'tentativas': inteiro(o['tentativas'], 0, tentativasAntesDeEsperaBloqueio, 0),
    'bloqueios': inteiro(o['bloqueios'], 0, 10, 0),
    'bloqueadoAte': ate > 0 ? ate : 0,
    'esperaSeg': 0,
  };
}

int restanteDeEsperaBloqueio(Map<String, Object?> config, int agora) {
  final ate = (config['bloqueadoAte'] is num) ? (config['bloqueadoAte'] as num).toInt() : 0;
  if (ate == 0) return 0;
  final resta = ate - agora;
  return resta > 0 ? (resta / 1000).ceil() : 0;
}

bool bloqueadoEmBloqueio(Map<String, Object?> config, int agora) =>
    restanteDeEsperaBloqueio(config, agora) > 0;

Map<String, Object?> avaliarTentativaBloqueio(Map<String, Object?> opcoes) {
  final o = opcoes;
  final config = normalizarConfigBloqueio(o['config'] is Map ? Map<String, Object?>.from(o['config'] as Map) : null);
  final agora = (o['agora'] is num) ? (o['agora'] as num).toInt() : DateTime.now().millisecondsSinceEpoch;
  final resta = restanteDeEsperaBloqueio(config, agora);
  if (resta > 0) {
    return <String, Object?>{
      'ok': false,
      'bloquado': true,
      'mensagem': 'Muitas tentativas. Aguarde ${formatarEsperaBloqueio(resta)} antes de tentar de novo.',
      'config': config,
      'esperaSeg': resta,
    };
  }
  final pinCorreto = o['pinCorreto'] == true;
  if (pinCorreto) {
    return <String, Object?>{
      'ok': true,
      'bloqueado': false,
      'mensagem': 'Desbloqueado.',
      'config': <String, Object?>{
        'ativo': config['ativo'],
        'tentativas': 0,
        'bloqueios': 0,
        'bloqueadoAte': 0,
      },
      'esperaSeg': 0,
    };
  }
  final falhas = (config['tentativas'] as int) + 1;
  if (falhas >= tentativasAntesDeEsperaBloqueio) {
    final espera = esperaDeBloqueiosBloqueio(config['bloqueios'] as int);
    return <String, Object?>{
      'ok': false,
      'bloqueado': true,
      'mensagem': 'PIN incorreto. Aguarde ${formatarEsperaBloqueio(espera)} antes de tentar de novo.',
      'config': <String, Object?>{
        'ativo': config['ativo'],
        'tentativas': 0,
        'bloqueios': ((config['bloqueios'] as int) + 1).clamp(0, 10),
        'bloqueadoAte': agora + espera * 1000,
      },
      'esperaSeg': espera,
    };
  }
  final restantes = tentativasAntesDeEsperaBloqueio - falhas;
  return <String, Object?>{
    'ok': false,
    'bloqueado': false,
    'mensagem': 'PIN incorreto. ${restantes == 1 ? 'Resta 1 tentativa' : 'Restam $restantes tentativas'}.',
    'config': <String, Object?>{
      'ativo': config['ativo'],
      'tentativas': falhas,
      'bloqueios': config['bloqueios'],
      'bloqueadoAte': 0,
    },
    'esperaSeg': 0,
  };
}

String hexDeBloqueio(List<int> bytes) {
  final sb = StringBuffer();
  for (final b in bytes) {
    sb.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

List<int>? bytesDeHexBloqueio(String hex) {
  final limpo = hex.trim().toLowerCase();
  if (limpo.isEmpty || limpo.length.isOdd || !RegExp(r'^[0-9a-f]+$').hasMatch(limpo)) return null;
  final saida = <int>[];
  for (var i = 0; i < limpo.length; i += 2) {
    saida.add(int.parse(limpo.substring(i, i + 2), radix: 16));
  }
  return saida;
}

List<int> derivarPinBloqueio(String pin, List<int> sal, {int iteracoes = iteracoesBloqueio}) {
  if (iteracoes < 1) throw ArgumentError('iterações precisam ser positivas');
  final bloco = <int>[...sal, 0, 0, 0, 1];
  var u = Hmac(sha256, utf8.encode(pin)).convert(bloco).bytes;
  final saida = List<int>.from(u);
  for (var i = 1; i < iteracoes; i++) {
    u = Hmac(sha256, utf8.encode(pin)).convert(u).bytes;
    for (var j = 0; j < saida.length; j++) {
      saida[j] ^= u[j];
    }
  }
  return saida.sublist(0, bytesHashBloqueio < saida.length ? bytesHashBloqueio : saida.length);
}

bool compararDigestBloqueio(List<int> a, List<int> b) {
  if (a.isEmpty || a.length != b.length) return false;
  var diferenca = 0;
  for (var i = 0; i < a.length; i++) {
    diferenca |= a[i] ^ b[i];
  }
  return diferenca == 0;
}

String empacotarDigestBloqueio(String salHex, String digestHex) => 'pbkdf2\$$salHex\$$digestHex';

Map<String, Object?>? separarDigestBloqueio(String valor) {
  final partes = valor.split('\$');
  if (partes.length != 3 || partes[0] != 'pbkdf2') return null;
  final sal = bytesDeHexBloqueio(partes[1]);
  final digest = bytesDeHexBloqueio(partes[2]);
  if (sal == null || sal.length != bytesSalBloqueio || digest == null || digest.length != bytesHashBloqueio) return null;
  return <String, Object?>{'sal': sal, 'digest': digest, 'salHex': partes[1], 'digestHex': partes[2]};
}

List<int> novoSalBloqueio(Random random) =>
    List<int>.generate(bytesSalBloqueio, (_) => random.nextInt(256));
