/// Rodízio de chaves de API — Dart puro.
library;

class _EntradaRodizioChaves {
  _EntradaRodizioChaves(this.chave);
  final String chave;
  int erros = 0;
  int cooldownAte = 0;
  int usos = 0;
  int ok = 0;
}

class PoolRodizioChaves {
  PoolRodizioChaves(List<Object?> chaves, {int cooldownMs = 60000, int maxErros = 3}) {
    this.cooldownMs = cooldownMs > 0 ? cooldownMs : 60000;
    this.maxErros = maxErros > 0 ? maxErros : 3;
    final lista = chaves.map((c) => c.toString().trim()).where((c) => c.isNotEmpty).toList();
    _estado = lista.map((c) => _EntradaRodizioChaves(c)).toList();
  }

  late int cooldownMs;
  late int maxErros;
  late List<_EntradaRodizioChaves> _estado;
  int _cursor = 0;

  int _agora() => DateTime.now().millisecondsSinceEpoch;

  List<_EntradaRodizioChaves> _disponiveis() {
    final t = _agora();
    for (final e in _estado) {
      if (e.erros >= maxErros && e.cooldownAte <= t) {
        e.erros = 0;
      }
    }
    return _estado.where((e) => e.cooldownAte <= t && e.erros < maxErros).toList();
  }

  String? proxima() {
    final disp = _disponiveis();
    if (disp.isEmpty) return null;
    final escolhida = disp[_cursor % disp.length];
    _cursor = (_cursor + 1) % (disp.isEmpty ? 1 : disp.length);
    escolhida.usos++;
    return escolhida.chave;
  }

  bool reportarSucesso(String chave) {
    _EntradaRodizioChaves? e;
    for (final x in _estado) {
      if (x.chave == chave) {
        e = x;
        break;
      }
    }
    if (e == null) return false;
    e.ok++;
    e.erros = 0;
    e.cooldownAte = 0;
    return true;
  }

  bool reportarErro(String chave, [Object? motivo]) {
    _EntradaRodizioChaves? e;
    for (final x in _estado) {
      if (x.chave == chave) {
        e = x;
        break;
      }
    }
    if (e == null) return false;
    e.erros++;
    if (e.erros >= maxErros) {
      e.cooldownAte = _agora() + cooldownMs;
    }
    return true;
  }

  List<Map<String, Object?>> status() {
    final t = _agora();
    return _estado.map((e) => <String, Object?>{
          'chave': e.chave.length > 6 ? '${e.chave.substring(0, 6)}…' : e.chave,
          'erros': e.erros,
          'usos': e.usos,
          'ok': e.ok,
          'emCooldown': e.cooldownAte > t,
        }).toList();
  }

  void resetar() {
    for (final e in _estado) {
      e.erros = 0;
      e.cooldownAte = 0;
    }
  }


  int get total => _estado.length;
}

PoolRodizioChaves criarPoolRodizioChaves(List<Object?> chaves, {int cooldownMs = 60000, int maxErros = 3}) {
  return PoolRodizioChaves(chaves, cooldownMs: cooldownMs, maxErros: maxErros);
}
