import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/persona.dart';
import '../core/sequencia_ativacao.dart';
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
          // 1) terminal com as linhas aparecendo
          Positioned.fill(
            child: AnimatedOpacity(
              opacity: _sequencia.mostrarTerminal ? 1 : 0,
              duration: reduzir ? Duration.zero : const Duration(seconds: 1),
              child: Container(
                color: const Color(0xFF000000),
                padding: const EdgeInsets.fromLTRB(18, 90, 18, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final linha in linhasTerminalAtivacao
                        .take(_sequencia.linhasVisiveis(_ms)))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Text(
                          linha,
                          key: ValueKey('ativacao-terminal-${linha.hashCode}'),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            height: 1.35,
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
