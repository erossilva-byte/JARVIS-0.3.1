import 'package:jarvis_nova/core/academia.dart';

void main() {
  // --- focos e exercícios ---
  assert(focosAcademia.length == 7);
  final ids = <String>{};
  for (final e in exerciciosAcademia) {
    assert(e.id.isNotEmpty && e.nome.isNotEmpty && e.series.isNotEmpty && e.dica.isNotEmpty && e.imagem.isNotEmpty);
    assert(e.comoFazer.length >= 3);
    assert(ids.add(e.id), 'id repetido: ${e.id}');
  }
  for (final f in focosAcademia) {
    assert(exerciciosDoFocoAcademia(f.id).length >= 3, 'foco com menos de 3 exercícios: ${f.id}');
  }
  assert(focoAcademiaDoTexto('quero treinar peito') == 'peito');
  assert(focoAcademiaDoTexto('ombros e braços') == 'ombros e bracos');
  assert(focoAcademiaDoTexto('core') == 'abdomen');
  assert(focoAcademiaDoTexto('alongamento') == 'mobilidade');
  assert(focoAcademiaDoTexto('nada disso').isEmpty);
  assert(nomeFocoAcademia('pernas') == 'Pernas');

  // --- sessão por foco ---
  final s = criarSessaoAcademia(foco: 'peito')!;
  assert(s.foco == 'peito');
  assert(s.origem == 'foco');
  assert(s.indice == 0);
  assert(s.exercicios.length >= 3);
  assert(s.exercicios.any((e) => e.id == 'flexao'));
  assert(s.exercicios.first.id == 'flexao');
  assert(exercicioAtualAcademia(s)!.nome == 'Flexão de braço');
  assert(fraseSessaoAcademia(s).contains('Treino de Peito'));
  assert(fraseSessaoAcademia(s).contains('Exercício 1 de ${s.exercicios.length}'));
  final desc = descreverExercicioAcademia(exercicioAtualAcademia(s));
  assert(desc.contains('Flexão de braço.') && desc.contains('3 séries') && desc.contains('1. ') && desc.contains('Dica:'));
  assert(consultaImagemAcademia(exercicioAtualAcademia(s)) == 'Push-up exercise');
  assert(consultaImagemAcademia(null).isEmpty);

  // --- avançar e concluir ---
  final r1 = proximoExercicioAcademia(s);
  assert(r1.ok && !r1.acabou);
  assert(r1.sessao!.indice == 1);
  assert(r1.mensagem.startsWith('Exercício 2 de '));
  var atual = s;
  var passos = 0;
  late ResultadoProximoAcademia ultimo;
  for (var i = 0; i < 50; i++) {
    ultimo = proximoExercicioAcademia(atual);
    if (ultimo.acabou) break;
    atual = ultimo.sessao!;
    passos++;
  }
  assert(ultimo.acabou);
  assert(passos == s.exercicios.length - 1);
  assert(ultimo.mensagem.contains('Treino concluído'));
  final semTreino = proximoExercicioAcademia(null);
  assert(!semTreino.ok && !semTreino.acabou);
  assert(exercicioAtualAcademia(null) == null);

  // --- treinos prontos do acervo local (cultura.dart) ---
  final cultura = treinosDeCulturaAcademia();
  assert(cultura.length == 5);
  assert(cultura.every((t) => t['origem'] == 'cultura' && (t['exercicios'] as List).length >= 3));
  final sc = criarSessaoAcademia(treino: 'Core curto')!;
  assert(sc.origem == 'cultura');
  assert(sc.treino == 'Core curto');
  assert(sc.exercicios.length >= 4);
  assert(sc.exercicios.first.id.startsWith('cultura-'));
  assert(fraseSessaoAcademia(sc).contains('Treino do acervo local: Core curto.'));
  assert(consultaImagemAcademia(sc.exercicios.first).isNotEmpty);
  assert(criarSessaoAcademia(treino: 'treino que não existe') == null);
  final sf = criarSessaoAcademia(foco: 'inexistente');
  assert(sf != null && sf.foco == 'corpo todo');

  // --- intenção de voz ---
  void igual(IntencaoAcademia? i, String acao, String foco) {
    assert(i != null && i.acao == acao && i.foco == foco, 'esperado $acao/$foco, veio ${i?.acao}/${i?.foco}');
  }

  igual(intencaoAcademia('modo academia'), 'abrir', '');
  igual(intencaoAcademia('abre o modo academia'), 'abrir', '');
  igual(intencaoAcademia('JARVIS, abre a academia'), 'abrir', '');
  igual(intencaoAcademia('treino de peito'), 'treino', 'peito');
  igual(intencaoAcademia('quero treinar pernas'), 'treino', 'pernas');
  igual(intencaoAcademia('monta um treino de costas'), 'treino', 'costas');
  igual(intencaoAcademia('treino de hoje'), 'treino', 'corpo todo');
  igual(intencaoAcademia('treinar'), 'treino', 'corpo todo');
  igual(intencaoAcademia('próximo exercício'), 'proximo', '');
  igual(intencaoAcademia('avançar exercício'), 'proximo', '');
  igual(intencaoAcademia('qual o exercício atual'), 'atual', '');
  igual(intencaoAcademia('repetir exercício'), 'atual', '');
  igual(intencaoAcademia('parar treino'), 'parar', '');
  assert(intencaoAcademia('bom dia') == null);
  assert(intencaoAcademia('') == null);

  // --- guardar e restaurar a sessão no aparelho ---
  final mapa = r1.sessao!.paraMapa();
  assert(mapa['indice'] == 1);
  final voltou = SessaoAcademia.deMapa(mapa)!;
  assert(voltou.indice == 1);
  assert(voltou.exercicios.length == s.exercicios.length);
  assert(exercicioAtualAcademia(voltou)!.id == exercicioAtualAcademia(r1.sessao)!.id);
  assert(SessaoAcademia.deMapa(null) == null);
  assert(SessaoAcademia.deMapa(<String, Object?>{'exercicios': <Object?>[]}) == null);
  assert(SessaoAcademia.deMapa(<String, Object?>{
    'exercicios': <Object?>[
      <String, Object?>{'nome': ''},
    ],
  }) == null);
  final fora = SessaoAcademia.deMapa(<String, Object?>{'foco': 'peito', 'origem': 'foco', 'indice': 99, 'exercicios': mapa['exercicios']});
  assert(fora!.indice == fora.exercicios.length - 1);
  final neg = SessaoAcademia.deMapa(<String, Object?>{'foco': 'peito', 'origem': 'foco', 'indice': -5, 'exercicios': mapa['exercicios']});
  assert(neg!.indice == 0);

  print('ok academia');
}
