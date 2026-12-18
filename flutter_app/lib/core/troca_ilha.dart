/// A troca de persona pela pílula do topo.
///
/// A pílula já mostra a cor do modo (azul no JARVIS, vermelho no ULTRON). Faltava
/// o toque: um botão que chama o mesmo takeover da voz, sem abrir a conversa.
///
/// Regras:
/// - o botão diz **para onde** vai, não onde está: "ULTRON" no JARVIS,
///   "JARVIS" no ULTRON;
/// - o toque usa a origem [OrigemDaTroca.pilula], então o histórico sabe de onde
///   veio a troca;
/// - a persona escolhida é gravada na mesma chave que o app lê ao abrir
///   (`jarvis.persona.modo`), senão a pílula trocaria e o app voltaria atrás;
/// - a memória e a conversa não são tocadas.
///
/// Dart puro: a tela e o Android leem daqui.
library;

import 'atalho_modo.dart';
import 'ilha.dart';
import 'persona.dart';
import 'tile_modo.dart';
import 'troca_persona.dart';

/// O toque de troca de modo na pílula.
class TrocaPelaIlha {
  const TrocaPelaIlha._();

  /// Id do toque, igual ao que `JarvisIlha.kt` envia no canal `acao`.
  static const String acao = 'trocarModo';

  /// A mesma chave de `PersonaService`, para a escolha sobreviver ao fechar.
  static const String chaveDaPersona = 'jarvis.persona.modo';

  /// O toque é este?
  static bool reconhece(String id) => id.trim() == acao;

  /// Origem da troca pelo id recebido: pílula, atalho, tile ou `null`.
  ///
  /// A pílula, o atalho e o tile pedem a mesma coisa por portas diferentes;
  /// separar a origem é o que deixa o histórico dizer de onde veio a troca.
  static OrigemDaTroca? origemDe(String id) {
    final limpo = id.trim();
    if (limpo == acao) return OrigemDaTroca.pilula;
    if (AtalhoDoModo.reconhece(limpo)) return OrigemDaTroca.atalho;
    if (TileDoModo.reconhece(limpo)) return OrigemDaTroca.tileDeConfiguracoes;
    return null;
  }

  /// Para onde o toque leva: sempre a outra persona.
  static Persona destino(Persona atual) => atual.outra;

  /// Rótulo do botão: o destino, em caixa alta como no resto da pílula.
  static String rotuloDoBotao(Persona atual) => destino(atual).curto;

  /// Dica curta para o painel expandido.
  static String dica(Persona atual) =>
      'abre o takeover e troca para ${destino(atual).curto}';

  /// Plano do takeover pedido pela pílula.
  static PlanoDeTroca plano(Persona atual) => PlanoDeTroca.entre(
        atual,
        destino(atual),
        origem: OrigemDaTroca.pilula,
      );

  /// Modo da pílula correspondente à persona (a cor sai daqui).
  static ModoDaIlha modoDe(Persona persona) =>
      persona == Persona.ultron ? ModoDaIlha.ultron : ModoDaIlha.jarvis;
}
