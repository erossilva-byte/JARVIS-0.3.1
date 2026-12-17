/// Textos visíveis da conversa por persona — Fase 5.3 do roteiro.
///
/// O título do app, o nome de quem responde no compartilhamento, o aviso de
/// “processando” e o texto do campo de mensagem saem de `Persona.textos`.
/// Trocar de modo troca esses textos; nada fica preso ao JARVIS.
///
/// Dart puro: nada aqui depende de Flutter, de som ou de rede.
library;

import 'persona.dart';

/// Textos da conversa para uma persona.
class TextosDaConversa {
  const TextosDaConversa({
    required this.tituloApp,
    required this.autorAssistente,
    required this.processando,
    required this.placeholder,
  });

  /// Título do app (barra de tarefas e `MaterialApp.title`).
  final String tituloApp;

  /// Nome de quem responde quando a conversa é copiada ou compartilhada.
  final String autorAssistente;

  /// Aviso enquanto a resposta é gerada.
  final String processando;

  /// Texto de dica do campo de mensagem.
  final String placeholder;

  /// Monta os textos a partir dos textos da persona.
  factory TextosDaConversa.de(TextosDaPersona textos) => TextosDaConversa(
        tituloApp: textos.nomeApp,
        autorAssistente: textos.rotuloModo,
        processando: '${textos.rotuloModo} está processando…',
        placeholder: textos.placeholderConversa,
      );

  /// Textos da persona em vigor.
  static TextosDaConversa get atual => TextosDaConversa.de(PersonaAtiva.textos);

  Map<String, String> paraMapa() => {
        'tituloApp': tituloApp,
        'autorAssistente': autorAssistente,
        'processando': processando,
        'placeholder': placeholder,
      };
}
