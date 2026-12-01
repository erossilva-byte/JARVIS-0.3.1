// Teste do núcleo visual puro: cadência, formato e geometria dos dois estilos.
//
// Roda sem Flutter, com `dart run tool/nucleo_visual_test.dart`, e é chamado
// pelo tests/test_dart_core.py na esteira.
import 'dart:io';
import 'dart:math' as math;

import 'package:jarvis_nova/core/nucleo_visual.dart';
import 'package:jarvis_nova/core/paleta.dart';
import 'package:jarvis_nova/core/persona.dart';

var falhas = 0;

void confere(bool condicao, String mensagem) {
  if (condicao) return;
  falhas++;
  stdout.writeln('FALHOU: $mensagem');
}

void conferePerto(double a, double b, String mensagem) {
  confere((a - b).abs() < 0.0001, '$mensagem ($a != $b)');
}

void main() {
  // 1. Os dois estilos existem, são distintos e cada um tem os quatro humores.
  confere(EstiloNucleo.values.length == 2, 'faltam estilos de núcleo');
  for (final humor in HumorNucleoVisual.values) {
    confere(desenhoJarvis.cadencia.containsKey(humor),
        'JARVIS sem cadência para ${humor.name}');
    confere(desenhoUltron.cadencia.containsKey(humor),
        'ULTRON sem cadência para ${humor.name}');
  }
  confere(desenhoJarvis.formato == FormatoNucleo.esfera,
      'o JARVIS deixou de ser esfera');
  confere(desenhoUltron.formato == FormatoNucleo.casca,
      'o ULTRON não usa a casca angular');
  confere(desenhoJarvis.clarao == false, 'o JARVIS ganhou clarões');
  confere(desenhoUltron.clarao, 'o ULTRON perdeu os clarões');
  confere(desenhoUltron.estilo == EstiloNucleo.ultron,
      'o desenho do ULTRON não se declara ULTRON');

  // 2. ULTRON gira mais rápido em TODOS os humores e respira diferente.
  var maisRapido = 0;
  for (final humor in HumorNucleoVisual.values) {
    final jarvis = desenhoJarvis.para(humor);
    final ultron = desenhoUltron.para(humor);
    if (ultron.giro > jarvis.giro) maisRapido++;
    confere(ultron.respiro != jarvis.respiro,
        'o respiro do ULTRON é cópia do JARVIS em ${humor.name}');
    confere(ultron.amplitude >= jarvis.amplitude,
        'o ULTRON respira menos que o JARVIS em ${humor.name}');
  }
  confere(maisRapido == HumorNucleoVisual.values.length,
      'o ULTRON precisa girar mais rápido em todos os humores');

  // 3. Valores dentro das faixas que o desenho já usa (giro 0,85 a 3,1;
  //    respiro 1 a 5,8; amplitude 3 a 6,5).
  for (final desenho in [desenhoJarvis, desenhoUltron]) {
    for (final humor in HumorNucleoVisual.values) {
      final c = desenho.para(humor);
      confere(c.giro >= .8 && c.giro <= 3.2,
          'giro fora da faixa em ${desenho.estilo}/${humor.name}: ${c.giro}');
      confere(c.respiro >= 1 && c.respiro <= 6,
          'respiro fora da faixa em ${desenho.estilo}/${humor.name}');
      confere(c.amplitude >= 3 && c.amplitude <= 7,
          'amplitude fora da faixa em ${desenho.estilo}/${humor.name}');
    }
  }

  // 4. Modo econômico reduz sem sumir com o desenho.
  for (final desenho in [desenhoJarvis, desenhoUltron]) {
    confere(desenho.particulasEconomico < desenho.particulas,
        'o modo econômico não reduz partículas em ${desenho.estilo}');
    confere(desenho.particulasEconomico >= 8,
        'o modo econômico apagou o desenho em ${desenho.estilo}');
    confere(desenho.fragmentosEconomico <= desenho.fragmentos,
        'o modo econômico aumentou os fragmentos em ${desenho.estilo}');
  }

  // 5. Estilo derivado da persona e do tema, sem preferência própria.
  confere(estiloDaPersona(Persona.ultron) == EstiloNucleo.ultron,
      'a persona ULTRON não escolhe o desenho do ULTRON');
  confere(estiloDaPersona(Persona.jarvis) == EstiloNucleo.jarvis,
      'a persona JARVIS não volta ao desenho do JARVIS');
  confere(estiloDeTema(TemaDoApp.ultron) == EstiloNucleo.ultron,
      'o tema do ULTRON não escolhe o desenho do ULTRON');
  PaletaAtual.definir(TemaDoApp.ultron);
  confere(estiloAtual == EstiloNucleo.ultron,
      'estiloAtual não segue a paleta ativa');
  confere(desenhoAtual.formato == FormatoNucleo.casca,
      'desenhoAtual não é a casca no ULTRON');
  PaletaAtual.reiniciarParaTeste();
  confere(estiloAtual == EstiloNucleo.jarvis,
      'a volta ao azul não devolve a esfera');

  // 6. Geometria da casca diferente da esfera, com as pontas anunciadas.
  final casca = malhaCascaUltron;
  confere(casca.pontas == 8, 'a casca não tem oito pontas');
  confere(casca.totalVertices == 14, 'a casca não tem 14 vértices');
  confere(casca.totalArestas == 32, 'a casca não tem 32 arestas');
  confere(casca.totalVertices != 42 && casca.totalArestas != 120,
      'a casca repete a contagem da esfera geodésica');
  for (final v in casca.vertices) {
    final norma = (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    confere(norma > .3 && norma < 1.01, 'vértice da casca fora do raio');
  }
  for (final aresta in casca.arestas) {
    confere(aresta.length == 2 && aresta[0] < casca.totalVertices,
        'aresta da casca aponta para vértice inexistente');
  }
  // Duas construções seguidas dão a mesma malha (nada de aleatório no desenho).
  final outra = criarCascaUltron();
  confere(
      outra.totalVertices == casca.totalVertices &&
          outra.totalArestas == casca.totalArestas,
      'a casca não é determinística');

  // 7. Cor por humor vem da paleta, nos dois temas.
  for (final paleta in [paletaJarvis, paletaUltron]) {
    confere(corDoHumor(paleta, HumorNucleoVisual.espera) == paleta.primaria,
        'a espera não usa a primária em ${paleta.tema}');
    confere(
        corDoHumor(paleta, HumorNucleoVisual.pensando) == paleta.nucleoPensando,
        'o pensamento não usa a cor da paleta em ${paleta.tema}');
  }
  confere(paletaJarvis.nucleoOuvindo != paletaUltron.nucleoOuvindo,
      'os dois temas repetem a cor de escuta');

  // 8. Clarões no relógio em segundos: acendem em 0, apagam em 0,22 s e
  //    voltam a cada 2,6 s — sem depender da fração 0..1 da animação.
  confere(intervaloClarao == 2.6, 'o intervalo do clarão mudou');
  confere(duracaoClarao == .22, 'a duração do clarão mudou');
  conferePerto(faseDoClarao(0)!, 0, 'o clarão não começa no instante zero');
  conferePerto(faseDoClarao(.11)!, .5, 'o meio do clarão não está na metade');
  confere(faseDoClarao(.21) != null, 'o clarão apagou antes dos 0,22 s');
  confere(faseDoClarao(.22) == null, 'o clarão não apaga em 0,22 s');
  confere(faseDoClarao(.5) == null, 'há clarão no meio do intervalo');
  confere(faseDoClarao(1.3) == null, 'há clarão no meio do intervalo');
  conferePerto(faseDoClarao(2.6)!, 0, 'o segundo clarão não chega em 2,6 s');
  conferePerto(
      faseDoClarao(5.2 + .055)!, .25, 'o clarão não se repete a cada 2,6 s');
  confere(faseDoClarao(-1) == null && faseDoClarao(double.nan) == null,
      'um tempo inválido virou clarão');

  // 9. Respiro em segundos, nos DOIS formatos, com o mesmo 1,6 do Android.
  confere(frequenciaRespiro == 1.6, 'a frequência do respiro mudou');
  final esperaJarvis = desenhoJarvis.para(HumorNucleoVisual.espera);
  final esperaUltron = desenhoUltron.para(HumorNucleoVisual.espera);
  conferePerto(respiroDoNucleo(0, esperaJarvis), 0,
      'o JARVIS não começa o respiro no centro');
  confere(respiroDoNucleo(.5, esperaJarvis).abs() > .5,
      'o JARVIS não respira no app');
  confere(respiroDoNucleo(.5, esperaUltron).abs() > .5,
      'o ULTRON não respira no app');
  conferePerto(
      respiroDoNucleo(.5, esperaJarvis, densidade: 2),
      respiroDoNucleo(.5, esperaJarvis) * 2,
      'a densidade não escala o respiro');
  conferePerto(
      respiroDoNucleo(.5, esperaJarvis),
      esperaJarvis.amplitude * math.sin(.5 * 1.6 * esperaJarvis.respiro),
      'a fórmula do respiro não é sin(segundos * 1,6 * respiro) * amplitude');

  // 10. Marcas de humor: círculos dentro da esfera, hexágonos fora da casca.
  confere(marcasDe(FormatoNucleo.esfera) == marcasEsfera,
      'o formato esfera não usa as marcas da esfera');
  confere(marcasDe(FormatoNucleo.casca) == marcasCasca,
      'o formato casca não usa as marcas da casca');
  confere(
      marcasEsfera.forma == FormaMarca.circulo &&
          marcasCasca.forma == FormaMarca.hexagono,
      'a forma da marca não acompanha o formato');
  confere(
      marcasCasca.pulsoInicio > 1 &&
          marcasCasca.ondasInicio > 1 &&
          marcasCasca.arco > 1,
      'as marcas da casca voltaram para cima das pontas');
  confere(marcasEsfera.ondasFim < 1 && marcasEsfera.pulsoFim < 1,
      'as marcas da esfera saíram da malha');
  confere(marcasCasca.boca < marcasEsfera.boca,
      'a boca do ULTRON ficou sobre as arestas da casca');
  final hexagono = pontosPoligono(giro: 0);
  confere(hexagono.length == 6, 'o polígono da casca não tem seis lados');
  for (final p in hexagono) {
    conferePerto(math.sqrt(p[0] * p[0] + p[1] * p[1]), 1,
        'vértice do polígono fora do raio 1');
  }
  confere(pontosPoligono(giro: math.pi / 6)[0][0] != hexagono[0][0],
      'o giro do polígono não muda os pontos');

  if (falhas > 0) {
    stdout.writeln('$falhas falha(s) no núcleo visual');
    exit(1);
  }
  stdout
      .writeln('ok — núcleo visual: estilos, cadência, casca e modo econômico');
}
