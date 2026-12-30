// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/gestos_mao.dart';

int total = 0;
int falhas = 0;

void ok(String nome, bool cond, [Object? detalhe]) {
  total++;
  if (cond) {
    print('OK: $nome');
  } else {
    falhas++;
    print('FALHA: $nome${detalhe != null ? ' -> $detalhe' : ''}');
  }
}

const List<String> FRASES_VOZ_GESTOS_MAO = <String>[
  'Jarvis, modo gestos de mão',
  'modo gestos de mão',
  'Jarvis, ativar gestos de mão',
  'ligar o modo gestos de mão',
  'Jarvis, desativar gestos de mão',
  'desligar o modo gestos de mão',
  'sair do modo gestos de mão',
  'Jarvis, estado dos gestos de mão',
];
const List<String> RESULTADOS_VOZ_GESTOS_MAO = <String>[
  'ativar',
  'ativar',
  'ativar',
  'ativar',
  'desativar',
  'desativar',
  'desativar',
  'estado',
];

void main() {
  // 1. Os 4 gestos e as 4 ações.
  ok('4 gestos definidos', gestosMao.length == 4, gestosMao.length);
  ok('4 ações definidas', acoesGestosMao.length == 4, acoesGestosMao.length);
  ok('gesto pinça → zoom',
      gestosMao[0].id == 'pinca' && gestosMao[0].nome == 'Pinça' && gestosMao[0].acao == 'zoom');
  ok('gesto mão direita → avançar',
      gestosMao[1].id == 'direita' && gestosMao[1].nome == 'Mão direita' && gestosMao[1].acao == 'avancar');
  ok('gesto mão esquerda → voltar',
      gestosMao[2].id == 'esquerda' && gestosMao[2].nome == 'Mão esquerda' && gestosMao[2].acao == 'voltar');
  ok('gesto dois toques → clique',
      gestosMao[3].id == 'dois_toques' && gestosMao[3].nome == 'Dois toques' && gestosMao[3].acao == 'clique');
  ok('ação zoom definida', acoesGestosMao[0].id == 'zoom' && acoesGestosMao[0].nome == 'Zoom');
  ok('ação avançar definida', acoesGestosMao[1].id == 'avancar' && acoesGestosMao[1].nome == 'Avançar');
  ok('ação voltar definida', acoesGestosMao[2].id == 'voltar' && acoesGestosMao[2].nome == 'Voltar');
  ok('ação clique definida', acoesGestosMao[3].id == 'clique' && acoesGestosMao[3].nome == 'Clique');
  for (final g in gestosMao) {
    final m = mapearGestoGestosMao(g.id);
    ok('mapeamento de ${g.id}', m != null && m.acao.id == g.acao);
    ok('descrição de ${g.id} não vazia', g.descricao.length > 20);
  }
  ok('gesto desconhecido não mapeia', mapearGestoGestosMao('voar') == null);
  ok('id vazio não mapeia', mapearGestoGestosMao('') == null);

  // 2. Limite honesto: sem modelo de mãos, sem câmera.
  ok('texto sem modelo exato',
      textoModeloAusenteGestosMao == 'Detecção de mãos requer modelo que não está instalado.');
  ok('limites citam MediaPipe Hands',
      limitesGestosMao.any((l) => l.contains('MediaPipe Hands')));
  ok('limites dizem que não acessa a câmera',
      limitesGestosMao.any((l) => l.contains('sem acessar a câmera')));
  ok('limites dizem que nenhuma imagem é gravada',
      limitesGestosMao.any((l) => l.contains('Nenhuma imagem é gravada nem enviada.')));
  ok('limites separam do gesto de virar o celular',
      limitesGestosMao.any((l) => l.contains('Gestos e modo noturno')));
  ok('timeout de 5 minutos', tempoLimiteGestosMaoMs == 300000, tempoLimiteGestosMaoMs);

  // 3. Modo de gestos: ativar, tempo restante, desativar e expirar.
  const T0 = 1000000;
  var e = estadoInicialGestosMao();
  ok('modo começa desligado',
      e.ativo == false && e.iniciadoEm == null && e.feedback.isEmpty);
  ok('desligado não tem tempo restante', tempoRestanteGestosMao(e, T0) == 0);
  ok('gesto com modo desligado é ignorado',
      reconhecerGestoGestosMao(e, 'pinca', T0).ok == false);
  ok('modo desligado devolve feedback inativo',
      reconhecerGestoGestosMao(e, 'pinca', T0).feedback == textoModoInativoGestosMao);
  ok('feedback inicial é o texto de inativo',
      feedbackGestosMao(e) == textoModoInativoGestosMao);

  e = ativarModoGestosMao(e, T0);
  ok('ativar liga o modo e marca o início',
      e.ativo && e.iniciadoEm == T0 && e.motivo == 'ativado');
  ok('ativar devolve feedback com o limite honesto',
      e.feedback == textoModoAtivadoGestosMao &&
          e.feedback.contains(textoModeloAusenteGestosMao));
  ok(
      'ativar lista os 4 gestos',
      <String>['pinça', 'mão direita', 'mão esquerda', 'dois toques']
          .every((n) => e.feedback.contains(n)));
  ok('tempo restante cheio ao ativar', tempoRestanteGestosMao(e, T0) == 300000);
  ok('tempo restante depois de 1 minuto',
      tempoRestanteGestosMao(e, T0 + 60000) == 240000);
  ok('tempo restante nunca é negativo',
      tempoRestanteGestosMao(e, T0 + 999999) == 0);
  ok('expirar antes do tempo mantém o modo',
      expirarGestosMao(e, T0 + 299999).ativo);
  ok('expirar no limite desliga',
      expirarGestosMao(e, T0 + 300000).ativo == false);
  ok('expirar devolve feedback de tempo',
      expirarGestosMao(e, T0 + 300000).feedback == textoModoExpiradoGestosMao);
  ok('expirar marca motivo tempo',
      expirarGestosMao(e, T0 + 300000).motivo == 'tempo');

  // 4. Gestos reconhecidos no modo ligado, com feedback visual e ação.
  final r1 = reconhecerGestoGestosMao(e, 'pinca', T0 + 1000);
  ok('pinça reconhecida',
      r1.ok && r1.gesto?.id == 'pinca' && r1.acao?.id == 'zoom');
  ok('feedback visual da pinça',
      r1.feedback == 'Gesto: Pinça. Aproxima ou afasta o conteúdo.');
  ok('estado guarda último gesto e última ação',
      r1.estado.ultimoGesto == 'pinca' && r1.estado.ultimaAcao == 'zoom');
  ok('reconhecer mantém o início do modo', r1.estado.iniciadoEm == T0);
  final r2 = reconhecerGestoGestosMao(r1.estado, 'direita', T0 + 2000);
  ok('mão direita avança',
      r2.ok && r2.acao?.id == 'avancar' && r2.estado.ultimoGesto == 'direita');
  final r3 = reconhecerGestoGestosMao(r2.estado, 'esquerda', T0 + 3000);
  ok('mão esquerda volta',
      r3.ok && r3.acao?.id == 'voltar' && r3.estado.ultimoGesto == 'esquerda');
  final r4 = reconhecerGestoGestosMao(r3.estado, 'dois_toques', T0 + 4000);
  ok('dois toques clicam',
      r4.ok && r4.acao?.id == 'clique' && r4.estado.ultimoGesto == 'dois_toques');
  ok('gesto desconhecido é recusado',
      reconhecerGestoGestosMao(e, 'voar', T0 + 1000).motivo == 'gesto-desconhecido');
  ok('gesto desconhecido devolve feedback',
      reconhecerGestoGestosMao(e, 'voar', T0 + 1000).feedback ==
          textoGestoDesconhecidoGestosMao);
  ok('gesto não renova o timeout',
      reconhecerGestoGestosMao(e, 'pinca', T0 + 299000).estado.iniciadoEm == T0);
  final expirado = reconhecerGestoGestosMao(e, 'pinca', T0 + 300000);
  ok('gesto depois do timeout é recusado',
      expirado.ok == false && expirado.motivo == 'tempo');
  ok('gesto depois do timeout devolve feedback de tempo',
      expirado.feedback == textoModoExpiradoGestosMao && expirado.estado.ativo == false);
  final desligado = desativarModoGestosMao(e);
  ok(
      'desativar desliga e devolve feedback',
      desligado.ativo == false &&
          desligado.feedback == textoModoDesativadoGestosMao &&
          desligado.iniciadoEm == null);
  ok('desativar preserva motivo pedido',
      desativarModoGestosMao(e, 'voz').motivo == 'voz');

  // 5. Voz: mesmas frases exercitadas no JS.
  for (var i = 0; i < FRASES_VOZ_GESTOS_MAO.length; i++) {
    final frase = FRASES_VOZ_GESTOS_MAO[i];
    final pedido = pedidoVozGestosMao(frase);
    ok('frase "$frase" → ${RESULTADOS_VOZ_GESTOS_MAO[i]}',
        pedido == RESULTADOS_VOZ_GESTOS_MAO[i], pedido);
  }
  for (final frase in <String>[
    'modo gestos',
    'abre os gestos',
    'modo noturno',
    'virar o celular para calar',
    'gestos de mão no rato',
    '',
  ]) {
    ok('frase "$frase" não é comando de gestos de mão',
        pedidoVozGestosMao(frase) == null, pedidoVozGestosMao(frase));
  }

  // 6. Execução por voz e estado.
  final vozLigar =
      executarPedidoVozGestosMao(estadoInicialGestosMao(), 'ativar', T0);
  ok('pedido ativar liga o modo e fala',
      vozLigar.ok && vozLigar.estado.ativo && vozLigar.fala == textoModoAtivadoGestosMao);
  ok('pedido ativar registra no histórico',
      vozLigar.registro == 'gestos de mao: modo ativado');
  final vozEstado =
      executarPedidoVozGestosMao(vozLigar.estado, 'estado', T0 + 60000);
  ok(
      'pedido estado informa minutos restantes e limite',
      vozEstado.fala.contains('4 minutos restantes') &&
          vozEstado.fala.contains(textoModeloAusenteGestosMao),
      vozEstado.fala);
  ok('pedido estado registra ligado',
      vozEstado.registro == 'gestos de mao: ligado');
  final vozEstado1 = executarPedidoVozGestosMao(
      ativarModoGestosMao(estadoInicialGestosMao(), T0), 'estado', T0 + 240000);
  ok('pedido estado no último minuto usa singular',
      vozEstado1.fala.contains('1 minuto restante'), vozEstado1.fala);
  final vozDesligar =
      executarPedidoVozGestosMao(vozLigar.estado, 'desativar', T0 + 1000);
  ok('pedido desativar desliga e fala',
      vozDesligar.ok &&
          vozDesligar.estado.ativo == false &&
          vozDesligar.fala == textoModoDesativadoGestosMao);
  ok('pedido desativar registra no histórico',
      vozDesligar.registro == 'gestos de mao: modo desativado');
  final vozEstadoOff =
      executarPedidoVozGestosMao(estadoInicialGestosMao(), 'estado', T0);
  ok('pedido estado desligado fala desativado',
      vozEstadoOff.fala == textoModoDesativadoGestosMao);
  final vozExpirado =
      executarPedidoVozGestosMao(vozLigar.estado, 'estado', T0 + 300000);
  ok('pedido estado depois do tempo desliga',
      vozExpirado.estado.ativo == false && vozExpirado.fala == textoModoExpiradoGestosMao);
  final vozInvalida =
      executarPedidoVozGestosMao(vozLigar.estado, 'dancar', T0);
  ok('pedido inválido é recusado sem mudar o estado',
      vozInvalida.ok == false &&
          vozInvalida.estado.ativo &&
          vozInvalida.fala == textoPedidoDesconhecidoGestosMao);

  print('test_gestos_mao: ${total - falhas} de $total verificações');
  if (falhas > 0) throw StateError('$falhas verificação(ões) falharam');
}
