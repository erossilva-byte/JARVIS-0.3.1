import 'package:shared_preferences/shared_preferences.dart';

import '../core/modos_chat.dart';

/// Guarda no aparelho o modo de conversa escolhido (padrão: Normal) e a opção
/// de troca automática de assunto com aviso.
class ModoChatStore {
  static const String chaveModo = 'jarvis_modo_chat';
  static const String chaveAuto = 'jarvis_modo_auto_troca';
  const ModoChatStore._();

  static Future<String> carregarModo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return normalizarModoChat(prefs.getString(chaveModo));
    } catch (_) {
      return modoChatPadrao;
    }
  }

  static Future<void> salvarModo(String modo) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chaveModo, normalizarModoChat(modo));
    } catch (_) {
      // O armazenamento é auxiliar: não quebra a tela.
    }
  }

  /// A troca automática vem ligada por padrão; o usuário pode desligar.
  static Future<bool> autoTrocaLigada() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(chaveAuto) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> salvarAutoTroca(bool ligada) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(chaveAuto, ligada);
    } catch (_) {
      // O armazenamento é auxiliar: não quebra a tela.
    }
  }
}
