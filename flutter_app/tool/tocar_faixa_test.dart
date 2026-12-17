/// Teste da faixa certa na busca — bloco 181 (roteiro, item 4.4).
///
/// Roda com `dart run tool/tocar_faixa_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/execucao.dart';
import 'package:jarvis_nova/core/tocar_faixa.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

ResultadoAparelho resposta({
  bool ok = true,
  String? situacao,
  String mensagem = 'Tocando "Tempo Perdido" — Legião Urbana, no Spotify.',
}) =>
    ResultadoAparelho(
      ok: ok,
      mensagem: mensagem,
      detalhes: {
        'ok': ok,
        if (situacao != null) 'situacao': situacao,
      },
    );

void main() {
  // -------------------------------------------------- leitura da situação
  final esperado = <String, SituacaoDaFaixa>{
    'confirmada': SituacaoDaFaixa.confirmada,
    'tocado': SituacaoDaFaixa.tocadaSemConfirmacao,
    'sem_resultado': SituacaoDaFaixa.semResultado,
    'recusado': SituacaoDaFaixa.toqueRecusado,
    'sem_servico': SituacaoDaFaixa.semServico,
    'interrompido': SituacaoDaFaixa.interrompido,
    'sem_confirmacao': SituacaoDaFaixa.semConfirmacao,
  };
  esperado.forEach((chave, situacao) {
    exigir(
      situacaoDaFaixa(resposta(situacao: chave)) == situacao,
      'situação «$chave» deveria virar ${situacao.name}',
    );
  });

  exigir(
    situacaoDaFaixa(resposta(situacao: '  CONFIRMADA ')) ==
        SituacaoDaFaixa.confirmada,
    'situação com espaço e maiúscula é lida',
  );
  exigir(
    situacaoDaFaixa(resposta(situacao: 'qualquer_outra')) ==
        SituacaoDaFaixa.desconhecida,
    'situação desconhecida não vira sucesso',
  );
  exigir(
    situacaoDaFaixa(resposta()) == SituacaoDaFaixa.confirmada,
    'Android antigo com ok verdadeiro continua confirmado',
  );
  exigir(
    situacaoDaFaixa(resposta(ok: false)) == SituacaoDaFaixa.recusaDoAndroid,
    'ok falso sem situação é a recusa do Android',
  );
  exigir(
    situacaoDaFaixa(resposta(ok: false, situacao: 'sem_servico')) ==
        SituacaoDaFaixa.semServico,
    'situação presente vale mesmo com ok falso',
  );
  exigir(
    situacaoDaFaixa(resposta(
            ok: false,
            situacao: 'tocado',
            mensagem: ''))
        == SituacaoDaFaixa.tocadaSemConfirmacao,
    'toque sem confirmação vale com ok falso',
  );

  // -------------------------------------------------- o que confirma a faixa
  for (final situacao in SituacaoDaFaixa.values) {
    final confirmada = situacao == SituacaoDaFaixa.confirmada;
    exigir(
      faixaConfirmada(situacao) == confirmada,
      'faixaConfirmada(${situacao.name}) deveria ser $confirmada',
    );
  }
  exigir(faixaConfirmada(SituacaoDaFaixa.confirmada),
      'confirmada é a única que confirma');
  exigir(!faixaConfirmada(SituacaoDaFaixa.tocadaSemConfirmacao),
      'toque sem confirmação não confirma');
  exigir(!faixaConfirmada(SituacaoDaFaixa.semConfirmacao),
      'sessão que não confirmou não confirma');
  exigir(!faixaConfirmada(SituacaoDaFaixa.recusaDoAndroid),
      'recusa do Android não confirma');
  exigir(!faixaConfirmada(SituacaoDaFaixa.desconhecida),
      'situação ausente não vira sucesso');

  // -------------------------------------------------- explicações e dicas
  for (final situacao in SituacaoDaFaixa.values) {
    final explicacao = explicacaoDaFaixa(situacao);
    exigir(explicacao.trim().isNotEmpty,
        '${situacao.name} precisa de explicação');
    exigir(!explicacao.endsWith('.'),
        '${situacao.name}: explicação entra no meio da frase, sem ponto final');
  }
  exigir(
    explicacaoDaFaixa(SituacaoDaFaixa.tocadaSemConfirmacao)
        .contains('não confirmou'),
    'toque sem confirmação diz que a sessão não confirmou',
  );
  exigir(
    explicacaoDaFaixa(SituacaoDaFaixa.semResultado)
        .contains('não achei'),
    'sem resultado diz que não achou na tela',
  );
  exigir(
    explicacaoDaFaixa(SituacaoDaFaixa.toqueRecusado).contains('recusou'),
    'toque recusado diz quem recusou',
  );
  exigir(
    explicacaoDaFaixa(SituacaoDaFaixa.semServico).contains('acessibilidade'),
    'sem serviço cita a acessibilidade',
  );
  exigir(
    explicacaoDaFaixa(SituacaoDaFaixa.interrompido).contains('interrompido'),
    'interrompido diz que o toque foi interrompido',
  );

  for (final situacao in const [
    SituacaoDaFaixa.semServico,
    SituacaoDaFaixa.semResultado,
    SituacaoDaFaixa.toqueRecusado,
    SituacaoDaFaixa.interrompido,
    SituacaoDaFaixa.tocadaSemConfirmacao,
    SituacaoDaFaixa.semConfirmacao,
  ]) {
    exigir(dicaParaTocarAFaixa(situacao).trim().isNotEmpty,
        '${situacao.name} precisa de dica');
  }
  for (final situacao in const [
    SituacaoDaFaixa.confirmada,
    SituacaoDaFaixa.recusaDoAndroid,
    SituacaoDaFaixa.desconhecida,
  ]) {
    exigir(dicaParaTocarAFaixa(situacao).isEmpty,
        '${situacao.name} não precisa de dica');
  }
  exigir(
    dicaParaTocarAFaixa(SituacaoDaFaixa.semServico).contains('acessibilidade'),
    'dica de sem serviço manda autorizar a acessibilidade',
  );
  exigir(
    dicaParaTocarAFaixa(SituacaoDaFaixa.semResultado).contains('toque na faixa'),
    'dica de sem resultado manda tocar na faixa',
  );
  exigir(
    dicaParaTocarAFaixa(SituacaoDaFaixa.semConfirmacao)
        .contains('spotify:track:'),
    'dica de sem confirmação aponta o link exato',
  );

  // -------------------------------------------------- frases do relato
  final confirmada = relatarFaixa(
    situacao: SituacaoDaFaixa.confirmada,
    faixa: 'Tempo Perdido',
    app: 'Spotify',
  );
  exigir(confirmada.contains('"Tempo Perdido"'),
      'confirmada cita a faixa pedida');
  exigir(confirmada.contains('sessão de mídia confirmou'),
      'confirmada diz quem confirmou');
  exigir(!confirmada.contains('Confira a busca'),
      'confirmada não manda tocar de novo');

  final tocada = relatarFaixa(
    situacao: SituacaoDaFaixa.tocadaSemConfirmacao,
    faixa: 'Tempo Perdido',
  );
  exigir(tocada.contains('toquei no primeiro resultado'),
      'toque sem confirmação diz que tocou no resultado');
  exigir(tocada.contains('não confirmou'),
      'toque sem confirmação diz o que faltou');
  exigir(tocada.contains('Confira a busca'),
      'toque sem confirmação dá a dica');

  final semResultado = relatarFaixa(
    situacao: SituacaoDaFaixa.semResultado,
    faixa: 'Tempo Perdido',
  );
  exigir(semResultado.contains('Abri a busca'),
      'sem resultado diz que abriu a busca');
  exigir(semResultado.contains('não achei'), 'sem resultado diz que não achou');
  exigir(!semResultado.contains('toquei'), 'sem resultado não finge toque');

  final semServico = relatarFaixa(
    situacao: SituacaoDaFaixa.semServico,
    faixa: 'Tempo Perdido',
  );
  exigir(semServico.contains('acessibilidade'),
      'sem serviço diz o que falta');
  exigir(semServico.contains('Autorize'),
      'sem serviço manda autorizar');

  final recusado = relatarFaixa(
    situacao: SituacaoDaFaixa.toqueRecusado,
    faixa: 'Tempo Perdido',
  );
  exigir(recusado.contains('recusou'), 'toque recusado diz que o app recusou');

  final semConfirmacao = relatarFaixa(
    situacao: SituacaoDaFaixa.semConfirmacao,
    faixa: 'Tempo Perdido',
  );
  exigir(semConfirmacao.contains('Mandei o Spotify tocar'),
      'sem confirmação diz o que mandou');
  exigir(semConfirmacao.contains('spotify:track:'),
      'sem confirmação dá a dica do link');

  final desconhecida = relatarFaixa(
    situacao: SituacaoDaFaixa.desconhecida,
    faixa: 'Tempo Perdido',
  );
  exigir(desconhecida.contains('não confirmou'),
      'desconhecida é honesta: não confirmou');

  final recusa = 'O Spotify não está instalado ou não aceitou o pedido.';
  final doAndroid = relatarFaixa(
    situacao: SituacaoDaFaixa.recusaDoAndroid,
    faixa: 'Tempo Perdido',
    recusa: recusa,
  );
  exigir(doAndroid == recusa,
      'recusa do Android devolve exatamente a mensagem dele');

  final semMensagem = relatarFaixa(
    situacao: SituacaoDaFaixa.recusaDoAndroid,
    faixa: 'Tempo Perdido',
  );
  exigir(semMensagem.contains('Não consegui tocar'),
      'sem mensagem do Android, a frase é própria e honesta');

  final vazia = relatarFaixa(
    situacao: SituacaoDaFaixa.confirmada,
    faixa: '  ',
    app: ' ',
  );
  exigir(vazia.contains('a faixa') && vazia.contains('Spotify'),
      'faixa e app vazios usam o padrão');

  // -------------------------------------------------- plano com toque
  final plano = PlanoDeExecucao.musica(
    acao: 'tocar "Tempo Perdido" no Spotify',
    alvo: 'Tempo Perdido',
    tocar: true,
  );
  exigir(
    plano.ordem.join(',') ==
        [
          Etapa.preparar,
          Etapa.acharAlvo,
          Etapa.abrir,
          Etapa.tocar,
          Etapa.verificarEfeito,
          Etapa.relatar,
        ].join(','),
    'a faixa tem o toque no resultado entre abrir e verificar o efeito',
  );
  exigir(plano.temToque, 'o plano da faixa tem etapa de toque');
  exigir(
    plano.passos.any((p) =>
        p.etapa == Etapa.tocar &&
        p.descricao.contains('primeiro resultado da busca')),
    'o plano deveria citar o toque no primeiro resultado da busca',
  );
  exigir(
    plano.passos.any((p) =>
        p.etapa == Etapa.verificarEfeito &&
        p.descricao.contains('sessão de mídia ficou tocando a faixa')),
    'o plano deveria dizer que a sessão confirma a faixa',
  );

  final semToque = PlanoDeExecucao.musica(
    acao: 'pausar o Spotify',
    alvo: 'Tempo Perdido',
  );
  exigir(
    semToque.ordem.join(',') ==
        [
          Etapa.preparar,
          Etapa.acharAlvo,
          Etapa.abrir,
          Etapa.verificarEfeito,
          Etapa.relatar,
        ].join(','),
    'o plano de música sem faixa continua sem etapa de toque',
  );
  exigir(!semToque.temToque, 'pausar não ganha toque');
  exigir(
    semToque.passos.any((p) =>
        p.etapa == Etapa.verificarEfeito &&
        p.descricao.contains('aceitou a ação')),
    'o plano de música sem faixa mantém a frase antiga',
  );

  // ------------------------------------------- app escolhido (bloco 196)
  final noDeezer = interpretarSpotify('toca Bohemian Rhapsody no Deezer');
  exigir(noDeezer != null && noDeezer.acao == AcaoSpotify.tocar,
      'tocar faixa no Deezer foi reconhecido');
  exigir(noDeezer!.faixa.toLowerCase() == 'bohemian rhapsody',
      '“no Deezer” sai do nome da faixa e veio "${noDeezer.faixa}"');
  exigir(noDeezer.app?.id == 'deezer',
      'o app citado no pedido é o Deezer');
  exigir(noDeezer.pacote == 'deezer.android.app',
      'o pacote do Deezer vai para o Android');
  exigir(noDeezer.nomeDoApp == 'Deezer',
      'o nome do app na resposta é Deezer');
  exigir(noDeezer.resumo == 'tocar "Bohemian Rhapsody" no Deezer',
      'o resumo cita o app e a faixa limpa');

  final noYoutube = interpretarSpotify('toca Bohemian Rhapsody no YouTube Music');
  exigir(noYoutube != null && noYoutube.acao == AcaoSpotify.tocar,
      'tocar faixa no YouTube Music foi reconhecido');
  exigir(noYoutube!.faixa.toLowerCase() == 'bohemian rhapsody',
      '“no YouTube Music” sai do nome da faixa e veio "${noYoutube.faixa}"');
  exigir(noYoutube.app?.id == 'youtube_music',
      'o app citado no pedido é o YouTube Music');
  exigir(noYoutube.pacote == 'com.google.android.apps.youtube.music',
      'o pacote do YouTube Music vai para o Android');

  final semApp = interpretarSpotify('coloca a faixa Bohemian Rhapsody');
  exigir(semApp != null && semApp.acao == AcaoSpotify.tocar,
      'tocar faixa sem app continua valendo');
  exigir(semApp!.app == null, 'sem app citado o pedido não inventa app');
  exigir(semApp.pacote == 'com.spotify.music',
      'sem app citado o pacote continua o do Spotify');
  exigir(semApp.nomeDoApp == 'Spotify',
      'sem app citado a resposta continua Spotify');
  exigir(semApp.faixa.toLowerCase() == 'bohemian rhapsody',
      'sem app citado a faixa não muda');

  final soApp = interpretarSpotify('toca no Deezer');
  exigir(soApp == null,
      '“toca no Deezer” sem faixa continua sendo retomada, não busca');

  // --------------------------------------------- endereços de busca
  final uSpotify = urisDeBuscaDaFaixa('com.spotify.music', 'Tempo Perdido');
  exigir(uSpotify.length == 1 && uSpotify.first.startsWith('spotify:search:'),
      'busca do Spotify usa spotify:search:');
  final uDeezer = urisDeBuscaDaFaixa('deezer.android.app', 'Tempo Perdido');
  exigir(uDeezer.length == 2,
      'busca do Deezer tenta o esquema do app e depois o site');
  exigir(uDeezer.first.startsWith('deezer://www.deezer.com/search/'),
      'busca do Deezer abre o esquema do app');
  exigir(uDeezer.last.startsWith('https://www.deezer.com/search/'),
      'busca do Deezer tem o site como reserva');
  final uYoutube = urisDeBuscaDaFaixa(
      'com.google.android.apps.youtube.music', 'Tempo Perdido');
  exigir(uYoutube.length == 1 &&
          uYoutube.first.startsWith('https://music.youtube.com/search?q='),
      'busca do YouTube Music usa o endereço de busca do app');
  exigir(uDeezer.first.contains('Tempo%20Perdido'),
      'os espaços da faixa vão codificados');
  exigir(urisDeBuscaDaFaixa('org.videolan.vlc', 'Tempo Perdido').isEmpty,
      'app fora da lista não ganha endereço de busca inventado');
  exigir(urisDeBuscaDaFaixa('deezer.android.app', '  ').isEmpty,
      'faixa vazia não gera endereço de busca');

  final fraseDeezer = relatarFaixa(
    situacao: SituacaoDaFaixa.confirmada,
    faixa: 'Bohemian Rhapsody',
    app: 'Deezer',
  );
  exigir(fraseDeezer.contains('no Deezer'),
      'a frase da faixa confirmada cita o app do pedido');
  exigir(!fraseDeezer.contains('Spotify'),
      'a frase do Deezer não cita o Spotify');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) {
    throw StateError('tocar faixa: $falhas falha(s)');
  }
}
