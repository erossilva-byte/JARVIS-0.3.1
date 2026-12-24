import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/briefing.dart';

/// Armazenamento do briefing no aparelho.
///
/// Três chaves separadas, para não misturar ajuste com dado do dia:
/// - `jarvis.briefing.config.v1` — interruptor, seções, horário, VIPs,
///   palavras-chave e silêncio;
/// - `jarvis.briefing.estado.v1` — itens já mostrados hoje e último resumo;
/// - `jarvis.briefing.cache.v1` — último briefing coletado, com o horário, para
///   uso offline e em falha de rede.
///
/// Nada aqui fala com a rede. Falha de leitura devolve o padrão em vez de
/// quebrar a abertura do app.
class BriefingStore {
  BriefingStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<BriefingStore> abrir() async =>
      BriefingStore(await SharedPreferences.getInstance());

  BriefingConfig lerConfig() =>
      BriefingConfig.deJson(_prefs.getString(chaveBriefingConfig));

  Future<bool> salvarConfig(BriefingConfig config) =>
      _prefs.setString(chaveBriefingConfig, jsonEncode(config.paraJson()));

  BriefingEstado lerEstado() =>
      BriefingEstado.deJson(_prefs.getString(chaveBriefingEstado));

  Future<bool> salvarEstado(BriefingEstado estado) =>
      _prefs.setString(chaveBriefingEstado, jsonEncode(estado.paraJson()));

  Briefing? lerCache() =>
      Briefing.deJson(_prefs.getString(chaveBriefingCache));

  Future<bool> salvarCache(Briefing briefing) =>
      _prefs.setString(chaveBriefingCache, jsonEncode(briefing.paraJson()));

  /// Apaga tudo do briefing (configuração volta ao padrão).
  Future<void> limpar() async {
    await _prefs.remove(chaveBriefingConfig);
    await _prefs.remove(chaveBriefingEstado);
    await _prefs.remove(chaveBriefingCache);
  }
}
