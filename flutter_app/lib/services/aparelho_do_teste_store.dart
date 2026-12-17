import 'package:shared_preferences/shared_preferences.dart';

import '../core/wakelog_aparelhos.dart';

/// Guarda o nome do aparelho usado no teste da palavra de ativação.
///
/// Chave `jarvis.hotword.aparelho`, texto simples. O nome entra em cada
/// tentativa da medição, e é o que permite comparar dois celulares depois.
/// Nome vazio vale como “sem nome”; nada é inventado.
class AparelhoDoTesteStore {
  AparelhoDoTesteStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chave = 'jarvis.hotword.aparelho';

  final Future<SharedPreferences> Function() _prefs;

  /// Nome gravado; vazio quando ninguém nomeou este aparelho ainda.
  Future<String> carregar() async {
    try {
      final prefs = await _prefs();
      return (prefs.getString(chave) ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  /// Grava o nome já limpo; devolve o que ficou gravado.
  Future<String> salvar(String nome) async {
    final limpo = WakelogDeAparelhos.normalizar(nome);
    final valor = limpo == WakelogDeAparelhos.semNome ? '' : limpo;
    try {
      final prefs = await _prefs();
      await prefs.setString(chave, valor);
    } catch (_) {
      // Sem preferência, o nome não persiste — o cartão avisa pelo retorno.
    }
    return valor;
  }

  /// Esquece o nome; as tentativas já gravadas mantêm o nome que tinham.
  Future<void> limpar() async {
    try {
      final prefs = await _prefs();
      await prefs.remove(chave);
    } catch (_) {
      // Sem preferência, não há o que apagar.
    }
  }
}
