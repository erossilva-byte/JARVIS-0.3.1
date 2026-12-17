/// Teste do núcleo da luz da casa — bloco 174.
///
/// Roda com `dart run tool/luz_da_casa_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/luz_da_casa.dart';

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
  // ----------------------------------------------------- interpretação
  final simples = interpretarLuz('liga a luz');
  exigir(simples != null, '“liga a luz” é pedido de luz');
  iguais(true, simples!.ligar, '“liga a luz” é ligar');
  iguais(false, simples.explicitoDoCelular, '“a luz” não é lanterna explícita');
  iguais('', simples.ambiente, 'sem ambiente dito');

  final sala = interpretarLuz('acende a luz da sala');
  iguais('sala', sala?.ambiente, '“da sala” é o ambiente');
  iguais(true, sala?.ligar, 'acende é ligar');

  final desligar = interpretarLuz('desliga a luz do quarto');
  iguais(false, desligar?.ligar, 'desliga é desligar');
  iguais('quarto', desligar?.ambiente, '“do quarto” é o ambiente');

  final apagar = interpretarLuz('apaga as luzes');
  iguais(false, apagar?.ligar, 'apaga é desligar');

  final lanterna = interpretarLuz('liga a lanterna');
  iguais(true, lanterna?.explicitoDoCelular, 'lanterna é explícita');
  final celular = interpretarLuz('acende a luz do celular');
  iguais(true, celular?.explicitoDoCelular, '“luz do celular” é explícita');
  final telefone = interpretarLuz('liga a luz do telefone');
  iguais(true, telefone?.explicitoDoCelular, '“luz do telefone” é explícita');

  // -------------------------------------------------- não é pedido de luz
  for (final frase in const [
    'qual é a capital da França?',
    'liga para a Bia',
    'acende a tela',
    'liga a luz da tela',
    'desliga o painel',
    'luz',
  ]) {
    iguais(null, interpretarLuz(frase), '“$frase” não é pedido de luz');
  }

  // ------------------------------------------------------------ decisão
  final pedido = interpretarLuz('liga a luz')!;
  iguais(DestinoDaLuz.perguntar,
      decidirLuz(pedido, EscolhaDeLuz.perguntar).destino,
      'sem escolha, pergunta');
  iguais(DestinoDaLuz.lanterna,
      decidirLuz(pedido, EscolhaDeLuz.lanterna).destino,
      'escolha lanterna vai para a lanterna');
  iguais(DestinoDaLuz.lampada,
      decidirLuz(pedido, EscolhaDeLuz.lampada).destino,
      'escolha lâmpada vai para a lâmpada');
  iguais(DestinoDaLuz.lanterna,
      decidirLuz(interpretarLuz('liga a lanterna')!, EscolhaDeLuz.lampada)
          .destino,
      'pedido explícito do celular vence a escolha de lâmpada');
  iguais(false,
      decidirLuz(interpretarLuz('desliga a lanterna')!, EscolhaDeLuz.lampada)
          .ligar,
      'desligar a lanterna continua desligando');

  // ------------------------------------------------------- resposta curta
  iguais(EscolhaDeLuz.lanterna, EscolhaDeLuz.daResposta('lanterna'),
      '“lanterna” responde');
  iguais(EscolhaDeLuz.lanterna, EscolhaDeLuz.daResposta('a do celular'),
      '“celular” responde lanterna');
  iguais(EscolhaDeLuz.lampada, EscolhaDeLuz.daResposta('lâmpada'),
      '“lâmpada” responde');
  iguais(EscolhaDeLuz.lampada, EscolhaDeLuz.daResposta('Luz da casa'),
      '“luz da casa” responde lâmpada');
  iguais(null, EscolhaDeLuz.daResposta('não sei'), 'resposta vaga não é escolha');
  iguais(null, EscolhaDeLuz.daResposta(''), 'vazio não é escolha');
  iguais(EscolhaDeLuz.perguntar, EscolhaDeLuz.porChave('desconhecida'),
      'chave desconhecida volta a perguntar');
  iguais(EscolhaDeLuz.lampada, EscolhaDeLuz.porChave('lampada'),
      'chave gravada é lida');

  // ------------------------------------------------- endereço da Shelly
  final url = enderecoDaShelly('192.168.0.50', ligar: true);
  iguais('http://192.168.0.50/relay/0?turn=on', '$url',
      'endereço da Shelly para ligar');
  final porta = enderecoDaShelly('192.168.0.50:8080', ligar: false);
  iguais('http://192.168.0.50:8080/relay/0?turn=off', '$porta',
      'porta e desligar');
  final nome = enderecoDaShelly('shelly-sala', ligar: true, indice: 1);
  iguais('http://shelly-sala/relay/1?turn=on', '$nome',
      'nome local e segundo relé');
  for (final invalido in const [
    '',
    '8.8.8.8',
    'http://192.168.0.50',
    '192.168.0.50/relay/0',
    'usuario@192.168.0.50',
    '192.168.0.50:0',
    '192.168.0.50:70000',
    'shelly sala',
  ]) {
    iguais(null, enderecoDaShelly(invalido, ligar: true),
        '“$invalido” é endereço inválido');
  }

  // -------------------------------------------------- resposta da Shelly
  iguais(true, estadoDaShelly(200, '{"ison":true,"has_timer":false}'),
      'corpo 2xx com ison true');
  iguais(false, estadoDaShelly(200, '{"ison": false}'), 'ison false com espaço');
  iguais(null, estadoDaShelly(500, '{"ison":true}'), 'HTTP 500 não confirma');
  iguais(null, estadoDaShelly(200, 'ok'), 'corpo sem ison não confirma');

  // ------------------------------------------------------------- frases
  exigir(perguntaDeLuz.contains('lanterna') && perguntaDeLuz.contains('lâmpada'),
      'a pergunta oferece as duas opções');
  exigir(perguntaDeLuz.contains('memorizo'), 'a pergunta diz que memoriza');
  iguais('ligar a luz da sala',
      const PedidoDeLuz(ligar: true, explicitoDoCelular: false, ambiente: 'sala')
          .resumo,
      'o resumo diz a ação e o ambiente');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('luz da casa com $falhas falha(s)');
  }
  print('OK: luz da casa — $verificacoes verificações '
      '(pedido, escolha, Shelly e frases).');
}
