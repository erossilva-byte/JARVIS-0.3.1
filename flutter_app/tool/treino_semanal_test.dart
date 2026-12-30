import 'package:jarvis_nova/core/academia.dart';
import 'package:jarvis_nova/core/treino_semanal.dart';

void main() {
  // --- montar plano semanal ---
  final calistenia = montarTreinoSemanal('calistenia');
  assert(calistenia.objetivo == 'calistenia');
  assert(calistenia.origem == 'jarvis');
  assert(calistenia.dias.length == 7);
  assert(calistenia.dias.where((d) => !d.descanso).length == 4);
  assert(calistenia.dias.every((d) => d.horario.isNotEmpty && d.intervalo == 60));
  assert(calistenia.dias.where((d) => !d.descanso).every((d) => d.exercicios.length >= 3));
  assert(calistenia.dias.firstWhere((d) => d.dia == 'domingo').descanso);

  final peso = montarTreinoSemanal('perder peso');
  assert(peso.dias.where((d) => !d.descanso).length == 3);
  assert(montarTreinoSemanal('quero ganhar massa').objetivo == 'ganhar massa');
  assert(montarTreinoSemanal('nada').objetivo == 'saúde e resistência');

  // --- editar horário e intervalo ---
  var plano = editarDiaTreino(calistenia, 'quarta', horario: '7:05', intervalo: 45);
  assert(plano.dias.firstWhere((d) => d.dia == 'quarta').horario == '07:05');
  assert(plano.dias.firstWhere((d) => d.dia == 'quarta').intervalo == 45);
  assert(plano.dias.firstWhere((d) => d.dia == 'quarta').exercicios.every((e) => e.intervalo == 45));
  assert(editarDiaTreino(calistenia, 'quarta', intervalo: 5).dias.firstWhere((d) => d.dia == 'quarta').intervalo == 10);
  assert(editarDiaTreino(calistenia, 'inexistente', horario: '10:00').dias.length == 7);
  assert(calistenia.dias.firstWhere((d) => d.dia == 'quarta').horario == '07:00');

  // --- remover e sugerir exercício ---
  final sexta = plano.dias.firstWhere((d) => d.dia == 'sexta');
  final totalSexta = sexta.exercicios.length;
  final removidoNome = sexta.exercicios.first.nome;
  final semPrimeiro = removerExercicioTreino(plano, 'sexta', 0);
  assert(semPrimeiro.dias.firstWhere((d) => d.dia == 'sexta').exercicios.length == totalSexta - 1);
  assert(!semPrimeiro.dias.firstWhere((d) => d.dia == 'sexta').exercicios.any((e) => e.nome == removidoNome));
  final idAntes = plano.dias.firstWhere((d) => d.dia == 'sexta').exercicios.first.id;
  final sugerido = sugerirOutroExercicioTreino(plano, 'sexta', 0);
  final idDepois = sugerido.dias.firstWhere((d) => d.dia == 'sexta').exercicios.first.id;
  assert(idDepois != idAntes);
  assert(sugerido.dias.firstWhere((d) => d.dia == 'sexta').exercicios.length == totalSexta);

  // --- remover dia e adicionar exercício em dia de descanso ---
  final vazio = removerDiaTreino(calistenia, 'segunda');
  assert(vazio.dias.firstWhere((d) => d.dia == 'segunda').descanso);
  assert(vazio.dias.firstWhere((d) => d.dia == 'segunda').exercicios.isEmpty);
  final proprio = adicionarExercicioTreino(calistenia, 'domingo', 'flexao');
  final domingo = proprio.dias.firstWhere((d) => d.dia == 'domingo');
  assert(!domingo.descanso && domingo.exercicios.length == 1);
  assert(domingo.exercicios.first.id == 'flexao');
  assert(domingo.nome == 'Treino personalizado');

  // --- sugestão de outro treino ---
  final outro = sugerirOutroTreino(calistenia, 'segunda');
  assert(outro.dias.firstWhere((d) => d.dia == 'segunda').foco !=
      calistenia.dias.firstWhere((d) => d.dia == 'segunda').foco);
  assert(outro.dias.firstWhere((d) => d.dia == 'segunda').exercicios.length >= 3);

  // --- análise local ---
  final analise = analisarTreinoSemanal(calistenia);
  assert(analise.resumo.contains('Análise local'));
  assert(analise.resumo.contains('não substitui'));
  assert(analise.pontos.isNotEmpty);
  final analiseVazia = analisarTreinoSemanal(planoTreinoVazio());
  assert(analiseVazia.resumo.contains('Ainda não há'));
  final a2 = analisarTreinoSemanal(montarTreinoSemanal('perder peso'));
  assert(a2.pontos.any((p) => p.contains('mesmo foco')));

  // --- inspirado e voltar ---
  final insp = montarTreinoInspirado(calistenia);
  assert(insp.anterior != null);
  assert(insp.origem == 'inspirado');
  final segAntes = calistenia.dias.firstWhere((d) => d.dia == 'segunda');
  final segInsp = insp.dias.firstWhere((d) => d.dia == 'segunda');
  assert(segInsp.foco != segAntes.foco);
  assert(insp.dias.firstWhere((d) => d.dia == 'domingo').descanso);
  final voltou = voltarTreinoAnterior(insp)!;
  assert(voltou.dias.length == calistenia.dias.length);
  assert(voltou.dias.firstWhere((d) => d.dia == 'segunda').foco == segAntes.foco);
  assert(voltarTreinoAnterior(calistenia) == null);

  // --- intenções ---
  var i = intencaoTreinoSemanal('monta um treino para perder peso')!;
  assert(i.acao == 'montar' && i.objetivo == 'perder peso');
  i = intencaoTreinoSemanal('quero treinos dedicados para calistenia')!;
  assert(i.acao == 'montar' && i.objetivo == 'calistenia');
  i = intencaoTreinoSemanal('monta meu treino')!;
  assert(i.acao == 'montar' && i.objetivo == 'saúde e resistência');
  assert(intencaoTreinoSemanal('meus treinos')!.acao == 'abrir');
  assert(intencaoTreinoSemanal('abre a aba de treinos')!.acao == 'abrir');
  assert(intencaoTreinoSemanal('analisa meu treino')!.acao == 'analisar');
  assert(intencaoTreinoSemanal('monta um treino inspirado no meu treino')!.acao == 'inspirado');
  i = intencaoTreinoSemanal('muda o treino de quarta para 19 horas')!;
  assert(i.acao == 'horario' && i.dia == 'quarta' && i.hora == '19:00');
  i = intencaoTreinoSemanal('muda o treino de quarta para as 19:30')!;
  assert(i.acao == 'horario' && i.hora == '19:30');
  i = intencaoTreinoSemanal('aumenta o intervalo para 60 segundos')!;
  assert(i.acao == 'intervalo' && i.intervalo == 60);
  i = intencaoTreinoSemanal('sugere outro exercício para sexta')!;
  assert(i.acao == 'sugerir' && i.dia == 'sexta');
  i = intencaoTreinoSemanal('tira a flexão de sexta')!;
  assert(i.acao == 'remover' && i.exercicio == 'flexao' && i.dia == 'sexta');
  assert(intencaoTreinoSemanal('treino de peito') == null);
  assert(intencaoTreinoSemanal('próximo exercício') == null);
  assert(intencaoTreinoSemanal('modo academia') == null);
  assert(intencaoTreinoSemanal('parar treino') == null);
  assert(intencaoTreinoSemanal('bom dia') == null);

  // --- executar comandos ---
  var r = executarComandoTreinoSemanal(null, intencaoTreinoSemanal('monta um treino para perder peso'));
  assert(r.ok && r.abrir);
  assert(r.plano.dias.where((d) => !d.descanso).length == 3);
  r = executarComandoTreinoSemanal(r.plano, intencaoTreinoSemanal('muda o treino de quarta para 19 horas'));
  assert(r.ok && r.plano.dias.firstWhere((d) => d.dia == 'quarta').horario == '19:00');
  r = executarComandoTreinoSemanal(r.plano, intencaoTreinoSemanal('aumenta o intervalo para 60 segundos'));
  assert(r.ok && r.plano.dias.where((d) => !d.descanso).every((d) => d.intervalo == 60));
  r = executarComandoTreinoSemanal(r.plano, intencaoTreinoSemanal('sugere outro exercício para sexta'));
  assert(r.ok);
  r = executarComandoTreinoSemanal(r.plano, intencaoTreinoSemanal('tira a flexão de sexta'));
  assert(r.ok);
  r = executarComandoTreinoSemanal(r.plano, intencaoTreinoSemanal('analisa meu treino'));
  assert(r.ok && r.mensagem.contains('Análise local'));
  r = executarComandoTreinoSemanal(r.plano, intencaoTreinoSemanal('monta um treino inspirado no meu treino'));
  assert(r.ok && r.plano.anterior != null);
  r = executarComandoTreinoSemanal(null, intencaoTreinoSemanal('monta um treino inspirado no meu treino'));
  assert(!r.ok);
  r = executarComandoTreinoSemanal(planoTreinoVazio(), intencaoTreinoSemanal('tira a flexão de sexta'));
  assert(!r.ok);

  print('ok treino semanal P10');

  // --- P11: cobertura ampliada do treino semanal ---
  const FRASES_TREINO_P11 = <String>[
    'monta um treino para perder peso', 'quero treinos dedicados para calistenia',
    'monta meu treino', 'meus treinos', 'abre a aba de treinos', 'abre treinos',
    'analisa meu treino', 'monta um treino inspirado no meu treino',
    'muda o treino de quarta para 19 horas', 'muda o treino de sábado para 8h30',
    'aumenta o intervalo para 60 segundos', 'sugere outro exercício para sexta',
    'sugere outro treino para quinta', 'tira a flexão de sexta', 'JARVIS, monta meu treino',
  ];
  for (final frase in FRASES_TREINO_P11) {
    assert(intencaoTreinoSemanal(frase) != null);
  }
  assert(intencaoTreinoSemanal('') == null);
  assert(intencaoTreinoSemanal(null) == null);
  assert(intencaoTreinoSemanal('modo academia') == null);
  assert(intencaoTreinoSemanal('treino de costas') == null);
  assert(intencaoTreinoSemanal('qual o exercício atual') == null);
  assert(intencaoTreinoSemanal('parar treino') == null);
  final baseP11 = montarTreinoSemanal('ganhar massa');
  assert(removerExercicioTreino(baseP11, 'segunda', 99).dias.length == 7);
  assert(removerExercicioTreino(baseP11, 'segunda', -1).dias.firstWhere((d) => d.dia == 'segunda').exercicios.length ==
      baseP11.dias.firstWhere((d) => d.dia == 'segunda').exercicios.length);
  assert(sugerirOutroExercicioTreino(baseP11, 'segunda', 99).dias.firstWhere((d) => d.dia == 'segunda').exercicios.first.id ==
      baseP11.dias.firstWhere((d) => d.dia == 'segunda').exercicios.first.id);
  assert(adicionarExercicioTreino(baseP11, 'segunda', 'nao-existe').dias.firstWhere((d) => d.dia == 'segunda').exercicios.length ==
      baseP11.dias.firstWhere((d) => d.dia == 'segunda').exercicios.length);
  assert(editarDiaTreino(baseP11, 'segunda', intervalo: 9999).dias.firstWhere((d) => d.dia == 'segunda').intervalo == 600);
  assert(editarDiaTreino(baseP11, 'segunda', horario: 'hora errada').dias.firstWhere((d) => d.dia == 'segunda').horario == '07:00');
  assert(baseP11.dias.firstWhere((d) => d.dia == 'segunda').intervalo == 60);
  final analiseBase = analisarTreinoSemanal(baseP11);
  assert(analiseBase.pontos.isNotEmpty);
  assert(analisarTreinoSemanal(montarTreinoSemanal('perder peso')).sugestoes.isNotEmpty);
  assert(analisarTreinoSemanal(planoTreinoVazio()).resumo.contains('Ainda não há'));
  assert(voltarTreinoAnterior(planoTreinoVazio()) == null);
  final inspP11 = montarTreinoInspirado(baseP11);
  assert(inspP11.anterior != null && inspP11.anterior!.anterior == null);
  assert(inspP11.origem == 'inspirado');
  assert(trechosTreinoSemanal(inspP11).contains('Treino de ganhar massa'));
  assert(trechosTreinoSemanal(planoTreinoVazio()).contains('nenhum dia definido'));
  print('ok treino semanal P11');

  // --- P12: treino/sessão de hoje ligado ao dia da semana do plano ---
  final seg = DateTime(2026, 1, 5); // 05/01/2026 é segunda
  final ter = DateTime(2026, 1, 6);
  final qua = DateTime(2026, 1, 7);
  final dom = DateTime(2026, 1, 4);
  assert(diaDaSemanaTreino(seg) == 'segunda');
  assert(diaDaSemanaTreino(ter) == 'terca');
  assert(diaDaSemanaTreino(qua) == 'quarta');
  assert(diaDaSemanaTreino(dom) == 'domingo');
  assert(diaDeHojeTreino(calistenia, seg) == 'segunda');
  final hojeSeg = treinoDeHojeSemanal(calistenia, seg)!;
  assert(!hojeSeg.descanso && hojeSeg.dia == 'segunda' && hojeSeg.rotulo == 'Segunda');
  assert(hojeSeg.nome == 'Calistenia A — empurrar' && hojeSeg.horario == '07:00');
  assert(!hojeSeg.trocado && hojeSeg.mensagem.contains('Treino de hoje (Segunda)'));
  final hojeDom = treinoDeHojeSemanal(calistenia, dom)!;
  assert(hojeDom.descanso);
  assert(hojeDom.mensagem.contains('Hoje (Domingo) é dia de descanso no seu treino semanal.'));
  assert(hojeDom.mensagem.contains('Próximo treino: Segunda (Calistenia A — empurrar) às 07:00.'));
  assert(hojeDom.proximo != null && hojeDom.proximo!.dia == 'segunda');
  final hojeTer = treinoDeHojeSemanal(calistenia, ter)!;
  assert(hojeTer.descanso && hojeTer.mensagem.contains('Próximo treino: Quarta (Calistenia B — puxar)'));
  assert(treinoDeHojeSemanal(null, seg) == null);
  assert(treinoDeHojeSemanal(planoTreinoVazio(), seg) == null);
  final sessaoSeg = criarSessaoDoDiaTreino(calistenia, 'segunda');
  assert(sessaoSeg != null && sessaoSeg.origem == 'semanal');
  final ss12 = sessaoSeg!;
  assert(ss12.treino == 'Calistenia A — empurrar' && ss12.indice == 0);
  assert(ss12.exercicios.length == hojeSeg.exercicios.length);
  assert(ss12.exercicios.every((e) => e.comoFazer.isNotEmpty));
  assert(fraseSessaoAcademia(ss12)
      .startsWith('Treino da semana: Calistenia A — empurrar. Exercício 1 de '));
  assert(criarSessaoDoDiaTreino(calistenia, 'domingo') == null);
  assert(criarSessaoDoDiaTreino(calistenia, 'inexistente') == null);
  assert(criarSessaoDoDiaTreino(null, 'segunda') == null);
  final trocado = definirDiaDeHojeTreino(calistenia, 'sexta', seg);
  assert(trocado.hojeDia == 'sexta' && trocado.hojeData == '2026-01-05');
  assert(treinoDeHojeSemanal(trocado, seg)!.dia == 'sexta');
  assert(treinoDeHojeSemanal(trocado, seg)!.trocado);
  assert(treinoDeHojeSemanal(trocado, qua)!.dia == 'quarta');
  assert(definirDiaDeHojeTreino(calistenia, 'inexistente', seg).hojeDia.isEmpty);
  final r12a = trocarTreinoDeHojeSemanal(calistenia, 'sexta', seg);
  assert(r12a.ok && r12a.plano.hojeDia == 'sexta');
  assert(r12a.mensagem == 'Treino de hoje trocado para Sexta: Calistenia C — pernas, às 07:00.');
  assert(!trocarTreinoDeHojeSemanal(calistenia, 'domingo', seg).ok);
  assert(trocarTreinoDeHojeSemanal(calistenia, 'domingo', seg).mensagem ==
      'Domingo é dia de descanso no seu treino semanal.');
  assert(trocarTreinoDeHojeSemanal(calistenia, 'inexistente', seg).mensagem ==
      'Não encontrei esse dia no treino.');
  assert(trocarTreinoDeHojeSemanal(null, 'sexta', seg).mensagem ==
      'Monte um treino semanal primeiro para escolher o treino de hoje.');
  const FRASES_HOJE_P12 = <String>[
    'treino de hoje', 'qual o treino de hoje', 'o que eu treino hoje', 'abre o treino de hoje',
    'troca o treino de hoje para quinta', 'muda a sessão de hoje para sexta',
    'troca o treino de hoje para segunda',
  ];
  for (final frase in FRASES_HOJE_P12) {
    assert(intencaoTreinoSemanal(frase) != null);
  }
  assert(intencaoTreinoSemanal('treino de hoje')!.acao == 'hoje');
  assert(intencaoTreinoSemanal('qual o treino de hoje')!.acao == 'hoje');
  assert(intencaoTreinoSemanal('o que eu treino hoje')!.acao == 'hoje');
  assert(intencaoTreinoSemanal('abre o treino de hoje')!.acao == 'hoje');
  var i12 = intencaoTreinoSemanal('troca o treino de hoje para quinta')!;
  assert(i12.acao == 'trocarHoje' && i12.dia == 'quinta');
  i12 = intencaoTreinoSemanal('muda a sessão de hoje para sexta')!;
  assert(i12.acao == 'trocarHoje' && i12.dia == 'sexta');
  assert(intencaoTreinoSemanal('treino de peito') == null);
  assert(intencaoTreinoSemanal('próximo exercício') == null);
  assert(intencaoTreinoSemanal('modo academia') == null);
  assert(intencaoTreinoSemanal('parar treino') == null);
  assert(intencaoTreinoSemanal('qual o exercício atual') == null);
  assert(intencaoTreinoSemanal('o que faço agora') == null);
  assert(intencaoTreinoSemanal('bom dia') == null);
  assert(intencaoTreinoSemanal('') == null);
  assert(intencaoTreinoSemanal(null) == null);
  var r12 = executarComandoTreinoSemanal(
      calistenia, intencaoTreinoSemanal('treino de hoje'), data: seg);
  assert(r12.ok && r12.abrir);
  assert(r12.sessao != null && r12.sessao!.origem == 'semanal');
  assert(r12.mensagem.contains('Treino de hoje (Segunda)'));
  r12 = executarComandoTreinoSemanal(
      calistenia, intencaoTreinoSemanal('treino de hoje'), data: dom);
  assert(r12.ok && r12.descanso && r12.sessao == null);
  assert(r12.mensagem.contains('descanso'));
  r12 = executarComandoTreinoSemanal(
      planoTreinoVazio(), intencaoTreinoSemanal('treino de hoje'), data: seg);
  assert(!r12.ok);
  assert(r12.mensagem == 'Monte um treino semanal primeiro para eu ver o treino de hoje.');
  r12 = executarComandoTreinoSemanal(
      calistenia, intencaoTreinoSemanal('troca o treino de hoje para quinta'), data: seg);
  assert(!r12.ok && r12.mensagem == 'Quinta é dia de descanso no seu treino semanal.');
  r12 = executarComandoTreinoSemanal(
      calistenia, intencaoTreinoSemanal('troca o treino de hoje para sexta'), data: seg);
  assert(r12.ok && r12.plano.hojeDia == 'sexta' && r12.plano.hojeData == '2026-01-05');
  assert(r12.mensagem.contains('Treino de hoje trocado para Sexta'));
  assert(!executarComandoTreinoSemanal(
          null, intencaoTreinoSemanal('troca o treino de hoje para sexta'), data: seg)
      .ok);
  print('ok treino semanal P12: treino de hoje, troca pelo dia da semana e sessão da Academia');
}
