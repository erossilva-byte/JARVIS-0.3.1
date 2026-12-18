/// Atalhos do palco e da visão na pílula do topo — bloco 202 (Fase 4).
///
/// O roteiro lista, entre as sugestões extras da pílula, o “atalho do
/// palco/visão”. As duas telas já existem no app (`TelaJarvis.palco` e
/// `TelaJarvis.visao`, abertas por voz com `AbrirTela.abrir`). Falta o toque
/// direto na pílula.
///
/// O caminho é o mesmo do “falar agora”: o botão do painel manda o Android
/// abrir o app com a chave da tela (`JarvisAbrirTela.EXTRA_TELA`); o app já
/// traduz essa chave em intenção `tela` e abre a página certa. O id do toque
/// (`abrirPalco`, `abrirVisao`) também chega ao Flutter pelo canal da pílula,
/// para o contrato e o histórico não perderem o que foi pedido.
///
/// Dart puro: aqui ficam só os ids, rótulos e chaves das telas.
library;

import 'pedido_abrir.dart' show TelaJarvis;

/// Um atalho da pílula para uma tela do JARVIS.
class AtalhoDaPilula {
  const AtalhoDaPilula({
    required this.id,
    required this.rotulo,
    required this.tela,
  });

  /// Id enviado pelo painel (`abrirPalco`, `abrirVisao`).
  final String id;

  /// Rótulo curto do botão.
  final String rotulo;

  /// Chave da tela (`TelaJarvis`), a mesma que o Android recebe.
  final String tela;

  /// Tela correspondente, ou `null` se a chave não existir nesta versão.
  TelaJarvis? get telaDoJarvis => TelaJarvis.porChave(tela);

  /// Os dois atalhos, na ordem do painel.
  static const List<AtalhoDaPilula> todos = [
    AtalhoDaPilula(id: 'abrirPalco', rotulo: 'Palco', tela: 'palco'),
    AtalhoDaPilula(id: 'abrirVisao', rotulo: 'Visão', tela: 'visao'),
  ];

  /// Ids dos atalhos, na ordem do painel.
  static List<String> get ids => [for (final atalho in todos) atalho.id];

  /// Atalho pelo id recebido, ou `null` quando o id não é um atalho.
  static AtalhoDaPilula? porId(String? id) {
    final limpo = (id ?? '').trim();
    if (limpo.isEmpty) return null;
    for (final atalho in todos) {
      if (atalho.id == limpo) return atalho;
    }
    return null;
  }
}
