import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/persona.dart';
import '../core/sequencia_ativacao.dart';
import '../core/transicao_nucleo.dart';
import 'fala_jarvis.dart';
import 'persona_store.dart';

/// Cena de volta ao JARVIS: o núcleo do ULTRON vira o do JARVIS devagar.
///
/// A ordem e as durações vêm de [SequenciaRetorno] (núcleo puro). A cena é
/// pulável, respeita a redução de animações do sistema e só troca a persona ao
/// terminar. Quem abriu já pediu a volta: não há confirmação aqui.
class RetornoJarvisPage extends StatefulWidget {
  const RetornoJarvisPage({
    super.key,
    this.falar,
    this.reduzirAnimacoes,
    this.aoConcluir,
  });

  /// Injetável para teste; o padrão usa [FalaJarvis].
  final Future<void> Function(String texto, Persona persona)? falar;

  /// `null` = pergunta ao sistema (reduzir animações).
  final bool? reduzirAnimacoes;

  /// Injetável para teste; o padrão grava a persona no aparelho.
  final Future<bool> Function()? aoConcluir;

  @override
  State<RetornoJarvisPage> createState() => _RetornoJarvisPageState();
}

class _RetornoJarvisPageState extends State<RetornoJarvisPage>
    with SingleTickerProviderStateMixin {
  late final SequenciaRetorno _sequencia;
  late final AnimationController _morfose;
  Timer? _tique;
  Timer? _temporizador;
  Completer<void>? _espera;
  int _ms = 0;
  bool _saindo = false;
  bool _concluido = false;
  String _voz = '';

  @override
  void initState() {
    super.initState();
    final sistemaPedeMenosAnimacao = WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    _sequencia = SequenciaRetorno(
        reduzirAnimacoes: widget.reduzirAnimacoes ?? sistemaPedeMenosAnimacao);
    _morfose = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 6400));
    if (!_sequencia.reduzirAnimacoes) {
      _morfose.forward();
      _morfose.addListener(() {
        if (mounted) setState(() {});
      });
    } else {
      _morfose.value = 1;
    }
    unawaited(_rodar());
  }

  @override
  void dispose() {
    _tique?.cancel();
    _temporizador?.cancel();
    _morfose.dispose();
    super.dispose();
  }

  Future<void> _esperar(Duration duracao) {
    if (duracao <= Duration.zero) return Future<void>.value();
    final espera = Completer<void>();
    _espera = espera;
    _temporizador = Timer(duracao, () {
      if (!espera.isCompleted) espera.complete();
    });
    return espera.future;
  }

  void _cancelarEspera() {
    _temporizador?.cancel();
    _temporizador = null;
    final espera = _espera;
    _espera = null;
    if (espera != null && !espera.isCompleted) espera.complete();
  }

  Future<void> _rodar() async {
    final total = _sequencia.duracaoDe(EtapaRetorno.transformacao).inMilliseconds +
        _sequencia.duracaoDe(EtapaRetorno.restauracao).inMilliseconds;
    if (total > 0) {
      _tique = Timer.periodic(const Duration(milliseconds: 80), (t) {
        if (!mounted || _saindo) {
          t.cancel();
          return;
        }
        setState(() => _ms += 80);
        if (_ms >= total) t.cancel();
      });
    }
    await _esperar(_sequencia.duracaoDe(EtapaRetorno.transformacao));
    if (!mounted || _saindo) return;
    setState(() => _sequencia.avancar());

    await _esperar(_sequencia.duracaoDe(EtapaRetorno.restauracao));
    if (!mounted || _saindo) return;
    _tique?.cancel();
    setState(() => _sequencia.avancar());

    await _falar();
    if (!mounted || _saindo) return;
    setState(() => _sequencia.avancar());
    await _esperar(_sequencia.reduzirAnimacoes
        ? Duration.zero
        : _sequencia.duracaoDe(EtapaRetorno.fala));
    if (!mounted || _saindo) return;
    await _concluir();
  }

  Future<void> _falar() async {
    try {
      await (widget.falar?.call(textoDesativacaoUltron, Persona.jarvis) ??
          FalaJarvis().falar(textoDesativacaoUltron, persona: Persona.jarvis));
      if (mounted) setState(() => _voz = textoDesativacaoUltron);
    } catch (_) {
      // A voz não é obrigatória para a volta valer.
    }
  }

  Future<void> _pular() async {
    if (_saindo) return;
    _saindo = true;
    _tique?.cancel();
    _cancelarEspera();
    setState(() {
      _morfose.value = 1;
      _sequencia.pular();
    });
    await _falar();
    if (!mounted) return;
    await _concluir();
  }

  Future<void> _concluir() async {
    if (_concluido) return;
    _concluido = true;
    bool ok;
    try {
      ok = await (widget.aoConcluir?.call() ??
          PersonaAtual.definir(Persona.jarvis));
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    Navigator.of(context).pop(ok);
  }

  @override
  Widget build(BuildContext context) {
    final reduzir = _sequencia.reduzirAnimacoes;
    final progresso = _morfose.value.clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Stack(children: [
        Positioned.fill(
          child: CustomPaint(
            key: const ValueKey('retorno-morfose'),
            painter: _MorfosePainter(
              progresso: reduzir ? 1 : progresso,
              reduzir: reduzir,
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 90, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final linha in linhasTerminalRetorno
                      .take(_sequencia.linhasVisiveis(_ms)))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Text(
                        linha,
                        key: ValueKey('retorno-terminal-${linha.hashCode}'),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                          height: 1.35,
                          color: Color(0xFF8FD3E8),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: AnimatedOpacity(
                opacity: _sequencia.naFala ? 1 : 0,
                duration: reduzir ? Duration.zero : const Duration(seconds: 1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    textoDesativacaoUltron,
                    key: const ValueKey('retorno-texto'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1,
                      color: Color(0xFF8FD3E8),
                      shadows: [Shadow(color: Color(0xAA0A6FA0), blurRadius: 22)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_voz.isNotEmpty)
          Positioned(
            left: 20,
            right: 20,
            bottom: 30,
            child: Text(
              'Voz do JARVIS: $_voz',
              key: const ValueKey('retorno-voz'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF8AA6B8)),
            ),
          ),
        Positioned(
          top: 10,
          right: 12,
          child: SafeArea(
            child: TextButton(
              key: const ValueKey('retorno-pular'),
              onPressed: _pular,
              child: const Text('Pular',
                  style: TextStyle(color: Color(0xFF8FB8CC))),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Desenha o núcleo do ULTRON (casca vermelha e angular) se desfazendo
/// devagar enquanto a esfera azul do JARVIS se recompõe.
class _MorfosePainter extends CustomPainter {
  _MorfosePainter({required this.progresso, required this.reduzir});

  final double progresso;
  final bool reduzir;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF000000));
    final centro = Offset(size.width / 2, size.height / 2);
    final raio = size.shortestSide * 0.30;
    final giro = reduzir ? 0.0 : progresso * math.pi * 1.5;

    // Véu vermelho que se apaga.
    final vermelho = (1 - progresso).clamp(0.0, 1.0);
    if (vermelho > 0) {
      canvas.drawCircle(
        centro,
        raio * 2.2,
        Paint()
          ..shader = RadialGradient(colors: [
            Color.fromRGBO(255, 42, 26, 0.22 * vermelho),
            const Color(0x00000000),
          ]).createShader(Rect.fromCircle(center: centro, radius: raio * 2.2)),
      );
    }

    // Casca do ULTRON: oito pontas (dois tetraedros) girando e sumindo.
    final paintUltron = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Color.fromRGBO(255, 59, 48, 0.9 * vermelho);
    if (vermelho > 0) {
      final pontos = <Offset>[];
      for (var i = 0; i < 8; i++) {
        final angulo = giro + i * math.pi / 4;
        final comprimento = raio * (0.9 + 0.15 * (i.isEven ? 1 : -1));
        pontos.add(centro +
            Offset(math.cos(angulo), math.sin(angulo)) * comprimento);
      }
      for (var i = 0; i < 8; i++) {
        for (var j = i + 1; j < 8; j++) {
          if ((i + j) % 2 == 0) {
            canvas.drawLine(pontos[i], pontos[j], paintUltron);
          }
        }
      }
    }

    // Esfera do JARVIS: aparece aos poucos, com meridianos e paralelos.
    final azul = progresso.clamp(0.0, 1.0);
    if (azul > 0) {
      final paintJarvis = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Color.fromRGBO(0, 212, 255, 0.25 + 0.75 * azul);
      final r = raio * (0.65 + 0.35 * azul);
      canvas.drawCircle(centro, r, paintJarvis);
      for (var i = 1; i < 4; i++) {
        final fator = math.cos(i * math.pi / 8);
        canvas.drawOval(
          Rect.fromCenter(
              center: centro, width: r * 2 * fator.abs(), height: r * 2),
          paintJarvis..color = Color.fromRGBO(0, 212, 255, 0.5 * azul),
        );
        canvas.drawOval(
          Rect.fromCenter(
              center: centro, width: r * 2, height: r * 2 * fator.abs()),
          paintJarvis..color = Color.fromRGBO(0, 212, 255, 0.35 * azul),
        );
      }
      // Núcleo claro que cresce junto com a esfera.
      canvas.drawCircle(
        centro,
        r * 0.18,
        Paint()
          ..color = Color.fromRGBO(143, 211, 232, 0.7 * azul)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }

    // Partículas: vermelhas saem, azuis entram.
    final aleatorio = math.Random(7);
    for (var i = 0; i < 28; i++) {
      final angulo = aleatorio.nextDouble() * math.pi * 2 + giro * 0.4;
      final distancia = raio * (0.9 + aleatorio.nextDouble() * 0.9);
      final p = centro + Offset(math.cos(angulo), math.sin(angulo)) * distancia;
      final cor = i.isEven
          ? Color.fromRGBO(255, 59, 48, 0.5 * vermelho)
          : Color.fromRGBO(0, 212, 255, 0.55 * azul);
      canvas.drawCircle(p, 1.4, Paint()..color = cor);
    }
  }

  @override
  bool shouldRepaint(_MorfosePainter oldDelegate) =>
      oldDelegate.progresso != progresso || oldDelegate.reduzir != reduzir;
}
