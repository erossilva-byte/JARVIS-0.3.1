// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/ambiente_da_pilula.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/core/leitura_da_pilula.dart';
import 'package:jarvis_nova/core/pilula_viva.dart';
import 'package:jarvis_nova/core/ultimos_comandos.dart';

int verificacoes = 0;
int falhas = 0;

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

RegistroExecucao registro(
  int minuto,
  String pedido, {
  String acao = '',
  bool ok = true,
}) =>
    RegistroExecucao(
      em: DateTime(2026, 12, 16, 10, minuto),
      origem: OrigemExecucao.voz,
      pedido: pedido,
      acao: acao,
      ok: ok,
      mensagem: '',
    );

void main() {
  // --------------------------------------------------------------- limites
  iguais(3, ultimosComandosNaPilula, 'a pílula lista três comandos');
  iguais(const <String>[], linhasDosUltimosComandos(null),
      'sem leitura a lista fica vazia');
  iguais(const <String>[], linhasDosUltimosComandos(const [], quantos: 0),
      'zero comandos devolve lista vazia');
  iguais(const ['sem comandos recentes'],
      linhasDosUltimosComandos(const []),
      'histórico lido e vazio diz sem comandos recentes');

  // --------------------------------------------------------------- linhas
  final okLinha = linhaDoUltimoComando(
      registro(1, 'abre o zap', acao: 'abrir o app WhatsApp'));
  iguais('✓ abrir o app WhatsApp', okLinha,
      'comando executado usa a ação decidida com ✓');
  final falhaLinha = linhaDoUltimoComando(
      registro(2, 'liga a lanterna', acao: 'ligar a lanterna', ok: false));
  iguais('✗ ligar a lanterna', falhaLinha,
      'comando não executado usa ✗');
  iguais('✓ liga a lanterna',
      linhaDoUltimoComando(registro(3, 'liga a lanterna')),
      'sem ação decidida usa o pedido');
  iguais('✓ comando sem descrição',
      linhaDoUltimoComando(registro(4, '   ')),
      'sem pedido nem ação não vira linha vazia');
  iguais('✓ bom dia jarvis',
      linhaDoUltimoComando(registro(5, 'bom  dia   jarvis')),
      'espaços repetidos viram um só');
  iguais('✓ abrir o app Zap',
      linhaDoUltimoComando(registro(6, 'abre o zap', acao: 'abrir o app Zap')),
      'ação decidida vence o pedido');

  final comprida =
      linhaDoUltimoComando(registro(7, 'x' * 80, ok: false));
  exigir(comprida.startsWith('✗ '), 'linha comprida mantém a marca');
  exigir(comprida.endsWith('…'), 'linha comprida termina com …');
  exigir(comprida.length <= limiteDaLinhaDoComando + 3,
      'linha comprida respeita o limite do painel');
  exigir(!comprida.contains('\n'), 'linha não quebra no meio');

  // --------------------------------------------------------------- ordem
  final registros = [
    registro(5, 'quinto'),
    registro(1, 'primeiro'),
    registro(3, 'terceiro'),
    registro(2, 'segundo'),
    registro(4, 'quarto'),
  ];
  final linhas = linhasDosUltimosComandos(registros);
  iguais(3, linhas.length, 'só os três últimos entram no painel');
  iguais('✓ quinto', linhas[0], 'o mais recente vem primeiro');
  iguais('✓ quarto', linhas[1], 'o segundo mais recente vem depois');
  iguais('✓ terceiro', linhas[2], 'o terceiro mais recente fecha a lista');
  exigir(!linhas.contains('✓ segundo') && !linhas.contains('✓ primeiro'),
      'os antigos ficam de fora');

  final ordenados = linhasDosUltimosComandos(
    [registro(9, 'novo'), registro(8, 'antigo')],
  );
  iguais('✓ novo', ordenados.first, 'a função ordena pelo horário');

  // ------------------------------------------------ retrato e painel
  final momento = DateTime(2026, 12, 16, 10, 30);
  final retrato = PilulaViva.montar(
    agora: momento,
    ultimosComandos: linhas,
  );
  iguais(3, retrato.ultimosComandos.length,
      'o retrato carrega os três comandos');
  exigir(retrato.linhasDoPainel.contains('✓ quinto'),
      'a linha do comando entra no painel');
  exigir(retrato.linhasDoPainel.contains('✓ terceiro'),
      'a terceira linha também entra no painel');
  final mapa = retrato.paraMapa();
  iguais(3, (mapa['ultimosComandos'] as List).length,
      'o mapa do retrato leva os comandos');

  final volta = RetratoDaIlha.deMapa(mapa);
  iguais('✓ quinto|✓ quarto|✓ terceiro', volta.ultimosComandos.join('|'),
      'RetratoDaIlha lê os comandos de volta');
  final lixo = RetratoDaIlha.deMapa({
    'ultimosComandos': ['ok', '', 3, '  ', null],
  });
  iguais('ok|3', lixo.ultimosComandos.join('|'),
      'deMapa ignora itens vazios e aceita número como texto');
  iguais(const <String>[],
      RetratoDaIlha.deMapa({'ultimosComandos': 'texto'}).ultimosComandos,
      'valor que não é lista vira lista vazia');

  final semComandos = PilulaViva.montar(agora: momento);
  exigir(semComandos.ultimosComandos.isEmpty,
      'sem leitura o retrato não inventa comandos');
  exigir(!semComandos.linhasDoPainel.any((l) => l.startsWith('✓')),
      'sem leitura o painel não mostra comando');

  exigir(
      PilulaViva.mudou(
        retrato,
        PilulaViva.montar(
          agora: momento,
          ultimosComandos: const ['✓ outro'],
        ),
      ),
      'lista nova de comandos reenvia o retrato');
  exigir(
      !PilulaViva.mudou(
        retrato,
        PilulaViva.montar(agora: momento, ultimosComandos: [...linhas]),
      ),
      'mesma lista (outra instância) não reenvia o retrato');

  // ------------------------------------------------------------- leitura
  final leitura = LeituraDaPilula.deFontes(
    ambiente: const AmbienteDaPilula(),
    registros: [registro(1, 'abre o zap', acao: 'abrir o app WhatsApp')],
  );
  iguais('✓ abrir o app WhatsApp', leitura.ultimosComandos.single,
      'a leitura da pílula formata o histórico');
  exigir(
      LeituraDaPilula.deFontes(ambiente: const AmbienteDaPilula())
          .ultimosComandos
          .isEmpty,
      'leitura sem histórico fica sem comandos');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('últimos comandos com $falhas falha(s)');
  }
  print('OK: últimos comandos — $verificacoes verificações (limite, linhas, '
      'ordem, painel e retrato).');
}
