import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/continuidade_resposta.dart';

/// Guarda o resto da resposta que a fala não alcançou.
///
/// Chave `jarvis.resposta.continuidade`, JSON, um único pendente. Passado o
/// prazo de validade, `carregar` devolve `null` e apaga o registro. Falha de
/// leitura ou JSON inválido também devolvem `null`: a tela mostra o vazio em
/// vez de um resto inventado.
class ContinuidadeRespostaStore {
  ContinuidadeRespostaStore({
    Future<SharedPreferences> Function()? prefs,
    DateTime Function()? agora,
  })  : _prefs = prefs ?? SharedPreferences.getInstance,
        _agora = agora ?? DateTime.now;

  static const String chave = 'jarvis.resposta.continuidade';

  final Future<SharedPreferences> Function() _prefs;
  final DateTime Function() _agora;

  /// O pendente ainda válido; `null` quando não há, expirou ou está ilegível.
  Future<RespostaPendente?> carregar() async {
    try {
      final prefs = await _prefs();
      final bruto = prefs.getString(chave);
      if (bruto == null || bruto.trim().isEmpty) return null;
      final pendente = RespostaPendente.deJson(jsonDecode(bruto));
      if (pendente == null) return null;
      if (!ContinuidadeDaResposta.viva(pendente, agora: _agora())) {
        await prefs.remove(chave);
        return null;
      }
      return pendente;
    } catch (_) {
      return null;
    }
  }

  Future<bool> guardar(RespostaPendente pendente) async {
    try {
      final prefs = await _prefs();
      await prefs.setString(chave, jsonEncode(pendente.paraJson()));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> limpar() async {
    try {
      final prefs = await _prefs();
      await prefs.remove(chave);
      return true;
    } catch (_) {
      return false;
    }
  }
}
