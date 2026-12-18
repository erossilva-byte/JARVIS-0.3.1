/// O atalho do sistema para trocar de persona — Fase 5 do roteiro.
///
/// A troca já acontece pela voz, pela pílula e pela conversa. O roteiro pede
/// também o **atalho do sistema**: tocar e manter o ícone do JARVIS e escolher
/// "Trocar para ULTRON" (ou o contrário) sem abrir a conversa.
///
/// O atalho não é um caminho paralelo: ele entrega o mesmo pedido que a pílula,
/// com a origem [OrigemDaTroca.atalho], e quem desenha é a mesma `TakeoverPage`.
///
/// Dart puro: o Android manda só o id da ação; o resto mora aqui.
library;

import 'persona.dart';
import 'troca_persona.dart';

/// Dados e regras do atalho de modo.
class AtalhoDoModo {
  const AtalhoDoModo._();

  /// Id do atalho no Android (`shortcuts.xml`).
  static const String id = 'jarvis_modo';

  /// Ação Android que o atalho dispara; precisa existir no manifesto gerado.
  static const String acaoAndroid = 'com.jarvis.nova.ACAO_MODO';

  /// Id do pedido no app. Diferente de `trocarModo` (pílula) para o histórico
  /// saber de onde veio a troca.
  static const String acaoNoApp = 'trocarModoAtalho';

  /// O pedido é do atalho?
  static bool reconhece(String acao) => acao.trim() == acaoNoApp;

  /// Rótulo curto do atalho: para onde ele leva, não onde está.
  static String rotuloCurto(Persona atual) => 'Trocar para ${atual.outra.curto}';

  /// Rótulo longo, com a promessa que interessa: nada é apagado.
  static String rotuloLongo(Persona atual) =>
      'Alterna entre ${atual.curto} e ${atual.outra.curto} sem apagar a conversa';

  /// Descrição para a tela de ajustes e o contrato.
  static String descricao(Persona atual) =>
      'Atalho do sistema: ${rotuloCurto(atual).toLowerCase()}. '
      'Mesmo takeover da voz, mesma memória.';

  /// Plano do takeover pedido pelo atalho.
  static PlanoDeTroca plano(Persona atual) => PlanoDeTroca.entre(
        atual,
        atual.outra,
        origem: OrigemDaTroca.atalho,
      );
}
