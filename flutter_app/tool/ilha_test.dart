/// Teste da ilha do topo (Fase 4 do roteiro).
///
/// Roda com `dart run tool/ilha_test.dart` — Dart puro, sem emulador.
/// O que se prende aqui é a regra da pílula: o que mostra, o que cada toque faz,
/// quando some e o que o Android recebe. O desenho em si só se vê no aparelho.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/ilha.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

void main() {
  // ---------------------------------------------------------------- horário
  final momento = DateTime(2026, 12, 8, 14, 5);
  iguais('14:05', formatarHora(momento), 'hora com zero à esquerda');
  iguais('ter, 8 dez', formatarDataCurta(momento), 'data curta em português');
  iguais('09:00', formatarHora(DateTime(2026, 1, 1, 9)), 'hora de um dígito');
  iguais('0:07', formatarDuracao(const Duration(seconds: 7)),
      'duração curta sem zero no minuto');
  iguais('3:07', formatarDuracao(const Duration(minutes: 3, seconds: 7)),
      'duração de música');
  iguais('1:02:03',
      formatarDuracao(const Duration(hours: 1, minutes: 2, seconds: 3)),
      'duração com hora');

  // ----------------------------------------------------------------- faixa
  final faixa = FaixaNaIlha(
    titulo: '  Tempo Perdido ',
    artista: 'Legião Urbana',
    posicao: const Duration(seconds: 60),
    duracao: const Duration(seconds: 120),
  );
  exigir(faixa.valida, 'faixa com título é válida');
  iguais(0.5, faixa.fracao, 'metade da faixa é meia barra');
  iguais('1:00 / 2:00', faixa.tempo, 'tempo da faixa');
  iguais('Tempo Perdido — Legião Urbana', faixa.descricao,
      'título e artista sem espaços sobrando');

  final passouDoFim = FaixaNaIlha(
    titulo: 'X',
    posicao: const Duration(seconds: 200),
    duracao: const Duration(seconds: 120),
  );
  iguais(1.0, passouDoFim.fracao, 'a barra não passa de 100%');

  final semDuracao =
      FaixaNaIlha(titulo: 'X', posicao: const Duration(seconds: 30));
  iguais(0.0, semDuracao.fracao, 'sem duração a barra fica em zero');
  iguais('0:30', semDuracao.tempo, 'sem duração só a posição');
  exigir(!const FaixaNaIlha(titulo: '   ').valida,
      'título vazio não é faixa');
  iguais('X', const FaixaNaIlha(titulo: 'X', artista: '  ').descricao,
      'artista vazio não deixa travessão solto');

  // ------------------------------------------------------- retrato e textos
  final retrato = RetratoDaIlha(
    momento: momento,
    bateria: 82,
    audio: EstadoDeAudio.tocando,
    faixa: faixa,
    lanternaAcesa: false,
    musicaTocando: true,
  );
  iguais('14:05 · ter, 8 dez', retrato.linhaDoTempo,
      'linha do tempo da pílula');
  iguais('82%', retrato.bateriaTexto, 'bateria comum');
  iguais('Tempo Perdido — Legião Urbana', retrato.audioTexto,
      'tocando mostra a faixa, não a palavra genérica');
  exigir(retrato.pontoPulsando, 'a escuta armada pulsa');
  iguais(0xFF3E8FBF, retrato.cor, 'cor do JARVIS');
  iguais(0xFF2ED47A, retrato.corDoEstado, 'ponto verde da escuta');
  exigir(!retrato.privacidadeEmUso, 'sem microfone nem câmera em uso');
  iguais('', retrato.privacidadeTexto, 'privacidade vazia não mostra nada');

  final semBateria = RetratoDaIlha(momento: momento);
  iguais('?', semBateria.bateriaTexto,
      'bateria desconhecida é interrogação, nunca 0%');
  final carregando = RetratoDaIlha(momento: momento, bateria: 41, carregando: true);
  iguais('41% ⚡', carregando.bateriaTexto, 'carregando tem o raio');
  iguais('100%', RetratoDaIlha(momento: _fixo, bateria: 142).bateriaTexto,
      'bateria acima de 100 é presa em 100');
  iguais('ouvindo você', EstadoDoJarvis.ouvindo.texto, 'texto de ouvindo');
  iguais('quieto', EstadoDeAudio.silencio.texto, 'texto do silêncio');

  final tocandoSemFaixa = RetratoDaIlha(
    momento: momento,
    audio: EstadoDeAudio.tocando,
  );
  iguais('tocando', tocandoSemFaixa.audioTexto,
      'tocando sem título não inventa faixa');

  final ultron = RetratoDaIlha(
    momento: momento,
    modo: ModoDaIlha.ultron,
  );
  iguais(0xFFD92332, ultron.cor, 'cor do ULTRON');
  iguais('ULTRON', ultron.modo.rotulo, 'rótulo do modo');

  final discreto = RetratoDaIlha(momento: momento, modoDiscreto: true);
  iguais(0xFF8A9AA5, discreto.cor, 'modo discrição em cinza');
  exigir(!discreto.pontoPulsando, 'discrição não pulsa');

  final privado = RetratoDaIlha(
    momento: momento,
    microfoneEmUso: true,
    cameraEmUso: true,
  );
  iguais('microfone e câmera em uso', privado.privacidadeTexto,
      'os dois indicadores juntos');
  exigir(privado.linhasDoPainel.contains('microfone e câmera em uso'),
      'o painel expandido mostra o indicador de privacidade');
  exigir(privado.linhasDoPainel.length == 5,
      'o painel tem cinco linhas com privacidade e quatro sem');

  // ---------------------------------------------------------------- botões
  final botoes = BotaoDaIlha.lista(
    lanternaAcesa: true,
    musicaTocando: true,
    mudo: false,
  );
  iguais(4, botoes.length, 'quatro botões');
  iguais(AcaoDaIlha.lanterna, botoes[0].acao, 'lanterna primeiro');
  iguais(AcaoDaIlha.falarAgora, botoes[3].acao, 'falar agora por último');
  iguais('apagar lanterna', botoes[0].rotulo,
      'com a lanterna acesa o rótulo manda apagar');
  exigir(botoes[0].ligado, 'lanterna acesa aparece ligada');
  iguais('pausar música', botoes[1].rotulo, 'música tocando manda pausar');
  iguais('silenciar', botoes[2].rotulo, 'volume normal manda silenciar');
  iguais('falar agora', botoes[3].rotulo, 'falar agora é o rótulo fixo');
  iguais(
      'lanterna|musica|silencio|falarAgora',
      [for (final b in botoes) b.acao.name].join('|'),
      'a ordem dos botões é a do desenho');

  final mudoECalmo = BotaoDaIlha.lista(
    lanternaAcesa: false,
    musicaTocando: false,
    mudo: true,
  );
  iguais('acender lanterna', mudoECalmo[0].rotulo, 'lanterna apagada manda acender');
  iguais('tocar música', mudoECalmo[1].rotulo, 'música parada manda tocar');
  iguais('desmutar', mudoECalmo[2].rotulo, 'mudo manda desmutar');
  exigir(mudoECalmo[2].dica.contains('50%'),
      'a dica do desmutar diz que o volume volta em 50%');

  iguais('liga a lanterna', BotaoDaIlha.frase(
    acao: AcaoDaIlha.lanterna,
    lanternaAcesa: false,
    musicaTocando: false,
    mudo: false,
  ), 'frase da lanterna apagada');
  iguais('desliga a lanterna', BotaoDaIlha.frase(
    acao: AcaoDaIlha.lanterna,
    lanternaAcesa: true,
    musicaTocando: false,
    mudo: false,
  ), 'frase da lanterna acesa');
  iguais('pausa a música', BotaoDaIlha.frase(
    acao: AcaoDaIlha.musica,
    lanternaAcesa: false,
    musicaTocando: true,
    mudo: false,
  ), 'frase de pausar');
  iguais('continua o som', BotaoDaIlha.frase(
    acao: AcaoDaIlha.musica,
    lanternaAcesa: false,
    musicaTocando: false,
    mudo: false,
  ), 'frase de retomar (a que o léxico entende)');
  iguais('silencia', BotaoDaIlha.frase(
    acao: AcaoDaIlha.silencio,
    lanternaAcesa: false,
    musicaTocando: false,
    mudo: false,
  ), 'frase de silenciar');
  iguais('volume em 50', BotaoDaIlha.frase(
    acao: AcaoDaIlha.silencio,
    lanternaAcesa: false,
    musicaTocando: false,
    mudo: true,
  ), 'frase de desmutar com volume explícito');
  exigir(
      BotaoDaIlha.frase(
            acao: AcaoDaIlha.falarAgora,
            lanternaAcesa: false,
            musicaTocando: false,
            mudo: false,
          ) ==
          null,
      'falar agora não vira frase de voz');

  // --------------------------------------------------------------- gestos
  iguais(GestoDaIlha.nada,
      GestosDaIlha.deArrasto(dx: 2, dy: 3, duracaoMs: 100),
      'dedo parado não é gesto');
  iguais(GestoDaIlha.proximaFaixa,
      GestosDaIlha.deArrasto(dx: 120, dy: 4, duracaoMs: 180),
      'deslize rápido é próxima faixa');
  iguais(GestoDaIlha.mover,
      GestosDaIlha.deArrasto(dx: 120, dy: 4, duracaoMs: 900),
      'arrasto lento é mover, não pular faixa');
  iguais(GestoDaIlha.pausarEscuta,
      GestosDaIlha.deArrasto(dx: 4, dy: -30, duracaoMs: 400),
      'arrastar para cima pausa a escuta');
  iguais(GestoDaIlha.expandir,
      GestosDaIlha.deArrasto(dx: 4, dy: 30, duracaoMs: 400),
      'arrastar para baixo abre o painel');
  iguais(GestoDaIlha.mover,
      GestosDaIlha.deArrasto(dx: 18, dy: 2, duracaoMs: 800),
      'arrasto lateral curto move');
  iguais(GestoDaIlha.expandir, GestosDaIlha.deToque(duplo: false),
      'toque simples expande');
  iguais(GestoDaIlha.falarAgora, GestosDaIlha.deToque(duplo: true),
      'toque duplo fala agora');

  // ----------------------------------------------------------- convivência
  final bloqueada = RegrasDaIlha.avaliar(
    telaBloqueada: true,
    modoDiscreto: false,
    appEmFoco: 'com.jarvis.nova',
  );
  exigir(!bloqueada.visivel, 'nada de pílula na tela de bloqueio');
  iguais(RegrasDaIlha.motivoTelaBloqueada, bloqueada.motivo,
      'motivo da tela bloqueada');

  final youtube = RegrasDaIlha.avaliar(
    telaBloqueada: false,
    modoDiscreto: false,
    appEmFoco: 'com.google.android.youtube',
  );
  exigir(!youtube.visivel, 'a pílula some no YouTube');
  iguais(RegrasDaIlha.motivoVideoOuJogo, youtube.motivo,
      'motivo de vídeo ou jogo');

  final youtubeComAtividade = RegrasDaIlha.avaliar(
    telaBloqueada: false,
    modoDiscreto: false,
    appEmFoco: 'com.google.android.youtube/.HomeActivity',
  );
  exigir(!youtubeComAtividade.visivel,
      'pacote com atividade também esconde');

  final jogo = RegrasDaIlha.avaliar(
    telaBloqueada: false,
    modoDiscreto: false,
    appEmFoco: 'com.miHoYo.Yuanshen:remote',
  );
  exigir(!jogo.visivel, 'pacote com processo também esconde');

  final normal = RegrasDaIlha.avaliar(
    telaBloqueada: false,
    modoDiscreto: false,
    appEmFoco: 'com.jarvis.nova',
  );
  exigir(normal.visivel, 'no JARVIS a pílula aparece');
  exigir(!normal.discreta, 'sem discrição a pílula tem cor');

  final discretoNoApp = RegrasDaIlha.avaliar(
    telaBloqueada: false,
    modoDiscreto: true,
    appEmFoco: '',
  );
  exigir(discretoNoApp.visivel, 'discrição aparece');
  exigir(discretoNoApp.discreta, 'discrição fica em cinza');

  exigir(RegrasDaIlha.escondePara('com.netflix.mediaclient'),
      'Netflix está na lista');
  exigir(!RegrasDaIlha.escondePara('com.netflix.mediaclient.extra'),
      'prefixo estranho não é o mesmo app');
  exigir(!RegrasDaIlha.escondePara('  '), 'pacote vazio não esconde');
  exigir(RegrasDaIlha.appsQueEscondem.length >= 10,
      'a lista de vídeo e jogo tem um punhado de apps');

  // ------------------------------------------------- desligar e estado nativo
  iguais('parar', DesligamentoDaIlha.metodo,
      'o método de desligar é único e se chama parar');
  iguais(3, DesligamentoDaIlha.origens.length,
      'pílula, app e núcleo desligam pelo mesmo caminho');

  final estadoLigado = EstadoDaIlhaNoAparelho(
    ativo: true,
    permissao: true,
    visivel: true,
    iniciado: true,
  );
  exigir(estadoLigado.ativo && !estadoLigado.semPermissao,
      'estado ligado com permissão');
  iguais('Pílula no topo da tela.', estadoLigado.explicacao,
      'explicação do estado ligado');
  iguais(
    'Falta autorizar “Exibir sobre outros apps” para a pílula aparecer.',
    const EstadoDaIlhaNoAparelho(permissao: false, motivo: 'sem_permissao')
        .explicacao,
    'explicação da falta de permissão',
  );
  exigir(
      const EstadoDaIlhaNoAparelho(motivo: 'tela_bloqueada')
          .explicacao
          .contains('bloqueada'),
      'explicação da tela bloqueada');

  // ------------------------------------------------------- serialização
  final mapa = RetratoDaIlha(
    momento: momento,
    bateria: 82,
    audio: EstadoDeAudio.tocando,
    faixa: faixa,
    modo: ModoDaIlha.ultron,
    musicaTocando: true,
    telaBloqueada: false,
  ).paraMapa();
  for (final chave in const [
    'modo',
    'rotuloModo',
    'corModo',
    'jarvis',
    'estadoTexto',
    'corEstado',
    'pulsa',
    'audio',
    'audioTexto',
    'hora',
    'data',
    'bateria',
    'bateriaTexto',
    'carregando',
    'tituloFaixa',
    'tempoDaFaixa',
    'fracaoFaixa',
    'privacidade',
    'visivel',
    'motivo',
    'discreto',
    'telaBloqueada',
    'botoes',
  ]) {
    exigir(mapa.containsKey(chave), 'o retrato enviado ao Android tem «$chave»');
  }
  iguais('ultron', mapa['modo'], 'modo serializado');
  iguais(82, mapa['bateria'], 'bateria serializada');
  iguais(true, mapa['visivel'], 'visibilidade serializada');
  final botoesNoMapa = mapa['botoes'];
  exigir(botoesNoMapa is List && botoesNoMapa.length == 4,
      'os quatro botões vão no retrato');
  if (botoesNoMapa is List) {
    final primeiro = botoesNoMapa.first;
    exigir(primeiro is Map && primeiro['acao'] == 'lanterna',
        'o primeiro botão do retrato é a lanterna');
    exigir(primeiro is Map && primeiro['rotulo'] == 'acender lanterna',
        'o rótulo do botão vai no retrato');
  }

  final vazio = RetratoDaIlha(momento: momento).paraMapa();
  iguais(-1, vazio['bateria'],
      'bateria desconhecida vai como -1 (o Android mostra ?)');
  iguais('', vazio['tituloFaixa'], 'sem faixa não vai título inventado');
  iguais(0.0, vazio['fracaoFaixa'], 'sem faixa a fração é zero');

  final deVolta = RetratoDaIlha.deMapa({
    'modo': 'ultron',
    'jarvis': 'erro',
    'audio': 'tocando',
    'bateria': 55,
    'carregando': true,
    'discreto': true,
    'telaBloqueada': true,
    'faixa': {
      'titulo': 'Ainda Bem',
      'artista': 'Marisa Monte',
      'posicaoMs': 30000,
      'duracaoMs': 60000,
    },
  });
  iguais(ModoDaIlha.ultron, deVolta.modo, 'modo lido de volta');
  iguais(EstadoDoJarvis.erro, deVolta.jarvis, 'estado lido de volta');
  iguais(EstadoDeAudio.tocando, deVolta.audio, 'áudio lido de volta');
  iguais(55, deVolta.bateria, 'bateria lida de volta');
  exigir(deVolta.carregando, 'carregando lido de volta');
  exigir(deVolta.modoDiscreto, 'discrição lida de volta');
  exigir(deVolta.telaBloqueada, 'tela bloqueada lida de volta');
  iguais(0.5, deVolta.faixa?.fracao, 'fração da faixa lida de volta');

  final semNada = RetratoDaIlha.deMapa(null);
  iguais(ModoDaIlha.jarvis, semNada.modo, 'sem dados cai no JARVIS');
  iguais(EstadoDoJarvis.esperando, semNada.jarvis,
      'sem dados cai na escuta armada');
  exigir(semNada.bateria == null, 'sem dados a bateria é desconhecida');

  final estadoNativo = EstadoDaIlhaNoAparelho.deMapa({
    'ativo': true,
    'permissao': true,
    'visivel': false,
    'discreta': true,
    'expandida': true,
    'motivo': '',
    'iniciado': true,
  });
  exigir(estadoNativo.ativo, 'estado nativo ativo');
  exigir(estadoNativo.discreta, 'estado nativo discreto');
  exigir(estadoNativo.expandida, 'estado nativo expandido');
  exigir(estadoNativo.iniciado, 'estado nativo iniciado');
  exigir(!EstadoDaIlhaNoAparelho.deMapa('lixo').ativo,
      'estado nativo inválido não inventa atividade');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('ilha do topo com $falhas falha(s)');
  }
  print('OK: ilha do topo — $verificacoes verificações '
      '(textos, botões, gestos, visibilidade e retrato).');
}

/// Data fixa para os casos de bateria (não depende do relógio da máquina).
final DateTime _fixo = DateTime(2026, 12, 8, 14, 5);
