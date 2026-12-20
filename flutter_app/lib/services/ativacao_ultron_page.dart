import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/persona.dart';
import '../core/sequencia_ativacao.dart';
import '../core/transicao_nucleo.dart';
import 'ativacao_ultron_service.dart';
import 'persona_store.dart';

/// Cena de ativação do ULTRON: terminal, fumaça, a frase e a fala.
///
/// A ordem e as durações vêm de [SequenciaAtivacao] (núcleo puro). A cena é
/// pulável, respeita a redução de animações do sistema e nunca bloqueia a
/// navegação: o botão de pular conclui na hora. Só roda por escolha explícita —
/// quem abre esta tela já passou pela confirmação da troca.
class AtivacaoUltronPage extends StatefulWidget {
  const AtivacaoUltronPage({
    super.key,
    this.servico,
    this.reduzirAnimacoes,
    this.aoConcluir,
  });

  /// Injetável para teste; o padrão usa o pacote offline, a voz externa e a
  /// voz local do aparelho.
  final AtivacaoUltronService? servico;

  /// `null` = pergunta ao sistema (reduzir animações).
  final bool? reduzirAnimacoes;

  /// Injetável para teste; o padrão grava a persona no aparelho.
  final Future<bool> Function()? aoConcluir;

  @override
  State<AtivacaoUltronPage> createState() => _AtivacaoUltronPageState();
}

class _AtivacaoUltronPageState extends State<AtivacaoUltronPage>
    with SingleTickerProviderStateMixin {
  late final SequenciaAtivacao _sequencia;
  late final AtivacaoUltronService _servico;
  late final AnimationController _fumaca;
  Timer? _tique;
  Timer? _temporizador;
  Completer<void>? _espera;
  int _ms = 0;
  bool _saindo = false;
  bool _concluido = false;
  ResultadoAtivacao? _resultado;

  @override
  void initState() {
    super.initState();
    final sistemaPedeMenosAnimacao = WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    _sequencia = SequenciaAtivacao(
        reduzirAnimacoes: widget.reduzirAnimacoes ?? sistemaPedeMenosAnimacao);
    _servico = widget.servico ?? AtivacaoUltronService();
    _fumaca =
        AnimationController(vsync: this, duration: const Duration(seconds: 14));
    if (!_sequencia.reduzirAnimacoes) _fumaca.repeat();
    unawaited(_rodar());
  }

  @override
  void dispose() {
    _tique?.cancel();
    _cancelarEspera();
    _fumaca.dispose();
    super.dispose();
  }

  /// Espera a etapa com um temporizador cancelável: pular não deixa relógio
  /// pendurado nem segura a navegação.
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
    final totalTerminal =
        _sequencia.duracaoDe(EtapaAtivacao.terminal).inMilliseconds;
    if (totalTerminal > 0) {
      _tique = Timer.periodic(const Duration(milliseconds: 80), (t) {
        if (!mounted || _saindo) {
          t.cancel();
          return;
        }
        setState(() => _ms += 80);
        if (_ms >= totalTerminal) t.cancel();
      });
    }
    await _esperar(_sequencia.duracaoDe(EtapaAtivacao.terminal));
    if (!mounted || _saindo) return;
    _tique?.cancel();
    setState(() => _sequencia.avancar());

    await _esperar(_sequencia.duracaoDe(EtapaAtivacao.fumaca));
    if (!mounted || _saindo) return;
    setState(() => _sequencia.avancar());

    await _esperar(_sequencia.duracaoDe(EtapaAtivacao.texto));
    if (!mounted || _saindo) return;
    setState(() => _sequencia.avancar());

    await _falar();
    if (!mounted || _saindo) return;
    setState(() => _sequencia.avancar());
    await _esperar(_sequencia.reduzirAnimacoes
        ? Duration.zero
        : _sequencia.duracaoDe(EtapaAtivacao.fala));
    if (!mounted || _saindo) return;
    await _concluir();
  }

  Future<void> _falar() async {
    final resultado = await _servico.falar();
    if (!mounted) return;
    setState(() => _resultado = resultado);
  }

  Future<void> _pular() async {
    if (_saindo) return;
    _saindo = true;
    _tique?.cancel();
    _cancelarEspera();
    setState(() => _sequencia.pular());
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
          PersonaAtual.definir(
            Persona.ultron,
          ));
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    Navigator.of(context).pop(ok);
  }

  @override
  Widget build(BuildContext context) {
    final etapa = _sequencia.etapa;
    final reduzir = _sequencia.reduzirAnimacoes;
    return PopScope(
      // Sair da cena não troca a persona: a escolha só vale ao terminar.
      canPop: true,
      child: Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Stack(children: [
          // 2) fumaça vermelha no fundo
          Positioned.fill(
            child: AnimatedOpacity(
              opacity: _sequencia.terminalApagado ? 1 : 0,
              duration: reduzir ? Duration.zero : const Duration(seconds: 2),
              child: AnimatedBuilder(
                animation: _fumaca,
                builder: (_, __) => CustomPaint(
                  painter: _FumacaPainter(progresso: _fumaca.value),
                ),
              ),
            ),
          ),
          // 0) o ULTRON destruindo o núcleo azul do JARVIS enquanto o terminal
          // escreve: a esfera quebra e a casca vermelha toma o lugar.
          if (!reduzir)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _sequencia.terminalApagado ? 0.18 : 0.9,
                  duration: const Duration(seconds: 2),
                  child: CustomPaint(
                    key: const ValueKey('ativacao-destruicao'),
                    painter: _DestruicaoPainter(
                      progresso: fatorDestruicao(_ms),
                      tempo: _ms / 1000,
                    ),
                  ),
                ),
              ),
            ),
          // 1) terminal com as linhas aparecendo, em painel na base para o
          // ataque entre os dois núcleos continuar visível por cima.
          Positioned(
            left: 12,
            right: 12,
            bottom: 32,
            child: AnimatedOpacity(
              opacity: _sequencia.mostrarTerminal ? 1 : 0,
              duration: reduzir
                  ? Duration.zero
                  : const Duration(milliseconds: 500),
              child: Container(
                key: const ValueKey('ativacao-terminal'),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: const Color(0xE605080C),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: const Color(0x99FF3B30), width: 1.2),
                  boxShadow: const [
                    BoxShadow(color: Color(0x55FF2A1A), blurRadius: 22),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF3B30),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'J.A.R.V.I.S. · INVASÃO ULTRON',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFF7A6E),
                            ),
                          ),
                        ),
                        const Text(
                          'SETOR 07',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: Color(0xFFB08A8A),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final linha in linhasTerminalAtivacao
                        .take(_sequencia.linhasVisiveis(_ms)))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          linha,
                          key: ValueKey('ativacao-terminal-${linha.hashCode}'),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            height: 1.3,
                            color: linha.startsWith('> olá')
                                ? const Color(0xFFFF5A4E)
                                : const Color(0xFF7DFFB2),
                          ),
                        ),
                      ),
                    if (etapa == EtapaAtivacao.terminal)
                      const Text('_',
                          style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              color: Color(0xFF7DFFB2))),
                  ],
                ),
              ),
            ),
          ),
          // 3) a frase, aparecendo devagar
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: AnimatedOpacity(
                  opacity: _sequencia.mostrarTexto ? 1 : 0,
                  duration:
                      reduzir ? Duration.zero : const Duration(seconds: 2),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      textoAtivacaoUltron,
                      key: const ValueKey('ativacao-texto'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                        color: Color(0xFFFF3B30),
                        shadows: [
                          Shadow(color: Color(0xAAFF2A1A), blurRadius: 26),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // O que falou de verdade, sem prometer o que não aconteceu.
          if (_resultado != null)
            Positioned(
              left: 20,
              right: 20,
              bottom: 30,
              child: Text(
                _resultado!.descricao,
                key: const ValueKey('ativacao-voz'),
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 10.5, color: Color(0xFFB08A8A)),
              ),
            ),
          Positioned(
            top: 10,
            right: 12,
            child: SafeArea(
              child: TextButton(
                key: const ValueKey('ativacao-pular'),
                onPressed: _pular,
                child: const Text('Pular',
                    style: TextStyle(color: Color(0xFFB98C8C))),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// O núcleo azul do JARVIS e a casca vermelha do ULTRON ficam lado a lado.
/// O ULTRON dispara raios que vão grudando no JARVIS e apagando a esfera azul
/// aos poucos, como no filme. É a cena de ida: o terminal escreve na base.
class _DestruicaoPainter extends CustomPainter {
  _DestruicaoPainter({required this.progresso, required this.tempo});

  final double progresso;
  final double tempo;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final quebra = progresso.clamp(0.0, 1.0).toDouble();
    final centro = Offset(size.width / 2, size.height * 0.27);
    final raio = math.min(size.width * 0.17, size.height * 0.14);
    final jarvis = centro - Offset(raio * 1.12, 0);
    final ultron = centro + Offset(raio * 1.12, 0);

    _desenharNucleoJarvis(canvas, jarvis, raio, quebra);
    _desenharUltronERaios(canvas, jarvis, ultron, raio, quebra);
  }

  /// O núcleo azul do JARVIS: esfera geodésica que racha e apaga conforme os
  /// raios do ULTRON se prendem nela.
  void _desenharNucleoJarvis(
    Canvas canvas,
    Offset centro,
    double raio,
    double quebra,
  ) {
    final azul = (1 - quebra * 0.55).clamp(0.0, 1.0).toDouble();
    final raioAtual = raio * (1 - 0.26 * quebra);
    final halo = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.fromRGBO(0, 212, 255, 0.24 * azul),
          const Color(0x00000000),
        ],
      ).createShader(
          Rect.fromCircle(center: centro, radius: raioAtual * 1.45));
    canvas.drawCircle(centro, raioAtual * 1.45, halo);

    // Esfera geodésica do JARVIS.
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Color.fromRGBO(0, 212, 255, 0.9 * azul);
    canvas.drawCircle(centro, raioAtual, paint);
    for (var i = 1; i < 4; i++) {
      final fator = math.cos(i * math.pi / 8).abs();
      paint.color = Color.fromRGBO(0, 212, 255, 0.68 * azul);
      canvas.drawOval(
        Rect.fromCenter(
            center: centro, width: raioAtual * 2 * fator, height: raioAtual * 2),
        paint,
      );
      paint.color = Color.fromRGBO(0, 212, 255, 0.48 * azul);
      canvas.drawOval(
        Rect.fromCenter(
            center: centro, width: raioAtual * 2, height: raioAtual * 2 * fator),
        paint,
      );
    }
    // Núcleo claro no centro da esfera azul.
    canvas.drawCircle(
      centro,
      raioAtual * 0.22,
      Paint()
        ..color = Color.fromRGBO(130, 235, 255, 0.85 * azul)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // Rachaduras que aumentam com os raios grudados.
    if (quebra > 0.04) {
      final rachadura = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = Color.fromRGBO(255, 245, 235, 0.8 * quebra);
      for (var i = 0; i < 6; i++) {
        final angulo = i * math.pi * 2 / 6 + 0.25 * math.sin(tempo * 0.9 + i);
        final meio = centro +
            Offset(math.cos(angulo), math.sin(angulo)) *
                raioAtual *
                0.48 *
                quebra;
        final ponta = centro +
            Offset(math.cos(angulo + 0.42), math.sin(angulo + 0.42)) *
                raioAtual;
        canvas.drawLine(centro, meio, rachadura);
        canvas.drawLine(meio, ponta, rachadura);
      }
    }
  }

  /// O núcleo do ULTRON, ao lado do núcleo azul do JARVIS, dispara raios que
  /// vão grudando nele. Cada raio preso continua ligado até a destruição:
  /// não solta mais, e a esfera azul perde força a cada impacto.
  void _desenharUltronERaios(
    Canvas canvas,
    Offset centroJarvis,
    Offset centroUltron,
    double raio,
    double quebra,
  ) {
    if (quebra <= 0) return;
    final raioJarvis = raio * (1 - 0.26 * quebra);
    final raioUltron = raio * (0.9 + 0.08 * quebra);
    final totalRaios = 6;
    final ativos = raiosUltronAtivos(quebra, total: totalRaios);
    final aleatorio = math.Random(23);
    final brilho = (0.55 + 0.45 * quebra).clamp(0.0, 1.0).toDouble();

    // Brilho vermelho ao redor do núcleo do ULTRON.
    canvas.drawCircle(
      centroUltron,
      raioUltron * 1.5,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(255, 120, 70, 0.36 * brilho),
            Color.fromRGBO(255, 40, 24, 0.18 * brilho),
            const Color(0x00000000),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(
            center: centroUltron, radius: raioUltron * 1.5)),
    );

    // Núcleo angular do ULTRON girando, do lado direito do JARVIS.
    final giro = tempo * 1.6;
    final nucleo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeJoin = StrokeJoin.miter
      ..color = Color.fromRGBO(255, 150, 90, 0.96 * brilho);
    final pontos = <Offset>[
      for (var i = 0; i < 6; i++)
        centroUltron +
            Offset(math.cos(giro + i * math.pi / 3),
                    math.sin(giro + i * math.pi / 3)) *
                raioUltron *
                0.82,
    ];
    final caminhoNucleo = Path()..moveTo(pontos[0].dx, pontos[0].dy);
    for (var i = 1; i < pontos.length; i++) {
      caminhoNucleo.lineTo(pontos[i].dx, pontos[i].dy);
    }
    caminhoNucleo.close();
    canvas.drawPath(caminhoNucleo, nucleo);
    // Hexágono interno, mais fechado.
    final interno = <Offset>[
      for (var i = 0; i < 6; i++)
        centroUltron +
            Offset(math.cos(-giro + i * math.pi / 3),
                    math.sin(-giro + i * math.pi / 3)) *
                raioUltron *
                0.42,
    ];
    final caminhoInterno = Path()..moveTo(interno[0].dx, interno[0].dy);
    for (var i = 1; i < interno.length; i++) {
      caminhoInterno.lineTo(interno[i].dx, interno[i].dy);
    }
    caminhoInterno.close();
    canvas.drawPath(caminhoInterno, nucleo);
    canvas.drawCircle(
      centroUltron,
      raioUltron * 0.12 * brilho,
      Paint()..color = Color.fromRGBO(255, 235, 210, 0.95 * brilho),
    );
    canvas.drawCircle(
      centroUltron,
      raioUltron * 0.2 * brilho,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Color.fromRGBO(255, 90, 55, 0.7 * brilho),
    );

    // Raios: cada um sai do núcleo do ULTRON, gruda num ponto do núcleo azul
    // do JARVIS e não solta mais. Quanto maior a quebra, mais raios presos.
    for (var i = 0; i < ativos; i++) {
      final angulo =
          i * math.pi * 2 / totalRaios + 0.35 * math.sin(tempo * 0.8 + i);
      final alvo = centroJarvis +
          Offset(math.cos(angulo), math.sin(angulo)) * raioJarvis * 0.95;
      final origem = centroUltron -
          Offset(math.cos(angulo), math.sin(angulo)) * raioUltron * 0.72;
      final caminho = Path()..moveTo(origem.dx, origem.dy);
      const partes = 6;
      for (var parte = 1; parte < partes; parte++) {
        final t = parte / partes;
        final base = Offset.lerp(origem, alvo, t)!;
        final normal = Offset(-(alvo.dy - origem.dy), alvo.dx - origem.dx);
        final tamanho = math.sqrt(normal.dx * normal.dx + normal.dy * normal.dy);
        final desvio = (aleatorio.nextDouble() - 0.5) *
            raio *
            0.20 *
            (0.6 + 0.4 * math.sin(tempo * 6 + i + parte));
        final ponto = tamanho <= 0
            ? base
            : base + normal / tamanho * desvio;
        caminho.lineTo(ponto.dx, ponto.dy);
      }
      caminho.lineTo(alvo.dx, alvo.dy);

      // Resplandor do raio.
      canvas.drawPath(
        caminho,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Color.fromRGBO(255, 50, 30, 0.30 * brilho)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      // Raio firme, com núcleo quase branco.
      canvas.drawPath(
        caminho,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 + 0.6 * quebra
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Color.fromRGBO(255, 120, 70, 0.96 * brilho),
      );
      canvas.drawPath(
        caminho,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Color.fromRGBO(255, 235, 210, 0.85 * brilho),
      );

      // Ponta grudada no núcleo do JARVIS.
      canvas.drawCircle(
        alvo,
        raio * 0.04 * (0.7 + quebra),
        Paint()..color = Color.fromRGBO(255, 235, 210, 0.96 * brilho),
      );
      canvas.drawCircle(
        alvo,
        raio * 0.10,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Color.fromRGBO(255, 80, 50, 0.7 * brilho),
      );
      // Faíscas curtas no ponto de impacto.
      final faisca = Paint()
        ..color = Color.fromRGBO(255, 200, 150, 0.75 * brilho)
        ..strokeWidth = 1;
      for (var j = 0; j < 3; j++) {
        final a = angulo + j * 2.1 + tempo * 2;
        canvas.drawLine(
          alvo,
          alvo + Offset(math.cos(a), math.sin(a)) * raio * 0.18,
          faisca,
        );
      }
    }

    // Clarão vermelho sobre o que resta do JARVIS no fim da destruição.
    if (quebra > 0.75) {
      final forca = (quebra - 0.75) / 0.25;
      canvas.drawCircle(
        centroJarvis,
        raioJarvis * 1.2,
        Paint()
          ..color = Color.fromRGBO(255, 45, 28, 0.32 * forca)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    }
  }

  @override
  bool shouldRepaint(_DestruicaoPainter oldDelegate) =>
      oldDelegate.progresso != progresso || oldDelegate.tempo != tempo;
}

/// Fumaça vermelha lenta: manchas que sobem e se abrem atrás do texto.
class _FumacaPainter extends CustomPainter {
  _FumacaPainter({required this.progresso});

  final double progresso;

  @override
  void paint(Canvas canvas, Size size) {
    final tinta = Paint()..blendMode = BlendMode.plus;
    const manchas = <(double, double, double, double)>[
      (0.28, 0.30, 0.42, 0.34),
      (0.72, 0.46, 0.48, 0.30),
      (0.50, 0.76, 0.55, 0.26),
      (0.16, 0.72, 0.34, 0.24),
    ];
    for (var i = 0; i < manchas.length; i++) {
      final (x, y, raio, forca) = manchas[i];
      final fase = progresso * 2 * math.pi + i * 1.7;
      final deslocamento = Offset(
        size.width * x + math.sin(fase) * size.width * 0.06,
        size.height * y - progresso * size.height * 0.05,
      );
      final alcance =
          size.shortestSide * raio * (0.9 + 0.1 * math.sin(fase * 0.7));
      canvas.drawCircle(
        deslocamento,
        alcance,
        tinta
          ..shader = RadialGradient(
            colors: [
              Color.fromRGBO(255, 42, 26, 0.22 * forca * 3),
              const Color(0x00000000),
            ],
          ).createShader(
              Rect.fromCircle(center: deslocamento, radius: alcance)),
      );
    }
    // Véu preto nas bordas: a fumaça não vira clarão.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          radius: 0.9,
          colors: [Color(0x00000000), Color(0xCC000000)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_FumacaPainter oldDelegate) =>
      oldDelegate.progresso != progresso;
}
