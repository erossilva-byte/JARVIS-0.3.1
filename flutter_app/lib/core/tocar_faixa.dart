/// Tocar a faixa certa na busca do Spotify (roteiro, Fase 1, item 4.4).
///
/// `MEDIA_PLAY_FROM_SEARCH` é pedido, não garantia: o Spotify escolhe o
/// resultado e pode só abrir a busca. Quando a sessão de mídia não confirma a
/// faixa, o Android abre `spotify:search:<faixa>`, toca no primeiro resultado
/// que confere com o título pela acessibilidade (`JarvisFaixaSemToque`) e
/// confere a sessão de novo. Aqui só se lê a situação que o Android devolve e
/// se monta a frase — sem inventar sucesso.
///
/// Dart puro: sem Flutter, sem Android e sem relógio.
library;

import 'aparelho.dart' show ResultadoAparelho;
import 'texto_vivo.dart';

/// Endereços de busca de faixa que cada app de música aceita (bloco 196).
///
/// O Android tenta primeiro a busca de mídia do sistema com o pacote do app;
/// se o app só abrir a busca, estes são os endereços para abrir a lista de
/// resultados. App fora da lista devolve lista vazia: nada é inventado.
List<String> urisDeBuscaDaFaixa(String pacote, String faixa) {
  final q = Uri.encodeComponent(faixa.trim());
  if (q.isEmpty) return const [];
  switch (pacote.trim()) {
    case 'com.spotify.music':
      return ['spotify:search:$q'];
    case 'deezer.android.app':
      return [
        'deezer://www.deezer.com/search/$q',
        'https://www.deezer.com/search/$q',
      ];
    case 'com.google.android.apps.youtube.music':
      return ['https://music.youtube.com/search?q=$q'];
    default:
      return const [];
  }
}

/// O que o Android viu ao tentar tocar a faixa pedida.
enum SituacaoDaFaixa {
  /// A sessão de mídia confirmou que a faixa está tocando.
  confirmada,

  /// O primeiro resultado foi tocado, mas a sessão não confirmou a faixa.
  tocadaSemConfirmacao,

  /// A busca abriu, mas não apareceu na tela um resultado com o título pedido.
  semResultado,

  /// O resultado apareceu, mas o app recusou o toque.
  toqueRecusado,

  /// O serviço de acessibilidade não está autorizado; nada foi tocado.
  semServico,

  /// O toque no resultado foi interrompido.
  interrompido,

  /// A sessão não confirmou e não houve toque (por exemplo, só a URI saiu).
  semConfirmacao,

  /// O Android não confirmou a faixa e não mandou situação.
  recusaDoAndroid,

  /// O Android informou uma situação desconhecida.
  desconhecida,
}

/// Lê a situação da resposta do Android, sem inventar o que não veio.
///
/// Sem `situacao`, um `ok` verdadeiro vale como confirmada: no Android antigo
/// o `ok` de "tocar faixa" só saía depois de a sessão de mídia conferir o
/// título. Com `ok` falso, a frase devolve a mensagem do próprio Android.
SituacaoDaFaixa situacaoDaFaixa(ResultadoAparelho resultado) {
  final bruto = resultado.detalhes['situacao'];
  final chave = bruto is String ? bruto.trim().toLowerCase() : '';
  return switch (chave) {
    'confirmada' => SituacaoDaFaixa.confirmada,
    'tocado' => SituacaoDaFaixa.tocadaSemConfirmacao,
    'sem_resultado' => SituacaoDaFaixa.semResultado,
    'recusado' => SituacaoDaFaixa.toqueRecusado,
    'sem_servico' => SituacaoDaFaixa.semServico,
    'interrompido' => SituacaoDaFaixa.interrompido,
    'sem_confirmacao' => SituacaoDaFaixa.semConfirmacao,
    '' => resultado.ok
        ? SituacaoDaFaixa.confirmada
        : SituacaoDaFaixa.recusaDoAndroid,
    _ => SituacaoDaFaixa.desconhecida,
  };
}

/// Só é verdadeiro quando a sessão de mídia confirmou a faixa.
bool faixaConfirmada(SituacaoDaFaixa situacao) =>
    situacao == SituacaoDaFaixa.confirmada;

/// Frase curta da situação, sem ponto no fim, para entrar no meio do relato.
String explicacaoDaFaixa(SituacaoDaFaixa situacao) => switch (situacao) {
      SituacaoDaFaixa.confirmada =>
        'a sessão de mídia confirmou que a faixa está tocando',
      SituacaoDaFaixa.tocadaSemConfirmacao =>
        'a sessão de mídia não confirmou que a faixa está tocando',
      SituacaoDaFaixa.semResultado =>
        'não achei na tela um resultado com esse título',
      SituacaoDaFaixa.toqueRecusado =>
        'o app recusou o toque no resultado',
      SituacaoDaFaixa.semServico =>
        comPersona('o serviço de acessibilidade do JARVIS não está autorizado, ' 'então não toquei no resultado'),
      SituacaoDaFaixa.interrompido =>
        'o toque no resultado da busca foi interrompido',
      SituacaoDaFaixa.semConfirmacao =>
        'a sessão de mídia não confirmou que a faixa ficou tocando',
      SituacaoDaFaixa.recusaDoAndroid =>
        'o Android não confirmou a faixa',
      SituacaoDaFaixa.desconhecida =>
        'o Android não confirmou que a faixa está tocando',
    };

/// Dica de uma frase quando falta um toque ou uma autorização; vazia quando
/// a faixa já está confirmada.
String dicaParaTocarAFaixa(SituacaoDaFaixa situacao) => switch (situacao) {
      SituacaoDaFaixa.semServico =>
        comPersona('Autorize o serviço de acessibilidade do JARVIS para eu tocar ' 'no resultado da busca.'),
      SituacaoDaFaixa.semResultado ||
      SituacaoDaFaixa.toqueRecusado ||
      SituacaoDaFaixa.interrompido ||
      SituacaoDaFaixa.tocadaSemConfirmacao =>
        'Confira a busca no app e toque na faixa.',
      SituacaoDaFaixa.semConfirmacao =>
        'Mande o link spotify:track:… para eu entregar a faixa exata '
            'à sessão do Spotify.',
      _ => '',
    };

/// Frase completa dita ao usuário sobre a faixa pedida.
///
/// [recusa] é a mensagem do Android quando ele não confirmou e nem mandou
/// situação: nesse caso a frase devolve exatamente o que o Android respondeu,
/// sem inventar motivo.
String relatarFaixa({
  required SituacaoDaFaixa situacao,
  required String faixa,
  String app = 'Spotify',
  String recusa = '',
}) {
  final nome = faixa.trim().isEmpty ? 'a faixa' : '"${faixa.trim()}"';
  final servico = app.trim().isEmpty ? 'Spotify' : app.trim();
  if (situacao == SituacaoDaFaixa.recusaDoAndroid) {
    final dita = recusa.trim();
    return dita.isEmpty ? 'Não consegui tocar $nome no $servico.' : dita;
  }
  final explicacao = explicacaoDaFaixa(situacao);
  final dica = dicaParaTocarAFaixa(situacao);
  final corpo = switch (situacao) {
    SituacaoDaFaixa.confirmada =>
      'Tocando $nome no $servico; a sessão de mídia confirmou a faixa.',
    SituacaoDaFaixa.tocadaSemConfirmacao =>
      'Abri a busca por $nome no $servico e toquei no primeiro resultado, '
          'mas $explicacao.',
    SituacaoDaFaixa.semResultado ||
    SituacaoDaFaixa.semServico =>
      'Abri a busca por $nome no $servico, mas $explicacao.',
    SituacaoDaFaixa.toqueRecusado ||
    SituacaoDaFaixa.interrompido =>
      'Na busca por $nome no $servico, $explicacao.',
    _ => 'Mandei o $servico tocar $nome, mas $explicacao.',
  };
  return dica.isEmpty ? corpo : '$corpo $dica';
}
