import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/triagem_notificacoes.dart';

/// Guarda as regras da triagem no aparelho.
///
/// Chave `jarvis.notificacoes.triagem`, JSON. Falha de leitura devolve as
/// regras padrão: a triagem continua funcionando, com o que é seguro.
class TriagemNotificacoesStore {
  TriagemNotificacoesStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chave = 'jarvis.notificacoes.triagem';

  final Future<SharedPreferences> Function() _prefs;

  Future<RegrasDaTriagem> carregar() async {
    try {
      final prefs = await _prefs();
      final bruto = prefs.getString(chave);
      if (bruto == null || bruto.trim().isEmpty) {
        return RegrasDaTriagem.padrao;
      }
      final dados = jsonDecode(bruto);
      if (dados is! Map) return RegrasDaTriagem.padrao;
      return RegrasDaTriagem.deJson(Map<String, Object?>.from(dados));
    } catch (_) {
      return RegrasDaTriagem.padrao;
    }
  }

  Future<bool> salvar(RegrasDaTriagem regras) async {
    try {
      final prefs = await _prefs();
      await prefs.setString(chave, jsonEncode(regras.paraJson()));
      return true;
    } catch (_) {
      return false;
    }
  }
}
