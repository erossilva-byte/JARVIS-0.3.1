import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../avatar3d.dart';
import '../core/avatar_facial.dart';
import '../core/visema_tempo.dart';
import 'avatar_fala_controller.dart';
import 'avatar_microfone_service.dart';
import '../nucleo/nucleo_page.dart';
import '../ui_common.dart';

/// Avatar 3D do JARVIS: busto desenhado por projeção em perspectiva.
///
/// A tela é honesta sobre o que existe: a geometria, o giro, a luz e as
/// expressões são calculados no aparelho, sem motor 3D de terceiros e sem
/// modelo importado. As expressões são prévia — este avatar ainda não sabe se
/// você está falando de verdade; os estados são os mesmos que a conversa usa.
class AvatarPage extends StatefulWidget {
  const AvatarPage({
    super.key,
    this.estadoInicial = AvatarEstado.espera,
    this.textoFalado,
  });

  final AvatarEstado estadoInicial;

  /// Texto que o avatar está falando. Quando presente e o estado é “falando”,
  /// a boca anima com os visemas desse texto.
  final String? textoFalado;

  @override
  State<AvatarPage> createState() => _AvatarPageState();
}

class _AvatarPageState extends State<AvatarPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();

  late AvatarEstado estado = widget.estadoInicial;

  @override
  void initState() {
    super.initState();
    _textoFalado = widget.textoFalado;
    _prepararLinhaVisema();
    _definirEstado(widget.estadoInicial, iniciarTimer: false);
    avatarTextoFalado.addListener(_onAvatarTexto);
    _onAvatarTexto();
  }

  void _onAvatarTexto() {
    _atualizarTextoFalado(avatarTextoFalado.value);
  }

  void _onBlendMicrofone() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    avatarTextoFalado.removeListener(_onAvatarTexto);
    _timerVisema?.cancel();
    _microfoneService?.dispose();
    motion.dispose();
    super.dispose();
  }

  void _prepararLinhaVisema() {
    final texto = _textoFalado;
    if (texto != null && texto.trim().isNotEmpty) {
      _linhaVisema = linhaDoTempoDeTexto(texto);
    } else {
      _linhaVisema = null;
    }
  }

  void _atualizarTextoFalado(String? texto) {
    _textoFalado = texto;
    _prepararLinhaVisema();
    if (estado == AvatarEstado.falando && _linhaVisema != null) {
      _definirEstado(AvatarEstado.falando);
    } else if (estado == AvatarEstado.falando) {
      _visemaAtual = Visema.silencio;
    }
    if (mounted) setState(() {});
  }

  void _definirEstado(AvatarEstado novo, {bool iniciarTimer = true}) {
    estado = novo;
    _timerVisema?.cancel();
    _timerVisema = null;
    if (novo == AvatarEstado.falando &&
        _linhaVisema != null &&
        iniciarTimer) {
      _inicioFala = DateTime.now();
      _visemaAtual = Visema.silencio;
      _timerVisema = Timer.periodic(const Duration(milliseconds: 80), (_) {
        final inicio = _inicioFala;
        final linha = _linhaVisema;
        if (inicio == null || linha == null) return;
        final t = DateTime.now().difference(inicio).inMilliseconds / 1000.0;
        if (t >= linha.duracaoTotal) {
          _timerVisema?.cancel();
          _timerVisema = null;
          if (mounted) setState(() => _visemaAtual = Visema.silencio);
          return;
        }
        final novoVisema = linha.visemaNoTempo(t);
        if (novoVisema != _visemaAtual && mounted) {
          setState(() => _visemaAtual = novoVisema);
        }
      });
    } else {
      _visemaAtual = Visema.silencio;
    }
  }
  double giro = 0;
  bool girarSozinho = true;
  bool reagirMicrofone = false;
  AvatarMicrofoneService? _microfoneService;
  Visema _visemaAtual = Visema.silencio;
  LinhaDoTempoVisema? _linhaVisema;
  Timer? _timerVisema;
  DateTime? _inicioFala;
  String? _textoFalado;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduzir = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduzir) {
      motion.stop();
      motion.value = 0;
    } else if (!motion.isAnimating) {
      motion.repeat();
    }
  }

  void _arrastar(DragUpdateDetails detalhe) {
    setState(() => giro += detalhe.delta.dx * 0.010);
  }

  void _centralizar() => setState(() => giro = 0);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Avatar 3D', style: TextStyle(fontSize: 15)),
          actions: [
            IconButton(
              key: const ValueKey('avatar-centralizar'),
              tooltip: 'Centralizar o avatar',
              onPressed: _centralizar,
              icon: const Icon(Icons.center_focus_strong_rounded),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Eyebrow('AVATAR 3D'),
            const SizedBox(height: 8),
            const Text('Um busto, girado por você',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300)),
            const SizedBox(height: 7),
            Text(
              'Geometria, perspectiva, luz e expressões são calculadas neste '
              'aparelho. Arraste para os lados para girar, dê dois toques para '
              'centralizar e escolha um estado para ver a reação.',
              style: TextStyle(color: muted, height: 1.5, fontSize: 12),
            ),
            const SizedBox(height: 14),
            Container(
              key: const ValueKey('avatar-3d'),
              height: 360,
              decoration: BoxDecoration(
                color: const Color(0xFF03080F),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: cyan.withValues(alpha: .18)),
              ),
              clipBehavior: Clip.antiAlias,
              // Giro no eixo horizontal: o deslize vertical continua rolando
              // a página, sem disputa entre os dois gestos.
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: _arrastar,
                onDoubleTap: _centralizar,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: motion,
                    builder: (_, __) => CustomPaint(
                      painter: Avatar3DPainter(
                        t: motion.value,
                        estado: estado,
                        giro: giro,
                        autoGiro: girarSozinho,
                        visema: estado == AvatarEstado.falando
                            ? _visemaAtual
                            : null,
                        blendShapes: reagirMicrofone
                            ? _microfoneService?.blendShapes.value
                            : null,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            ListTile(
              key: const ValueKey('avatar-nucleo-flutuante'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.blur_on_rounded, color: cyan),
              title: const Text('Núcleo flutuante',
                  style: TextStyle(fontSize: 14)),
              subtitle: Text(
                'Um núcleo 3D pequeno que se move e se teletransporta por cima '
                'dos outros apps.',
                style: TextStyle(color: muted, fontSize: 11, height: 1.4),
              ),
              trailing: Icon(Icons.chevron_right_rounded, color: muted),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const NucleoPage())),
            ),
            Row(
              children: [
                Icon(Icons.circle, size: 8, color: _corDoEstado(estado)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${estado.rotulo} · ${estado.frase}',
                    key: const ValueKey('avatar-estado-atual'),
                    style: const TextStyle(fontSize: 11, height: 1.4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Eyebrow('ESTADOS'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final valor in AvatarEstado.values)
                  ChoiceChip(
                    key: ValueKey('avatar-estado-${valor.name}'),
                    label: Text(valor.rotulo,
                        style: const TextStyle(fontSize: 11)),
                    selected: estado == valor,
                    onSelected: (_) => setState(() => _definirEstado(valor)),
                    selectedColor: _corDoEstado(valor).withValues(alpha: .22),
                    labelStyle: TextStyle(
                      color: estado == valor ? _corDoEstado(valor) : muted,
                    ),
                    side: BorderSide(
                      color: estado == valor
                          ? _corDoEstado(valor).withValues(alpha: .55)
                          : Colors.white12,
                    ),
                    backgroundColor: panel,
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const ValueKey('avatar-girar-sozinho'),
              value: girarSozinho,
              onChanged: (valor) => setState(() => girarSozinho = valor),
              contentPadding: EdgeInsets.zero,
              title:
                  const Text('Girar sozinho', style: TextStyle(fontSize: 12.5)),
              subtitle: Text(
                'Um balanço lento em volta do busto. Desligado, o avatar só '
                'gira com o dedo.',
                style: TextStyle(color: muted, fontSize: 10.5),
              ),
            ),
            SwitchListTile(
              key: const ValueKey('avatar-reagir-microfone'),
              value: reagirMicrofone,
              onChanged: (valor) async {
                setState(() => reagirMicrofone = valor);
                if (valor) {
                  _microfoneService ??= AvatarMicrofoneService();
                  _microfoneService!.blendShapes.removeListener(_onBlendMicrofone);
                  _microfoneService!.blendShapes.addListener(_onBlendMicrofone);
                  await _microfoneService!.iniciar();
                } else {
                  _microfoneService?.blendShapes.removeListener(_onBlendMicrofone);
                  await _microfoneService?.parar();
                }
                if (mounted) setState(() {});
              },
              contentPadding: EdgeInsets.zero,
              title: const Text('Reagir ao microfone',
                  style: TextStyle(fontSize: 12.5)),
              subtitle: Text(
                'A boca acompanha a amplitude da fala capturada pelo '
                'microfone.',
                style: TextStyle(color: muted, fontSize: 10.5),
              ),
            ),
            SwitchListTile(
              key: const ValueKey('avatar-microfone'),
              value: reagirMicrofone,
              onChanged: (valor) async {
                setState(() => reagirMicrofone = valor);
                if (valor) {
                  _microfoneService ??= AvatarMicrofoneService();
                  _microfoneService!.blendShapes.removeListener(_onBlendMicrofone);
                  _microfoneService!.blendShapes.addListener(_onBlendMicrofone);
                  await _microfoneService!.iniciar();
                } else {
                  _microfoneService?.blendShapes.removeListener(_onBlendMicrofone);
                  await _microfoneService?.parar();
                }
                if (mounted) setState(() {});
              },
              contentPadding: EdgeInsets.zero,
              title: const Text('Reagir ao microfone',
                  style: TextStyle(fontSize: 12.5)),
              subtitle: Text(
                'A boca acompanha a amplitude da fala capturada pelo '
                'microfone.',
                style: TextStyle(color: muted, fontSize: 10.5),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cyan.withValues(alpha: .18)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('O QUE ESTE AVATAR É',
                      style: TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.3,
                          color: cyan,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final linha in _limitesDoAvatar)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline_rounded,
                              size: 13, color: muted),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              linha,
                              key: const ValueKey('avatar-limite'),
                              style: TextStyle(
                                  color: muted, fontSize: 10.5, height: 1.45),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
}

Color _corDoEstado(AvatarEstado estado) => switch (estado) {
      AvatarEstado.espera => cyan,
      AvatarEstado.ouvindo => const Color(0xFF8FF4FF),
      AvatarEstado.pensando => const Color(0xFFB5E9FF),
      AvatarEstado.falando => const Color(0xFFD4FAFF),
      AvatarEstado.erro => const Color(0xFFFF7166),
    };

const _limitesDoAvatar = <String>[
  'Não há modelo importado (glTF, OBJ) nem motor 3D de terceiros: a malha é '
      'gerada por revolução do perfil e pintada no próprio Flutter.',
  'A boca agora segue os visemas do texto falado, quando a tela recebe o '
      'texto. Sem texto, a boca segue o ritmo do estado “falando”.',
  'O avatar não fala, não ouve e não grava nada; nenhum quadro sai do aparelho.',
  'É um busto estilizado, não um rosto com semelhança de pessoa real.',
];
