/// Textos do serviço em segundo plano por persona — Fase 5.3 do roteiro.
///
/// A notificação e os avisos do serviço não podem continuar dizendo “JARVIS”
/// quando o ULTRON está no comando. Este arquivo é a fonte única dos textos; o
/// `JarvisTextosDoModo.kt` repete as mesmas frases no Android, e o contrato
/// confere que os dois lados não divergem.
///
/// Dart puro: nada aqui depende de Flutter, de som ou de rede.
library;

/// Frases do serviço para uma persona.
class TextosDoServico {
  const TextosDoServico({
    required this.nomeApp,
    required this.tituloAtivo,
    required this.ouvindo,
    required this.pedido,
    required this.naoEntendi,
    required this.confirmarToque,
    required this.agindoNaTela,
    required this.abrindoPrefixo,
  });

  /// Nome na notificação fixa do serviço.
  final String nomeApp;

  /// Título do aviso de alta prioridade quando o JARVIS acorda.
  final String tituloAtivo;

  /// Texto da notificação fixa enquanto ouve o comando.
  final String ouvindo;

  /// Pedido curto no aviso, logo depois de acordar.
  final String pedido;

  /// Repetição quando o reconhecedor não entendeu.
  final String naoEntendi;

  /// Pedido de confirmação antes de tocar na tela.
  final String confirmarToque;

  /// Aviso enquanto executa um toque na tela.
  final String agindoNaTela;

  /// Começo da frase ao abrir uma tela; o alvo entra depois.
  final String abrindoPrefixo;

  /// Frase de abertura com o alvo: “Abrindo a visão…”.
  String abrindo(String alvo) {
    final limpo = alvo.trim();
    if (limpo.isEmpty) return '$abrindoPrefixo…';
    return '$abrindoPrefixo $limpo…';
  }

  Map<String, String> paraMapa() => {
        'nomeApp': nomeApp,
        'tituloAtivo': tituloAtivo,
        'ouvindo': ouvindo,
        'pedido': pedido,
        'naoEntendi': naoEntendi,
        'confirmarToque': confirmarToque,
        'agindoNaTela': agindoNaTela,
        'abrindoPrefixo': abrindoPrefixo,
      };

  /// Textos do JARVIS.
  static const jarvis = TextosDoServico(
    nomeApp: 'J.A.R.V.I.S. Nova',
    tituloAtivo: 'JARVIS ativo',
    ouvindo: 'JARVIS ativo · ouvindo sua pergunta ou comando',
    pedido: 'Pergunte ou dê um comando…',
    naoEntendi: 'Não entendi. Fale de novo, por favor…',
    confirmarToque: 'Confirme o toque: diga confirmar ou cancelar.',
    agindoNaTela: 'Agindo na tela…',
    abrindoPrefixo: 'Abrindo',
  );

  /// Textos do ULTRON: curtos, sem “por favor” e sem bajulação.
  static const ultron = TextosDoServico(
    nomeApp: 'ULTRON',
    tituloAtivo: 'ULTRON no comando',
    ouvindo: 'ULTRON no comando · ouvindo',
    pedido: 'Diga o comando.',
    naoEntendi: 'Não entendi. Repita.',
    confirmarToque: 'Confirme: confirmar ou cancelar.',
    agindoNaTela: 'Agindo na tela.',
    abrindoPrefixo: 'Abrindo',
  );

  /// Escolhe os textos pelo modo gravado; modo desconhecido cai no JARVIS.
  static TextosDoServico doModo(String modo) =>
      modo.trim().toLowerCase() == 'ultron' ? ultron : jarvis;
}
