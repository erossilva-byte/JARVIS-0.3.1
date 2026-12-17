/// O que cada toque e gesto da pílula do topo faz — bloco 193.
///
/// A pílula entrega ids crus: os quatro botões (`lanterna`, `musica`,
/// `silencio`, `falarAgora`), os gestos (`pausarEscuta`, `proximaFaixa`) e o
/// botão de modo (`trocarModo`, `trocarModoAtalho`, `trocarModoTile`). Até aqui
/// os ids chegavam ao canal e ninguém os executava.
///
/// Aqui mora a tradução, em Dart puro:
/// - os botões de lanterna, música e silêncio viram a **frase** que o executor
///   de voz já entende (`BotaoDaIlha.frase`), com o estado atual dos botões;
/// - `proximaFaixa` vira a frase “próxima música”;
/// - `falarAgora` abre o microfone pelo Android (`ACAO_VOZ`), sem frase;
/// - `pausarEscuta` pausa a palavra de ativação;
/// - o botão de modo é a troca de persona, com a origem de sempre;
/// - `expandir` e ids desconhecidos não fazem nada (o painel é desenhado no
///   Android; id estranho não vira comando).
///
/// Dart puro: quem executa é `services/acoes_da_pilula_service.dart`.
library;

import 'atalho_da_pilula.dart';
import 'ilha.dart';
import 'silencio_temporizado.dart';
import 'troca_ilha.dart';

/// O que um id da pílula pede.
enum TipoDeAcaoDaPilula {
  /// Troca de persona (pílula, atalho ou tile).
  trocaDeModo,

  /// Vira uma frase para o executor de comandos ou de tarefas.
  comando,

  /// Abre o microfone do app pelo Android (`ACAO_VOZ`).
  falarAgora,

  /// Pausa a palavra de ativação.
  pausarEscuta,

  /// Avança para o próximo perfil de timbre da voz (bloco 201).
  trocarTimbre,

  /// Abre uma tela do JARVIS (palco ou visão) a partir da pílula (bloco 202).
  abrirTela,

  /// Abre o aparelho para responder a última notificação (bloco 204).
  responderUltima,

  /// Nada a fazer (expandir painel, id desconhecido ou vazio).
  ignorar,
}

/// Plano de um id recebido da pílula.
class AcaoDaPilula {
  const AcaoDaPilula({required this.id, required this.tipo, this.frase});

  final String id;
  final TipoDeAcaoDaPilula tipo;

  /// Frase pronta para o executor; só existe quando [tipo] é comando.
  final String? frase;

  /// Ids dos quatro botões, na ordem do desenho.
  static const List<String> idsDosBotoes = [
    'lanterna',
    'musica',
    'silencio',
    'falarAgora',
  ];

  /// Ids dos gestos que viram ação.
  static const List<String> idsDosGestos = ['pausarEscuta', 'proximaFaixa'];

  /// Ids dos três botões de silêncio temporizado do painel (bloco 198).
  static const List<String> idsDoSilencioTemporizado = [
    'silenciar15',
    'silenciar30',
    'silenciar60',
  ];

  /// Ids dos atalhos de tela do painel (palco e visão, bloco 202).
  static List<String> get idsDosAtalhos => AtalhoDaPilula.ids;

  /// Traduz o id conforme o estado atual dos botões.
  ///
  /// O estado muda a frase: lanterna acesa desliga, música tocando pausa, mudo
  /// desmuta em 50% (o Android não devolve o volume anterior).
  static AcaoDaPilula de(
    String id, {
    required bool lanternaAcesa,
    required bool musicaTocando,
    required bool mudo,
  }) {
    final limpo = id.trim();
    if (limpo.isEmpty) {
      return const AcaoDaPilula(id: '', tipo: TipoDeAcaoDaPilula.ignorar);
    }
    if (TrocaPelaIlha.origemDe(limpo) != null) {
      return AcaoDaPilula(id: limpo, tipo: TipoDeAcaoDaPilula.trocaDeModo);
    }
    if (AtalhoDaPilula.porId(limpo) != null) {
      // Botões “Palco” e “Visão” do painel expandido (bloco 202).
      return AcaoDaPilula(id: limpo, tipo: TipoDeAcaoDaPilula.abrirTela);
    }
    switch (limpo) {
      case 'lanterna':
        return AcaoDaPilula(
          id: limpo,
          tipo: TipoDeAcaoDaPilula.comando,
          frase: BotaoDaIlha.frase(
            acao: AcaoDaIlha.lanterna,
            lanternaAcesa: lanternaAcesa,
            musicaTocando: musicaTocando,
            mudo: mudo,
          ),
        );
      case 'musica':
        return AcaoDaPilula(
          id: limpo,
          tipo: TipoDeAcaoDaPilula.comando,
          frase: BotaoDaIlha.frase(
            acao: AcaoDaIlha.musica,
            lanternaAcesa: lanternaAcesa,
            musicaTocando: musicaTocando,
            mudo: mudo,
          ),
        );
      case 'silencio':
        return AcaoDaPilula(
          id: limpo,
          tipo: TipoDeAcaoDaPilula.comando,
          frase: BotaoDaIlha.frase(
            acao: AcaoDaIlha.silencio,
            lanternaAcesa: lanternaAcesa,
            musicaTocando: musicaTocando,
            mudo: mudo,
          ),
        );
      case 'proximaFaixa':
        return const AcaoDaPilula(
          id: 'proximaFaixa',
          tipo: TipoDeAcaoDaPilula.comando,
          frase: 'próxima música',
        );
      case 'falarAgora':
        return const AcaoDaPilula(
            id: 'falarAgora', tipo: TipoDeAcaoDaPilula.falarAgora);
      case 'pausarEscuta':
        return const AcaoDaPilula(
            id: 'pausarEscuta', tipo: TipoDeAcaoDaPilula.pausarEscuta);
      case 'pararTudo':
        // Botão “Parar tudo” do painel expandido (bloco 197).
        return const AcaoDaPilula(
          id: 'pararTudo',
          tipo: TipoDeAcaoDaPilula.comando,
          frase: 'para tudo',
        );
      case 'trocarTimbre':
        // Botão “Trocar timbre” do painel expandido (bloco 201): avança o
        // perfil de timbre e relata o que a síntese respondeu.
        return const AcaoDaPilula(
            id: 'trocarTimbre', tipo: TipoDeAcaoDaPilula.trocarTimbre);
      case 'responderUltima':
        // Botão “Responder” do painel expandido (bloco 204): confere se há
        // notificação respondível e relata o que o Android responder.
        return const AcaoDaPilula(
            id: 'responderUltima',
            tipo: TipoDeAcaoDaPilula.responderUltima);
      case 'silenciar15':
      case 'silenciar30':
      case 'silenciar60':
        // Botões “15/30/60 min” do painel expandido (bloco 198): viram a mesma
        // frase que a pessoa falaria, com o prazo que o executor entende.
        final minutos = switch (limpo) {
          'silenciar15' => 15,
          'silenciar30' => 30,
          _ => 60,
        };
        return AcaoDaPilula(
          id: limpo,
          tipo: TipoDeAcaoDaPilula.comando,
          frase: pedidoDeSilencioTemporizado(minutos),
        );
      default:
        // “expandir” e qualquer id novo: o painel é do Android; nada roda.
        return AcaoDaPilula(id: limpo, tipo: TipoDeAcaoDaPilula.ignorar);
    }
  }
}
