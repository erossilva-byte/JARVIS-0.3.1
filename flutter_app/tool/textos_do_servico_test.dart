// Teste puro do Bloco 186 — a notificação do serviço fala a persona em vigor.
//
// Roda sem Flutter: `dart run --enable-asserts tool/textos_do_servico_test.dart`.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/textos_do_servico.dart';

int verificacoes = 0;
int falhas = 0;

void exigir(bool condicao, String motivo) {
  verificacoes++;
  if (!condicao) {
    falhas++;
    print('FALHA: $motivo');
  }
}

void main() {
  final jarvis = TextosDoServico.doModo('jarvis');
  final ultron = TextosDoServico.doModo('ultron');

  // JARVIS: os textos antigos continuam iguais.
  exigir(jarvis.nomeApp == 'J.A.R.V.I.S. Nova', 'nome do app no JARVIS');
  exigir(jarvis.tituloAtivo == 'JARVIS ativo', 'título ativo do JARVIS');
  exigir(jarvis.ouvindo.contains('JARVIS ativo'), 'notificação do JARVIS');
  exigir(jarvis.ouvindo.contains('ouvindo sua pergunta ou comando'),
      'notificação do JARVIS diz o que está ouvindo');
  exigir(jarvis.pedido == 'Pergunte ou dê um comando…', 'pedido do JARVIS');
  exigir(jarvis.naoEntendi.contains('por favor'),
      'JARVIS pede de novo com cortesia');
  exigir(jarvis.confirmarToque.contains('diga confirmar ou cancelar'),
      'confirmação do JARVIS explica as palavras');
  exigir(jarvis.agindoNaTela == 'Agindo na tela…', 'aviso de tela do JARVIS');
  exigir(jarvis.abrindo('a visão') == 'Abrindo a visão…',
      'abertura do JARVIS com alvo');

  // ULTRON: curto, seco e sem “por favor”.
  exigir(ultron.nomeApp == 'ULTRON', 'nome do app no ULTRON');
  exigir(ultron.tituloAtivo == 'ULTRON no comando', 'título ativo do ULTRON');
  exigir(ultron.ouvindo == 'ULTRON no comando · ouvindo',
      'notificação do ULTRON é curta');
  exigir(ultron.pedido == 'Diga o comando.', 'pedido do ULTRON é seco');
  exigir(ultron.naoEntendi == 'Não entendi. Repita.', 'repetição do ULTRON');
  exigir(!ultron.naoEntendi.contains('por favor'),
      'ULTRON não pede por favor');
  exigir(ultron.confirmarToque == 'Confirme: confirmar ou cancelar.',
      'confirmação do ULTRON é curta');
  exigir(ultron.agindoNaTela == 'Agindo na tela.', 'aviso de tela do ULTRON');
  exigir(ultron.abrindo('a visão') == 'Abrindo a visão…',
      'abertura do ULTRON com alvo');

  // Nenhum texto vazio e nenhuma menção cruzada.
  for (final textos in [jarvis, ultron]) {
    for (final entrada in textos.paraMapa().entries) {
      exigir(entrada.value.trim().isNotEmpty,
          'texto vazio em ${entrada.key}');
    }
  }
  exigir(!ultron.paraMapa().values.any((t) => t.contains('JARVIS')),
      'ULTRON não menciona o JARVIS nos textos do serviço');
  exigir(!jarvis.paraMapa().values.any((t) => t.contains('ULTRON')),
      'JARVIS não menciona o ULTRON nos textos do serviço');

  // Modo desconhecido ou vazio cai no JARVIS, sem inventar persona.
  exigir(TextosDoServico.doModo('').tituloAtivo == 'JARVIS ativo',
      'modo vazio cai no JARVIS');
  exigir(TextosDoServico.doModo('  ULTRON ').tituloAtivo == 'ULTRON no comando',
      'modo com espaço e maiúsculas ainda é ULTRON');
  exigir(TextosDoServico.doModo('outro').nomeApp == 'J.A.R.V.I.S. Nova',
      'modo desconhecido cai no JARVIS');

  // Alvo vazio não deixa frase quebrada.
  exigir(ultron.abrindo('  ') == 'Abrindo…', 'alvo vazio não quebra a frase');
  exigir(jarvis.abrindo('') == 'Abrindo…', 'abertura sem alvo é honesta');

  // O mapa tem todas as chaves que o Android repete.
  for (final chave in [
    'nomeApp',
    'tituloAtivo',
    'ouvindo',
    'pedido',
    'naoEntendi',
    'confirmarToque',
    'agindoNaTela',
    'abrindoPrefixo',
  ]) {
    exigir(jarvis.paraMapa().containsKey(chave), 'mapa sem «$chave»');
  }

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) throw StateError('$falhas falha(s) no teste puro');
}
