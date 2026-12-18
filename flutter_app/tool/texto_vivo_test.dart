// Teste puro do Bloco 191 — texto visível que acompanha a persona em vigor.
//
// Roda sem Flutter: `dart run --enable-asserts tool/texto_vivo_test.dart`.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/texto_vivo.dart';

int verificacoes = 0;
int falhas = 0;

void exigir(bool condicao, String motivo) {
  verificacoes++;
  if (!condicao) {
    falhas++;
    print('FALHA: $motivo');
  }
}

void main() {
  // JARVIS: o texto sai igual ao escrito.
  PersonaAtiva.definir(Persona.jarvis);
  exigir(comPersona('O JARVIS usa a agenda.') == 'O JARVIS usa a agenda.',
      'JARVIS fica igual no modo JARVIS');
  exigir(comPersona('J.A.R.V.I.S. bloqueado') == 'J.A.R.V.I.S. bloqueado',
      'nome comprido igual no modo JARVIS');
  exigir(comPersona('') == '', 'texto vazio continua vazio');

  // ULTRON: JARVIS e J.A.R.V.I.S. viram ULTRON.
  PersonaAtiva.definir(Persona.ultron);
  exigir(comPersona('O JARVIS usa a agenda.') == 'O ULTRON usa a agenda.',
      'JARVIS vira ULTRON no texto');
  exigir(comPersona('Abra o JARVIS.') == 'Abra o ULTRON.',
      'JARVIS no começo da frase vira ULTRON');
  exigir(comPersona('J.A.R.V.I.S. bloqueado') == 'ULTRON bloqueado',
      'nome comprido vira ULTRON');
  exigir(comPersona('dois JARVIS e um JARVIS') == 'dois ULTRON e um ULTRON',
      'todas as ocorrências trocam');
  exigir(comPersona('O ULTRON já está aqui') == 'O ULTRON já está aqui',
      'ULTRON não é trocado');

  // Nomes protegidos ficam intactos mesmo no ULTRON.
  for (final protegido in [
    'Abra o JARVIS Nova em Ajustes.',
    'User-Agent JARVIS-Nova/2.2.0.',
    'Certificado JARVIS no celular.',
    'O JARVIS do PC mostra o código.',
    'Chamada do J.A.R.V.I.S. Nova.',
  ]) {
    exigir(comPersona(protegido) == protegido,
        'nome protegido mudou: $protegido');
  }

  // Mistura: o que é persona troca, o que é nome próprio não.
  final misto = comPersona('O JARVIS abre o JARVIS Nova em Ajustes.');
  exigir(misto == 'O ULTRON abre o JARVIS Nova em Ajustes.',
      'mistura troca só a persona');

  // Volta ao JARVIS: o mesmo texto volta ao original.
  PersonaAtiva.definir(Persona.jarvis);
  exigir(comPersona('O JARVIS usa a agenda.') == 'O JARVIS usa a agenda.',
      'voltar ao JARVIS restaura o texto');

  // Acento e maiúsculas não interferem na troca.
  PersonaAtiva.definir(Persona.ultron);
  exigir(
      comPersona('Você ouviu o “JARVIS” e o JARVIS respondeu.')
          == 'Você ouviu o “ULTRON” e o ULTRON respondeu.',
      'aspas e acentos não atrapalham');
  PersonaAtiva.definir(Persona.jarvis);

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) throw StateError('$falhas falha(s) no teste puro');
}
