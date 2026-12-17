/// Teste do formato dos arquivos empacotados — bloco 161.
///
/// Roda com `dart run tool/conjunto_empacotado_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/conjunto_empacotado.dart';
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

void main() {
  // ------------------------------------------------------------ caminhos
  iguais('assets/hotwords/keywords_jarvis.txt',
      ConjuntoEmpacotado.caminhoDe(Persona.jarvis), 'caminho do JARVIS');
  iguais('assets/hotwords/keywords_ultron.txt',
      ConjuntoEmpacotado.caminhoDe(Persona.ultron), 'caminho do ULTRON');
  iguais('keywords_ultron.txt', ConjuntoEmpacotado.nomeDe(Persona.ultron),
      'nome curto do ULTRON');

  // ----------------------------------------------------------- leitura
  final texto = '''
# comentário
  ▁JA R VI S

▁ UL T RO N
   ▁ UL   T  RO N
▁ AL T RO N
''';
  final linhas = ConjuntoEmpacotado.linhasDoTexto(texto);
  iguais(3, linhas.length, 'três linhas válidas, sem comentário nem vazio');
  iguais('▁JA R VI S', linhas.first, 'a primeira linha é o JARVIS');
  iguais('▁ UL T RO N', linhas[1], 'espaços internos repetidos são juntados');
  exigir(!linhas.any((l) => l.startsWith('#')), 'comentário não entra');
  exigir(!linhas.any((l) => l.isEmpty), 'linha vazia não entra');

  // --------------------------------------------------------- repetidas
  final repetidas = ConjuntoEmpacotado.linhasDoTexto(
      '▁JA R VI S\n▁JA R VI S\n▁ UL T RO N\n');
  iguais(2, repetidas.length, 'linha repetida fica uma vez só');
  iguais('▁JA R VI S', repetidas.first, 'mantém a primeira ocorrência');

  // ------------------------------------------------------------ limite
  final muitas = List.generate(20, (i) => '▁ LI N HA$i').join('\n');
  iguais(ConjuntoEmpacotado.limite,
      ConjuntoEmpacotado.linhasDoTexto(muitas).length,
      'para no limite do motor');
  exigir(ConjuntoEmpacotado.excedeLimite(muitas),
      'mais linhas que o limite precisa ser sinalizado');
  exigir(!ConjuntoEmpacotado.excedeLimite(texto),
      'três linhas não excedem o limite');

  // ---------------------------------------------------------- validade
  exigir(ConjuntoEmpacotado.valido(texto), 'texto com linhas é válido');
  exigir(!ConjuntoEmpacotado.valido('# só comentário\n\n'),
      'texto só de comentário não é válido');
  exigir(!ConjuntoEmpacotado.excedeLimite(''), 'texto vazio não excede');
  iguais(0, ConjuntoEmpacotado.linhasDoTexto('').length, 'vazio devolve nada');
  iguais('▁ UL T RO N', ConjuntoEmpacotado.normalizar('  ▁  UL  T RO N  '),
      'normalizar tira as pontas e junta o meio');

  // ------------------------------------------------------- descrição
  exigir(ConjuntoEmpacotado.descricaoDe(Persona.ultron).contains('ULTRON'),
      'descrição do ULTRON cita o nome');
  exigir(ConjuntoEmpacotado.descricaoDe(Persona.jarvis).contains('JARVIS'),
      'descrição do JARVIS cita o nome');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('conjunto empacotado com $falhas falha(s)');
  }
  print('OK: conjunto empacotado — $verificacoes verificações (caminhos, '
      'comentários, repetidas, limite e validade).');
}
