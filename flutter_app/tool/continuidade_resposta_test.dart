/// Teste da continuidade da resposta longa — bloco 165.
///
/// Roda com `dart run tool/continuidade_resposta_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/continuidade_resposta.dart';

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
  final agora = DateTime(2026, 12, 10, 12);

  const texto =
      'O contator precisa de proteção. O relé térmico protege o motor. '
      'A bitola do cabo segue a corrente. Confira o aterramento antes de ligar.';
  const falado = 'O contator precisa de proteção.';

  // ------------------------------------------------------- de onde parou
  final pendente = ContinuidadeDaResposta.deFala(
      texto: texto, falado: falado, agora: agora);
  exigir(pendente != null, 'o resto do texto vira pendente');
  exigir(pendente!.restante.startsWith('O relé térmico'),
      'o restante começa depois do trecho falado');
  exigir(!pendente.restante.contains('contator'),
      'o trecho falado não volta no restante');
  iguais('voz', pendente.origem, 'a origem padrão é voz');
  iguais(
      'digitado',
      ContinuidadeDaResposta.deFala(
              texto: texto, falado: falado, agora: agora, origem: 'digitado')!
          .origem,
      'a origem pedida é guardada');

  iguais(
      null,
      ContinuidadeDaResposta.deFala(
          texto: texto, falado: texto, agora: agora),
      'falar tudo não deixa pendente');
  iguais(
      null,
      ContinuidadeDaResposta.deFala(texto: texto, falado: '', agora: agora),
      'sem nada falado não dá para saber de onde continuar');
  iguais(
      null,
      ContinuidadeDaResposta.deFala(
          texto: texto, falado: 'frase que não existe', agora: agora),
      'trecho que não está no texto não vira pendente');
  iguais(
      null,
      ContinuidadeDaResposta.deFala(texto: '   ', falado: falado, agora: agora),
      'texto vazio não vira pendente');

  // O recorte de fala fecha com “…” — o pendente precisa aceitar isso.
  final comReticencias = ContinuidadeDaResposta.deFala(
      texto: texto, falado: '$falado…', agora: agora);
  exigir(comReticencias != null, 'as reticências do recorte não atrapalham');
  exigir(comReticencias!.restante.startsWith('O relé'),
      'o resto continua certo com reticências');

  // ------------------------------------------------------------ validade
  exigir(ContinuidadeDaResposta.viva(pendente, agora: agora),
      'pendente recém-criado vale');
  exigir(
      ContinuidadeDaResposta.viva(pendente,
          agora: agora.add(const Duration(minutes: 19))),
      '19 minutos ainda vale');
  exigir(
      !ContinuidadeDaResposta.viva(pendente,
          agora: agora.add(const Duration(minutes: 21))),
      '21 minutos já expirou');
  exigir(
      !ContinuidadeDaResposta.viva(pendente.comMaisFalado(pendente.restante),
          agora: agora),
      'sem restante não há pendente vivo');

  // -------------------------------------------------------------- partes
  final partes = ContinuidadeDaResposta.emPartes(texto, limite: 60);
  exigir(partes.length > 1, 'texto longo vira mais de uma parte');
  exigir(partes.every((p) => p.length <= 60),
      'nenhuma parte passa do limite');
  iguais(texto.replaceAll(RegExp(r'\s+'), ' ').trim(),
      partes.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
      'juntar as partes devolve o texto, sem perder palavra');
  exigir(partes.first.endsWith('.') || partes.first.endsWith(';'),
      'a parte corta numa pausa quando existe');
  iguais(0, ContinuidadeDaResposta.emPartes('   ').length,
      'texto vazio não tem parte');
  iguais(1, ContinuidadeDaResposta.emPartes('Curto.', limite: 60).length,
      'texto curto é uma parte só');
  iguais(60, ContinuidadeDaResposta.emPartes('a' * 300, limite: 20).first.length,
      'limite abaixo do mínimo vira 60');

  final restantes = ContinuidadeDaResposta.partesPendentes(pendente);
  exigir(restantes.isNotEmpty, 'o pendente tem partes a falar');
  exigir(!restantes.join(' ').contains('contator'),
      'as partes pendentes não repetem o trecho falado');

  // -------------------------------------------------------------- resumo
  final resumo = ContinuidadeDaResposta.resumo(pendente, agora: agora);
  exigir(resumo.contains('agora há pouco'), 'recém-cortada: agora há pouco');
  exigir(resumo.contains('parte(s)'), 'o resumo conta as partes');
  exigir(resumo.contains('voz'), 'o resumo mostra a origem');
  exigir(
      ContinuidadeDaResposta.resumo(pendente,
              agora: agora.add(const Duration(minutes: 5)))
          .contains('há 5 min'),
      'o resumo conta os minutos');
  exigir(
      ContinuidadeDaResposta.resumo(pendente,
              agora: agora.add(const Duration(minutes: 90)))
          .contains('há 1 h'),
      'o resumo conta as horas');

  // ------------------------------------------------------------- amostra
  exigir(pendente.amostra.startsWith('O relé térmico'),
      'a amostra começa no restante');
  exigir(pendente.amostra.length <= 120, 'a amostra cabe na tela');
  final grande = RespostaPendente(
    texto: 'a${'b' * 400}',
    falado: 'a',
    quando: agora,
  );
  exigir(grande.amostra.endsWith('…'), 'amostra longa fecha com reticências');

  // ------------------------------------------------------------- comMais
  final mais = pendente.comMaisFalado('O relé térmico protege o motor.');
  exigir(mais.falado.contains('protege o motor'), 'o falado cresce');
  exigir(!mais.restante.startsWith('O relé'), 'o restante encolhe');
  iguais(pendente.quando, mais.quando, 'a hora original é preservada');

  // --------------------------------------------------------------- JSON
  final volta = RespostaPendente.deJson(pendente.paraJson());
  exigir(volta != null, 'o pendente volta do JSON');
  iguais(pendente.texto, volta!.texto, 'o texto volta');
  iguais(pendente.falado, volta.falado, 'o falado volta');
  iguais(pendente.quando, volta.quando, 'a hora volta');
  iguais(pendente.origem, volta.origem, 'a origem volta');
  iguais(pendente.restante, volta.restante, 'o restante volta igual');
  iguais(null, RespostaPendente.deJson({'texto': 'sem falado', 'quando': 'x'}),
      'pendente sem falado é descartado');
  iguais(null,
      RespostaPendente.deJson({'texto': 'x', 'falado': 'x', 'quando': 'ontem'}),
      'hora ilegível descarta o pendente');
  iguais(null, RespostaPendente.deJson('lixo'), 'o que não é mapa é descartado');
  iguais('voz', RespostaPendente.deJson({
    'texto': 'a b',
    'falado': 'a',
    'quando': agora.toIso8601String(),
  })!.origem, 'origem ausente volta a voz');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('continuidade com $falhas falha(s)');
  }
  print('OK: continuidade da resposta — $verificacoes verificações (de onde '
      'parou, validade, partes, resumo, amostra e JSON).');
}
