/// Teste da palavra de ativação por modo — Fase 6.
///
/// Roda com `dart run tool/hotword_modo_test.dart`; Dart puro, sem emulador.
/// Prende: os tokens do ULTRON existem no modelo, as linhas fecham a palavra,
/// um conjunto é armado por vez, o disparo cruzado é recusado, o ULTRON
/// exige mais (sensibilidade menor), a guarda tolera uma letra e a queda para
/// o conjunto do JARVIS não deixa o detector mudo.
library;

// ignore_for_file: avoid_print

import 'dart:io';

import 'package:jarvis_nova/core/hotword_portugues.dart';
import 'package:jarvis_nova/core/hotword_por_modo.dart';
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
  // ---------------------------------------------------- vocabulário do modelo
  final modelo = File('android/app/src/main/assets/kws/tokens.txt');
  final referencia = File('test/fixtures/kws/tokens.txt');
  final tokens = modelo.existsSync() ? modelo : referencia;
  exigir(tokens.existsSync(), 'sem tokens.txt não dá para validar os tokens');
  final vocabulario = tokens.existsSync()
      ? tokens
          .readAsLinesSync()
          .map((linha) => linha.trim().split(RegExp(r'\s+')).first)
          .where((token) => token.isNotEmpty)
          .toSet()
      : <String>{};

  for (final variante in variantesUltron) {
    for (final token in variante.tokens.split(' ')) {
      exigir(vocabulario.contains(token),
          'token $token de ${variante.frase} não existe no modelo');
    }
    iguais(variante.frase.toUpperCase(),
        HotwordPortugues.letras(variante.tokens),
        'os tokens de ${variante.frase} precisam formar a palavra');
  }
  exigir(variantesUltron.length >= 3, 'o ULTRON precisa de pelo menos três variantes');
  for (final variante in variantesUltron) {
    exigir(variante.tokens.startsWith('▁'),
        'a linha ${variante.frase} precisa começar palavra');
  }

  // ------------------------------------------------------------- conjuntos
  final jarvis = HotwordDoModo.conjunto(Persona.jarvis);
  final ultron = HotwordDoModo.conjunto(Persona.ultron);
  iguais('palavra de ativação do JARVIS', jarvis.nome, 'nome do conjunto JARVIS');
  iguais('palavra de ativação do ULTRON', ultron.nome, 'nome do conjunto ULTRON');
  exigir(jarvis.linhas.length > 3, 'o JARVIS mantém o conjunto de fábrica');
  iguais(3, ultron.linhas.length, 'o ULTRON arma três linhas');
  iguais(0, jarvis.ajusteDeSensibilidade, 'o JARVIS não ajusta a sensibilidade');
  iguais(HotwordDoModo.ajusteDeSensibilidadeUltron,
      ultron.ajusteDeSensibilidade, 'o ULTRON usa o ajuste próprio');
  iguais(-10, ultron.ajusteDeSensibilidade,
      'o ULTRON exige mais: ajuste negativo de dez pontos');

  // Nenhuma linha do ULTRON pode ser também do JARVIS (disparo cruzado).
  for (final linha in ultron.linhas) {
    exigir(!jarvis.linhas.contains(linha),
        'linha $linha não pode estar nos dois conjuntos');
  }

  exigir(ultron.aceita('▁ UL T RO N'), 'o conjunto do ULTRON aceita a própria linha');
  exigir(ultron.aceita('ULTRON'), 'aceita a palavra escrita');
  exigir(jarvis.aceita('▁ JA R VI S'), 'o conjunto do JARVIS aceita a própria linha');

  // -------------------------------------------------------- guarda cruzada
  exigir(HotwordDoModo.aceita(Persona.ultron, '▁ JA R VI S') == false,
      'no ULTRON, “Jarvis” não pode acordar');
  exigir(HotwordDoModo.aceita(Persona.jarvis, '▁ UL T RO N') == false,
      'no JARVIS, “Ultron” não pode acordar');
  exigir(HotwordDoModo.aceita(Persona.ultron, '▁ UL T RO N'),
      'no ULTRON, o próprio conjunto acorda');
  exigir(HotwordDoModo.aceita(Persona.jarvis, '▁ JA R VI S'),
      'no JARVIS, o próprio conjunto acorda');
  exigir(HotwordDoModo.aceita(Persona.jarvis, '') == false,
      'palavra vazia não acorda');

  // ------------------------------------------- guarda tolerante (Fase 1)
  exigir(HotwordDoModo.aceita(Persona.ultron, 'ULTRON'),
      'no ULTRON, a palavra escrita sem token acorda');
  exigir(HotwordDoModo.aceita(Persona.ultron, 'ALTRON'),
      'no ULTRON, ALTRON acorda');
  exigir(HotwordDoModo.aceita(Persona.ultron, 'ULTRO'),
      'uma letra faltando em alvo com 5+ letras ainda acorda');
  exigir(HotwordDoModo.aceita(Persona.ultron, 'ALTRAM') == false,
      'duas letras diferentes já não acordam');
  exigir(HotwordDoModo.aceita(Persona.jarvis, 'JAVA') == false,
      'alvo com menos de 5 letras não aceita distância');
  exigir(HotwordDoModo.aceita(Persona.ultron, 'JARVIS') == false,
      'no ULTRON, Jarvis escrito não acorda');
  exigir(HotwordDoModo.aceita(Persona.jarvis, 'ALTRON') == false,
      'no JARVIS, ALTRON não acorda');
  exigir(HotwordDoModo.aceita(Persona.jarvis, 'ULTRON') == false,
      'no JARVIS, ULTRON não acorda');

  // ----------------------------------------------- queda sem conjunto próprio
  // Com o conjunto do ULTRON ausente, ele arma o do JARVIS em vez de ficar mudo.
  final quedas = HotwordDoModo.linhasArmadas(Persona.ultron,
      temConjuntoUltron: false);
  iguais(HotwordPortugues.linhas(HotwordPortugues.idsPadrao).join('|'),
      quedas.join('|'), 'sem conjunto próprio, o ULTRON arma o do JARVIS');
  exigir(HotwordDoModo.aceita(Persona.ultron, '▁ JA R VI S',
          temConjuntoUltron: false),
      'na queda, a guarda segue o conjunto realmente armado');
  exigir(!HotwordDoModo.completo(Persona.ultron, temConjuntoUltron: false),
      'o serviço precisa dizer que o conjunto do ULTRON falta');
  exigir(HotwordDoModo.completo(Persona.jarvis), 'o JARVIS está sempre completo');

  // ------------------------------------------------------------- chaves
  iguais('jarvis.hotword.linhas', HotwordDoModo.chaveLinhasJarvis,
      'chave do JARVIS continua a mesma');
  iguais('jarvis.hotword.linhas.ultron', HotwordDoModo.chaveLinhasUltron,
      'chave própria do ULTRON');
  iguais('jarvis.persona.modo', HotwordDoModo.chaveDaPersona,
      'a persona vem da chave que o app já grava');
  exigir(HotwordDoModo.chaveLinhasDe(Persona.jarvis) !=
          HotwordDoModo.chaveLinhasDe(Persona.ultron),
      'os dois conjuntos não podem dividir a mesma chave');

  // ------------------------------------------------------------ limiar
  iguais(75, HotwordDoModo.sensibilidadeDe(Persona.jarvis, 75),
      'JARVIS mantém a sensibilidade escolhida');
  iguais(65, HotwordDoModo.sensibilidadeDe(Persona.ultron, 75),
      'ULTRON tira dez pontos: fica mais exigente');
  iguais(85, HotwordDoModo.sensibilidadeDe(Persona.ultron, 95),
      'ULTRON tira dez pontos da base 95');
  iguais(0, HotwordDoModo.sensibilidadeDe(Persona.ultron, 5),
      'o piso continua 0');
  iguais(0, HotwordDoModo.sensibilidadeDe(Persona.jarvis, 0),
      'o piso continua 0');

  // ---------------------------------------------------- estado na tela
  exigir(HotwordDoModo.armadoAgora(Persona.ultron, Persona.ultron),
      'no ULTRON, o conjunto do ULTRON está armado');
  exigir(!HotwordDoModo.armadoAgora(Persona.jarvis, Persona.ultron),
      'no JARVIS, o conjunto do ULTRON fica em espera');
  iguais('armado agora',
      HotwordDoModo.estadoDoConjunto(Persona.ultron, Persona.ultron),
      'rótulo do conjunto armado');
  iguais('em espera',
      HotwordDoModo.estadoDoConjunto(Persona.jarvis, Persona.ultron),
      'rótulo do conjunto em espera');
  exigir(HotwordDoModo.motivoDoEstado(Persona.ultron, Persona.ultron)
          .contains('recusa "Jarvis"'),
      'armado, o motivo diz que "Jarvis" é recusado');
  exigir(HotwordDoModo.motivoDoEstado(Persona.jarvis, Persona.ultron)
          .contains('JARVIS está no comando'),
      'em espera, o motivo diz quem está no comando');
  exigir(HotwordDoModo.resumoDoConjunto(Persona.ultron).contains('3 linha'),
      'o resumo conta as linhas do ULTRON');
  exigir(HotwordDoModo.resumoDoConjunto(Persona.ultron).contains('65%'),
      'o resumo mostra o limiar padrão do ULTRON (65%)');

  // ----------------------------------------------------- queda na tela
  exigir(HotwordDoModo.quedaParaJarvis(Persona.ultron,
          conjuntoUltronGravado: false),
      'no ULTRON sem conjunto gravado, a queda acontece');
  exigir(!HotwordDoModo.quedaParaJarvis(Persona.ultron,
          conjuntoUltronGravado: true),
      'com conjunto gravado não há queda');
  exigir(!HotwordDoModo.quedaParaJarvis(Persona.jarvis,
          conjuntoUltronGravado: false),
      'no JARVIS não existe queda para o JARVIS');
  exigir(HotwordDoModo.avisoDeQueda(Persona.ultron,
          conjuntoUltronGravado: false)
      .contains('"Jarvis" ainda acorda'),
      'o aviso diz qual palavra continua acordando');
  iguais('', HotwordDoModo.avisoDeQueda(Persona.jarvis,
      conjuntoUltronGravado: false), 'sem queda, sem aviso');
  iguais('caiu para o JARVIS',
      HotwordDoModo.estadoComQueda(Persona.ultron,
          conjuntoUltronGravado: false),
      'o estado mostra a queda');
  iguais('armado agora',
      HotwordDoModo.estadoComQueda(Persona.ultron,
          conjuntoUltronGravado: true),
      'com conjunto, o estado é armado');
  iguais('conjunto do JARVIS',
      HotwordDoModo.conjuntoArmado(Persona.ultron,
          conjuntoUltronGravado: false),
      'na queda, o conjunto armado é o do JARVIS');
  iguais('conjunto do ULTRON',
      HotwordDoModo.conjuntoArmado(Persona.ultron,
          conjuntoUltronGravado: true),
      'sem queda, o conjunto armado é o do ULTRON');

  // ------------------------------------------------------------ avisos
  exigir(HotwordDoModo.avisoDeRearme(Persona.ultron).contains('Jarvis'),
      'o aviso do ULTRON diz qual palavra dorme');
  exigir(HotwordDoModo.avisoDeRearme(Persona.jarvis).contains('Ultron'),
      'o aviso do JARVIS diz qual palavra dorme');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('palavra por modo com $falhas falha(s)');
  }
  print('OK: palavra por modo — $verificacoes verificações (tokens, conjuntos, '
      'guarda cruzada, chaves e limiar).');
}
