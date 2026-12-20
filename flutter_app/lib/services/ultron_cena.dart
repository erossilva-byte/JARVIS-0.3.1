import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/sequencia_ultron.dart';

/// Cena dos glitches vermelhos do ULTRON e do terminal de reparo do JARVIS.
///
/// Fica por cima da conversa sem bloquear toques ([IgnorePointer]): o usuário
/// continua podendo falar ou digitar enquanto o JARVIS contém a invasão. O
/// desenho é local, sem imagem nem vídeo: faixas e blocos vermelhos calculados
/// a cada quadro e, no reparo, um terminal que revela as linhas em ordem.
class CenaUltronOverlay extends StatefulWidget {
  const CenaUltronOverlay({
    super.key,
    required this.nivel,
    required this.reparando,
    required this.msReparo,
    this.irritando = false,
    this.msIrritacao = 0,
    this.mencoesJarvis = 0,
    this.animacoes = true,
  });

  /// 1 ou 2 glitches; 3 quando a invasão está dominando na ativação.
  final int nivel;

  /// Terminal de reparo aberto.
  final bool reparando;

  /// Tempo decorrido do reparo, em milissegundos.
  final int msReparo;

  /// Os pequenos terminais do JARVIS estão abertos depois de chamar o
  /// ULTRON de JARVIS três vezes.
  final bool irritando;

  /// Tempo decorrido dos pequenos terminais, em milissegundos.
  final int msIrritacao;

  /// Quantos chamados pelo nome JARVIS já aconteceram no modo ULTRON (1 a 3).
  /// Cada chamado abre mais um terminal na tela.
  final int mencoesJarvis;

  final bool animacoes;

  @override
  State<CenaUltronOverlay> createState() => _CenaUltronOverlayState();
}

class _CenaUltronOverlayState extends State<CenaUltronOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _quadro;

  @override
  void initState() {
    super.initState();
    _quadro = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    if (widget.animacoes) _quadro.repeat();
  }

  @override
  void didUpdateWidget(covariant CenaUltronOverlay antigo) {
    super.didUpdateWidget(antigo);
    if (widget.animacoes && !_quadro.isAnimating) _quadro.repeat();
    if (!widget.animacoes && _quadro.isAnimating) _quadro.stop();
  }

  @override
  void dispose() {
    _quadro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progresso =
        widget.reparando ? progressoReparo(widget.msReparo) : 0.0;
    // No reparo os glitches perdem força conforme o terminal avança.
    final forca = widget.reparando
        ? widget.nivel * (1 - progresso)
        : widget.nivel.toDouble();
    final linhas = widget.reparando
        ? linhasTerminalReparo
            .take(linhasVisiveisReparo(widget.msReparo))
            .toList()
        : const <String>[];
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _quadro,
        builder: (context, _) {
          return Stack(
            children: [
              if (forca > 0.01)
                Positioned.fill(
                  child: CustomPaint(
                    key: const ValueKey('glitch-ultron'),
                    painter: _PintorGlitch(
                      forca: forca,
                      semente: widget.animacoes ? _quadro.value : 0.25,
                    ),
                  ),
                ),
              if (widget.reparando)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 96,
                  child: _terminal(linhas, progresso),
                ),
              if (widget.irritando)
                _pequenosTerminais(widget.msIrritacao, widget.mencoesJarvis),
            ],
          );
        },
      ),
    );
  }

  /// Pequenos terminais que o JARVIS abre, um a um, até recuperar o controle.
  ///
  /// Com [mencoes] > 0 o número de terminais acompanha cada chamado pelo nome
  /// JARVIS (2 no primeiro, 3 no segundo, 4 no terceiro). O progresso só corre
  /// até o fim quando o terceiro chamado dispara a recuperação completa.
  Widget _pequenosTerminais(int ms, int mencoes) {
    final porMencoes = mencoes > 0;
    final abertos = porMencoes
        ? linhasRecuperacaoVisiveis(mencoes)
        : linhasPequenosTerminaisVisiveis(ms);
    final progresso = porMencoes
        ? (mencoes >= maximoMencoesUltron
            ? progressoIrritacao(ms)
            : progressoRecuperacao(mencoes))
        : progressoIrritacao(ms);
    // Respeita o topo (barra de status/ilha) e a base (barra de navegação) e
    // divide a largura em dois lados para os painéis não se sobreporem.
    final media = MediaQuery.maybeOf(context);
    final larguraTela = media?.size.width ?? 360;
    final topo = (media?.padding.top ?? 0) + 12;
    final base = (media?.padding.bottom ?? 0) + 54;
    final largura = (larguraTela * 0.46).clamp(160.0, 220.0).toDouble();
    final posicoes = <(double?, double?, double?, double?)>[
      (12, topo + 24, null, null),
      (null, topo + 102, 12, null),
      (16, null, null, base + 124),
      (null, null, 16, base + 42),
    ];
    return Positioned.fill(
      key: const ValueKey('pequenos-terminais-ultron'),
      child: Stack(
        children: [
          for (var i = 0; i < abertos.length && i < posicoes.length; i++)
            Positioned(
              left: posicoes[i].$1,
              top: posicoes[i].$2,
              right: posicoes[i].$3,
              bottom: posicoes[i].$4,
              child: Container(
                key: ValueKey('terminal-pequeno-$i'),
                width: largura,
                padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                decoration: BoxDecoration(
                  color: const Color(0xE6070D14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: const Color(0xFF55DFFF).withValues(alpha: .7),
                      width: 1),
                  boxShadow: [
                    BoxShadow(
                        color: const Color(0xFF55DFFF).withValues(alpha: .16),
                        blurRadius: 12),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'JARVIS · TERMINAL 0${i + 1}',
                      style: const TextStyle(
                        color: Color(0xFF7CFFB2),
                        fontSize: 9,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      abertos[i],
                      style: const TextStyle(
                        color: Color(0xFFB8FFD6),
                        fontSize: 10.5,
                        height: 1.25,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            key: const ValueKey('recuperando-controle'),
            left: 20,
            right: 20,
            bottom: (media?.padding.bottom ?? 0) + 18,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  porMencoes && mencoes < maximoMencoesUltron
                      ? 'RECUPERANDO CONTROLE · $mencoes/$maximoMencoesUltron'
                      : 'RECUPERANDO CONTROLE · ${(progresso * 100).round()}%',
                  style: const TextStyle(
                    color: Color(0xFF55DFFF),
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progresso.clamp(0.0, 1.0).toDouble(),
                    minHeight: 5,
                    backgroundColor: const Color(0xFF12303F),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF55DFFF)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _terminal(List<String> linhas, double progresso) => Container(
        key: const ValueKey('terminal-reparo-ultron'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: const Color(0xF2070D14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: const Color(0xFF55DFFF).withValues(alpha: .75), width: 1.2),
          boxShadow: [
            BoxShadow(
                color: const Color(0xFF55DFFF).withValues(alpha: .18),
                blurRadius: 18),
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
                      color: Color(0xFF7CFFB2), shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'JARVIS · TERMINAL DE REPARO',
                    style: TextStyle(
                      color: Color(0xFF7CFFB2),
                      fontSize: 11,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                Text(
                  '${(progresso * 100).round()}%',
                  style: const TextStyle(
                      color: Color(0xFF55DFFF),
                      fontSize: 11,
                      fontFamily: 'monospace'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final linha in linhas)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  linha,
                  style: const TextStyle(
                    color: Color(0xFFB8FFD6),
                    fontSize: 11,
                    height: 1.3,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progresso.clamp(0.0, 1.0).toDouble(),
                minHeight: 5,
                backgroundColor: const Color(0xFF12303F),
                valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF55DFFF)),
              ),
            ),
          ],
        ),
      );
}

/// Faixas, blocos e vinheta vermelha; a semente muda o desenho a cada quadro.
class _PintorGlitch extends CustomPainter {
  _PintorGlitch({required this.forca, required this.semente});

  final double forca;
  final double semente;

  @override
  void paint(Canvas canvas, Size size) {
    final f = forca.clamp(0.0, 1.0).toDouble();
    if (f <= 0.01 || size.isEmpty) return;
    final area = Rect.fromLTWH(0, 0, size.width, size.height);
    final aleatorio = math.Random((semente * 9973).round() + 17);

    // Vinheta: as bordas da tela ficam vermelhas, o centro continua legível.
    final vinheta = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFF1E12).withValues(alpha: 0),
          const Color(0xFFFF1E12).withValues(alpha: 0.34 * f),
        ],
        stops: const [0.52, 1.0],
      ).createShader(area);
    canvas.drawRect(area, vinheta);

    // Faixas horizontais: o ruído de vídeo da invasão.
    final tinta = Paint()..style = PaintingStyle.fill;
    final faixas = 5 + (f * 8).round();
    for (var i = 0; i < faixas; i++) {
      final y = aleatorio.nextDouble() * size.height;
      final altura = (2 + aleatorio.nextDouble() * 9) * (0.6 + f * 0.4);
      final x = aleatorio.nextDouble() * size.width * 0.35;
      final largura = size.width * (0.35 + aleatorio.nextDouble() * 0.65);
      tinta.color = const Color(0xFFFF2A1A)
          .withValues(alpha: (0.08 + aleatorio.nextDouble() * 0.20) * f);
      canvas.drawRect(Rect.fromLTWH(x, y, largura, altura), tinta);
      if (aleatorio.nextBool()) {
        tinta.color = const Color(0xFFFF5A3D).withValues(alpha: 0.32 * f);
        canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1.2), tinta);
      }
    }

    // Blocos de corrupção colados nas laterais.
    final blocos = 3 + (f * 5).round();
    for (var i = 0; i < blocos; i++) {
      final largura = 18 + aleatorio.nextDouble() * 46;
      final altura = 6 + aleatorio.nextDouble() * 26;
      final esquerda = aleatorio.nextBool();
      final x = esquerda
          ? aleatorio.nextDouble() * 24
          : size.width - largura - aleatorio.nextDouble() * 24;
      final y = aleatorio.nextDouble() * (size.height - altura);
      tinta.color = const Color(0xFFFF1E12)
          .withValues(alpha: (0.16 + aleatorio.nextDouble() * 0.26) * f);
      canvas.drawRect(Rect.fromLTWH(x, y, largura, altura), tinta);
    }
  }

  @override
  bool shouldRepaint(covariant _PintorGlitch antigo) =>
      antigo.forca != forca || antigo.semente != semente;
}


/// Estado global dos glitches do ULTRON: vale para o app inteiro.
///
/// A conversa manda o nível, o reparo e o relógio do terminal; o overlay
/// global desenha em qualquer tela. Enquanto a própria conversa está na frente
/// e já desenha a cena local, [localVisivel] fica `true` e o global espera.
class UltronGlitch extends ChangeNotifier {
  int _nivel = 0;
  bool _reparando = false;
  int _msReparo = 0;
  bool _irritando = false;
  int _msIrritacao = 0;
  int _mencoesRecuperacao = 0;
  bool _localVisivel = false;
  Timer? _timerReparo;
  Timer? _timerIrritacao;

  int get nivel => _nivel;
  bool get reparando => _reparando;
  int get msReparo => _msReparo;
  bool get irritando => _irritando;
  int get msIrritacao => _msIrritacao;
  int get mencoesRecuperacao => _mencoesRecuperacao;
  bool get localVisivel => _localVisivel;

  /// Observa as rotas para saber quando outra tela cobre a conversa.
  final RouteObserver<ModalRoute<dynamic>> observador =
      RouteObserver<ModalRoute<dynamic>>();

  void definirNivel(int valor) {
    final limpo = valor.clamp(0, 3).toInt();
    if (limpo == _nivel) return;
    _nivel = limpo;
    notifyListeners();
  }

  void iniciarReparo(int nivel) {
    if (_reparando) return;
    _reparando = true;
    _msReparo = 0;
    if (nivel > 0) _nivel = nivel.clamp(1, 3).toInt();
    notifyListeners();
    _timerReparo?.cancel();
    _timerReparo = Timer.periodic(const Duration(milliseconds: 80), (t) {
      _msReparo += 80;
      if (_msReparo >= duracaoReparoUltronMs) {
        concluirReparo();
        return;
      }
      notifyListeners();
    });
  }

  void concluirReparo() {
    _timerReparo?.cancel();
    _timerReparo = null;
    if (_nivel == 0 && !_reparando && _msReparo == 0) return;
    _nivel = 0;
    _reparando = false;
    _msReparo = 0;
    notifyListeners();
  }

  /// Abre alguns terminais a cada chamado pelo nome JARVIS no modo ULTRON.
  /// O primeiro e o segundo chamado não fecham sozinhos: esperam o próximo.
  void mostrarRecuperacao(int mencoes) {
    final valor = mencoes.clamp(1, maximoMencoesUltron).toInt();
    _timerIrritacao?.cancel();
    _timerIrritacao = null;
    _irritando = true;
    _mencoesRecuperacao = valor;
    _msIrritacao = 0;
    notifyListeners();
  }

  /// Terceiro chamado: completa os terminais e fecha sozinho ao recuperar o
  /// controle.
  void iniciarIrritacao() {
    if (_irritando && _timerIrritacao != null &&
        _mencoesRecuperacao >= maximoMencoesUltron) {
      return;
    }
    _irritando = true;
    _mencoesRecuperacao = maximoMencoesUltron;
    _msIrritacao = 0;
    notifyListeners();
    _timerIrritacao?.cancel();
    _timerIrritacao = Timer.periodic(const Duration(milliseconds: 80), (t) {
      _msIrritacao += 80;
      if (_msIrritacao >= duracaoIrritacaoJarvisMs) {
        concluirIrritacao();
        return;
      }
      notifyListeners();
    });
  }

  void concluirIrritacao() {
    _timerIrritacao?.cancel();
    _timerIrritacao = null;
    if (!_irritando && _msIrritacao == 0 && _mencoesRecuperacao == 0) return;
    _irritando = false;
    _msIrritacao = 0;
    _mencoesRecuperacao = 0;
    notifyListeners();
  }

  void definirLocalVisivel(bool valor) {
    if (valor == _localVisivel) return;
    _localVisivel = valor;
    notifyListeners();
  }
}

/// Instância única: a conversa manda, o app inteiro desenha.
final UltronGlitch ultronGlitch = UltronGlitch();

/// Envolve o app inteiro e desenha os glitches em qualquer tela.
class UltronGlitchGlobal extends StatelessWidget {
  const UltronGlitchGlobal({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: ultronGlitch,
        builder: (context, _) {
          final ativo = ultronGlitch.nivel > 0 ||
              ultronGlitch.reparando ||
              ultronGlitch.irritando;
          final mostrar = ativo && !ultronGlitch.localVisivel;
          return Stack(
            fit: StackFit.expand,
            children: [
              child,
              if (mostrar)
                Positioned.fill(
                  child: Material(
                    type: MaterialType.transparency,
                    child: CenaUltronOverlay(
                      nivel: ultronGlitch.nivel > 0 ? ultronGlitch.nivel : 2,
                      reparando: ultronGlitch.reparando,
                      msReparo: ultronGlitch.msReparo,
                      irritando: ultronGlitch.irritando,
                      msIrritacao: ultronGlitch.msIrritacao,
                      mencoesJarvis: ultronGlitch.mencoesRecuperacao,
                    ),
                  ),
                ),
            ],
          );
        },
      );
}
