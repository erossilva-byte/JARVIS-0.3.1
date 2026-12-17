/// Teste do diário de ativação por aparelho — bloco 167.
///
/// Roda com `dart run tool/wakelog_aparelhos_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/medicao_ativacao.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/wakelog_aparelhos.dart';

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

FalaMedida fala(Persona persona, String aparelho, bool acordou,
        [int minuto = 0]) =>
    FalaMedida(
      persona: persona,
      aparelho: aparelho,
      acordou: acordou,
      quando: DateTime(2026, 12, 11, 10, minuto),
    );

/// N tentativas no aparelho, com os primeiros acertos.
List<FalaMedida> lote(String aparelho, int total, int acertos,
        {Persona persona = Persona.jarvis, int inicio = 0}) =>
    [
      for (var i = 0; i < total; i++)
        fala(persona, aparelho, i < acertos, (inicio + i) % 60),
    ];

void main() {
  // ---------------------------------------------------------- normalizar
  iguais('Moto G', WakelogDeAparelhos.normalizar('  Moto   G  '),
      'espaços repetidos viram um');
  iguais('Moto G', WakelogDeAparelhos.normalizar('Moto\tG\n'),
      'tabulação e quebra viram espaço');
  iguais(WakelogDeAparelhos.semNome, WakelogDeAparelhos.normalizar('   '),
      'só espaço vira sem nome');
  iguais(WakelogDeAparelhos.semNome, WakelogDeAparelhos.normalizar(''),
      'vazio vira sem nome');
  final longo = WakelogDeAparelhos.normalizar('a' * 80);
  iguais(WakelogDeAparelhos.limiteDoNome, longo.length,
      'nome longo é cortado no limite');
  iguais(20, WakelogDeAparelhos.minimoPorAparelho,
      'a amostra mínima por aparelho é 20');

  // --------------------------------------------------------------- medir
  iguais(0, WakelogDeAparelhos.medir(const [], Persona.jarvis).length,
      'sem tentativa não há aparelho');

  final lista = [
    ...lote('Moto G', 3, 2),
    ...lote('Galaxy', 2, 0, inicio: 10),
    ...lote('Moto G', 1, 1, inicio: 20),
  ];
  final medidas = WakelogDeAparelhos.medir(lista, Persona.jarvis);
  iguais(2, medidas.length, 'dois aparelhos medidos');
  iguais('Moto G', medidas.first.aparelho, 'a ordem é a da primeira fala');
  iguais(4, medidas.first.tentativas, 'o Moto G soma as duas passagens');
  iguais(3, medidas.first.acertos, 'três acertos no Moto G');
  iguais('75.0%', medidas.first.porcentagem, '3 de 4 = 75%');
  exigir(!medidas.first.temAmostra, 'quatro falas não são amostra');
  iguais('Galaxy', medidas.last.aparelho, 'o segundo aparelho aparece');
  iguais('0.0%', medidas.last.porcentagem, '0 de 2 = 0%');
  iguais(0, WakelogDeAparelhos.medir(lista, Persona.ultron).length,
      'tentativa do JARVIS não entra no ULTRON');

  final semNome = WakelogDeAparelhos.medir(
      [fala(Persona.jarvis, '', true)], Persona.jarvis);
  iguais(WakelogDeAparelhos.semNome, semNome.first.aparelho,
      'tentativa sem nome cai no grupo sem nome');

  final comVinte =
      WakelogDeAparelhos.medir(lote('Moto G', 20, 15), Persona.jarvis);
  exigir(comVinte.first.temAmostra, 'vinte falas já são amostra');
  iguais('75.0%', comVinte.first.porcentagem, '15 de 20 = 75%');

  // ------------------------------------------------------------ vencedor
  iguais(null, WakelogDeAparelhos.vencedor(const []), 'sem aparelho não há vencedor');
  iguais(
      null,
      WakelogDeAparelhos.vencedor(
          WakelogDeAparelhos.medir(lote('Moto G', 20, 10), Persona.jarvis)),
      'um aparelho só não tem vencedor');
  iguais(
      null,
      WakelogDeAparelhos.vencedor(WakelogDeAparelhos.medir(
          [...lote('A', 20, 20), ...lote('B', 5, 5, inicio: 20)],
          Persona.jarvis)),
      'amostra curta não elege vencedor');
  final dois = WakelogDeAparelhos.medir(
      [...lote('A', 20, 15), ...lote('B', 20, 10, inicio: 20)],
      Persona.jarvis);
  iguais('A', WakelogDeAparelhos.vencedor(dois)?.aparelho,
      'mais acertos vence');
  final empate = WakelogDeAparelhos.medir(
      [...lote('A', 20, 10), ...lote('B', 20, 10, inicio: 20)],
      Persona.jarvis);
  iguais(null, WakelogDeAparelhos.vencedor(empate),
      'taxa igual é empate, não sorteio');

  // ---------------------------------------------------------- comparação
  final vazia = WakelogDeAparelhos.comparacao(const [], Persona.jarvis);
  exigir(vazia.contains('Sem tentativas'), 'sem tentativa a frase diz isso');

  final uma = WakelogDeAparelhos.comparacao(
      lote('Moto G', 25, 20), Persona.jarvis);
  exigir(uma.contains('Só um aparelho medido'), 'um aparelho é avisado');
  exigir(uma.contains('segundo aparelho'), 'a frase pede o segundo');

  final curta = WakelogDeAparelhos.comparacao(
      [...lote('A', 3, 2), ...lote('B', 4, 1, inicio: 10)], Persona.jarvis);
  exigir(curta.contains('amostra curta'), 'amostra curta é dita');
  exigir(curta.contains('20'), 'a frase lembra o mínimo');
  exigir(!curta.contains('acordou mais'), 'amostra curta não elege');

  final pronta = WakelogDeAparelhos.comparacao(
      [...lote('Moto G', 20, 16), ...lote('Galaxy', 20, 12, inicio: 20)],
      Persona.jarvis);
  exigir(pronta.contains('Moto G acordou mais'), 'o vencedor é nomeado');
  exigir(pronta.contains('20.0 pontos'), 'a diferença sai em pontos');
  exigir(pronta.contains('Galaxy: 12 de 20 (60.0%)'),
      'as duas taxas aparecem');

  final empateFrase = WakelogDeAparelhos.comparacao(
      [...lote('A', 20, 10), ...lote('B', 20, 10, inicio: 20)],
      Persona.jarvis);
  exigir(empateFrase.contains('empate na taxa'), 'empate é dito');

  final tres = WakelogDeAparelhos.comparacao(
      [
        ...lote('A', 20, 20),
        ...lote('B', 20, 0, inicio: 20),
        ...lote('C', 20, 10, inicio: 40),
      ],
      Persona.jarvis,
    );
  exigir(tres.contains('A acordou mais'), 'os dois primeiros decidem');
  exigir(!tres.contains('C:'), 'o terceiro fica fora da frase');

  final doUltron = WakelogDeAparelhos.comparacao(
      lote('Moto G', 20, 20, persona: Persona.ultron), Persona.jarvis);
  exigir(doUltron.contains('Sem tentativas do JARVIS'),
      'a persona separa as contas');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('diário por aparelho com $falhas falha(s)');
  }
  print('OK: diário por aparelho — $verificacoes verificações (nome, '
      'agrupamento, taxa, amostra mínima, vencedor e comparação).');
}
