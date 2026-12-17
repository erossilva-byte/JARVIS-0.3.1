import 'package:shared_preferences/shared_preferences.dart';

import '../core/persona.dart';
import '../core/troca_ilha.dart';
import 'voz_jarvis.dart';

/// Chave da persona ativa nas preferências.
///
/// A pílula grava a mesma chave ao trocar o modo; se as duas divergirem, o app
/// abriria na persona errada depois de um toque no topo.
const chavePersonaAtiva = TrocaPelaIlha.chaveDaPersona;

/// Guarda qual persona está no comando, para o modo sobreviver ao fechar o app.
///
/// Não guarda conversa, memória nem nenhum outro estado — trocar de persona
/// muda tom e voz, nunca o conteúdo.
class PersonaService {
  const PersonaService();

  Future<Persona> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return Persona.porNome(prefs.getString(chavePersonaAtiva)) ??
          Persona.padrao;
    } catch (_) {
      return Persona.padrao;
    }
  }

  Future<bool> gravar(Persona persona) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chavePersonaAtiva, persona.name);
      // A persona mudou no aparelho: o motor de voz é reavaliado (no ULTRON,
      // o Google é evitado quando há outro motor instalado).
      await const VozJarvis().aplicarPersona();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Lê a preferência e deixa [PersonaAtiva] pronta para a primeira tela.
  static Future<Persona> carregarAtiva() async {
    final persona = await const PersonaService().carregar();
    PersonaAtiva.definir(persona);
    return persona;
  }
}
