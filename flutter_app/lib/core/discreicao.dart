/// Modo discrição — Fase 7 do roteiro.
///
/// A tabela da fase diz que o “modo discrição / camuflagem” já equivale ao modo
/// visita. Ele **não** é a mesma coisa: o modo visita esconde os dados com o PIN
/// de coação; a discrição é para quando o app está aberto e a pessoa só quer que
/// o JARVIS fique quieto e discreto, sem esconder nada.
///
/// O que este arquivo decide:
///
/// - **voz muda** — a resposta fica na tela e nada sai pelo alto-falante;
/// - **pílula em cinza** — a pílula do topo continua visível, mas sem cor e sem
///   pulso (o desenho nativo já aceita `discreto` no retrato);
/// - **nada mais muda** — conversa, memória, comandos e notificação do serviço
///   continuam como estavam.
///
/// A pílula já tinha a regra de cinza (`PilulaViva`, `RegrasDaIlha`), mas nada
/// ligava essa opção. Aqui está o botão e o estado que a alimenta.
///
/// Dart puro, testável sem emulador.
library;
import 'texto_vivo.dart';

/// O estado e as regras do modo discrição.
///
/// O estado é estático, como `PersonaAtiva`: quem fala e quem desenha a pílula
/// precisam da resposta na hora, sem esperar armazenamento.
class Discreicao {
  Discreicao._();

  /// Chave usada nas preferências do aparelho.
  static const String chave = 'jarvis.discreicao.ativa';

  /// Nome visível.
  static const String rotulo = 'Modo discrição';

  static bool _ativa = false;

  /// O modo está ligado agora?
  static bool get ativa => _ativa;

  /// Liga ou desliga; quem chama também grava a preferência.
  static void definir(bool valor) => _ativa = valor;

  /// Só para teste: volta ao padrão (desligado).
  static void reiniciarParaTeste() => _ativa = false;

  /// A voz pode falar? Com discrição ligada, não.
  static bool get falaPermitida => !_ativa;

  /// Por que a resposta não foi falada.
  static const String motivoSilencio =
      'Modo discrição ligado: a resposta ficou só na tela, sem voz.';

  /// O que o modo muda de verdade.
  static const List<String> efeitos = [
    'A voz fica muda: a resposta aparece na tela e nada sai pelo alto-falante.',
    'A pílula do topo fica cinza e para de pulsar, mas não some.',
    'A conversa, a memória e os comandos continuam iguais.',
  ];

  /// O que o modo **não** faz — para ninguém esperar camuflagem completa.
  static List<String> get limites => [
    'Não troca o ícone nem o nome do app na gaveta do celular.',
    'Não esconde a notificação do serviço de escuta.',
    comPersona('Não silencia o aparelho inteiro: só a voz do JARVIS.'),
    'Não esconde conversas nem dados: quem abrir o app vê o mesmo conteúdo. '
        'Para esconder dados, o caminho é o modo de visita.',
  ];

  /// Frase curta do estado.
  static String get resumo => _ativa
      ? 'Ligado: voz muda e pílula em cinza. A resposta fica na tela.'
      : 'Desligado: voz e pílula normais.';

  /// Explicação do que acontece ao ligar ou desligar.
  static String explicacao(bool valor) => valor
      ? comPersona('A partir de agora o JARVIS não fala: cada resposta fica escrita. A ' 'pílula continua no topo, em cinza.'): comPersona('O JARVIS volta a falar e a pílula volta à cor do modo.');
}
