import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/academia.dart';

/// Guarda no aparelho a sessão do modo Academia: foco ou treino escolhido,
/// lista de exercícios e em qual exercício o usuário parou.
class AcademiaStore {
  static const String chaveSessao = 'jarvis_academia_sessao';
  const AcademiaStore._();

  static Future<SessaoAcademia?> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bruto = prefs.getString(chaveSessao);
      if (bruto == null || bruto.trim().isEmpty) return null;
      return SessaoAcademia.deMapa(jsonDecode(bruto));
    } catch (_) {
      return null;
    }
  }

  static Future<void> salvar(SessaoAcademia? sessao) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (sessao == null) {
        await prefs.remove(chaveSessao);
        return;
      }
      await prefs.setString(chaveSessao, jsonEncode(sessao.paraMapa()));
    } catch (_) {
      // O armazenamento é auxiliar: não quebra a tela nem a voz.
    }
  }
}
