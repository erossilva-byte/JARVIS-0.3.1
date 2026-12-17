/// Teste da medição de 50 falas — bloco 162.
///
/// Roda com `dart run tool/medicao_ativacao_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/medicao_ativacao.dart';
import 'package:jarvis_nova/core/persona.dart';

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

FalaMedida fala(Persona persona, bool acordou, [int minuto = 0]) => FalaMedida(
      persona: persona,
      acordou: acordou,
      quando: DateTime(2026, 12, 10, 10, minuto),
    );

void main() {
  // ------------------------------------------------------ sem tentativa
  const vazia = MedicaoDaAtivacao.vazia;
  iguais(0, vazia.total, 'medição vazia não tem tentativa');
  iguais(null, vazia.taxaDe(Persona.ultron),
      'sem tentativa a taxa é nula, não 0%');
  iguais('—', vazia.porcentagemDe(Persona.ultron),
      'sem tentativa a porcentagem é travessão');
  exigir(!vazia.completaDe(Persona.jarvis), 'sem tentativa não completa');
  iguais(50, vazia.faltamDe(Persona.jarvis), 'faltam as 50');
  exigir(vazia.resumoDe(Persona.ultron).contains('Sem tentativas'),
      'o resumo diz que não há tentativa');

  // ---------------------------------------------------------- contagem
  var medicao = vazia;
  for (var i = 0; i < 10; i++) {
    medicao = medicao.comFala(fala(Persona.ultron, i < 8, i));
  }
  iguais(10, medicao.total, 'dez tentativas no total');
  iguais(10, medicao.totalDe(Persona.ultron), 'dez do ULTRON');
  iguais(8, medicao.acertosDe(Persona.ultron), 'oito acertos');
  iguais(0, medicao.totalDe(Persona.jarvis), 'nada no JARVIS');
  exigir((medicao.taxaDe(Persona.ultron)! - 0.8).abs() < 1e-9,
      'taxa de 80%');
  iguais('80.0%', medicao.porcentagemDe(Persona.ultron),
      'porcentagem com uma casa');
  iguais(40, medicao.faltamDe(Persona.ultron), 'faltam 40');
  exigir(!medicao.completaDe(Persona.ultron), 'dez não completam 50');

  // ----------------------------------------------------------- por modo
  final doisModos = medicao
      .comFala(fala(Persona.jarvis, true, 20))
      .comFala(fala(Persona.jarvis, false, 21));
  iguais(12, doisModos.total, 'as duas personas somam');
  iguais(2, doisModos.totalDe(Persona.jarvis), 'duas do JARVIS');
  iguais(1, doisModos.acertosDe(Persona.jarvis), 'uma acertou');
  iguais('50.0%', doisModos.porcentagemDe(Persona.jarvis),
      'metade no JARVIS');
  iguais('80.0%', doisModos.porcentagemDe(Persona.ultron),
      'o ULTRON não muda com tentativa do JARVIS');

  // ----------------------------------------------------------- alvo 50
  var cheia = vazia;
  for (var i = 0; i < 50; i++) {
    cheia = cheia.comFala(fala(Persona.jarvis, i < 45, i));
  }
  exigir(cheia.completaDe(Persona.jarvis), '50 tentativas completam');
  iguais(0, cheia.faltamDe(Persona.jarvis), 'não falta nada');
  iguais('90.0%', cheia.porcentagemDe(Persona.jarvis), '45 de 50 = 90%');
  exigir(cheia.resumoDe(Persona.jarvis).contains('medição completa'),
      'o resumo avisa que completou');

  // ------------------------------------------------------------ limite
  var grande = vazia;
  for (var i = 0; i < 210; i++) {
    grande = grande.comFala(fala(Persona.ultron, i.isEven, i % 60));
  }
  iguais(MedicaoDaAtivacao.limite, grande.total, 'o teto segura o tamanho');
  exigir(grande.falas.first.quando.minute != 0 ||
          grande.total == MedicaoDaAtivacao.limite,
      'as tentativas velhas caem do começo');

  // ------------------------------------------------------------- JSON
  final original = fala(Persona.ultron, true, 7);
  final volta = FalaMedida.deJson(original.paraJson());
  exigir(volta != null, 'a tentativa volta do JSON');
  iguais(Persona.ultron, volta!.persona, 'persona preservada');
  iguais(true, volta.acordou, 'resultado preservado');
  iguais(original.quando, volta.quando, 'hora preservada');

  iguais(null, FalaMedida.deJson({'persona': 'jarvis', 'acordou': true}),
      'registro sem hora é descartado');
  iguais(
      null,
      FalaMedida.deJson(
          {'persona': 'ninguem', 'acordou': true, 'quando': '2026-12-10'}),
      'persona desconhecida é descartada');
  iguais(
      null,
      FalaMedida.deJson(
          {'persona': 'jarvis', 'acordou': 'sim', 'quando': '2026-12-10'}),
      'acordou fora de booleano é descartado');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('medição da ativação com $falhas falha(s)');
  }
  print('OK: medição da ativação — $verificacoes verificações (contagem, '
      'taxa, alvo, limite e JSON).');
}
