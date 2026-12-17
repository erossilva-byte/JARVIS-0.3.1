import 'package:shared_preferences/shared_preferences.dart';

import '../core/luz_da_casa.dart';

/// Escolha e endereço da luz da casa.
///
/// Chaves `jarvis.luz.escolha` e `jarvis.luz.host`. Sem escolha gravada, a
/// primeira vez pergunta; nada acende sozinho.
class LuzDaCasaStore {
  LuzDaCasaStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chaveEscolha = 'jarvis.luz.escolha';
  static const String chaveHost = 'jarvis.luz.host';

  final Future<SharedPreferences> Function() _prefs;

  Future<EscolhaDeLuz> carregarEscolha() async {
    try {
      final prefs = await _prefs();
      return EscolhaDeLuz.porChave(prefs.getString(chaveEscolha));
    } catch (_) {
      return EscolhaDeLuz.perguntar;
    }
  }

  Future<String> carregarHost() async {
    try {
      final prefs = await _prefs();
      return (prefs.getString(chaveHost) ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  Future<EscolhaDeLuz> salvarEscolha(EscolhaDeLuz escolha) async {
    try {
      final prefs = await _prefs();
      await prefs.setString(chaveEscolha, escolha.chave);
    } catch (_) {
      // Sem preferência a escolha vale só nesta execução.
    }
    return escolha;
  }

  Future<String> salvarHost(String host) async {
    final limpo = host.trim();
    try {
      final prefs = await _prefs();
      await prefs.setString(chaveHost, limpo);
    } catch (_) {}
    return limpo;
  }
}
