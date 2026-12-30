import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/treino_semanal.dart';

/// Guarda no aparelho o treino semanal do modo Personal, incluindo a versão
/// anterior quando há um treino inspirado.
class TreinoSemanalStore {
  static const String chavePlano = 'jarvis_treino_semanal';
  const TreinoSemanalStore._();

  static Future<PlanoTreinoSemanal?> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bruto = prefs.getString(chavePlano);
      if (bruto == null || bruto.trim().isEmpty) return null;
      return PlanoTreinoSemanal.deMapa(Map<String, dynamic>.from(jsonDecode(bruto) as Map));
    } catch (_) {
      return null;
    }
  }

  static Future<void> salvar(PlanoTreinoSemanal? plano) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (plano == null) {
        await prefs.remove(chavePlano);
        return;
      }
      await prefs.setString(chavePlano, jsonEncode(plano.paraMapa()));
    } catch (_) {
      // O armazenamento é auxiliar: não quebra a tela nem a voz.
    }
  }
}
