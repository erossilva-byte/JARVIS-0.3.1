/// Textos das telas de ajustes, módulos, bloqueio e tarefas por persona —
/// Fase 5.3 do roteiro.
///
/// Os rótulos que ainda diziam “J.A.R.V.I.S.” fixo passam a vir da persona em
/// vigor, como já acontece com a conversa, a notificação do serviço, a tela
/// inicial e o menu lateral.
///
/// Dart puro: nada aqui depende de Flutter, de som ou de rede.
library;

import 'persona.dart';

/// Textos de várias telas para uma persona.
class TextosDasTelas {
  const TextosDasTelas({
    required this.capacidadesTitulo,
    required this.personalidadeTitulo,
    required this.bloqueioTitulo,
    required this.visitaTitulo,
    required this.tarefaPrefixo,
    required this.envioSemToqueLigado,
    required this.envioSemToqueDesligado,
    required this.limiteAcessibilidade,
  });

  /// Título da lista de módulos.
  final String capacidadesTitulo;

  /// Rótulo da tela de personalidade.
  final String personalidadeTitulo;

  /// Título da tela de bloqueio.
  final String bloqueioTitulo;

  /// Nome no app de visita.
  final String visitaTitulo;

  /// Começo dos títulos de tarefa: “JARVIS · ” ou “ULTRON · ”.
  final String tarefaPrefixo;

  /// Explicação do envio sem toque ligado.
  final String envioSemToqueLigado;

  /// Explicação do envio sem toque desligado.
  final String envioSemToqueDesligado;

  /// Limite honesto da leitura de tela.
  final String limiteAcessibilidade;

  /// Monta os textos a partir da persona.
  factory TextosDasTelas.daPersona(Persona persona) {
    final nome = persona.nome;
    final curto = persona.curto;
    return TextosDasTelas(
      capacidadesTitulo: 'Capacidades do $nome',
      personalidadeTitulo: 'COMO O $nome FALA',
      bloqueioTitulo: '$nome BLOQUEADO',
      visitaTitulo: nome,
      tarefaPrefixo: '$curto · ',
      envioSemToqueLigado:
          'Ligado. Depois de abrir a conversa com o texto pronto, o $curto toca '
          'no botão Enviar pelo serviço de acessibilidade. Só age com a sua '
          'autorização acima.',
      envioSemToqueDesligado:
          'Desligado. O $curto abre a conversa com o texto e você toca em enviar.',
      limiteAcessibilidade:
          'Limite honesto: apps de banco e alguns apps de mensagem bloqueiam a '
          'leitura da tela. Nesse caso o Android devolve pouco ou nada, e o '
          '$curto diz que não encontrou — em vez de fingir que agiu.',
    );
  }

  /// Textos da persona em vigor.
  static TextosDasTelas get atual => TextosDasTelas.daPersona(PersonaAtiva.atual);

  Map<String, String> paraMapa() => {
        'capacidadesTitulo': capacidadesTitulo,
        'personalidadeTitulo': personalidadeTitulo,
        'bloqueioTitulo': bloqueioTitulo,
        'visitaTitulo': visitaTitulo,
        'tarefaPrefixo': tarefaPrefixo,
        'envioSemToqueLigado': envioSemToqueLigado,
        'envioSemToqueDesligado': envioSemToqueDesligado,
        'limiteAcessibilidade': limiteAcessibilidade,
      };
}
