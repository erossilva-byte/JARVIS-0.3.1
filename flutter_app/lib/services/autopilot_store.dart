import 'package:shared_preferences/shared_preferences.dart';

import '../core/autopilot.dart';

/// Onde o nível do Autopilot fica gravado.
///
/// É preferência, não segredo: não passa pelo cofre. O serviço de segundo plano
/// lê a mesma chave direto de `FlutterSharedPreferences` (prefixo `flutter.`),
/// por isso o identificador é curto e estável — ver `JarvisTelaVoz.kt`.
abstract interface class PreferenciasAutopilot {
  Future<NivelAutopilot> nivel();
  Future<NivelAutopilot> definir(NivelAutopilot nivel);
}

class PreferencesAutopilot implements PreferenciasAutopilot {
  @override
  Future<NivelAutopilot> nivel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return nivelAutopilotDe(prefs.getString(chaveNivelAutopilot));
    } catch (_) {
      // Sem armazenamento vale o padrão conservador: perguntar.
      return nivelAutopilotPadrao;
    }
  }

  @override
  Future<NivelAutopilot> definir(NivelAutopilot nivel) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chaveNivelAutopilot, nivel.id);
    } catch (_) {
      // Sem armazenamento a escolha vale só nesta sessão; a tela não mente.
    }
    return nivel;
  }
}

/// Nível carregado no arranque, como `VozExternaConfig`.
///
/// A conversa decide a cada turno e não pode consultar o disco no meio da fala;
/// por isso o valor fica em memória, atualizado quando a tela muda e recarregado
/// em `main()` e em `mainFundo()` (o motor sem tela do serviço).
class AutopilotConfig {
  AutopilotConfig._();

  static NivelAutopilot nivel = nivelAutopilotPadrao;

  /// O disco já foi lido nesta execução?
  static bool carregado = false;

  static Future<void> carregar({PreferenciasAutopilot? loja}) async {
    nivel = await (loja ?? PreferencesAutopilot()).nivel();
    carregado = true;
  }

  static Future<void> definir(
    NivelAutopilot novo, {
    PreferenciasAutopilot? loja,
  }) async {
    nivel = await (loja ?? PreferencesAutopilot()).definir(novo);
    carregado = true;
  }

  /// Volta ao padrão para um teste não herdar o nível do anterior.
  static void reiniciarParaTeste() {
    nivel = nivelAutopilotPadrao;
    carregado = false;
  }
}
