import 'package:shared_preferences/shared_preferences.dart';

/// Guarda se o celular aceita pedidos vindos do túnel (Tailscale).
///
/// Chave `jarvis.ponte.tunel`, booleano. Ausente ou ilegível vale como
/// desligado: a ponte nunca abre sozinha.
class PonteRemotaStore {
  PonteRemotaStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chave = 'jarvis.ponte.tunel';

  final Future<SharedPreferences> Function() _prefs;

  Future<bool> carregar() async {
    try {
      final prefs = await _prefs();
      return prefs.getBool(chave) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> salvar(bool ativo) async {
    try {
      final prefs = await _prefs();
      await prefs.setBool(chave, ativo);
    } catch (_) {
      // Sem preferência o interruptor vale só nesta tela.
    }
    return ativo;
  }
}
