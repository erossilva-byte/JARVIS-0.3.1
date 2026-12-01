/// Desenho do núcleo: JARVIS azul geodésico e ULTRON vermelho angular.
///
/// Dart puro, sem Flutter: a tabela de cadência (giro, respiro, amplitude), o
/// formato e a geometria da casca ficam aqui para poderem ser testados e para
/// o Kotlin ler os MESMOS números — o contrato do bloco 150 confere a paridade.
///
/// O estilo é derivado da persona (a mesma escolha do tema), então não existe
/// uma segunda preferência para o núcleo.
library;

import 'dart:math' as math;

import 'paleta.dart';
import 'persona.dart';

/// Quem assina o desenho.
enum EstiloNucleo { jarvis, ultron }

/// Como a malha é desenhada.
enum FormatoNucleo {
  /// Esfera geodésica do JARVIS: malha fechada e lisa.
  esfera,

  /// Casca angular do ULTRON: pontas, anéis partidos e núcleo interno.
  casca,
}

/// Os quatro humores do núcleo (o erro do app é um aviso em cima do humor).
enum HumorNucleoVisual { espera, ouvindo, pensando, falando }

/// Cadência de um humor: quanto gira, quanto respira e quanto sobe e desce.
class CadenciaNucleo {
  const CadenciaNucleo({
    required this.giro,
    required this.respiro,
    required this.amplitude,
  });

  /// Multiplicador de giro (1 = uma volta por ciclo de referência).
  final double giro;

  /// Frequência da respiração vertical.
  final double respiro;

  /// Amplitude da respiração, em unidades do desenho.
  final double amplitude;

  @override
  String toString() =>
      'CadenciaNucleo(giro: $giro, respiro: $respiro, amplitude: $amplitude)';
}

/// Tabela completa de um estilo: geometria + cadência dos quatro humores.
class DesenhoNucleo {
  const DesenhoNucleo({
    required this.estilo,
    required this.formato,
    required this.clarao,
    required this.particulas,
    required this.particulasEconomico,
    required this.fragmentos,
    required this.fragmentosEconomico,
    required this.cadencia,
  });

  final EstiloNucleo estilo;
  final FormatoNucleo formato;

  /// Clarões curtos e periódicos, um a cada [intervaloClarao] segundos de
  /// relógio e com [duracaoClarao] de duração (o ULTRON pisca; o JARVIS só no
  /// clarão de chegada do teletransporte, que não é este).
  final bool clarao;

  /// Partículas no modo normal e no econômico.
  final int particulas;
  final int particulasEconomico;

  /// Pedaços de anel (0 = anéis inteiros, como no JARVIS).
  final int fragmentos;
  final int fragmentosEconomico;

  final Map<HumorNucleoVisual, CadenciaNucleo> cadencia;

  CadenciaNucleo para(HumorNucleoVisual humor) =>
      cadencia[humor] ?? cadencia[HumorNucleoVisual.espera]!;

  @override
  String toString() => 'DesenhoNucleo($estilo, $formato)';
}

/// O desenho do JARVIS é o de hoje: esfera geodésica, sem anéis partidos e sem
/// clarões. Os números de cadência são os mesmos que a janela flutuante já
/// usava, para o app e o Android girarem igual.
const desenhoJarvis = DesenhoNucleo(
  estilo: EstiloNucleo.jarvis,
  formato: FormatoNucleo.esfera,
  clarao: false,
  particulas: 58,
  particulasEconomico: 22,
  fragmentos: 0,
  fragmentosEconomico: 0,
  cadencia: {
    HumorNucleoVisual.espera:
        CadenciaNucleo(giro: 1.0, respiro: 1.0, amplitude: 3.0),
    HumorNucleoVisual.ouvindo:
        CadenciaNucleo(giro: .85, respiro: 1.5, amplitude: 3.0),
    HumorNucleoVisual.pensando:
        CadenciaNucleo(giro: 2.1, respiro: 2.2, amplitude: 3.0),
    HumorNucleoVisual.falando:
        CadenciaNucleo(giro: 1.3, respiro: 5.2, amplitude: 5.0),
  },
);

/// O desenho do ULTRON: casca angular, anéis partidos, giro mais rápido em
/// todos os humores, respiro próprio, amplitude maior e clarões curtos.
const desenhoUltron = DesenhoNucleo(
  estilo: EstiloNucleo.ultron,
  formato: FormatoNucleo.casca,
  clarao: true,
  particulas: 26,
  particulasEconomico: 10,
  fragmentos: 7,
  fragmentosEconomico: 5,
  cadencia: {
    HumorNucleoVisual.espera:
        CadenciaNucleo(giro: 1.35, respiro: 1.7, amplitude: 4.0),
    HumorNucleoVisual.ouvindo:
        CadenciaNucleo(giro: 1.6, respiro: 1.9, amplitude: 4.0),
    HumorNucleoVisual.pensando:
        CadenciaNucleo(giro: 3.1, respiro: 2.6, amplitude: 4.0),
    HumorNucleoVisual.falando:
        CadenciaNucleo(giro: 2.2, respiro: 5.8, amplitude: 6.5),
  },
);

/// Intervalo entre um clarão e o próximo, em segundos de relógio (o mesmo
/// 2,6 s da janela flutuante).
const intervaloClarao = 2.6;

/// Quanto um clarão dura, em segundos de relógio: o anel abre e os raios somem
/// em 0,22 s.
const duracaoClarao = .22;

/// Fase do clarão em `segundos` reais: 0 no começo, caminhando para 1 no fim,
/// e `null` enquanto não há clarão.
///
/// O relógio é em segundos, não a fração da animação (0..1): assim o clarão
/// dura os mesmos 0,22 s em qualquer tela, mesmo que a animação de uma tela
/// dure 9 s e a de outra 20 s. É também o que deixa o app e a janela flutuante
/// piscarem no mesmo ritmo, já que o Kotlin já conta em segundos.
double? faseDoClarao(double segundos) {
  if (!segundos.isFinite || segundos < 0) return null;
  final desdeOInicio = segundos % intervaloClarao;
  if (desdeOInicio >= duracaoClarao) return null;
  return desdeOInicio / duracaoClarao;
}

/// Desenho de um estilo.
DesenhoNucleo desenhoDe(EstiloNucleo estilo) =>
    estilo == EstiloNucleo.ultron ? desenhoUltron : desenhoJarvis;

/// Estilo que corresponde à persona ativa.
EstiloNucleo estiloDaPersona(Persona persona) =>
    persona == Persona.ultron ? EstiloNucleo.ultron : EstiloNucleo.jarvis;

/// Estilo que corresponde ao tema (tema e persona são a mesma escolha).
EstiloNucleo estiloDeTema(TemaDoApp tema) =>
    tema == TemaDoApp.ultron ? EstiloNucleo.ultron : EstiloNucleo.jarvis;

/// Estilo em vigor nesta sessão, lido da paleta ativa.
EstiloNucleo get estiloAtual => estiloDeTema(PaletaAtual.atual.tema);

/// Desenho em vigor nesta sessão.
DesenhoNucleo get desenhoAtual => desenhoDe(estiloAtual);

/// Cor de um humor na paleta informada (a espera usa a primária).
int corDoHumor(Paleta paleta, HumorNucleoVisual humor) => switch (humor) {
      HumorNucleoVisual.espera => paleta.primaria,
      HumorNucleoVisual.ouvindo => paleta.nucleoOuvindo,
      HumorNucleoVisual.pensando => paleta.nucleoPensando,
      HumorNucleoVisual.falando => paleta.nucleoFalando,
    };

/// Frequência do respiro vertical, em radianos por segundo de relógio: é o
/// mesmo 1,6 que a janela flutuante do Android usa (`sin(tempo * 1.6 * respiro)`).
/// Contar em segundos, e não na fração 0..1 da animação, é o que faz o app e a
/// janela flutuante respirarem no mesmo ritmo, mesmo com ciclos diferentes.
const frequenciaRespiro = 1.6;

/// Deslocamento vertical do núcleo no instante `segundos` do relógio.
///
/// A [densidade] converte a amplitude em pixels: no Android é a densidade da
/// tela; no Flutter a unidade já é o dp, então fica no padrão 1. Os **dois**
/// formatos respiram — antes só a casca respirava no app, e o JARVIS ficava
/// parado enquanto o da janela flutuante subia e descia.
double respiroDoNucleo(
  double segundos,
  CadenciaNucleo cadencia, {
  double densidade = 1,
}) =>
    cadencia.amplitude *
    densidade *
    math.sin(segundos * frequenciaRespiro * cadencia.respiro);

/// Como uma marca de humor é desenhada.
enum FormaMarca {
  /// Círculo: a marca acompanha a malha redonda da esfera.
  circulo,

  /// Hexágono: a marca é angular, como a casca.
  hexagono,
}

/// Por onde as marcas de humor (pulso, ondas de escuta, arco de raciocínio e
/// boca de fala) passam, e com que forma, em cada formato.
class MarcasHumor {
  const MarcasHumor({
    required this.forma,
    required this.pulsoInicio,
    required this.pulsoFim,
    required this.ondasInicio,
    required this.ondasFim,
    required this.arco,
    required this.boca,
  });

  final FormaMarca forma;
  final double pulsoInicio;
  final double pulsoFim;
  final double ondasInicio;
  final double ondasFim;
  final double arco;

  /// Altura em que a boca de fala começa, em raios a partir do centro.
  final double boca;

  @override
  String toString() => 'MarcasHumor($forma)';
}

/// Na esfera as marcas são círculos por dentro da malha — é o desenho de sempre.
const marcasEsfera = MarcasHumor(
  forma: FormaMarca.circulo,
  pulsoInicio: .60,
  pulsoFim: .94,
  ondasInicio: .56,
  ondasFim: .98,
  arco: 1.10,
  boca: .50,
);

/// Na casca as marcas são hexágonos e ficam **fora** da casca (acima de 1,0,
/// onde terminam as pontas): anel redondo por cima das pontas devolveria a
/// silhueta redonda que a casca justamente não tem. A boca fala dentro do
/// núcleo interno, longe das arestas.
const marcasCasca = MarcasHumor(
  forma: FormaMarca.hexagono,
  pulsoInicio: 1.04,
  pulsoFim: 1.34,
  ondasInicio: 1.06,
  ondasFim: 1.40,
  arco: 1.22,
  boca: .30,
);

/// Marcas de humor do formato.
MarcasHumor marcasDe(FormatoNucleo formato) =>
    formato == FormatoNucleo.casca ? marcasCasca : marcasEsfera;

/// Pontos de um polígono regular de raio 1, começando em [giro] radianos.
///
/// Serve para desenhar as marcas da casca sem depender de Flutter (e para o
/// teste conferir que o hexágono é fechado e tem o raio pedido).
List<List<double>> pontosPoligono({int lados = 6, double giro = 0}) => [
      for (var i = 0; i < lados; i++)
        [
          math.cos(giro + i * math.pi * 2 / lados),
          math.sin(giro + i * math.pi * 2 / lados),
        ],
    ];

/// Malha da casca angular do ULTRON: pontas de dois tetraedros encaixados
/// (stella octangula) mais um octaedro interno. Nada de esfera subdividida.
class MalhaAngular {
  const MalhaAngular(this.vertices, this.arestas, this.pontas);

  /// Vértices normalizados (raio 1) no formato [x, y, z].
  final List<List<double>> vertices;

  /// Arestas como pares de índices.
  final List<List<int>> arestas;

  /// Quantas pontas a casca tem (os vértices que formam as pontas).
  final int pontas;

  int get totalVertices => vertices.length;
  int get totalArestas => arestas.length;
}

/// Constrói a casca: 8 pontas (cantos de um cubo) ligadas em dois tetraedros,
/// mais 6 vértices de um octaedro interno.
///
/// A contagem é de propósito diferente da esfera geodésica (42 vértices e 120
/// arestas): a casca sai com 8 pontas, 14 vértices e 32 arestas — é o teste que
/// prende isso, e o contrato confere os mesmos três números no Kotlin.
MalhaAngular criarCascaUltron() {
  const raiz3 = 1.7320508075688772;

  // Cantos do cubo normalizados: as oito pontas.
  final pontas = <List<double>>[
    [-1, -1, -1],
    [-1, -1, 1],
    [-1, 1, -1],
    [-1, 1, 1],
    [1, -1, -1],
    [1, -1, 1],
    [1, 1, -1],
    [1, 1, 1],
  ].map((v) => [v[0] / raiz3, v[1] / raiz3, v[2] / raiz3]).toList();

  // Tetraedro A: cantos com número par de sinais negativos.
  const tetraA = [0, 3, 5, 6];
  // Tetraedro B: os outros quatro.
  const tetraB = [1, 2, 4, 7];

  // Octaedro interno, em raio menor.
  const interno = 0.62;
  final octaedro = <List<double>>[
    [interno, 0, 0],
    [-interno, 0, 0],
    [0, interno, 0],
    [0, -interno, 0],
    [0, 0, interno],
    [0, 0, -interno],
  ];

  final vertices = [...pontas, ...octaedro];

  final arestas = <List<int>>[];
  void ligar(int a, int b) => arestas.add([a, b]);

  // Cada tetraedro é completo: 6 arestas cada.
  for (final tetra in [tetraA, tetraB]) {
    for (var i = 0; i < tetra.length; i++) {
      for (var j = i + 1; j < tetra.length; j++) {
        ligar(tetra[i], tetra[j]);
      }
    }
  }

  // Octaedro: cada vértice liga aos quatro que não são o seu oposto.
  const oposto = {8: 9, 9: 8, 10: 11, 11: 10, 12: 13, 13: 12};
  for (var i = 0; i < octaedro.length; i++) {
    for (var j = i + 1; j < octaedro.length; j++) {
      if (oposto[8 + i] == 8 + j) continue;
      ligar(8 + i, 8 + j);
    }
  }

  // Hastes: cada ponta se liga ao octaedro mais próximo, para a casca não
  // flutuar solta do núcleo.
  for (var i = 0; i < pontas.length; i++) {
    var melhor = 0;
    var melhorDistancia = double.infinity;
    for (var j = 0; j < octaedro.length; j++) {
      final dx = pontas[i][0] - octaedro[j][0];
      final dy = pontas[i][1] - octaedro[j][1];
      final dz = pontas[i][2] - octaedro[j][2];
      final distancia = math.sqrt(dx * dx + dy * dy + dz * dz);
      if (distancia < melhorDistancia) {
        melhorDistancia = distancia;
        melhor = j;
      }
    }
    ligar(i, 8 + melhor);
  }

  return MalhaAngular(vertices, arestas, pontas.length);
}

/// Casca já construída (a construção é determinística).
final malhaCascaUltron = criarCascaUltron();
