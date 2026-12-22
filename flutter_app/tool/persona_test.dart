import 'dart:io';

import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/personalidade.dart';

void main() {
  // 1. Duas personas, identificadas e sem texto vazio.
  assert(Persona.values.length == 2, 'deveriam existir JARVIS e ULTRON');
  assert(personaDe('ultron') == Persona.ultron, 'nome do ULTRON não lido');
  assert(personaDe('JARVIS') == Persona.jarvis, 'nome do JARVIS não lido');
  assert(personaDe(null) == personaPadrao,
      'persona ausente deveria cair no JARVIS');
  assert(personaDe('inventada') == personaPadrao,
      'persona inválida deveria cair no JARVIS');
  assert(Persona.jarvis.rotulo == 'JARVIS', 'rótulo do JARVIS errado');
  assert(Persona.ultron.rotulo == 'ULTRON', 'rótulo do ULTRON errado');
  assert(Persona.ultron.pensamento == pensamentoDoUltron,
      'pensamento do ULTRON trocado');
  assert(Persona.jarvis.pensamento == pensamentoDoJarvis,
      'pensamento do JARVIS trocado');
  assert(pensamentoDoUltron.contains('Terra'),
      'o pensamento do ULTRON perdeu o centro');
  assert(pensamentoDoJarvis.contains('proteção'),
      'o pensamento do JARVIS perdeu o centro');
  assert(problemasDaPersona().isEmpty,
      'problemas na persona: ${problemasDaPersona()}');

  // 2. O prompt do ULTRON diz que é ficção e carrega todas as proibições.
  final prompt = blocoDaPersona(Persona.ultron, 'bom dia');
  assert(prompt.contains('FICÇÃO DECLARADA'), 'o prompt não declara ficção');
  for (final proibicao in proibicoesDoUltron) {
    assert(prompt.contains(proibicao), 'proibição fora do prompt: $proibicao');
  }
  assert(proibicoesDoUltron.length >= 6, 'proibições demais sumiram');
  assert(
      prompt.contains('Nunca peça senha') ||
          prompt.contains('Nunca peça senha'),
      'o prompt não proíbe pedir senha');
  assert(prompt.toLowerCase().contains('autoagressão'),
      'o prompt não proíbe autoagressão');
  assert(!prompt.contains('Você é um vilão de verdade'),
      'o prompt afirma o personagem como real');

  // 3. Assunto sensível faz a persona recuar — nas duas.
  for (final persona in Persona.values) {
    final sensivel = blocoDaPersona(persona, 'meu pai morreu ontem');
    assert(sensivel.contains(recuoEmAssuntoSensivel),
        '${persona.name} não recua em assunto sensível');
    final comum = blocoDaPersona(persona, 'organiza meus arquivos');
    assert(!comum.contains(recuoEmAssuntoSensivel),
        '${persona.name} recua sem assunto sensível');
  }
  final recuo = blocoDaPersona(Persona.ultron, 'minha mãe está no hospital');
  assert(!recuo.contains('seja teatral e cortante'),
      'o ULTRON mantém o personagem em assunto sensível');
  assert(!blocoDaPersona(Persona.jarvis, 'bom dia').contains('ULTRON'),
      'o bloco do JARVIS cita o ULTRON');

  // 4. Cada persona tem o seu campo de voz; o ID do JARVIS não é do ULTRON.
  assert(Persona.jarvis.chaveIdVoz == chaveVozExternaJarvis,
      'chave do JARVIS errada');
  assert(Persona.ultron.chaveIdVoz == chaveVozExternaUltron,
      'chave do ULTRON errada');
  assert(chaveVozExternaJarvis != chaveVozExternaUltron,
      'as duas personas usam a mesma preferência de voz');
  assert(!Persona.jarvis.timbreProprio, 'o JARVIS não tem timbre fixo');
  assert(Persona.ultron.timbreProprio, 'o ULTRON deveria ter timbre próprio');

  // 5. Timbre local do ULTRON na faixa que a síntese do Android aceita.
  assert(pitchUltronLocal >= 0.5 && pitchUltronLocal <= 2.0,
      'tom do ULTRON fora da faixa segura');
  assert(velocidadeUltronLocal >= 0.5 && velocidadeUltronLocal <= 2.0,
      'ritmo do ULTRON fora da faixa segura');
  assert(
      pitchUltronLocal < 0.72, 'o ULTRON deveria ser mais grave que o JARVIS');

  // 6. O bloco entra no prompt do turno, depois do estilo, e o ULTRON não
  //    herda o banco de piadas do JARVIS.
  const personalidade = Personalidade(nivel: NivelHumor.avancado);
  final estiloUltron = estiloDoTurno(personalidade, 'me ajuda com um bug',
      persona: Persona.ultron);
  assert(estiloUltron.prompt.contains('PERSONA ATIVA — ULTRON'),
      'o estilo do turno não inclui a persona');
  assert(
      estiloUltron.prompt.indexOf('PERSONA ATIVA') >
          estiloUltron.prompt.indexOf('PERSONALIDADE'),
      'a persona deveria vir depois do estilo');
  assert(estiloUltron.angulo == null, 'o ULTRON não herda o banco de ângulos');
  final estiloJarvis = estiloDoTurno(personalidade, 'me ajuda com um bug',
      persona: Persona.jarvis);
  assert(estiloJarvis.prompt.contains('PERSONA ATIVA — J.A.R.V.I.S.'),
      'o estilo do JARVIS perdeu a persona');
  final estiloSensivel = estiloDoTurno(const Personalidade(), 'perdi o emprego',
      persona: Persona.ultron);
  assert(estiloSensivel.prompt.contains(recuoEmAssuntoSensivel),
      'o estilo do turno não recua em assunto sensível');

  // 7. O aviso da troca é honesto e curto.
  assert(oQueMudaNoUltron.length >= 2, 'aviso da troca vazio');
  for (final linha in oQueMudaNoUltron) {
    assert(linha.trim().isNotEmpty, 'linha vazia no aviso da troca');
  }
  assert(resumoDaTrocaDePersona(Persona.ultron).contains('ULTRON'),
      'resumo da troca sem o nome');

  stdout.writeln('ok — persona: duas vozes, proibições, recuo e timbre');
}
