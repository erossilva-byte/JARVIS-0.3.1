import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/humor_ultron.dart';
import '../core/persona.dart';
import '../core/troca_persona.dart';
import 'som_da_troca_service.dart';

/// A tela de takeover entre JARVIS e ULTRON — Fase 5 do roteiro.
///
/// O roteiro pede um evento, não um ajuste silencioso: a tela escurece, a cor de
/// quem assume toma conta, linhas de sistema correm, a fala da persona aparece e
/// o app restaura. Tudo entre 2,5 e 4 s, com o botão de pular sempre à mão.
///
/// A tela **não** troca a persona sozinha: quem manda nisso é `TrocaDePersona`,
/// no chamador. Assim, sair da tela por engano não muda o modo do app.
class TakeoverPage extends StatefulWidget {
  const TakeoverPage({super.key, required this.plano, this.aoConcluir});

  final PlanoDeTroca plano;

  /// Chamado uma vez, ao terminar ou ao pular. Quem chama aplica a troca.
  final VoidCallback? aoConcluir;

  @override
  State<TakeoverPage> createState() => _TakeoverPageState();
}

class _TakeoverPageState extends State<TakeoverPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle = AnimationController(
    vsync: this,
    duration: widget.plano.duracao,
  );
  bool _concluido = false;

  PlanoDeTroca get plano => widget.plano;

  @override
  void initState() {
    super.initState();
    // Som do takeover (Fase 5.4): fora do Android nada toca e nada falha.
    unawaited(const SomDaTrocaService().tocar(widget.plano));
    _controle.addStatusListener((status) {
      if (status == AnimationStatus.completed) _encerrar();
    });
    _controle.forward();
  }

  @override
  void dispose() {
    unawaited(const SomDaTrocaService().parar());
    _controle.dispose();
    super.dispose();
  }

  /// Fase visível agora, de 0 a 4.
  int get _fase {
    final v = _controle.value;
    if (v < 0.15) return 0; // escurecer
    if (v < 0.32) return 1; // tomar a tela
    if (v < 0.60) return 2; // linhas de sistema
    if (v < 0.85) return 3; // falar a linha
    return 4; // restaurar
  }

  void _encerrar() {
    if (_concluido) return;
    _concluido = true;
    widget.aoConcluir?.call();
    if (mounted) Navigator.of(context).pop(true);
  }

  /// Botão "Pular": aplica a troca na hora, sem esperar o desenho.
  void _pular() {
    unawaited(const SomDaTrocaService().parar());
    _controle.stop();
    _encerrar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('takeover-tela'),
      backgroundColor: Colors.black,
      body: AnimatedBuilder(
        animation: _controle,
        builder: (context, _) {
          final fase = _fase;
          final cor = Color(plano.cor);
          final tomada = fase >= 1;
          final mostraLinha = fase >= 3;
          return Stack(
            fit: StackFit.expand,
            children: [
              // 1. Escurecer: preto absoluto.
              Container(color: Colors.black),
              // 2. Tomar a tela: a cor de quem assume entra por baixo.
              Opacity(
                opacity: tomada
                    ? (fase == 1 ? (_controle.value - 0.15) / 0.17 : 1.0)
                        .clamp(0.0, 1.0)
                    : 0.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.center,
                      radius: 1.2,
                      colors: [cor.withValues(alpha: 0.85), Colors.black],
                    ),
                  ),
                ),
              ),
              // 3 e 4: conteúdo de sistema e a fala.
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        plano.para.nome,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 6,
                          color: cor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _rotuloDaFase(fase),
                        key: const Key('takeover-fase'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 24),
                      Expanded(child: _linhasDeSistema(fase, cor)),
                      if (mostraLinha)
                        Text(
                          plano.linha,
                          key: const Key('takeover-linha'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            height: 1.35,
                          ),
                        ),
                      const SizedBox(height: 20),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          key: const Key('takeover-pular'),
                          onPressed: _pular,
                          child: const Text(
                            'Pular',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Rótulo da fase, sem repetir a linha falada (ela tem o seu lugar).
  String _rotuloDaFase(int fase) => switch (fase) {
        0 => 'Iniciando transferência…',
        1 => 'Tomando a tela',
        2 => 'Linhas de sistema',
        3 => 'Assumindo',
        _ => 'Restaurando',
      };

  /// Linhas de sistema: o desenho de máquina assumindo, sem fingir dados.
  Widget _linhasDeSistema(int fase, Color cor) {
    final linhas = <String>[
      'conexão … ${plano.de.curto.toLowerCase()} → ${plano.para.curto.toLowerCase()}',
      'memória … preservada',
      'conversa … preservada',
      if (plano.para == Persona.ultron)
        'humor … ${HumorDoUltron.linhaDeTakeover().toLowerCase()}',
      'áudio … ${plano.sonsPendentes.isEmpty ? 'pronto' : 'silêncio (arquivo ausente)'}',
    ];
    final visiveis = fase >= 2
        ? linhas.length
        : (fase == 1 ? 1 : 0);
    return Column(
      children: [
        for (var i = 0; i < visiveis; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              '› ${linhas[i]}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontFamily: 'monospace',
                fontSize: 13,
              ),
            ),
          ),
        const Spacer(),
        // Fases do plano, na ordem — a tela pode pular, não inverter.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < PlanoDeTroca.fases.length; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: i == fase ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i <= fase
                      ? cor
                      : Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
