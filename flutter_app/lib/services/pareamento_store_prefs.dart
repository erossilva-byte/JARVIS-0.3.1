import 'package:shared_preferences/shared_preferences.dart';

import 'pareamento_store.dart';

/// Guarda o pareamento nas preferências locais do aparelho.
///
/// É o único lugar que conhece o `SharedPreferences`; o serviço de pareamento
/// só vê [ArmazenamentoDePareamento], então continua testável sem Flutter.
class PreferenciasDoPareamento implements ArmazenamentoDePareamento {
  PreferenciasDoPareamento(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? ler(String chave) => _prefs.getString(chave);

  @override
  Future<bool> gravar(String chave, String valor) =>
      _prefs.setString(chave, valor);

  @override
  Future<bool> apagar(String chave) => _prefs.remove(chave);
}

/// Abre o pareamento gravado no aparelho.
Future<PareamentoStore> abrirPareamentoStore() async => PareamentoStore(
    PreferenciasDoPareamento(await SharedPreferences.getInstance()));
