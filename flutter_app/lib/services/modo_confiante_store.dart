import 'package:shared_preferences/shared_preferences.dart';

/// Interruptor do modo confiante do toque na tela.
///
/// Desligado por padrão: a pergunta do "sim" continua sendo o caminho normal.
/// Quem liga sabe que toques de navegação em apps conhecidos saem sem pergunta
/// e ganham só o relato do que aconteceu.
abstract interface class PreferenciaModoConfiante {
  Future<bool> carregar();
  Future<void> definir(bool ligado);
}

const chaveModoConfiante = 'jarvis.toque.confiante';

class ModoConfianteStore implements PreferenciaModoConfiante {
  @override
  Future<bool> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(chaveModoConfiante) ?? false;
    } catch (_) {
      // Sem armazenamento a preferência não existe: pergunta como sempre.
      return false;
    }
  }

  @override
  Future<void> definir(bool ligado) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(chaveModoConfiante, ligado);
  }
}
