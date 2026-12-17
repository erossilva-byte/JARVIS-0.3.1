import 'package:shared_preferences/shared_preferences.dart';

import '../core/modo_tatico.dart';

/// Guarda o modo tático no aparelho.
///
/// Chave `jarvis.modo.tatico`, com o nome do enum. Valor ausente ou
/// desconhecido vale como modo livre — o app nunca bloqueia tela por engano.
/// Ler e gravar aplicam o modo em [ModoTaticoAtivo].
class ModoTaticoStore {
  ModoTaticoStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chave = 'jarvis.modo.tatico';

  final Future<SharedPreferences> Function() _prefs;

  Future<ModoTatico> carregar() async {
    try {
      final prefs = await _prefs();
      final modo = ModoTatico.porNome(prefs.getString(chave));
      ModoTaticoAtivo.definir(modo);
      return modo;
    } catch (_) {
      ModoTaticoAtivo.definir(ModoTatico.livre);
      return ModoTatico.livre;
    }
  }

  Future<ModoTatico> salvar(ModoTatico modo) async {
    ModoTaticoAtivo.definir(modo);
    try {
      final prefs = await _prefs();
      await prefs.setString(chave, modo.name);
    } catch (_) {
      // Sem preferência o modo vale nesta sessão, mas não sobrevive ao app.
    }
    return modo;
  }
}
