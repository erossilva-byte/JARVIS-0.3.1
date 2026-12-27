/// Modo Pilot — Dart puro.
library;

const List<String> acoesSensiveisPilot = <String>['apagar', 'enviar', 'confirmar-pagamento', 'desligar', 'formatar'];

const List<String> pacotesBloqueadosPilot = <String>[
  'com.nu.production', 'com.itau', 'br.com.bradesco', 'com.santander',
  'br.com.caixa', 'com.picpay', 'com.mercadopago', 'com.paypal',
  'com.lastpass', 'com.onepassword', 'com.x8bit.bitwarden',
  'com.google.android.apps.authenticator2', 'com.microsoft.authenticator',
  'com.authy', 'com.pagseguro', 'br.com.bb', 'com.bradescoseguros',
];

const List<String> palavrasBloqueadasPilot = <String>[
  'banco', 'bancos', 'bank', 'banking', 'nubank', 'nu bank', 'itau', 'bradesco',
  'santander', 'caixa economica', 'picpay', 'mercado pago', 'mercadopago',
  'pagseguro', 'paypal', 'pix', 'stone', 'infinitepay', 'senha', 'senhas',
  'password', 'passwords', 'gerenciador de senhas', 'cofre', 'keystore',
  'autenticador', 'authenticator', '1password', 'bitwarden', 'lastpass',
  'totp', 'cvv', 'cartao de credito', 'cartao de debito',
];

String _normalizarPilot(Object? v) {
  var s = (v ?? '').toString();
  // NFD remove acentos
  const acentos = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const sem = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = acentos.indexOf(ch);
    buf.write(i >= 0 ? sem[i] : ch);
  }
  return buf.toString().toLowerCase().trim();
}

final RegExp _rePalavrasPilot = RegExp(
  '(?:^|[^a-z0-9])(?:${palavrasBloqueadasPilot.map(RegExp.escape).join('|')})(?:[^a-z0-9]|\$)',
);

List<Object?> _alvosDaAcaoPilot(Map<String, Object?> acao) {
  final lista = <Object?>[acao['pacote'], acao['app'], acao['aplicativo'], acao['alvo'], acao['nome']];
  final tipo = (acao['tipo'] ?? '').toString();
  if (tipo == 'digitar' || tipo == 'preencher' || tipo == 'colar') {
    lista.add(acao['campo']);
  }
  return lista.where((x) => x != null && x.toString().trim().isNotEmpty).toList();
}

String motivoBloqueioPilot(Map<String, Object?> acao) {
  final alvos = _alvosDaAcaoPilot(acao);
  for (final alvo in alvos) {
    final bruto = alvo.toString();
    final n = _normalizarPilot(bruto);
    if (n.isEmpty) continue;
    for (final p in pacotesBloqueadosPilot) {
      if (n == p || n.startsWith('$p.')) {
        return 'app-bloqueado: $bruto (banco, pagamento ou senha)';
      }
    }
    if (_rePalavrasPilot.hasMatch(n)) {
      return 'app-bloqueado: $bruto (banco, pagamento ou senha)';
    }
  }
  return '';
}

bool appBloqueadoPilot(Map<String, Object?> acao) => motivoBloqueioPilot(acao).isNotEmpty;

bool ehSensivelPilot(Map<String, Object?> acao) => acoesSensiveisPilot.contains(acao['tipo']);

class Pilot {
  final List<Map<String, Object?>> _fila = <Map<String, Object?>>[];
  String _estado = 'ocioso';
  Map<String, Object?>? _atual;
  final List<Map<String, Object?>> _historico = <Map<String, Object?>>[];
  final Object? Function(Map<String, Object?> acao) executor;
  final Object? Function(Map<String, Object?> acao, Object? resultado)? verificador;

  Pilot({Object? Function(Map<String, Object?> acao)? executor, this.verificador})
      : executor = executor ?? ((a) => true);

  String get estado => _estado;
  int get filaRestante => _fila.length;
  List<Map<String, Object?>> historico() => _historico.map((e) => Map<String, Object?>.from(e)).toList();

  bool enfileirar(Map<String, Object?> acao) {
    if (acao['tipo'] == null) return false;
    final motivo = motivoBloqueioPilot(acao);
    if (motivo.isNotEmpty) {
      _historico.add(<String, Object?>{
        'acao': Map<String, Object?>.from(acao),
        'resultado': null,
        'confirmado': false,
        'bloqueado': true,
        'provado': false,
        'estado': 'bloqueado',
        'motivo': motivo,
      });
      return false;
    }
    _fila.add(Map<String, Object?>.from(acao));
    if (_estado == 'ocioso' || _estado == 'concluido') _estado = 'executando';
    return true;
  }

  Map<String, Object?>? _avaliar(Map<String, Object?> acao, Object? resultado) {
    if (resultado == false || resultado == null) {
      return <String, Object?>{'estado': 'falhou', 'provado': false, 'aviso': 'A ação não retornou resultado.'};
    }
    if (resultado is Map) {
      final r = resultado;
      if (r['ok'] == false || r['falhou'] == true || r['erro'] != null) {
        return <String, Object?>{'estado': 'falhou', 'provado': false, 'aviso': 'A ação falhou: ${r['erro'] ?? r['motivo'] ?? 'sem detalhe'}.'};
      }
      if (r['provado'] is bool) {
        final provado = r['provado'] == true;
        return provado
            ? <String, Object?>{'estado': 'provado', 'provado': true}
            : <String, Object?>{'estado': 'nao-provado', 'provado': false, 'aviso': 'Ação executada, mas o resultado não foi comprovado na tela.'};
      }
    }
    if (verificador != null) {
      try {
        final v = verificador!(acao, resultado);
        if (v == true) return <String, Object?>{'estado': 'provado', 'provado': true};
        if (v is Map) {
          final vm = v;
          if (vm['provado'] == true || vm['ok'] == true) return <String, Object?>{'estado': 'provado', 'provado': true};
          if (vm['provado'] == false || vm['ok'] == false) {
            return <String, Object?>{
              'estado': vm['ok'] == false ? 'falhou' : 'nao-provado',
              'provado': false,
              'aviso': (vm['motivo'] ?? 'Ação executada, mas o resultado não foi comprovado na tela.').toString(),
            };
          }
        }
      } catch (_) {}
    }
    return <String, Object?>{'estado': 'nao-provado', 'provado': false, 'aviso': 'Ação executada, mas o resultado não foi comprovado na tela.'};
  }

  Map<String, Object?>? proximo() {
    if (_estado == 'parado') return null;
    if (_fila.isEmpty) {
      if (_estado != 'parado') _estado = 'concluido';
      _atual = null;
      return null;
    }
    _atual = _fila.removeAt(0);
    final motivo = motivoBloqueioPilot(_atual!);
    if (motivo.isNotEmpty) {
      _historico.add(<String, Object?>{
        'acao': Map<String, Object?>.from(_atual!),
        'resultado': null,
        'confirmado': false,
        'bloqueado': true,
        'provado': false,
        'estado': 'bloqueado',
        'motivo': motivo,
      });
      final acaoBloqueada = Map<String, Object?>.from(_atual!);
      _atual = null;
      return <String, Object?>{'acao': acaoBloqueada, 'bloqueado': true, 'motivo': motivo};
    }
    if (ehSensivelPilot(_atual!)) {
      _estado = 'aguardando-confirmacao';
      return <String, Object?>{'acao': Map<String, Object?>.from(_atual!), 'requerConfirmacao': true};
    }
    _estado = 'executando';
    return <String, Object?>{'acao': Map<String, Object?>.from(_atual!), 'requerConfirmacao': false};
  }

  Map<String, Object?> _rodar(Map<String, Object?> acao, bool confirmado) {
    Object? resultado;
    String erro = '';
    try {
      resultado = executor(acao);
    } catch (e) {
      erro = (e is Exception ? e.toString() : e.toString());
      resultado = <String, Object?>{'ok': false, 'erro': erro};
    }
    final av = _avaliar(acao, resultado)!;
    final registro = <String, Object?>{
      'acao': Map<String, Object?>.from(acao),
      'resultado': resultado,
      'confirmado': confirmado,
      'provado': av['provado'],
      'estado': av['estado'],
    };
    if (av['aviso'] != null) registro['aviso'] = av['aviso'];
    _historico.add(registro);
    _atual = null;
    if (av['estado'] == 'falhou') {
      return <String, Object?>{
        'ok': false,
        'falhou': true,
        'resultado': resultado,
        'acao': acao,
        'provado': false,
        'estado': 'falhou',
        'aviso': av['aviso'],
        'erro': erro.isEmpty ? null : erro,
      };
    }
    return <String, Object?>{
      'ok': true,
      'resultado': resultado,
      'acao': acao,
      'provado': av['provado'],
      'estado': av['estado'],
      'aviso': av['aviso'],
    };
  }

  Map<String, Object?> confirmar() {
    if (_estado != 'aguardando-confirmacao' || _atual == null) {
      return <String, Object?>{'ok': false, 'motivo': 'nada a confirmar'};
    }
    final acao = Map<String, Object?>.from(_atual!);
    final motivo = motivoBloqueioPilot(acao);
    if (motivo.isNotEmpty) {
      _historico.add(<String, Object?>{
        'acao': acao,
        'resultado': null,
        'confirmado': false,
        'bloqueado': true,
        'provado': false,
        'estado': 'bloqueado',
        'motivo': motivo,
      });
      _atual = null;
      _estado = _fila.isNotEmpty ? 'executando' : 'concluido';
      return <String, Object?>{'ok': false, 'bloqueado': true, 'motivo': motivo, 'acao': acao, 'provado': false, 'estado': 'bloqueado'};
    }
    _estado = 'executando';
    final r = _rodar(acao, true);
    if (r['estado'] != 'falhou' && _fila.isEmpty) _estado = 'concluido';
    return r;
  }

  Map<String, Object?> cancelar() {
    if (_estado != 'aguardando-confirmacao' || _atual == null) {
      return <String, Object?>{'ok': false, 'motivo': 'nada a cancelar'};
    }
    _historico.add(<String, Object?>{
      'acao': Map<String, Object?>.from(_atual!),
      'resultado': null,
      'confirmado': false,
      'cancelado': true,
      'provado': false,
      'estado': 'cancelado',
    });
    _atual = null;
    _estado = _fila.isNotEmpty ? 'executando' : 'ocioso';
    return <String, Object?>{'ok': true};
  }

  Map<String, Object?> executarProxima() {
    if (_estado == 'parado') return <String, Object?>{'ok': false, 'motivo': 'parado', 'estado': 'parado', 'parado': true};
    if (_estado == 'aguardando-confirmacao' && _atual != null) {
      return <String, Object?>{'ok': true, 'aguardando': true, 'acao': Map<String, Object?>.from(_atual!)};
    }
    final p = proximo();
    if (p == null) return <String, Object?>{'ok': true, 'concluido': true};
    if (p['bloqueado'] == true) {
      return <String, Object?>{'ok': false, 'bloqueado': true, 'motivo': p['motivo'], 'acao': p['acao'], 'provado': false, 'estado': 'bloqueado'};
    }
    if (p['requerConfirmacao'] == true) {
      return <String, Object?>{'ok': true, 'aguardando': true, 'acao': p['acao']};
    }
    final r = _rodar(p['acao'] as Map<String, Object?>, false);
    if (_fila.isEmpty && r['estado'] != 'falhou') _estado = 'concluido';
    return r;
  }

  List<Map<String, Object?>> executarTudo() {
    final resultados = <Map<String, Object?>>[];
    while (_fila.isNotEmpty || _atual != null) {
      if (_estado == 'aguardando-confirmacao' || _estado == 'parado') break;
      final r = executarProxima();
      resultados.add(r);
      if (r['aguardando'] == true || r['concluido'] == true || r['falhou'] == true || r['bloqueado'] == true || r['parado'] == true) break;
    }
    return resultados;
  }

  void pausar() { if (_estado == 'executando') _estado = 'pausado'; }

  void retomar() {
    if (_estado == 'pausado' || _estado == 'parado') {
      _estado = (_fila.isNotEmpty || _atual != null) ? 'executando' : 'ocioso';
    }
  }

  Map<String, Object?> parar() {
    final restantes = _fila.length;
    var cancelouAtual = false;
    if (_atual != null) {
      _historico.add(<String, Object?>{
        'acao': Map<String, Object?>.from(_atual!),
        'resultado': null,
        'confirmado': false,
        'cancelado': true,
        'motivo': 'parado',
        'provado': false,
        'estado': 'cancelado',
      });
      _atual = null;
      cancelouAtual = true;
    }
    _fila.clear();
    _estado = 'parado';
    return <String, Object?>{'ok': true, 'paradas': restantes, 'cancelouAtual': cancelouAtual};
  }

  void resetar() {
    _fila.clear();
    _atual = null;
    _estado = 'ocioso';
    _historico.clear();
  }
}

Pilot criarPilot({Object? Function(Map<String, Object?> acao)? executor, Object? Function(Map<String, Object?> acao, Object? resultado)? verificador}) =>
    Pilot(executor: executor, verificador: verificador);
