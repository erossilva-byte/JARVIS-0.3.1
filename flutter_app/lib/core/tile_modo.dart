/// O tile de configurações rápidas para trocar de persona — Fase 5.5 do roteiro.
///
/// A troca já acontece pela voz, pela pílula e pelo atalho do ícone. Faltava o
/// **tile** que fica no painel de configurações rápidas do Android: um toque
/// abre o mesmo takeover, com a origem [OrigemDaTroca.tileDeConfiguracoes].
///
/// O tile não troca a persona sozinho: ele chama o app, que desenha o takeover
/// e só grava a persona no fim (ou ao pular). Assim a troca tem som, cor, linha
/// e a mesma memória, como manda o roteiro.
///
/// Dart puro: o Android lê os mesmos rótulos em `JarvisTileModo.kt`.
library;

import 'persona.dart';
import 'troca_persona.dart';

/// Dados e regras do tile de configurações rápidas.
class TileDoModo {
  const TileDoModo._();

  /// Id do tile no Android.
  static const String id = 'jarvis_tile_modo';

  /// Ação Android que o tile dispara; precisa existir no `MainActivity.kt`.
  static const String acaoAndroid = 'com.jarvis.nova.ACAO_TILE';

  /// Pedido do tile no app. Diferente da pílula e do atalho, para o histórico
  /// saber de onde veio a troca.
  static const String acaoNoApp = 'trocarModoTile';

  /// O pedido é do tile?
  static bool reconhece(String acao) => acao.trim() == acaoNoApp;

  /// Rótulo principal: quem está no comando agora, em caixa alta.
  static String rotulo(Persona atual) => atual.curto;

  /// Linha de baixo: para onde o toque leva.
  static String dica(Persona atual) => 'Trocar para ${atual.outra.curto}';

  /// O tile aparece ativo só no modo ULTRON; no JARVIS fica no estado neutro.
  static bool ativo(Persona atual) => atual == Persona.ultron;

  /// Descrição para a tela de ajustes e o contrato.
  static String descricao(Persona atual) =>
      'Tile de configurações rápidas: mostra quem está no comando '
      '(${rotulo(atual)}) e ${dica(atual).toLowerCase()} pelo mesmo takeover da '
      'voz. Mesma memória, nada apagado.';

  /// Plano do takeover pedido pelo tile.
  static PlanoDeTroca plano(Persona atual) => PlanoDeTroca.entre(
        atual,
        atual.outra,
        origem: OrigemDaTroca.tileDeConfiguracoes,
      );
}
