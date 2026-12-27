import 'package:jarvis_nova/core/estudo.dart';

void main() {
  assert(classificarPedidoEstudo('me explica o que é um contator')['tipo'] == 'explicar');
  assert(classificarPedidoEstudo('resuma este texto para mim')['tipo'] == 'resumir');
  assert(classificarPedidoEstudo('cria flashcards sobre física')['tipo'] == 'flashcards');
  assert(classificarPedidoEstudo('faz um quiz de matemática')['tipo'] == 'quiz');
  assert(classificarPedidoEstudo('monta um plano de estudo de 7 dias')['tipo'] == 'plano');
  assert(classificarPedidoEstudo('qual meu progresso')['tipo'] == 'progresso');

  final texto = 'O contator é um dispositivo eletromecânico. Ele liga e desliga cargas elétricas. É usado em comandos industriais. A bobina cria o campo magnético.';
  final r = resumirEstudo(texto, maxSentencas: 2);
  assert(r['ok'] == true);
  assert((r['pontos'] as List).length <= 2);
  assert(r['totalSentencas'] == 4);

  final f = gerarFlashcardsEstudo(texto, max: 3);
  assert(f['ok'] == true);
  assert((f['cartoes'] as List).isNotEmpty);

  final q = gerarQuizEstudo(texto, max: 2);
  assert(q['ok'] == true);
  assert((q['perguntas'] as List).isNotEmpty);

  final ex = explicarEstudo('contator', nivel: 'basico');
  assert(ex['ok'] == true);
  assert((ex['passos'] as List).length >= 4);

  final pl = gerarPlanoEstudo('eletrônica', dias: 5, minutosPorDia: 30);
  assert(pl['ok'] == true);
  assert(pl['dias'] == 5);
  assert((pl['plano'] as List).length == 5);
  assert(pl['totalMinutos'] == 150);

  final store = <String, String>{};
  final prog = ProgressoEstudo(store: store);
  assert(prog.registrar('contator', {'acertos': 3})['ok'] == true);
  assert(prog.listar().length == 1);
  assert(prog.resumo()['total'] == 1);
  assert(prog.limpar()['ok'] == true);
  assert(prog.listar().isEmpty);

  final nota = notaDeEstudo('contator', 'dispositivo eletromecânico');
  assert(nota['tema'] == 'estudos');

  assert(estiloAprendizado('prefiro respostas curtas') == 'curto');
  assert(estiloAprendizado('quero detalhado e completo') == 'detalhado');

  print('ok estudo');
}
