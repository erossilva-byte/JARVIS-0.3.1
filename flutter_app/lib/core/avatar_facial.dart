/// Modelo facial realista, rig de músculos e visemas por fonema, em Dart puro.
///
/// Sem Flutter e sem 3D engine: este arquivo modela os visemas (formas da
/// boca por fonema), o rig muscular (pesos por músculo) e os blend shapes do
/// rosto. A pintura final usa estes pesos para deformar a malha do avatar.
library;

/// Visema (forma da boca) por fonema.
enum Visema {
  silencio,
  p, // p, b, m
  f, // f, v
  th, // th
  t, // t, d, n, l
  k, // k, g
  ch, // ch, sh, j
  s, // s, z
  n, // n (nasal)
  r, // r
  a, // a
  e, // e
  i, // i
  o, // o
  u, // u
  oh, // oh
  ou, // ou
}

/// Mapeia um caractere/fonema para um visema.
Visema visemaDeFonema(String fonema) {
  final c = fonema.trim().toLowerCase();
  if (c.isEmpty) return Visema.silencio;
  switch (c) {
    case 'p':
    case 'b':
    case 'm':
      return Visema.p;
    case 'f':
    case 'v':
      return Visema.f;
    case 't':
    case 'd':
    case 'n':
    case 'l':
      return Visema.t;
    case 'k':
    case 'g':
    case 'q':
      return Visema.k;
    case 's':
    case 'z':
    case 'c':
      return Visema.s;
    case 'r':
      return Visema.r;
    case 'j':
    case 'x':
    case 'sh':
    case 'ch':
      return Visema.ch;
    case 'a':
      return Visema.a;
    case 'e':
      return Visema.e;
    case 'i':
      return Visema.i;
    case 'o':
      return Visema.o;
    case 'u':
      return Visema.u;
    default:
      return Visema.silencio;
  }
}

/// Converte texto em sequência de visemas (um por caractere relevante).
List<Visema> visemasDeTexto(String texto) {
  final saida = <Visema>[];
  final limpo = texto.toLowerCase();
  for (var i = 0; i < limpo.length; i++) {
    final c = limpo[i];
    if (RegExp(r'[a-zà-ÿ]').hasMatch(c)) {
      saida.add(visemaDeFonema(c));
    } else if (c == ' ') {
      saida.add(Visema.silencio);
    }
  }
  if (saida.isEmpty) saida.add(Visema.silencio);
  return saida;
}

/// Músculos do rig facial.
enum MusculoFacial {
  mandibula, // jaw open
  labioSuperior, // upper lip
  labioInferior, // lower lip
  cantoBoca, // mouth corner
  bochecha, // cheek
  sobrancelhaInterna, // inner brow
  sobrancelhaExterna, // outer brow
  palpebra, // eyelid
  nariz, // nose
  queixo, // chin
}

/// Pesos de um músculo (0..1).
class PesoMuscular {
  const PesoMuscular({required this.musculo, this.peso = 0.0});

  final MusculoFacial musculo;
  final double peso;

  PesoMuscular copiarCom({MusculoFacial? musculo, double? peso}) =>
      PesoMuscular(musculo: musculo ?? this.musculo, peso: peso ?? this.peso);

  Map<String, Object?> paraMapa() => <String, Object?>{
        'musculo': musculo.name,
        'peso': peso,
      };

  static PesoMuscular? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final nome = bruto['musculo']?.toString().trim() ?? '';
    MusculoFacial? m;
    for (final val in MusculoFacial.values) {
      if (val.name == nome) {
        m = val;
        break;
      }
    }
    if (m == null) return null;
    return PesoMuscular(
      musculo: m,
      peso: bruto['peso'] is num ? (bruto['peso'] as num).toDouble() : 0.0,
    );
  }
}

/// Rig muscular: conjunto de pesos por músculo.
class RigMuscular {
  const RigMuscular({this.pesos = const {}});

  final Map<MusculoFacial, double> pesos;

  double pesoDe(MusculoFacial m) => pesos[m] ?? 0.0;

  RigMuscular copiarComPeso(MusculoFacial m, double peso) {
    final novo = Map<MusculoFacial, double>.from(pesos);
    novo[m] = peso.clamp(0.0, 1.0);
    return RigMuscular(pesos: novo);
  }

  Map<String, Object?> paraMapa() => <String, Object?>{
        'pesos': pesos.map((k, v) => MapEntry(k.name, v)),
      };

  static RigMuscular? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final pesos = <MusculoFacial, double>{};
    final raw = bruto['pesos'];
    if (raw is Map) {
      for (final e in raw.entries) {
        MusculoFacial? m;
        for (final val in MusculoFacial.values) {
          if (val.name == e.key.toString()) {
            m = val;
            break;
          }
        }
        if (m != null && e.value is num) {
          pesos[m] = (e.value as num).toDouble();
        }
      }
    }
    return RigMuscular(pesos: pesos);
  }
}

/// Blend shapes do rosto (0..1).
class BlendShapesFacial {
  static const BlendShapesFacial neutro = BlendShapesFacial();
  const BlendShapesFacial({
    this.jawOpen = 0.0,
    this.mouthSmile = 0.0,
    this.mouthFrown = 0.0,
    this.browInnerUp = 0.0,
    this.browOuterUp = 0.0,
    this.eyeBlink = 0.0,
    this.cheekPuff = 0.0,
  });

  final double jawOpen;
  final double mouthSmile;
  final double mouthFrown;
  final double browInnerUp;
  final double browOuterUp;
  final double eyeBlink;
  final double cheekPuff;

  BlendShapesFacial copiarCom({
    double? jawOpen,
    double? mouthSmile,
    double? mouthFrown,
    double? browInnerUp,
    double? browOuterUp,
    double? eyeBlink,
    double? cheekPuff,
  }) =>
      BlendShapesFacial(
        jawOpen: jawOpen ?? this.jawOpen,
        mouthSmile: mouthSmile ?? this.mouthSmile,
        mouthFrown: mouthFrown ?? this.mouthFrown,
        browInnerUp: browInnerUp ?? this.browInnerUp,
        browOuterUp: browOuterUp ?? this.browOuterUp,
        eyeBlink: eyeBlink ?? this.eyeBlink,
        cheekPuff: cheekPuff ?? this.cheekPuff,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'jawOpen': jawOpen,
        'mouthSmile': mouthSmile,
        'mouthFrown': mouthFrown,
        'browInnerUp': browInnerUp,
        'browOuterUp': browOuterUp,
        'eyeBlink': eyeBlink,
        'cheekPuff': cheekPuff,
      };

  static BlendShapesFacial? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    double d(String k) => bruto[k] is num ? (bruto[k] as num).toDouble() : 0.0;
    return BlendShapesFacial(
      jawOpen: d('jawOpen'),
      mouthSmile: d('mouthSmile'),
      mouthFrown: d('mouthFrown'),
      browInnerUp: d('browInnerUp'),
      browOuterUp: d('browOuterUp'),
      eyeBlink: d('eyeBlink'),
      cheekPuff: d('cheekPuff'),
    );
  }
}

/// Converte um visema em blend shapes (forma da boca).
BlendShapesFacial blendShapesDeVisema(Visema v) {
  switch (v) {
    case Visema.silencio:
      return const BlendShapesFacial();
    case Visema.p:
      return const BlendShapesFacial(jawOpen: 0.05, mouthSmile: 0.1);
    case Visema.f:
      return const BlendShapesFacial(jawOpen: 0.1, mouthFrown: 0.2);
    case Visema.th:
      return const BlendShapesFacial(jawOpen: 0.15);
    case Visema.t:
      return const BlendShapesFacial(jawOpen: 0.2);
    case Visema.k:
      return const BlendShapesFacial(jawOpen: 0.25, cheekPuff: 0.1);
    case Visema.ch:
      return const BlendShapesFacial(jawOpen: 0.2, mouthSmile: 0.15);
    case Visema.s:
      return const BlendShapesFacial(jawOpen: 0.15, mouthSmile: 0.1);
    case Visema.r:
      return const BlendShapesFacial(jawOpen: 0.2);
    case Visema.a:
      return const BlendShapesFacial(jawOpen: 0.7, mouthSmile: 0.1);
    case Visema.e:
      return const BlendShapesFacial(jawOpen: 0.4, mouthSmile: 0.3);
    case Visema.i:
      return const BlendShapesFacial(jawOpen: 0.2, mouthSmile: 0.5);
    case Visema.o:
      return const BlendShapesFacial(jawOpen: 0.4, cheekPuff: 0.3);
    case Visema.u:
      return const BlendShapesFacial(jawOpen: 0.3, cheekPuff: 0.4);
    case Visema.oh:
      return const BlendShapesFacial(jawOpen: 0.5, cheekPuff: 0.2);
    case Visema.ou:
      return const BlendShapesFacial(jawOpen: 0.35, cheekPuff: 0.35);
    case Visema.n:
      return const BlendShapesFacial(jawOpen: 0.15);
  }
}

/// Interpola dois blend shapes (lerp) por fator t (0..1).
BlendShapesFacial interpolarBlendShapes(
  BlendShapesFacial a,
  BlendShapesFacial b,
  double t,
) {
  final f = t.clamp(0.0, 1.0);
  double lerp(double x, double y) => x + (y - x) * f;
  return BlendShapesFacial(
    jawOpen: lerp(a.jawOpen, b.jawOpen),
    mouthSmile: lerp(a.mouthSmile, b.mouthSmile),
    mouthFrown: lerp(a.mouthFrown, b.mouthFrown),
    browInnerUp: lerp(a.browInnerUp, b.browInnerUp),
    browOuterUp: lerp(a.browOuterUp, b.browOuterUp),
    eyeBlink: lerp(a.eyeBlink, b.eyeBlink),
    cheekPuff: lerp(a.cheekPuff, b.cheekPuff),
  );
}

/// Abertura da boca derivada de um visema (0..1).
double aberturaDeVisema(Visema v) {
  final bs = blendShapesDeVisema(v);
  return bs.jawOpen;
}

/// Sequência de blend shapes para um texto (um por caractere).
List<BlendShapesFacial> blendShapesDeTexto(String texto) {
  final visemas = visemasDeTexto(texto);
  return visemas.map(blendShapesDeVisema).toList();
}

/// Rig muscular a partir de blend shapes.
RigMuscular rigDeBlendShapes(BlendShapesFacial bs) {
  final pesos = <MusculoFacial, double>{
    MusculoFacial.mandibula: bs.jawOpen,
    MusculoFacial.labioSuperior: bs.mouthSmile * 0.5 + bs.mouthFrown * 0.3,
    MusculoFacial.labioInferior: bs.jawOpen * 0.6,
    MusculoFacial.cantoBoca: bs.mouthSmile,
    MusculoFacial.bochecha: bs.cheekPuff,
    MusculoFacial.sobrancelhaInterna: bs.browInnerUp,
    MusculoFacial.sobrancelhaExterna: bs.browOuterUp,
    MusculoFacial.palpebra: bs.eyeBlink,
  };
  return RigMuscular(pesos: pesos);
}

/// Blend shapes derivados da amplitude do microfone (0..1).
///
/// A boca abre conforme o volume da fala capturada; não identifica fonemas,
/// apenas anima a mandíbula e as bochechas de forma suave.
BlendShapesFacial blendShapesDeAmplitude(double amplitude) {
  final a = amplitude.clamp(0.0, 1.0);
  return BlendShapesFacial(
    jawOpen: a * 0.85,
    cheekPuff: a * 0.25,
    mouthSmile: a * 0.05,
  );
}

/// Suaviza a amplitude com passa-baixa (0..1).
double suavizarAmplitude(double anterior, double novo, double fator) {
  final f = fator.clamp(0.0, 1.0);
  return anterior + (novo - anterior) * f;
}

/// Detecta pedido de fala/visema no avatar.
bool pedidoDeVisemaAvatar(String texto) {
  final limpo = texto.trim().toLowerCase();
  return RegExp(r'\b(visema|fonema|boca|falar|avatar)\b').hasMatch(limpo);
}

// Aliases.
Visema visema(String f) => visemaDeFonema(f);
List<Visema> visemas(String t) => visemasDeTexto(t);
BlendShapesFacial blend(Visema v) => blendShapesDeVisema(v);
BlendShapesFacial interp(BlendShapesFacial a, BlendShapesFacial b, double t) =>
    interpolarBlendShapes(a, b, t);
RigMuscular rig(BlendShapesFacial bs) => rigDeBlendShapes(bs);
double abertura(Visema v) => aberturaDeVisema(v);
List<BlendShapesFacial> blends(String t) => blendShapesDeTexto(t);
bool pedido(String t) => pedidoDeVisemaAvatar(t);
BlendShapesFacial blendAmplitude(double a) => blendShapesDeAmplitude(a);
double suavizar(double ant, double novo, double f) =>
    suavizarAmplitude(ant, novo, f);