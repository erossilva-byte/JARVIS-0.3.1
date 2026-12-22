import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/administracao.dart';

/// Armazenamento local da administração ampliada (Fase 6).
///
/// Guarda pastas autorizadas, lotes de resposta, cenas, plugins e a política
/// de modelo local. Nada aqui executa nem envia: a tela lê, mostra e só muda
/// depois do toque do usuário.
class AdministracaoStore {
  AdministracaoStore(this._prefs);

  static const chavePastas = 'jarvis.admin.pastas.v1';
  static const chaveLotes = 'jarvis.admin.lotes.v1';
  static const chaveCenas = 'jarvis.admin.cenas.v1';
  static const chavePlugins = 'jarvis.admin.plugins.v1';
  static const chavePolitica = 'jarvis.admin.modelo_local.v1';

  final SharedPreferences _prefs;

  static Future<AdministracaoStore> abrir() async =>
      AdministracaoStore(await SharedPreferences.getInstance());

  List<PastaAutorizada> pastas() {
    final bruto = _jsonLista(_prefs.getString(chavePastas));
    return bruto.map(PastaAutorizada.deJson).whereType<PastaAutorizada>().toList();
  }

  Future<bool> salvarPastas(List<PastaAutorizada> pastas) =>
      _gravarLista(chavePastas, pastas.map((p) => p.paraJson()).toList());

  List<LoteRespostas> lotes() =>
      lotesDeJson(_prefs.getString(chaveLotes));

  Future<bool> salvarLotes(List<LoteRespostas> lotes) =>
      _gravarTexto(chaveLotes, jsonDeLotes(lotes));

  List<CenaCasa> cenas() => cenasDeJson(_prefs.getString(chaveCenas));

  Future<bool> salvarCenas(List<CenaCasa> cenas) =>
      _gravarTexto(chaveCenas, jsonDeCenas(cenas));

  List<PluginHabilidade> plugins() =>
      pluginsDeJson(_prefs.getString(chavePlugins));

  Future<bool> salvarPlugins(List<PluginHabilidade> plugins) =>
      _gravarTexto(chavePlugins, jsonDePlugins(plugins));

  PoliticaModeloLocal politica() {
    final bruto = _prefs.getString(chavePolitica);
    if (bruto == null || bruto.trim().isEmpty) return const PoliticaModeloLocal();
    try {
      return PoliticaModeloLocal.deJson(jsonDecode(bruto));
    } catch (_) {
      return const PoliticaModeloLocal();
    }
  }

  Future<bool> salvarPolitica(PoliticaModeloLocal politica) =>
      _gravarTexto(chavePolitica, jsonEncode(politica.paraJson()));

  List<Object?> _jsonLista(String? bruto) {
    if (bruto == null || bruto.trim().isEmpty) return const <Object?>[];
    try {
      final dados = jsonDecode(bruto);
      return dados is List ? dados : const <Object?>[];
    } catch (_) {
      return const <Object?>[];
    }
  }

  Future<bool> _gravarLista(String chave, List<Object?> lista) =>
      _gravarTexto(chave, jsonEncode(lista));

  Future<bool> _gravarTexto(String chave, String texto) async {
    try {
      return await _prefs.setString(chave, texto);
    } catch (_) {
      return false;
    }
  }
}
