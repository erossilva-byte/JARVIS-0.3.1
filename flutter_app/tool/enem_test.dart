import 'package:jarvis_nova/core/enem.dart';

void main() {
  // --- catálogo de matérias ---
  final materias = listarMateriasEnem();
  assert(materias.length == 12);
  assert(materias.map((m) => m.id).join(',') ==
      'matematica,portugues,biologia,historia,geografia,artes,filosofia,sociologia,ingles,fisica,quimica,redacao');
  const nomesEsperados = <String>[
    'Matemática', 'Português', 'Biologia', 'História', 'Geografia', 'Artes',
    'Filosofia', 'Sociologia', 'Inglês', 'Física', 'Química', 'Redação',
  ];
  assert(materias.map((m) => m.nome).join('|') == nomesEsperados.join('|'));
  for (final m in materias) {
    assert(m.temas.length >= 5, 'matéria sem temas suficientes: ${m.id}');
    assert(m.perguntas.length >= 3, 'matéria sem perguntas suficientes: ${m.id}');
    assert(m.temas.every((t) => t.length > 3));
    assert(m.perguntas.every((q) => q.contains('?')),
        'pergunta sem interrogação em ${m.id}');
  }
  assert(temasEnem('matematica').contains('Porcentagem e juros simples'));
  assert(temasEnem('Matemática').contains('Regra de três'));
  assert(temasEnem('Química').contains('Estequiometria'));
  assert(perguntasEnem('ingles').any((q) => q.contains('inglês')));
  assert(temasEnem('nao-existe').isEmpty);
  assert(perguntasEnem('').isEmpty);

  // --- reconhecer a matéria pelo texto (com acento, caixa e apelidos) ---
  assert(acharMateriaEnem('o que mais cai em Matemática?') == 'matematica');
  assert(acharMateriaEnem('MATEMATICA') == 'matematica');
  assert(acharMateriaEnem('temas de biologia do enem') == 'biologia');
  assert(acharMateriaEnem('me dá uma pergunta de química') == 'quimica');
  assert(acharMateriaEnem('Língua Portuguesa') == 'portugues');
  assert(acharMateriaEnem('língua inglesa') == 'ingles');
  assert(acharMateriaEnem('filosofia e sociologia') == 'filosofia');
  assert(acharMateriaEnem('redação do enem') == 'redacao');
  assert(acharMateriaEnem('bom dia').isEmpty);
  assert(acharMateriaEnem('').isEmpty);

  // --- contas passo a passo ---
  var c = resolverContaEnem('como resolver 25% de 80?');
  assert(c['ok'] == true);
  assert(c['resultado'] == 20);
  assert((c['passos'] as List<String>).join('|') ==
      'Conta: 25% de 80.|25% = 25/100 = 0,25.|0,25 × 80 = 20.|Resultado: 20.');
  assert(c['mensagem'] ==
      'Conta: 25% de 80. 25% = 25/100 = 0,25. 0,25 × 80 = 20. Resultado: 20.');

  c = resolverContaEnem('quanto é 12 + 7 * 3');
  assert(c['ok'] == true);
  assert(c['resultado'] == 33);
  assert((c['passos'] as List<String>).join('|') ==
      'Conta: 12 + 7 × 3.|7 × 3 = 21.|12 + 21 = 33.|Resultado: 33.');

  c = resolverContaEnem('passo a passo (12 + 8) × 2');
  assert(c['ok'] == true);
  assert(c['resultado'] == 40);
  assert((c['passos'] as List<String>).join('|') ==
      'Conta: (12 + 8) × 2.|12 + 8 = 20.|20 × 2 = 40.|Resultado: 40.');

  c = resolverContaEnem('desconto de 10% em 90');
  assert(c['ok'] == true);
  assert(c['resultado'] == 81);
  assert((c['mensagem'] as String).contains('90 − 9 = 81.'));
  assert((c['mensagem'] as String).contains('Resultado: 81.'));

  c = resolverContaEnem('aumento de 20% em 150');
  assert(c['ok'] == true);
  assert(c['resultado'] == 180);
  assert((c['mensagem'] as String).contains('150 + 30 = 180.'));
  assert((c['mensagem'] as String).contains('Resultado: 180.'));

  c = resolverContaEnem('quanto é 25 por cento de 80');
  assert(c['ok'] == true);
  assert(c['resultado'] == 20);

  c = resolverContaEnem('calcula 48 dividido por 6');
  assert(c['ok'] == true);
  assert(c['resultado'] == 8);
  assert((c['passos'] as List<String>).join('|') ==
      'Conta: 48 ÷ 6.|48 ÷ 6 = 8.|Resultado: 8.');

  c = resolverContaEnem('quanto é 2,5 + 1,5');
  assert(c['ok'] == true);
  assert(c['resultado'] == 4);
  assert((c['mensagem'] as String).contains('Resultado: 4.'));

  // Casos inválidos e divisão por zero.
  c = resolverContaEnem('10 / 0');
  assert(c['ok'] == false);
  assert(c['mensagem'] == 'Não dá para dividir por zero.');
  assert(c['erro'] == 'Não dá para dividir por zero.');
  c = resolverContaEnem('passo a passo 12 +');
  assert(c['ok'] == false);
  assert(c['mensagem'] == '');
  c = resolverContaEnem('bom dia');
  assert(c['ok'] == false);
  c = resolverContaEnem('');
  assert(c['ok'] == false);

  // --- intenções e respostas (frases compartilhadas com o JS) ---
  const FRASES_ENEM = <String>[
    'matérias do ENEM',
    'quais matérias caem no enem',
    'o que cai no enem',
    'o que mais cai em matemática?',
    'temas de biologia do enem',
    'o que mais cai em química?',
    'me dá uma pergunta de química',
    'sugere questões do enem',
    'sugere uma pergunta de português',
    'como resolver 25% de 80?',
    'conta 25% de 80',
    'quanto é 12 + 7 * 3',
    'passo a passo (12 + 8) × 2',
    'calcula 48 dividido por 6',
  ];
  for (final frase in FRASES_ENEM) {
    assert(intencaoEnem(frase, modo: 'enem') != null, 'frase do ENEM não reconhecida: $frase');
  }
  assert(intencaoEnem('matérias do ENEM')!.acao == 'materias');
  assert(intencaoEnem('o que cai no enem')!.acao == 'materias');
  assert(intencaoEnem('o que mais cai em matemática?')!.acao == 'temas');
  assert(intencaoEnem('o que mais cai em matemática?')!.materia == 'matematica');
  assert(intencaoEnem('temas de biologia do enem')!.acao == 'temas');
  assert(intencaoEnem('temas de biologia do enem')!.materia == 'biologia');
  assert(intencaoEnem('me dá uma pergunta de química')!.acao == 'perguntas');
  assert(intencaoEnem('me dá uma pergunta de química')!.materia == 'quimica');
  assert(intencaoEnem('sugere questões do enem')!.acao == 'perguntas');
  assert(intencaoEnem('sugere questões do enem')!.materia.isEmpty);
  assert(intencaoEnem('como resolver 25% de 80?')!.acao == 'conta');
  assert(intencaoEnem('conta 25% de 80')!.acao == 'conta');
  assert(intencaoEnem('quanto é 12 + 7 * 3', modo: 'enem')!.acao == 'conta');
  assert(intencaoEnem('quanto é 25% de 80') == null);
  assert(responderEnem('quanto é 25% de 80') == '');
  assert(intencaoEnem('bom dia') == null);
  assert(intencaoEnem('bom dia', modo: 'enem') == null);
  assert(intencaoEnem('') == null);
  assert(intencaoEnem(null, modo: 'enem') == null);
  assert(responderEnem('como cai porcentagem no ENEM?', modo: 'enem') == '');
  assert(responderEnem('corrija minha redação', modo: 'enem') == '');
  assert(responderEnem('monte um simulado', modo: 'enem') == '');

  // --- textos das respostas ---
  final rMaterias = responderEnem('matérias do ENEM');
  assert(rMaterias.contains(
      'Matérias do ENEM: Matemática, Português, Biologia, História, Geografia, Artes, Filosofia, Sociologia, Inglês, Física, Química e Redação.'));
  assert(rMaterias.contains('conta passo a passo'));

  final rTemas = responderEnem('o que mais cai em matemática?');
  assert(rTemas.startsWith('Principais temas de Matemática no ENEM: '));
  assert(rTemas.contains('Porcentagem e juros simples'));
  assert(rTemas.contains('Geometria plana: áreas e perímetros'));
  assert(rTemas.endsWith('. Peça uma pergunta dessa matéria para praticar.'));

  final rQuimica = responderEnem('me dá uma pergunta de química');
  assert(rQuimica.startsWith('Perguntas de Química no ENEM: '));
  assert(rQuimica.contains('“Como resolver cálculo estequiométrico?”'));
  assert(rQuimica.contains('quanto é 25% de 80.'));

  final rGerais = responderEnem('sugere questões do enem');
  assert(rGerais.startsWith('Sugestões de perguntas do ENEM: Matemática: '));
  assert(rGerais.contains('Português: '));
  assert(rGerais.contains('Biologia: '));
  assert(rGerais.contains('História: '));

  final rConta = responderEnem('como resolver 25% de 80?');
  assert(rConta.contains('25% = 25/100 = 0,25.'));
  assert(rConta.contains('Resultado: 20.'));
  final rContaEnem = responderEnem('quanto é 12 + 7 * 3', modo: 'enem');
  assert(rContaEnem.contains('7 × 3 = 21.'));
  assert(rContaEnem.contains('Resultado: 33.'));
  assert(responderEnem('passo a passo 10 / 0') == 'Não dá para dividir por zero.');

  print('ok enem: matérias, temas, perguntas, contas passo a passo e frases');
}
