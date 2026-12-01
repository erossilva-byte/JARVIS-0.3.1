import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/paleta.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/personalidade.dart';
import 'package:jarvis_nova/services/persona_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// O contrato da persona no lado do Flutter: os mesmos textos do núcleo puro,
/// e o ponto onde o prompt da conversa e da voz de fundo recebem a persona.
void main() {
  test('as duas personas existem, com pensamento e descrição', () {
    expect(Persona.values.length, 2);
    expect(Persona.jarvis.rotulo, 'JARVIS');
    expect(Persona.ultron.rotulo, 'ULTRON');
    expect(Persona.jarvis.pensamento, pensamentoDoJarvis);
    expect(Persona.ultron.pensamento, pensamentoDoUltron);
    expect(Persona.ultron.descricao, contains('ficção'));
    expect(problemasDaPersona(), isEmpty);
  });

  test('nome desconhecido nunca começa em ULTRON', () {
    expect(personaDe(null), personaPadrao);
    expect(personaDe(''), personaPadrao);
    expect(personaDe('ultron '), Persona.ultron);
    expect(personaDe('outra coisa'), personaPadrao);
  });

  test('o prompt do ULTRON proíbe dano e pedido de senha', () {
    final prompt = blocoDaPersona(Persona.ultron, 'fala sobre a humanidade');
    expect(prompt, contains('FICÇÃO DECLARADA'));
    for (final proibicao in proibicoesDoUltron) {
      expect(prompt, contains(proibicao));
    }
    expect(prompt, contains('Nunca peça senha'));
    expect(prompt, contains('Nunca ameace de verdade'));
  });

  test('assunto sensível faz a persona recuar, sem teatro', () {
    final recuo = blocoDaPersona(Persona.ultron, 'meu irmão faleceu');
    expect(recuo, contains(recuoEmAssuntoSensivel));
    expect(recuo, isNot(contains('seja teatral e cortante')));
    expect(blocoDaPersona(Persona.jarvis, 'meu irmão faleceu'),
        contains(recuoEmAssuntoSensivel));
    expect(emAssuntoSensivel('meu irmão faleceu'), isTrue);
    expect(emAssuntoSensivel('que horas são'), isFalse);
  });

  test('o prompt do turno recebe a persona ativa', () {
    const personalidade = Personalidade(nivel: NivelHumor.equilibrado);
    final ultron = estiloDoTurno(personalidade, 'me ajuda no código',
        persona: Persona.ultron);
    expect(ultron.prompt, contains('PERSONA ATIVA — ULTRON'));
    expect(ultron.angulo, isNull);
    final jarvis = estiloDoTurno(personalidade, 'me ajuda no código',
        persona: Persona.jarvis);
    expect(jarvis.prompt, contains('PERSONA ATIVA — J.A.R.V.I.S.'));
  });

  test('cada persona tem o seu campo de voz e o seu timbre local', () {
    expect(Persona.jarvis.chaveIdVoz, isNot(Persona.ultron.chaveIdVoz));
    expect(chaveVozExternaUltron, startsWith(chaveVozExternaJarvis));
    expect(Persona.ultron.timbreProprio, isTrue);
    expect(Persona.jarvis.timbreProprio, isFalse);
    expect(pitchUltronLocal, inInclusiveRange(0.5, 2.0));
    expect(velocidadeUltronLocal, inInclusiveRange(0.5, 2.0));
    expect(pitchUltronLocal, lessThan(0.72),
        reason: 'o ULTRON precisa soar mais grave que o JARVIS');
  });

  test('a persona gravada por fora do Flutter é lida ao voltar ao app',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    PersonaAtual.reiniciarParaTeste();
    await PersonaAtual.carregar();
    expect(PersonaAtual.atual, Persona.jarvis,
        reason: 'sem preferência, o app começa no JARVIS');

    // É o que o menu do núcleo flutuante do Android faz: grava a MESMA chave
    // `jarvis.persona.ativa` por fora do Flutter.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jarvis.persona.ativa', 'ultron');
    await PersonaAtual.recarregar();

    expect(PersonaAtual.atual, Persona.ultron,
        reason: 'o app não relê a persona gravada pelo núcleo flutuante');
    expect(PaletaAtual.atual.tema, TemaDoApp.ultron,
        reason: 'o tema não acompanhou a persona relida');

    await prefs.setString('jarvis.persona.ativa', 'jarvis');
    await PersonaAtual.recarregar();
    expect(PersonaAtual.atual, Persona.jarvis);
    expect(PaletaAtual.atual.tema, TemaDoApp.jarvis);
    PersonaAtual.reiniciarParaTeste();
  });

  test('a persona não espalhou texto pelo código', () {
    final arquivos = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.endsWith('core/persona.dart'))
        .where((f) => !f.path.endsWith('core/frases_offline.dart'));
    for (final arquivo in arquivos) {
      final texto = arquivo.readAsStringSync();
      expect(texto.contains(pensamentoDoUltron), isFalse,
          reason: 'pensamento do ULTRON duplicado em ${arquivo.path}');
      expect(texto.contains(pensamentoDoJarvis), isFalse,
          reason: 'pensamento do JARVIS duplicado em ${arquivo.path}');
    }
  });
}
