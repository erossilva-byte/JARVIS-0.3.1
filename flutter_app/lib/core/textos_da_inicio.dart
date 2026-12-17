/// Textos da tela inicial e do menu lateral por persona — Fase 5.3 do roteiro.
///
/// O nome na barra, o subtítulo, o título do menu e as faixas de microfone
/// seguem a persona em vigor. Nada fica preso ao JARVIS quando o ULTRON assume.
///
/// Dart puro: nada aqui depende de Flutter, de som ou de rede.
library;

import 'persona.dart';

/// Textos da tela inicial para uma persona.
class TextosDaInicio {
  const TextosDaInicio({
    required this.tituloBarra,
    required this.subtituloBarra,
    required this.tituloMenu,
    required this.rotuloMenu,
    required this.avisoMudo,
    required this.avisoAtivo,
  });

  /// Nome na barra do topo (maiúsculas).
  final String tituloBarra;

  /// Subtítulo pequeno abaixo do nome.
  final String subtituloBarra;

  /// Nome no cabeçalho do menu lateral.
  final String tituloMenu;

  /// Rótulo acima do nome no menu lateral.
  final String rotuloMenu;

  /// Faixa de microfone desligado.
  final String avisoMudo;

  /// Faixa de microfone aberto.
  final String avisoAtivo;

  /// Monta os textos a partir dos textos da persona.
  factory TextosDaInicio.de(TextosDaPersona textos) {
    final curto = textos.rotuloModo;
    final ehUltron = curto == 'ULTRON';
    return TextosDaInicio(
      tituloBarra: textos.nomeApp.toUpperCase(),
      subtituloBarra: textos.subtitulo.toUpperCase(),
      tituloMenu: textos.nomeApp,
      rotuloMenu: ehUltron ? 'CONTROLE ULTRON' : 'COMMAND CENTER',
      avisoMudo: '$curto MUDO · microfone desligado e fala interrompida',
      avisoAtivo: '$curto ATIVO · microfone aberto, pode falar',
    );
  }

  /// Textos da persona em vigor.
  static TextosDaInicio get atual => TextosDaInicio.de(PersonaAtiva.textos);

  Map<String, String> paraMapa() => {
        'tituloBarra': tituloBarra,
        'subtituloBarra': subtituloBarra,
        'tituloMenu': tituloMenu,
        'rotuloMenu': rotuloMenu,
        'avisoMudo': avisoMudo,
        'avisoAtivo': avisoAtivo,
      };
}
