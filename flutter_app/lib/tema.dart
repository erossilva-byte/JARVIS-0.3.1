import 'package:material_ui/material_ui.dart';

import 'core/paleta.dart' as cores;
import 'core/persona.dart';

/// Tema do Material para a persona ativa.
///
/// Fica separado da raiz do app para poder ser testado sem aparelho: é aqui que
/// a paleta (azul do JARVIS, vermelho do ULTRON) vira `ThemeData`. A raiz só
/// escuta a troca e reconstrói.
ThemeData temaDoApp(Persona persona) {
  final paleta = cores.paletaDe(cores.temaDaPersona(persona));
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Color(paleta.fundo),
    colorScheme: ColorScheme.fromSeed(
      seedColor: Color(paleta.primaria),
      brightness: Brightness.dark,
    ),
    useMaterial3: true,
  );
}
