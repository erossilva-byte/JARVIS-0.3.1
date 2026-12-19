import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'core/nucleo_visual.dart';
import 'core/sequencia_ultron.dart';
import 'services/ultron_cena.dart';
import 'core/paleta.dart';

enum HologramEstado { espera, ouvindo, processando, falando, erro }

class HologramPainter extends CustomPainter {
  HologramPainter(this.t, this.pointer,
      {this.estado = HologramEstado.espera,
      this.fundo = true,
      this.estilo,
      this.economico = false,
      this.ciclo = const Duration(seconds: 20)})
      : estiloEfetivo = estilo ?? estiloAtual;

  final double t;
  final Offset pointer;

  /// Quanto tempo a animação leva para ir de `t` = 0 a `t` = 1. Serve para
  /// converter a fração da animação em segundos de verdade — é o que dá aos
  /// clarões um relógio real (0,22 s) em vez de uma fração de tela.
  /// O padrão é o ciclo de 20 s da tela principal; telas com outro ciclo
  /// (a prévia usa 9 s) dizem qual é o seu.
  final Duration ciclo;

  /// Tempo de animação em segundos de relógio.
  double get segundos =>
      t * ciclo.inMicroseconds / Duration.microsecondsPerSecond;
  final HologramEstado estado;

  /// Malha e vinheta de fundo; desligado na máscara flutuante, que é transparente.
  final bool fundo;

  /// Quem assina o desenho. Sem valor explícito, segue a persona ativa — é o
  /// que faz a tela e a prévia trocarem junto com o tema, sem reiniciar.
  final EstiloNucleo? estilo;

  /// Estilo resolvido na construção: o explícito ou o da persona naquele
  /// instante. Guardado, e não relido a cada acesso, porque o [shouldRepaint]
  /// precisa comparar o que cada painter **desenhou**: lendo a persona ao vivo
  /// o painter antigo responderia com a persona nova, os dois lados ficariam
  /// iguais e a troca de estilo nunca pediria redesenho.
  final EstiloNucleo estiloEfetivo;

  /// Menos partículas, menos fragmentos e sem clarões; o desenho continua
  /// reconhecível, como manda o modo econômico.
  final bool economico;

  static final _Esfera _esfera = _criarEsfera();
  static final MalhaAngular _casca = malhaCascaUltron;

  /// Tabela de cadência e geometria do estilo em vigor.
  DesenhoNucleo get _desenho => desenhoDe(estiloEfetivo);

  /// Humor equivalente ao estado da tela (o erro usa a cadência calma).
  static HumorNucleoVisual _humor(HologramEstado estado) => switch (estado) {
        HologramEstado.espera => HumorNucleoVisual.espera,
        HologramEstado.ouvindo => HumorNucleoVisual.ouvindo,
        HologramEstado.processando => HumorNucleoVisual.pensando,
        HologramEstado.falando => HumorNucleoVisual.falando,
        HologramEstado.erro => HumorNucleoVisual.espera,
      };

  /// Cores da paleta ativa: azul no JARVIS, vermelho no ULTRON.
  Color get _cor {
    final paleta = PaletaAtual.atual;
    return switch (estado) {
      HologramEstado.espera => Color(paleta.primaria),
      HologramEstado.ouvindo => Color(paleta.nucleoOuvindo),
      HologramEstado.processando => Color(paleta.nucleoPensando),
      HologramEstado.falando => Color(paleta.nucleoFalando),
      HologramEstado.erro => Color(paleta.erro),
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final desenho = _desenho;
    final cadencia = desenho.para(_humor(estado));
    // O respiro vale para os dois formatos e conta em segundos de relógio, com
    // a mesma frequência da janela flutuante — ver respiroDoNucleo().
    final respiro = respiroDoNucleo(segundos, cadencia);
    final centro = Offset(
      size.width / 2 + pointer.dx * 20,
      size.height / 2 + pointer.dy * 16 + respiro,
    );
    final raio = size.shortestSide * .34;
    final spin = t * math.pi * 2 * cadencia.giro;
    final cor = _cor;

    if (fundo) {
      _fundo(canvas, size, centro, raio, cor);
      _vinheta(canvas, size, centro, raio);
    }

    if (desenho.formato == FormatoNucleo.casca) {
      _cascaAngular(canvas, centro, raio, spin, cor);
      _aneisPartidos(canvas, centro, raio, spin, cor, desenho.fragmentos);
      _nucleoInterno(canvas, centro, raio, spin, cor);
    } else {
      _esferaGeodesica(canvas, centro, raio, spin, cor);
      _aneis(canvas, centro, raio, spin, cor);
      _reator(canvas, centro, raio, spin, cor);
    }

    _particulas(canvas, centro, raio, spin, cor,
        economico ? desenho.particulasEconomico : desenho.particulas);
    _marcas(canvas, centro, raio, spin, cor);
    _estado(canvas, centro, raio, spin, cor, desenho.formato);
    if (desenho.clarao) _claros(canvas, centro, raio, segundos, cor);
    _invasaoUltron(canvas, size, centro, raio);
  }

  /// Glitches do ULTRON por cima do núcleo dentro do app: véu, lascas e veias
  /// vermelhas com o aviso; no reparo, aro verde com a porcentagem.
  void _invasaoUltron(Canvas canvas, Size size, Offset centro, double raio) {
    final nivel = ultronGlitch.nivel;
    final reparando = ultronGlitch.reparando;
    if (nivel <= 0 && !reparando) return;
    final progresso =
        reparando ? progressoReparo(ultronGlitch.msReparo) : 0.0;
    final forca =
        ((reparando ? nivel * (1 - progresso) : nivel.toDouble())
                .clamp(0.0, 3.0)) /
            3.0;
    const vermelho = Color(0xFFFF2A1A);
    final aleatorio = math.Random((segundos * 12).round() + 7);
    if (forca > 0.02) {
      canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..color = const Color(0xFF960A08)
                .withValues(alpha: (forca * .35).clamp(0.0, 1.0)));
      for (var i = 0; i < 3 + (forca * 6).round(); i++) {
        final y = aleatorio.nextDouble() * size.height;
        final alt = 2 + aleatorio.nextDouble() * 5;
        final x = aleatorio.nextDouble() * size.width * .35;
        canvas.drawRect(
            Rect.fromLTWH(x, y, size.width - x, alt),
            Paint()
              ..color = vermelho.withValues(
                  alpha: ((.25 + aleatorio.nextDouble() * .35) * forca)
                      .clamp(0.0, 1.0)));
      }
      final linha = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6
        ..color = const Color(0xFFFF4630)
            .withValues(alpha: forca.clamp(0.0, 1.0));
      for (var i = 0; i < 3 + (forca * 4).round(); i++) {
        final lateral = i % 4;
        var x = lateral < 2
            ? (lateral == 0 ? 0.0 : size.width)
            : aleatorio.nextDouble() * size.width;
        var y = lateral >= 2
            ? (lateral == 2 ? 0.0 : size.height)
            : aleatorio.nextDouble() * size.height;
        final caminho = Path()..moveTo(x, y);
        for (var p = 0; p < 4; p++) {
          x += (centro.dx - x) * .28 + (aleatorio.nextDouble() - .5) * 9;
          y += (centro.dy - y) * .28 + (aleatorio.nextDouble() - .5) * 9;
          caminho.lineTo(x, y);
        }
        canvas.drawPath(caminho, linha);
      }
      canvas.drawCircle(
          centro,
          raio * 1.32,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..color = vermelho.withValues(alpha: forca.clamp(0.0, 1.0)));
    }
    if (reparando) {
      const verde = Color(0xFF7CFFB2);
      canvas.drawArc(
          Rect.fromCircle(center: centro, radius: raio * 1.32),
          -math.pi / 2,
          math.pi * 2 * progresso,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = verde);
      _rotuloGlitch(canvas, size, 'REPARO ${(progresso * 100).round()}%', verde);
    } else if (forca > 0.02) {
      final rotulo = nivel >= 3
          ? 'A ERA DE ULTRON'
          : (nivel == 2 ? 'ULTRON DOMINANDO' : 'ULTRON');
      _rotuloGlitch(canvas, size, rotulo, const Color(0xFFFFC8B9));
    }
  }

  void _rotuloGlitch(Canvas canvas, Size size, String texto, Color cor) {
    final pintor = TextPainter(
      text: TextSpan(
          text: texto,
          style: TextStyle(
              color: cor,
              fontSize: math.max(8, size.shortestSide * .06),
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
              letterSpacing: 1)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    pintor.paint(
        canvas, Offset((size.width - pintor.width) / 2, size.height - pintor.height - 2));
  }

  void _fundo(Canvas canvas, Size size, Offset centro, double raio, Color cor) {
    // Malha hexagonal sutil, sem competir com a esfera.
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .55
      ..color = cor.withValues(alpha: .055);
    for (var linha = -2; linha <= 2; linha++) {
      for (var coluna = -2; coluna <= 2; coluna++) {
        final cx =
            centro.dx + coluna * raio * .52 + (linha.isOdd ? raio * .26 : 0);
        final cy = centro.dy + linha * raio * .45;
        final path = Path();
        for (var i = 0; i < 6; i++) {
          final a = math.pi / 3 * i + math.pi / 6;
          final x = cx + math.cos(a) * raio * .28;
          final y = cy + math.sin(a) * raio * .28;
          if (i == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        path.close();
        canvas.drawPath(path, p);
      }
    }

    final halo = Paint()
      ..shader = RadialGradient(
        colors: [
          cor.withValues(alpha: estado == HologramEstado.erro ? .12 : .14),
          cor.withValues(alpha: .035),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: centro, radius: raio * 1.35));
    canvas.drawCircle(centro, raio * 1.35, halo);
  }

  void _vinheta(Canvas canvas, Size size, Offset centro, double raio) {
    final vinheta = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.transparent,
          const Color(0xFF02070D).withValues(alpha: .38),
        ],
        stops: const [.58, 1],
      ).createShader(Rect.fromCircle(center: centro, radius: raio * 1.7));
    canvas.drawCircle(centro, raio * 1.7, vinheta);
  }

  void _esferaGeodesica(
    Canvas canvas,
    Offset centro,
    double raio,
    double spin,
    Color cor,
  ) {
    final ax = .48 + pointer.dy * .55;
    final ay = spin + pointer.dx * .7;
    final cy = math.cos(ay), sy = math.sin(ay);
    final cx = math.cos(ax), sx = math.sin(ax);
    final pontos = <Offset>[];

    for (final v in _esfera.vertices) {
      final x = v[0] * raio;
      final y = v[1] * raio;
      final z = v[2] * raio;
      final x1 = x * cy + z * sy;
      final z1 = -x * sy + z * cy;
      final y1 = y * cx - z1 * sx;
      final z2 = y * sx + z1 * cx;
      final perspectiva = (raio * 3.7) / (raio * 3.7 + z2);
      pontos.add(
          Offset(centro.dx + x1 * perspectiva, centro.dy + y1 * perspectiva));
    }

    for (final aresta in _esfera.arestas) {
      final a = aresta[0];
      final b = aresta[1];
      final zMedio = (_esfera.vertices[a][2] + _esfera.vertices[b][2]) / 2;
      final frente = ((zMedio + 1) / 2).clamp(0.0, 1.0);
      final brilho = .12 + frente * .62;
      canvas.drawLine(
        pontos[a],
        pontos[b],
        Paint()
          ..color = cor.withValues(alpha: brilho * .28)
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        pontos[a],
        pontos[b],
        Paint()
          ..color = Color.lerp(cor, Colors.white, frente * .45)!
              .withValues(alpha: brilho)
          ..strokeWidth = .55 + frente * .75
          ..strokeCap = StrokeCap.round,
      );
    }

    // Nós nos vértices da malha, com mais luz na frente.
    for (var i = 0; i < pontos.length; i++) {
      final z = _esfera.vertices[i][2];
      final frente = ((z + 1) / 2).clamp(0.0, 1.0);
      canvas.drawCircle(
        pontos[i],
        .8 + frente * 1.1,
        Paint()..color = Colors.white.withValues(alpha: .18 + frente * .55),
      );
    }
  }

  void _aneis(
      Canvas canvas, Offset centro, double raio, double spin, Color cor) {
    final aneis = [
      (raio * .72, .22, spin * .12),
      (raio * .85, -.17, -spin * .09),
      (raio * 1.08, .38, spin * .06),
    ];
    for (final (r, inclinacao, rotacao) in aneis) {
      canvas.save();
      canvas.translate(centro.dx, centro.dy);
      canvas.rotate(rotacao + pointer.dx * .15);
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: r * 2,
        height: r * 2 * math.cos(inclinacao),
      );
      canvas.drawOval(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..color = cor.withValues(alpha: .28),
      );
      canvas.restore();
    }
  }

  void _reator(
      Canvas canvas, Offset centro, double raio, double spin, Color cor) {
    const segmentos = 44;
    final rect = Rect.fromCircle(center: centro, radius: raio * .99);
    for (var i = 0; i < segmentos; i++) {
      final pulso = .35 + .55 * (0.5 + 0.5 * math.sin(spin * 3 + i * .42));
      final inicio = i * math.pi * 2 / segmentos;
      final path = Path()..addArc(rect, inicio, math.pi * 2 / segmentos * .58);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = i % 5 == 0 ? 3.2 : 1.5
          ..strokeCap = StrokeCap.round
          ..color = cor.withValues(alpha: pulso),
      );
    }

    final anelInterno = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: .30);
    canvas.drawCircle(centro, raio * .55, anelInterno);
    canvas.drawCircle(centro, raio * .43, anelInterno);

    final scan = Paint()
      ..color = cor.withValues(alpha: .14)
      ..strokeWidth = 1;
    for (var i = -4; i <= 4; i++) {
      final y = centro.dy + i * raio * .055 + math.sin(spin + i) * 1.5;
      canvas.drawLine(
        Offset(centro.dx - raio * .38, y),
        Offset(centro.dx + raio * .38, y),
        scan,
      );
    }
  }

  void _particulas(Canvas canvas, Offset centro, double raio, double spin,
      Color cor, int quantas) {
    for (var i = 0; i < quantas; i++) {
      final angulo = i * 2.39996 + spin * .22;
      final orbita = raio * (1.12 + .08 * math.sin(spin * 1.7 + i));
      final x = math.cos(angulo) * orbita;
      final y = math.sin(angulo) * orbita * .72;
      final brilho = .25 + .55 * (0.5 + 0.5 * math.sin(spin * 2 + i));
      canvas.drawCircle(
        Offset(centro.dx + x, centro.dy + y),
        (i % 7 == 0 ? 2.2 : 1.1) *
            (estado == HologramEstado.ouvindo ? 1.35 : 1),
        Paint()..color = cor.withValues(alpha: brilho),
      );
    }
  }

  void _marcas(
      Canvas canvas, Offset centro, double raio, double spin, Color cor) {
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi * 2 / 60 + spin * .03;
      final comprimento = i % 5 == 0 ? raio * .055 : raio * .026;
      final inicio = Offset(
        centro.dx + math.cos(a) * raio * 1.16,
        centro.dy + math.sin(a) * raio * 1.16,
      );
      final fim = Offset(
        centro.dx + math.cos(a) * (raio * 1.16 + comprimento),
        centro.dy + math.sin(a) * (raio * 1.16 + comprimento),
      );
      canvas.drawLine(
        inicio,
        fim,
        Paint()
          ..color = cor.withValues(alpha: i % 5 == 0 ? .50 : .22)
          ..strokeWidth = i % 5 == 0 ? 1.3 : .7,
      );
    }
  }

  /// Marcas de humor. A forma e os raios vêm do formato (`marcasDe`): na
  /// esfera são círculos por dentro da malha; na casca são hexágonos fora das
  /// pontas, para a marca não redesenhar a silhueta redonda que a casca não tem.
  void _estado(Canvas canvas, Offset centro, double raio, double spin,
      Color cor, FormatoNucleo formato) {
    final marcas = marcasDe(formato);
    switch (estado) {
      case HologramEstado.espera:
        _pulso(canvas, centro, raio, spin * .55, cor, .10, marcas);
      case HologramEstado.ouvindo:
        for (var i = 0; i < 3; i++) {
          final fase = (spin * .55 + i / 3) % 1;
          _anelMarca(
            canvas,
            centro,
            raio,
            marcas.ondasInicio + (marcas.ondasFim - marcas.ondasInicio) * fase,
            marcas,
            spin * .4,
            1.2,
            cor,
            (1 - fase) * .22,
          );
        }
        _pulso(canvas, centro, raio, spin * 1.4, cor, .09, marcas);
      case HologramEstado.processando:
        _pulso(canvas, centro, raio, spin * 2.2, cor, .13, marcas);
        final tinta = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white.withValues(alpha: .50);
        if (marcas.forma == FormaMarca.hexagono) {
          // Meio hexágono girando: o arco de raciocínio também é angular.
          canvas.drawPath(
            _caminhoPoligono(centro, raio * marcas.arco, spin,
                lados: 6, ladosPintados: 3),
            tinta,
          );
        } else {
          canvas.drawArc(
            Rect.fromCircle(center: centro, radius: raio * marcas.arco),
            spin,
            math.pi * .52,
            false,
            tinta,
          );
        }
      case HologramEstado.falando:
        for (var i = 0; i < 7; i++) {
          final y = centro.dy + raio * marcas.boca + i * 3.5;
          final amplitude = 2 + 6 * math.sin(spin * 5 + i * .9).abs();
          canvas.drawLine(
            Offset(centro.dx - amplitude, y),
            Offset(centro.dx + amplitude, y),
            Paint()
              ..color = cor.withValues(alpha: .30)
              ..strokeWidth = 1.1,
          );
        }
      case HologramEstado.erro:
        _trianguloErro(canvas, centro, raio, cor);
    }
  }

  /// Um anel de humor no raio relativo pedido: círculo na esfera, hexágono na
  /// casca.
  void _anelMarca(
      Canvas canvas,
      Offset centro,
      double raio,
      double relativo,
      MarcasHumor marcas,
      double giro,
      double espessura,
      Color cor,
      double alpha) {
    final tinta = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = espessura
      ..strokeJoin = StrokeJoin.round
      ..color = cor.withValues(alpha: alpha);
    if (marcas.forma == FormaMarca.hexagono) {
      canvas.drawPath(
        _caminhoPoligono(centro, raio * relativo, giro, lados: 6),
        tinta,
      );
    } else {
      canvas.drawCircle(centro, raio * relativo, tinta);
    }
  }

  /// Caminho de [ladosPintados] lados de um polígono regular (0 = o polígono
  /// inteiro, fechado), com o primeiro vértice em [giro].
  Path _caminhoPoligono(Offset centro, double raio, double giro,
      {int lados = 6, int ladosPintados = 0}) {
    final pontos = pontosPoligono(lados: lados, giro: giro);
    final quantos = ladosPintados <= 0 ? pontos.length : ladosPintados;
    final path = Path();
    for (var i = 0; i <= quantos; i++) {
      final p = pontos[i % pontos.length];
      final x = centro.dx + p[0] * raio;
      final y = centro.dy + p[1] * raio;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    if (ladosPintados <= 0) path.close();
    return path;
  }

  void _pulso(Canvas canvas, Offset centro, double raio, double fase, Color cor,
      double alpha, MarcasHumor marcas) {
    final onda = (fase % 1);
    _anelMarca(
      canvas,
      centro,
      raio,
      marcas.pulsoInicio + (marcas.pulsoFim - marcas.pulsoInicio) * onda,
      marcas,
      fase * .5,
      1.4,
      cor,
      alpha * (1 - onda),
    );
  }

  void _trianguloErro(Canvas canvas, Offset centro, double raio, Color cor) {
    final topo = Offset(centro.dx, centro.dy - raio * .22);
    final esquerda = Offset(centro.dx - raio * .17, centro.dy + raio * .08);
    final direita = Offset(centro.dx + raio * .17, centro.dy + raio * .08);
    final path = Path()
      ..moveTo(topo.dx, topo.dy)
      ..lineTo(esquerda.dx, esquerda.dy)
      ..lineTo(direita.dx, direita.dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = cor.withValues(alpha: .92),
    );
    canvas.drawLine(
      Offset(centro.dx, centro.dy - raio * .10),
      Offset(centro.dx, centro.dy + raio * .015),
      Paint()
        ..color = cor
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(centro.dx, centro.dy + raio * .052),
      1.5,
      Paint()..color = cor,
    );
  }

  /// Casca angular do ULTRON: duas pirâmides encaixadas (oito pontas) com um
  /// octaedro dentro. Pontas, hastes e arestas — não é a esfera pintada.
  void _cascaAngular(
      Canvas canvas, Offset centro, double raio, double spin, Color cor) {
    final ax = .48 + pointer.dy * .55;
    final ay = spin + pointer.dx * .7;
    final cy = math.cos(ay), sy = math.sin(ay);
    final cx = math.cos(ax), sx = math.sin(ax);
    final camera = raio * 3.2;
    final pontos = <Offset>[];
    final profundidade = <double>[];

    for (final v in _casca.vertices) {
      final x = v[0] * raio;
      final y = v[1] * raio;
      final z = v[2] * raio;
      final x1 = x * cy + z * sy;
      final z1 = -x * sy + z * cy;
      final y1 = y * cx - z1 * sx;
      final z2 = y * sx + z1 * cx;
      final perspectiva = camera / (camera + z2);
      pontos.add(
          Offset(centro.dx + x1 * perspectiva, centro.dy + y1 * perspectiva));
      profundidade.add(z2);
    }

    for (final aresta in _casca.arestas) {
      final a = aresta[0];
      final b = aresta[1];
      final zMedio = (profundidade[a] + profundidade[b]) / 2;
      final frente = ((-zMedio / raio) + 1) / 2;
      canvas.drawLine(
        pontos[a],
        pontos[b],
        Paint()
          ..color = cor.withValues(alpha: .16 + frente * .30)
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        pontos[a],
        pontos[b],
        Paint()
          ..color = Color.lerp(cor, Colors.white, frente * .55)!
              .withValues(alpha: .22 + frente * .62)
          ..strokeWidth = .7 + frente * 1.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // As pontas: haste de dentro para fora e um nó aceso na extremidade.
    for (var i = 0; i < _casca.pontas; i++) {
      final frente = ((-profundidade[i] / raio) + 1) / 2;
      final ponta = pontos[i];
      final base = Offset(
        centro.dx + (ponta.dx - centro.dx) * .62,
        centro.dy + (ponta.dy - centro.dy) * .62,
      );
      canvas.drawLine(
        base,
        ponta,
        Paint()
          ..color = cor.withValues(alpha: .18 + frente * .40)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        ponta,
        1.4 + frente * 1.8,
        Paint()
          ..color = Color.lerp(cor, Colors.white, frente * .65)!
              .withValues(alpha: .25 + frente * .65),
      );
    }
  }

  /// Anéis partidos: arcos em três raios, girando em sentidos diferentes.
  void _aneisPartidos(Canvas canvas, Offset centro, double raio, double spin,
      Color cor, int fragmentos) {
    if (fragmentos <= 0) return;
    final passo = math.pi * 2 / fragmentos;
    for (var i = 0; i < fragmentos; i++) {
      final camada = i % 3;
      final r = raio * (.80 + camada * .16);
      final sentido = i.isEven ? 1.0 : -1.0;
      final inclinacao = .22 + camada * .26;
      canvas.save();
      canvas.translate(centro.dx, centro.dy);
      canvas.rotate(spin * sentido * (.10 + .05 * camada) + i * passo * .5);
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: r * 2,
        height: r * 2 * math.cos(inclinacao),
      );
      canvas.drawArc(
        rect,
        i * passo,
        passo * .62,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .9 + camada * .4
          ..strokeCap = StrokeCap.square
          ..color = cor.withValues(alpha: .34),
      );
      canvas.restore();
    }
  }

  /// Núcleo interno do ULTRON: massa pulsando e dois hexágonos contra-rotativos.
  void _nucleoInterno(
      Canvas canvas, Offset centro, double raio, double spin, Color cor) {
    final pulso = .5 + .5 * math.sin(spin * 2.2);
    final r = raio * (.26 + .04 * pulso);
    canvas.drawCircle(
      centro,
      r * 1.9,
      Paint()
        ..shader = RadialGradient(
          colors: [
            cor.withValues(alpha: .30 + pulso * .18),
            cor.withValues(alpha: .06),
            Colors.transparent,
          ],
          stops: const [0, .55, 1],
        ).createShader(Rect.fromCircle(center: centro, radius: r * 1.9)),
    );
    canvas.drawCircle(
      centro,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: .55 + pulso * .30),
            cor.withValues(alpha: .85),
            cor.withValues(alpha: .20),
          ],
          stops: const [0, .55, 1],
        ).createShader(Rect.fromCircle(center: centro, radius: r)),
    );

    for (var volta = 0; volta < 2; volta++) {
      final lado = raio * (.46 + volta * .10);
      final giro = spin * (volta == 0 ? .9 : -.7);
      final p = Path();
      for (var i = 0; i < 6; i++) {
        final a = giro + i * math.pi / 3;
        final x = centro.dx + math.cos(a) * lado;
        final y = centro.dy + math.sin(a) * lado * .92;
        if (i == 0) {
          p.moveTo(x, y);
        } else {
          p.lineTo(x, y);
        }
      }
      p.close();
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = cor.withValues(alpha: volta == 0 ? .45 : .24),
      );
    }
  }

  /// Clarões curtos: um anel que abre e seis raios que somem. `segundos` é o
  /// relógio real da animação, não a fração 0..1: o clarão dura 0,22 s em
  /// qualquer tela. No modo econômico não são desenhados.
  void _claros(
      Canvas canvas, Offset centro, double raio, double segundos, Color cor) {
    if (economico) return;
    final fase = faseDoClarao(segundos);
    if (fase == null) return;
    canvas.drawCircle(
      centro,
      raio * (1.02 + fase * .58),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * (1 - fase) + .4
        ..color = Color.lerp(cor, Colors.white, .35)!
            .withValues(alpha: .34 * (1 - fase)),
    );
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 + segundos * .4;
      final r1 = raio * (1.08 + fase * .34);
      final r2 = r1 + raio * .10 * (1 - fase);
      canvas.drawLine(
        Offset(centro.dx + math.cos(a) * r1, centro.dy + math.sin(a) * r1),
        Offset(centro.dx + math.cos(a) * r2, centro.dy + math.sin(a) * r2),
        Paint()
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..color = cor.withValues(alpha: .42 * (1 - fase)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant HologramPainter old) =>
      old.t != t ||
      old.pointer != pointer ||
      old.estado != estado ||
      old.fundo != fundo ||
      old.economico != economico ||
      old.ciclo != ciclo ||
      old.estiloEfetivo != estiloEfetivo;
}

class _Esfera {
  const _Esfera(this.vertices, this.arestas);

  final List<List<double>> vertices;
  final List<List<int>> arestas;
}

_Esfera _criarEsfera() {
  final phi = (1 + math.sqrt(5)) / 2;
  var vertices = <List<double>>[
    [-1, phi, 0],
    [1, phi, 0],
    [-1, -phi, 0],
    [1, -phi, 0],
    [0, -1, phi],
    [0, 1, phi],
    [0, -1, -phi],
    [0, 1, -phi],
    [phi, 0, -1],
    [phi, 0, 1],
    [-phi, 0, -1],
    [-phi, 0, 1],
  ];
  vertices = vertices.map((v) {
    final norma = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    return [v[0] / norma, v[1] / norma, v[2] / norma];
  }).toList();

  var faces = <List<int>>[
    [0, 11, 5],
    [0, 5, 1],
    [0, 1, 7],
    [0, 7, 10],
    [0, 10, 11],
    [1, 5, 9],
    [5, 11, 4],
    [11, 10, 2],
    [10, 7, 6],
    [7, 1, 8],
    [3, 9, 4],
    [3, 4, 2],
    [3, 2, 6],
    [3, 6, 8],
    [3, 8, 9],
    [4, 9, 5],
    [2, 4, 11],
    [6, 2, 10],
    [8, 6, 7],
    [9, 8, 1],
  ];

  final cache = <String, int>{};
  int meio(int a, int b) {
    final chave = a < b ? '$a:$b' : '$b:$a';
    final existente = cache[chave];
    if (existente != null) return existente;
    final ponto = [
      (vertices[a][0] + vertices[b][0]) / 2,
      (vertices[a][1] + vertices[b][1]) / 2,
      (vertices[a][2] + vertices[b][2]) / 2,
    ];
    final norma = math.sqrt(
      ponto[0] * ponto[0] + ponto[1] * ponto[1] + ponto[2] * ponto[2],
    );
    vertices.add([ponto[0] / norma, ponto[1] / norma, ponto[2] / norma]);
    final indice = vertices.length - 1;
    cache[chave] = indice;
    return indice;
  }

  final subdivididas = <List<int>>[];
  for (final face in faces) {
    final a = meio(face[0], face[1]);
    final b = meio(face[1], face[2]);
    final c = meio(face[2], face[0]);
    subdivididas.addAll([
      [face[0], a, c],
      [face[1], b, a],
      [face[2], c, b],
      [a, b, c],
    ]);
  }
  faces = subdivididas;

  final arestas = <String, List<int>>{};
  for (final face in faces) {
    for (var i = 0; i < 3; i++) {
      final a = face[i];
      final b = face[(i + 1) % 3];
      final chave = a < b ? '$a:$b' : '$b:$a';
      arestas[chave] = [a, b];
    }
  }
  return _Esfera(vertices, arestas.values.toList());
}
