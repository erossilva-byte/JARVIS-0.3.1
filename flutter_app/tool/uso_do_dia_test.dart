// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/ambiente_da_pilula.dart';
import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/core/leitura_da_pilula.dart';
import 'package:jarvis_nova/core/pilula_viva.dart';
import 'package:jarvis_nova/core/sse.dart';
import 'package:jarvis_nova/core/uso_do_dia.dart';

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

void main() {
  final agora = DateTime(2026, 12, 16, 10, 30);

  // ------------------------------------------------------------- chave e número
  iguais('2026-12-16', chaveDoDia(agora), 'chave do dia local');
  iguais('2026-01-05', chaveDoDia(DateTime(2026, 1, 5, 23, 59)),
      'dia e mês com zero à esquerda');
  iguais('0', formatarInteiro(0), 'zero formatado');
  iguais('999', formatarInteiro(999), 'menos de mil fica igual');
  iguais('1.234', formatarInteiro(1234), 'milhar com ponto');
  iguais('1.234.567', formatarInteiro(1234567), 'milhões com pontos');
  iguais('-12.345', formatarInteiro(-12345), 'negativo mantém o sinal');

  // ------------------------------------------------------------- contagem
  final zero = UsoDoDia.deHoje(agora);
  iguais('2026-12-16', zero.dia, 'vazio nasce com o dia de hoje');
  iguais(0, zero.chamadas, 'vazio sem chamadas');
  exigir(zero.vazio, 'vazio está vazio');
  iguais('', zero.texto(), 'sem uso não aparece linha no painel');

  final um = zero.registrar(entrada: 100, saida: 40, agora: agora);
  iguais(1, um.chamadas, 'uma chamada registrada');
  iguais(100, um.tokensEntrada, 'tokens de entrada');
  iguais(40, um.tokensSaida, 'tokens de saída');
  iguais(140, um.tokensTotal, 'total soma entrada e saída');
  iguais('hoje: 1 resposta de IA · 140 tokens', um.texto(),
      'texto de uma resposta com tokens');

  final dois = um.registrar(entrada: 900, saida: 460, agora: agora);
  iguais(2, dois.chamadas, 'duas chamadas somam');
  iguais(1500, dois.tokensTotal, 'tokens somam no dia');
  iguais('hoje: 2 respostas de IA · 1.500 tokens', dois.texto(),
      'texto de duas respostas com milhar');

  final semTokens = zero.registrar(agora: agora);
  iguais(1, semTokens.chamadas, 'chamada sem usage ainda conta');
  iguais(0, semTokens.tokensTotal, 'chamada sem usage não inventa tokens');
  iguais('hoje: 1 resposta de IA · tokens não informados', semTokens.texto(),
      'texto honesto sem tokens');

  final negativo = zero.registrar(entrada: -5, saida: -9, agora: agora);
  iguais(0, negativo.tokensTotal, 'tokens negativos contam como zero');

  // ------------------------------------------------------------- virada do dia
  final ontem = UsoDoDia(dia: '2026-12-15', chamadas: 9, tokensEntrada: 500);
  final hoje = ontem.registrar(entrada: 10, saida: 5, agora: agora);
  iguais('2026-12-16', hoje.dia, 'registrar em outro dia troca o dia');
  iguais(1, hoje.chamadas, 'contagem recomeça no dia novo');
  iguais(15, hoje.tokensTotal, 'tokens recomeçam no dia novo');

  // ------------------------------------------------------------- mapa
  final mapa = dois.paraMapa();
  final lido = UsoDoDia.deMapa(mapa, agora: agora);
  iguais(2, lido.chamadas, 'mapa guarda chamadas');
  iguais(1500, lido.tokensTotal, 'mapa guarda tokens');
  final vencido = UsoDoDia.deMapa(mapa, agora: DateTime(2026, 12, 17, 0, 1));
  exigir(vencido.vazio, 'mapa de outro dia vira vazio');
  exigir(UsoDoDia.deMapa(null, agora: agora).vazio, 'mapa nulo vira vazio');
  exigir(UsoDoDia.deMapa('lixo', agora: agora).vazio, 'mapa inválido vira vazio');
  final torto = UsoDoDia.deMapa(
      {'dia': '2026-12-16', 'chamadas': -3, 'tokensEntrada': 'x'}, agora: agora);
  iguais(0, torto.chamadas, 'valor negativo não vira chamada');
  iguais(0, torto.tokensEntrada, 'valor de texto não vira token');

  // ------------------------------------------------------------- SSE e pílula
  {
    final vistos = <String>[];
    final parser = SseParser(aoUso: (e, s) => vistos.add('$e+$s'));
    final textos = parser.alimentar(
        'data: {"choices":[{"delta":{"content":"Oi"}}]}\n\n'
        'data: {"choices":[],"usage":{"prompt_tokens":11,"completion_tokens":7}}\n\n');
    iguais('Oi', textos.join(''), 'usage não vira texto');
    iguais('11+7', vistos.join('|'), 'parser repassa tokens do bloco usage');
  }
  {
    final parser = SseParser(aoUso: (e, s) {});
    final textos = parser.alimentar(
        'data: {"usage":{"total_tokens":20},"choices":[{"delta":{"content":"A"}}]}\n\n');
    iguais('A', textos.join(''), 'usage junto com texto não estraga o texto');
  }

  final comUso = LeituraDaPilula.deFontes(usoDoDia: dois);
  iguais(
      'hoje: 2 respostas de IA · 1.500 tokens',
      PilulaViva.montar(agora: agora, usoDoDia: comUso.usoDoDia).usoDoDia,
      'retrato monta a linha do uso');
  final retrato = PilulaViva.montar(agora: agora, usoDoDia: dois);
  exigir(retrato.linhasDoPainel.contains(dois.texto()),
      'linha do uso entra no painel');
  iguais(dois.texto(), retrato.paraMapa()['usoDoDia'], 'retrato leva usoDoDia');
  iguais(dois.texto(), RetratoDaIlha.deMapa(retrato.paraMapa()).usoDoDia,
      'usoDoDia sobrevive ao mapa');
  final semUso = PilulaViva.montar(agora: agora);
  exigir(!semUso.linhasDoPainel.any((l) => l.startsWith('hoje:')),
      'sem uso nenhuma linha de uso aparece');
  exigir(
      PilulaViva.mudou(
          PilulaViva.montar(agora: agora, usoDoDia: zero),
          PilulaViva.montar(agora: agora, usoDoDia: dois)),
      'mudar o uso reenvia o retrato');
  exigir(
      !PilulaViva.mudou(
          PilulaViva.montar(agora: agora, usoDoDia: dois),
          PilulaViva.montar(agora: agora, usoDoDia: dois)),
      'uso igual não reenvia o retrato');
  final ambiente = const AmbienteDaPilula();
  iguais(null, LeituraDaPilula.deFontes(ambiente: ambiente).usoDoDia,
      'sem leitura do uso fica nulo');

  if (falhas == 0) {
    print('OK: uso do dia — $verificacoes verificações');
  } else {
    print('$falhas falha(s) em $verificacoes verificações');
    throw Exception('uso_do_dia_test falhou');
  }
}
