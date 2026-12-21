import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/ilha.dart';
import '../ui_common.dart';
import 'ilha_service.dart';

/// Tela de personalização da ilha dinâmica: posição, tamanho, borda azul,
/// opacidade, o que aparece (hora, música, notificações, voz) e o ritmo.
///
/// A ilha em si é nativa (`JarvisIlha.kt`). Cada mudança é gravada e reaplicada
/// na hora; fora do Android a escolha fica salva e a tela avisa.
class IlhaDinamicaPage extends StatefulWidget {
  const IlhaDinamicaPage({super.key});

  @override
  State<IlhaDinamicaPage> createState() => _IlhaDinamicaPageState();
}

class _IlhaDinamicaPageState extends State<IlhaDinamicaPage> {
  bool carregando = true;
  bool ativo = false;
  bool permissao = true;
  ConfigIlha config = const ConfigIlha();
  EstadoDaIlha estado = const EstadoDaIlha();
  String aviso = '';

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(_carregar));
  }

  Future<void> _carregar() async {
    await IlhaConfigStore.carregar();
    var ligado = IlhaConfigStore.ativo;
    var permitido = true;
    var atual = const EstadoDaIlha();
    try {
      atual = await IlhaControle.estado();
      ligado = atual.ativo || IlhaConfigStore.ativo;
      permitido = atual.permissao;
    } catch (_) {
      // Fora do Android a ilha não existe; a tela continua mostrando o salvo.
    }
    if (!mounted) return;
    setState(() {
      ativo = ligado;
      permissao = permitido;
      config = IlhaConfigStore.config;
      estado = atual;
      carregando = false;
    });
  }

  Future<void> _alternar(bool ligar) async {
    try {
      final resultado = ligar
          ? await IlhaControle.mostrar(config: config)
          : await IlhaControle.esconder();
      await IlhaConfigStore.definir(ligar && resultado.ativo);
      if (!mounted) return;
      setState(() {
        ativo = resultado.ativo;
        permissao = resultado.permissao;
        estado = resultado;
        aviso = ligar && !resultado.ativo
            ? (resultado.motivo == 'sem_permissao'
                ? 'A ilha precisa de “Exibir sobre outros apps”.'
                : 'O Android não abriu a ilha.')
            : '';
      });
    } catch (_) {
      if (!mounted) return;
      await IlhaConfigStore.definir(ligar);
      if (!mounted) return;
      setState(() {
        ativo = ligar;
        aviso = 'Este aparelho não expõe a ilha dinâmica; a escolha fica salva.';
      });
    }
  }

  Future<void> _salvar(ConfigIlha nova) async {
    final limpa = nova.normalizada();
    setState(() => config = limpa);
    final aplicou = await IlhaConfigStore.salvarEAplicar(limpa);
    if (!mounted) return;
    if (!aplicou && ativo) {
      setState(() => aviso =
          'Personalização salva; a ilha vai usá-la quando abrir no Android.');
    }
  }

  Future<void> _testarGlitch(int nivel) async {
    try {
      await IlhaControle.glitch(nivel);
    } catch (_) {}
  }

  Future<void> _testarReparo() async {
    try {
      await IlhaControle.reparo(ativo: true, nivel: 2);
      await Future<void>.delayed(const Duration(milliseconds: 4800));
      await IlhaControle.reparo(ativo: false, nivel: 0);
      await IlhaControle.glitch(0);
    } catch (_) {}
  }

  Widget _slider({
    required String chave,
    required String rotulo,
    required double valor,
    required double min,
    required double max,
    required int divisoes,
    required String Function(double) texto,
    required ConfigIlha Function(double) aoMudar,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$rotulo · ${texto(valor)}',
              style: const TextStyle(fontSize: 12)),
          Slider(
            key: ValueKey(chave),
            value: valor.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisoes,
            activeColor: cyan,
            label: texto(valor),
            onChanged: (v) => setState(() => config = aoMudar(v)),
            onChangeEnd: (v) => unawaited(_salvar(aoMudar(v))),
          ),
        ],
      );

  Widget _interruptor({
    required String chave,
    required String titulo,
    String? subtitulo,
    required bool valor,
    required ConfigIlha Function(bool) aoMudar,
  }) =>
      SwitchListTile(
        key: ValueKey(chave),
        contentPadding: EdgeInsets.zero,
        value: valor,
        onChanged: carregando ? null : (v) => unawaited(_salvar(aoMudar(v))),
        activeThumbColor: cyan,
        title: Text(titulo, style: const TextStyle(fontSize: 13)),
        subtitle: subtitulo == null
            ? null
            : Text(subtitulo,
                style: TextStyle(color: muted, fontSize: 10.5, height: 1.4)),
      );

  Widget _previa() => Container(
        height: 268,
        key: const ValueKey('ilha-previa'),
        decoration: BoxDecoration(
          color: const Color(0xFF03080F),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cyan.withValues(alpha: .18)),
        ),
        clipBehavior: Clip.antiAlias,
        child: CustomPaint(
          painter: _PintorPreviaIlha(config: config),
          child: const SizedBox.expand(),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Ilha dinâmica', style: TextStyle(fontSize: 15)),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Eyebrow('ILHA DINÂMICA'),
              const SizedBox(height: 8),
              const Text('A pílula do JARVIS, onde você quiser',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w300)),
              const SizedBox(height: 7),
              Text(
                'Bordas azuis, relógio, música com controles, a última '
                'notificação e ações rápidas (lanterna, Spotify, mudo do '
                'microfone e abrir o JARVIS), por cima dos outros apps. Fique no topo, na base ou '
                'nas laterais. Toque para abrir, deslize para trocar de página '
                'e arraste a ilha recolhida se ela estiver móvel.',
                style: TextStyle(color: muted, height: 1.5, fontSize: 12),
              ),
              const SizedBox(height: 12),
              _previa(),
              const SizedBox(height: 8),
              Text(
                'Prévia no app. No sistema ela aparece na posição e no tamanho '
                'escolhidos abaixo.',
                style: TextStyle(color: muted, fontSize: 11),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                key: const ValueKey('ilha-ativo'),
                contentPadding: EdgeInsets.zero,
                value: ativo,
                onChanged: carregando ? null : _alternar,
                activeThumbColor: cyan,
                title: const Text('Mostrar sobre os outros apps',
                    style: TextStyle(fontSize: 14)),
                subtitle: Text(
                  ativo
                      ? 'Ligada · ${paginasDaIlha(config).length} páginas'
                      : 'Desligada',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
              ),
              if (!permissao)
                TextButton.icon(
                  key: const ValueKey('ilha-permissao'),
                  onPressed: () async {
                    try {
                      await IlhaControle.abrirAjusteSobreposicao();
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.layers_rounded, size: 16),
                  label: const Text('Autorizar “Exibir sobre outros apps”'),
                ),
              if (aviso.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(aviso,
                      key: const ValueKey('ilha-aviso'),
                      style: const TextStyle(
                          color: Color(0xFFFFC66D), fontSize: 11)),
                ),
              const SizedBox(height: 4),
              Text('Posição na tela', style: TextStyle(color: muted, fontSize: 11)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final posicao in PosicaoIlha.values)
                    ChoiceChip(
                      key: ValueKey('ilha-pos-${posicao.name}'),
                      selected: config.posicao == posicao,
                      onSelected: (_) => unawaited(_salvar(
                          config.copyWith(posicao: posicao))),
                      label: Text(posicao.rotulo,
                          style: const TextStyle(fontSize: 11)),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              _interruptor(
                chave: 'ilha-movel',
                titulo: 'Ilha móvel',
                subtitulo: 'Arraste a ilha recolhida para qualquer lugar da '
                    'tela. Desligado, ela fica presa na posição escolhida.',
                valor: config.movel,
                aoMudar: (v) => config.copyWith(movel: v),
              ),
              const SizedBox(height: 8),
              const Eyebrow('TAMANHO E BORDA'),
              _slider(
                chave: 'ilha-largura',
                rotulo: 'Largura',
                valor: config.largura,
                min: ConfigIlha.larguraMin,
                max: ConfigIlha.larguraMax,
                divisoes: 20,
                texto: (v) => '${v.round()} dp',
                aoMudar: (v) => config.copyWith(largura: v),
              ),
              _slider(
                chave: 'ilha-altura',
                rotulo: 'Altura recolhida',
                valor: config.altura,
                min: ConfigIlha.alturaMin,
                max: ConfigIlha.alturaMax,
                divisoes: 16,
                texto: (v) => '${v.round()} dp',
                aoMudar: (v) => config.copyWith(altura: v),
              ),
              _slider(
                chave: 'ilha-altura-expandida',
                rotulo: 'Altura aberta',
                valor: config.alturaExpandida,
                min: ConfigIlha.alturaExpandidaMin,
                max: ConfigIlha.alturaExpandidaMax,
                divisoes: 26,
                texto: (v) => '${v.round()} dp',
                aoMudar: (v) => config.copyWith(alturaExpandida: v),
              ),
              _slider(
                chave: 'ilha-raio',
                rotulo: 'Raio dos cantos',
                valor: config.raio,
                min: ConfigIlha.raioMin,
                max: ConfigIlha.raioMax,
                divisoes: 16,
                texto: (v) => '${v.round()} dp',
                aoMudar: (v) => config.copyWith(raio: v),
              ),
              _slider(
                chave: 'ilha-opacidade',
                rotulo: 'Opacidade do fundo',
                valor: config.opacidade,
                min: ConfigIlha.opacidadeMin,
                max: ConfigIlha.opacidadeMax,
                divisoes: 13,
                texto: (v) => '${(v * 100).round()}%',
                aoMudar: (v) => config.copyWith(opacidade: v),
              ),
              _slider(
                chave: 'ilha-borda',
                rotulo: 'Espessura da borda',
                valor: config.bordaEspessura,
                min: ConfigIlha.bordaEspessuraMin,
                max: ConfigIlha.bordaEspessuraMax,
                divisoes: 10,
                texto: (v) => '${v.toStringAsFixed(1)} dp',
                aoMudar: (v) => config.copyWith(bordaEspessura: v),
              ),
              _slider(
                chave: 'ilha-brilho',
                rotulo: 'Brilho da borda',
                valor: config.brilhoBorda,
                min: ConfigIlha.brilhoBordaMin,
                max: ConfigIlha.brilhoBordaMax,
                divisoes: 10,
                texto: (v) => '${(v * 100).round()}%',
                aoMudar: (v) => config.copyWith(brilhoBorda: v),
              ),
              _slider(
                chave: 'ilha-auto-recolher',
                rotulo: 'Recolher sozinha depois de',
                valor: config.autoRecolher,
                min: ConfigIlha.autoRecolherMin,
                max: ConfigIlha.autoRecolherMax,
                divisoes: 18,
                texto: (v) => '${v.round()} s',
                aoMudar: (v) => config.copyWith(autoRecolher: v),
              ),
              const SizedBox(height: 4),
              const Eyebrow('CONTEÚDO'),
              _interruptor(
                chave: 'ilha-hora',
                titulo: 'Mostrar relógio',
                valor: config.mostrarHora,
                aoMudar: (v) => config.copyWith(mostrarHora: v),
              ),
              _interruptor(
                chave: 'ilha-midia',
                titulo: 'Mostrar música e controles',
                subtitulo: 'Tocar, pausar, próxima e anterior pela sessão de mídia.',
                valor: config.mostrarMidia,
                aoMudar: (v) => config.copyWith(mostrarMidia: v),
              ),
              _interruptor(
                chave: 'ilha-notificacoes',
                titulo: 'Mostrar notificações',
                subtitulo: 'A ilha abre com a última notificação e volta a '
                    'recolher sozinha. Toque nela para abrir o app de origem. '
                    'Precisa do acesso a notificações.',
                valor: config.mostrarNotificacoes,
                aoMudar: (v) => config.copyWith(mostrarNotificacoes: v),
              ),
              _interruptor(
                chave: 'ilha-voz',
                titulo: 'Mostrar estado da voz',
                subtitulo: 'Ondas quando o JARVIS está ouvindo, pensando ou falando.',
                valor: config.mostrarVoz,
                aoMudar: (v) => config.copyWith(mostrarVoz: v),
              ),
              const SizedBox(height: 4),
              const Eyebrow('AÇÕES RÁPIDAS'),
              _interruptor(
                chave: 'ilha-acoes',
                titulo: 'Mostrar ações rápidas',
                subtitulo: 'Página com botões para ligar a lanterna, abrir o '
                    'Spotify tocando, mudar o microfone e abrir o JARVIS.',
                valor: config.mostrarAcoes,
                aoMudar: (v) => config.copyWith(mostrarAcoes: v),
              ),
              _interruptor(
                chave: 'ilha-acao-lanterna',
                titulo: 'Lanterna',
                subtitulo: 'Liga e desliga a lanterna do aparelho.',
                valor: config.acaoLanterna,
                aoMudar: (v) => config.copyWith(acaoLanterna: v),
              ),
              _interruptor(
                chave: 'ilha-acao-musica',
                titulo: 'Música (Spotify)',
                subtitulo: 'Abre o Spotify e manda tocar a música.',
                valor: config.acaoMusica,
                aoMudar: (v) => config.copyWith(acaoMusica: v),
              ),
              _interruptor(
                chave: 'ilha-acao-microfone',
                titulo: 'Microfone (mudo / desmute)',
                subtitulo: 'Toque para mudar o microfone. Enquanto estiver '
                    'mudo, o JARVIS não escuta nem fala; ele só volta a ouvir '
                    'quando você desmutar.',
                valor: config.acaoMicrofone,
                aoMudar: (v) => config.copyWith(acaoMicrofone: v),
              ),
              _interruptor(
                chave: 'ilha-acao-jarvis',
                titulo: 'Abrir JARVIS',
                subtitulo: 'Abre o app do JARVIS.',
                valor: config.acaoJarvis,
                aoMudar: (v) => config.copyWith(acaoJarvis: v),
              ),
              const SizedBox(height: 4),
              const Eyebrow('MOVIMENTO E COR'),
              _interruptor(
                chave: 'ilha-animacoes',
                titulo: 'Animações da ilha',
                subtitulo: 'Abrir e fechar suavemente e o brilho da borda.',
                valor: config.animacoes,
                aoMudar: (v) => config.copyWith(animacoes: v),
              ),
              _interruptor(
                chave: 'ilha-pulsar',
                titulo: 'Pulsar com a música',
                valor: config.pulsarComMusica,
                aoMudar: (v) => config.copyWith(pulsarComMusica: v),
              ),
              _interruptor(
                chave: 'ilha-expandir',
                titulo: 'Abrir com um toque',
                subtitulo: 'Desligado, só notificação, música e voz abrem a ilha.',
                valor: config.expandirAoTocar,
                aoMudar: (v) => config.copyWith(expandirAoTocar: v),
              ),
              _interruptor(
                chave: 'ilha-persona',
                titulo: 'Seguir a cor da persona',
                subtitulo: 'Azul no JARVIS e vermelho no ULTRON. Desligado, '
                    'a borda fica azul mesmo no modo ULTRON.',
                valor: config.seguirPersona,
                aoMudar: (v) => config.copyWith(seguirPersona: v),
              ),
              const SizedBox(height: 6),
              const Eyebrow('TESTE'),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  OutlinedButton(
                    key: const ValueKey('ilha-testar-glitch1'),
                    onPressed: ativo ? () => unawaited(_testarGlitch(1)) : null,
                    child: const Text('Glitch 1'),
                  ),
                  OutlinedButton(
                    key: const ValueKey('ilha-testar-glitch2'),
                    onPressed: ativo ? () => unawaited(_testarGlitch(2)) : null,
                    child: const Text('Glitch 2'),
                  ),
                  OutlinedButton(
                    key: const ValueKey('ilha-testar-reparo'),
                    onPressed: ativo ? () => unawaited(_testarReparo()) : null,
                    child: const Text('Reparo'),
                  ),
                  TextButton(
                    key: const ValueKey('ilha-restaurar'),
                    onPressed: carregando
                        ? null
                        : () => unawaited(_salvar(const ConfigIlha())),
                    child: const Text('Restaurar padrão'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'A ilha aparece por cima dos outros apps e funciona sem o app '
                'aberto. O terminal de reparo do ULTRON também é desenhado nela.',
                style: TextStyle(color: muted, fontSize: 11, height: 1.5),
              ),
            ],
          ),
        ),
      );
}

/// Prévia dentro do app com o mesmo desenho da ilha nativa: reator arc, nome
/// espaçado, moldura de HUD, relógio, música com controles e a página aberta.
class _PintorPreviaIlha extends CustomPainter {
  _PintorPreviaIlha({required this.config});

  final ConfigIlha config;

  static const Color _ciano = Color(0xFF55DFFF);
  static const Color _base = Color(0xFF08101C);
  static const Color _clara = Color(0xFFE8F8FF);
  static const Color _suave = Color(0xFF96C4DA);

  @override
  void paint(Canvas canvas, Size size) {
    // Fundo com grade discreta de HUD.
    final grade = Paint()
      ..color = _ciano.withValues(alpha: .04)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 18) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grade);
    }
    for (double y = 0; y < size.height; y += 18) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grade);
    }

    final recolhida = config.altura;
    final aberta = config.alturaExpandida;
    final escalaAltura = (size.height - 44) / (recolhida + aberta + 16);
    final escala = math.min(
        1.0, math.min((size.width - 28) / config.largura, escalaAltura));
    final largura = config.largura * escala;

    final topoRecolhida = 14.0;
    final rectRecolhida = Rect.fromLTWH(
        (size.width - largura) / 2, topoRecolhida, largura, recolhida * escala);
    _desenharRecolhida(canvas, rectRecolhida, escala);

    final topoAberta = rectRecolhida.bottom + 14;
    final rectAberta = Rect.fromLTWH((size.width - largura) / 2, topoAberta,
        largura, aberta * escala);
    _desenharAberta(canvas, rectAberta, escala);
  }

  void _pilula(Canvas canvas, Rect r, double raio, Paint p) =>
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(raio)), p);

  Path _caminhoPilula(Rect r, double raio) => Path()
    ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(raio)));

  void _fundoEPincel(Canvas canvas, Rect r, double raio) {
    canvas.save();
    canvas.clipPath(_caminhoPilula(r, raio));
    final opacidade = config.opacidade.clamp(0.35, 1.0);
    _pilula(
        canvas,
        r,
        raio,
        Paint()..color = _base.withValues(alpha: opacidade));
    _pilula(
        canvas,
        r,
        raio,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _ciano.withValues(alpha: .10),
              _ciano.withValues(alpha: .02),
              _ciano.withValues(alpha: 0),
              _ciano.withValues(alpha: .04),
            ],
            stops: const [0, .35, .80, 1],
          ).createShader(r));
    canvas.restore();

    final double forcaBrilho = config.brilhoBorda.clamp(0.0, 1.0).toDouble();
    final double espessura = config.bordaEspessura.clamp(0.6, 5.0).toDouble();
    if (forcaBrilho > 0.01) {
      final caixa = r.deflate(espessura / 2 + 0.5);
      final double raioBorda = math.max(0.0, raio - espessura / 2).toDouble();
      // Resplandor difuso + halo próximo: brilho azul forte.
      _pilula(
          canvas,
          caixa,
          raioBorda,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = espessura + 3
            ..color = _ciano.withValues(alpha: .85 * forcaBrilho)
            ..maskFilter =
                MaskFilter.blur(BlurStyle.normal, 6 + espessura * 1.6));
      _pilula(
          canvas,
          caixa,
          raioBorda,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = espessura + 1.5
            ..color = _ciano.withValues(alpha: .55 * forcaBrilho)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8));
    }
    _pilula(
        canvas,
        r.deflate(espessura / 2 + 0.5),
        math.max(0.0, raio - espessura / 2).toDouble(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = espessura
          ..color = _ciano.withValues(alpha: math.max(.55, forcaBrilho)));
  }

  void _cantos(Canvas canvas, Rect r, double raio) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.square
      ..color = _ciano.withValues(alpha: .5);
    const folga = 4.0;
    const comp = 7.0;
    final l = r.left;
    final t = r.top;
    final rr = r.right;
    final b = r.bottom;
    canvas.drawLine(Offset(l + folga, t + raio + 2),
        Offset(l + folga, t + folga + comp), p);
    canvas.drawLine(
        Offset(l + folga, t + folga), Offset(l + folga + comp, t + folga), p);
    canvas.drawLine(Offset(rr - folga, t + raio + 2),
        Offset(rr - folga, t + folga + comp), p);
    canvas.drawLine(Offset(rr - folga, t + folga),
        Offset(rr - folga - comp, t + folga), p);
    canvas.drawLine(Offset(l + folga, b - raio - 2),
        Offset(l + folga, b - folga - comp), p);
    canvas.drawLine(
        Offset(l + folga, b - folga), Offset(l + folga + comp, b - folga), p);
    canvas.drawLine(Offset(rr - folga, b - raio - 2),
        Offset(rr - folga, b - folga - comp), p);
    canvas.drawLine(Offset(rr - folga, b - folga),
        Offset(rr - folga - comp, b - folga), p);
  }

  void _reator(Canvas canvas, Offset c, double raio) {
    canvas.drawCircle(
        c,
        raio * 2.4,
        Paint()
          ..shader = RadialGradient(colors: [
            _ciano.withValues(alpha: .78),
            _ciano.withValues(alpha: .26),
            _ciano.withValues(alpha: 0),
          ], stops: const [
            0,
            .5,
            1,
          ]).createShader(Rect.fromCircle(center: c, radius: raio * 2.4)));
    final anel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    anel
      ..color = _ciano.withValues(alpha: .42)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(c, raio, anel);
    anel
      ..color = _ciano
      ..strokeWidth = math.max(1.8, raio * .24);
    final caixa = Rect.fromCircle(center: c, radius: raio);
    for (int i = 0; i < 3; i++) {
      canvas.drawArc(caixa, 0.35 + i * 2.094, 0.80, false, anel);
    }
    anel
      ..strokeWidth = 1
      ..color = _ciano.withValues(alpha: .75);
    canvas.drawCircle(c, raio * .62, anel);
    canvas.drawArc(
        Rect.fromCircle(center: c, radius: raio * .62), -0.4, 2.6, false, anel);
    canvas.drawCircle(c, raio * .44, Paint()..color = _ciano.withValues(alpha: .35));
    canvas.drawCircle(c, raio * .30, Paint()..color = _ciano);
    canvas.drawCircle(
        c, raio * .12, Paint()..color = const Color(0xF2FFFFFF));
  }

  void _texto(
    Canvas canvas,
    String texto,
    Offset posicao,
    TextStyle estilo, {
    double? maxWidth,
    double? espaco,
    TextAlign alinhamento = TextAlign.left,
  }) {
    final pintor = TextPainter(
      text: TextSpan(
          text: texto,
          style: estilo.copyWith(letterSpacing: espaco ?? estilo.letterSpacing)),
      textDirection: TextDirection.ltr,
      textAlign: alinhamento,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth ?? double.infinity);
    pintor.paint(canvas, posicao);
  }

  void _barras(Canvas canvas, Offset centro, double tempo, {int total = 4}) {
    final p = Paint()..color = _ciano;
    for (int i = 0; i < total; i++) {
      final altura = 2.2 + 4.6 * math.sin(tempo + i * .9).abs();
      final x = centro.dx + (i - (total - 1) / 2) * 4.4;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(x - 1.1, centro.dy - altura, x + 1.1,
                  centro.dy + altura),
              const Radius.circular(1.1)),
          p);
    }
  }

  void _desenharRecolhida(Canvas canvas, Rect r, double escala) {
    final raio = math.min(config.raio * escala, r.height / 2);
    _fundoEPincel(canvas, r, raio);
    final cy = r.center.dy;
    final margem = 12.0 * escala;
    final raioReator = math.min(8.5 * escala, r.height * .24);
    _reator(canvas, Offset(r.left + margem + raioReator, cy), raioReator);

    final xTexto = r.left + margem + raioReator * 2 + 8 * escala;
    var direitaLargura = 0.0;
    if (config.mostrarHora) {
      const hora = '12:00';
      final estiloHora = TextStyle(
          color: const Color(0xFFD6F5FF),
          fontSize: 9.2 * escala,
          fontWeight: FontWeight.w700,
          fontFamily: 'monospace');
      final pintor = TextPainter(
          text: TextSpan(text: hora, style: estiloHora),
          textDirection: TextDirection.ltr)
        ..layout();
      pintor.paint(
          canvas,
          Offset(r.right - margem - pintor.width,
              cy - pintor.height / 2));
      direitaLargura = pintor.width + 14 * escala;
      canvas.drawRect(
          Rect.fromLTWH(r.right - margem - direitaLargura,
              cy - r.height * .24, 1, r.height * .48),
          Paint()..color = _ciano.withValues(alpha: .28));
    } else if (config.mostrarMidia) {
      _barras(canvas, Offset(r.right - margem - 8 * escala, cy), 0.9);
      direitaLargura = 26 * escala;
    }

    final disponivel = r.right - margem - direitaLargura - 6 * escala - xTexto;
    _texto(
        canvas,
        'J.A.R.V.I.S.',
        Offset(xTexto, cy - 12 * escala),
        const TextStyle(
            color: _ciano,
            fontSize: 7.6,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace'),
        espaco: 1.15 * escala);
    _texto(
        canvas,
        'SISTEMA ONLINE',
        Offset(xTexto, cy + 0.5 * escala),
        TextStyle(
            color: _suave,
            fontSize: 11.5 * escala,
            fontWeight: FontWeight.w700),
        maxWidth: disponivel < 10 ? 10 : disponivel);
    _cantos(canvas, r, raio);
  }

  void _desenharCabecalho(Canvas canvas, Rect r, double escala) {
    final margem = 14.0 * escala;
    final yCentro = r.top + 21 * escala;
    _reator(canvas, Offset(r.left + margem + 7.5 * escala, yCentro),
        7.0 * escala);
    _texto(
        canvas,
        'J.A.R.V.I.S.',
        Offset(r.left + margem + 20 * escala, r.top + 14 * escala),
        const TextStyle(
            color: _ciano,
            fontSize: 9.2,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace'),
        espaco: 1.35 * escala);
    const paginas = ['MÚSICA', 'NOTIFICAÇÃO', 'RELÓGIO'];
    _texto(
        canvas,
        config.mostrarMidia ? paginas[0] : paginas[2],
        Offset(r.left + margem + 92 * escala, r.top + 16 * escala),
        TextStyle(
            color: _ciano.withValues(alpha: .72),
            fontSize: 7.2 * escala,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace'),
        espaco: .7 * escala);
    // Barras de página à direita.
    double x = r.right - margem;
    final ativa = config.mostrarMidia ? 0 : 2;
    for (int i = 2; i >= 0; i--) {
      final larguraBarra = (i == ativa ? 11.0 : 5.0) * escala;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x - larguraBarra, r.top + 20.2 * escala,
                  larguraBarra, 2.4 * escala),
              Radius.circular(1.2 * escala)),
          Paint()
            ..color = i == ativa ? _ciano : _ciano.withValues(alpha: .32));
      x -= larguraBarra + 3.5 * escala;
    }
    final yLinha = r.top + 37 * escala;
    canvas.drawRect(
        Rect.fromLTWH(r.left + margem, yLinha, r.width - margem * 2, 1),
        Paint()..color = _ciano.withValues(alpha: .22));
    canvas.drawRect(
        Rect.fromLTWH(
            r.left + margem, yLinha - .4 * escala, 26 * escala, 1.8 * escala),
        Paint()..color = _ciano);
    canvas.drawCircle(Offset(r.left + margem + 30 * escala, yLinha + .5 * escala),
        1.3 * escala, Paint()..color = _ciano.withValues(alpha: .6));
  }

  void _botao(Canvas canvas, Offset c, String tipo, double escala) {
    final r = 18.0 * escala;
    canvas.drawCircle(
        c, r, Paint()..color = _ciano.withValues(alpha: .14));
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * escala
          ..color = _ciano.withValues(alpha: .65));
    if (tipo == 'tocar' || tipo == 'pausar') {
      final arco = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6 * escala
        ..color = _ciano.withValues(alpha: .9);
      final caixa = Rect.fromCircle(center: c, radius: 21 * escala);
      canvas.drawArc(caixa, -1.22, 1.57, false, arco);
      canvas.drawArc(caixa, 1.92, 1.57, false, arco);
    }
    final frente = Paint()..color = _ciano;
    final lado = 8.5 * escala;
    if (tipo == 'tocar') {
      final p = Path()
        ..moveTo(c.dx - lado * .55, c.dy - lado)
        ..lineTo(c.dx + lado * .9, c.dy)
        ..lineTo(c.dx - lado * .55, c.dy + lado)
        ..close();
      canvas.drawPath(p, frente);
    } else if (tipo == 'pausar') {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(c.dx - lado * .75, c.dy - lado,
                  c.dx - lado * .2, c.dy + lado),
              const Radius.circular(1)),
          frente);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(c.dx + lado * .2, c.dy - lado, c.dx + lado * .75,
                  c.dy + lado),
              const Radius.circular(1)),
          frente);
    } else {
      final sentido = tipo == 'anterior' ? -1.0 : 1.0;
      for (int parte = 0; parte < 2; parte++) {
        final base = c.dx + sentido * (parte * lado * .9 - sentido * lado * .45);
        final p = Path();
        if (sentido > 0) {
          p
            ..moveTo(base - lado * .55, c.dy - lado * .9)
            ..lineTo(base + lado * .45, c.dy)
            ..lineTo(base - lado * .55, c.dy + lado * .9);
        } else {
          p
            ..moveTo(base + lado * .55, c.dy - lado * .9)
            ..lineTo(base - lado * .45, c.dy)
            ..lineTo(base + lado * .55, c.dy + lado * .9);
        }
        canvas.drawPath(p..close(), frente);
      }
    }
  }

  void _desenharAberta(Canvas canvas, Rect r, double escala) {
    final raio = math.min(config.raio * escala, 20 * escala);
    _fundoEPincel(canvas, r, raio);
    _desenharCabecalho(canvas, r, escala);
    final margem = 16.0 * escala;
    if (config.mostrarMidia) {
      _texto(canvas, 'Luzes da Cidade', Offset(r.left + margem, r.top + 47 * escala),
          TextStyle(
              color: _clara,
              fontSize: 14 * escala,
              fontWeight: FontWeight.w700),
          maxWidth: r.width - margem * 2);
      _texto(canvas, 'ORBITAL', Offset(r.left + margem, r.top + 68 * escala),
          TextStyle(
              color: _suave,
              fontSize: 10.5 * escala,
              fontWeight: FontWeight.w500),
          maxWidth: r.width - margem * 2);
      // Onda de música.
      final ondaY = r.bottom - 60 * escala;
      final larguraOnda = math.min(r.width - margem * 2, 120 * escala);
      const barras = 21;
      for (int i = 0; i < barras; i++) {
        final fator = 1 - (i - (barras - 1) / 2).abs() / ((barras - 1) / 2);
        final oscilacao = .45 + .55 * math.sin(1.3 + i * .55).abs();
        final altura =
            1.2 * escala + 4.6 * escala * fator * (fator == 0 ? .4 : oscilacao);
        final x = r.center.dx - larguraOnda / 2 + larguraOnda * i / (barras - 1);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTRB(x - .9 * escala, ondaY - altura,
                    x + .9 * escala, ondaY + altura),
                Radius.circular(escala)),
            Paint()..color = _ciano.withValues(alpha: .65));
      }
      final cy = r.bottom - 26 * escala;
      _botao(canvas, Offset(r.center.dx - 62 * escala, cy), 'anterior', escala);
      _botao(canvas, Offset(r.center.dx, cy), 'pausar', escala);
      _botao(canvas, Offset(r.center.dx + 62 * escala, cy), 'proxima', escala);
    } else {
      _texto(canvas, '12:00', Offset(r.left + margem, r.top + 50 * escala),
          TextStyle(
              color: _clara,
              fontSize: 30 * escala,
              fontWeight: FontWeight.w700),
          maxWidth: r.width - margem * 2,
          alinhamento: TextAlign.center);
      _texto(canvas, 'SEX, 19 DE DEZ', Offset(r.left + margem, r.top + 96 * escala),
          TextStyle(
              color: _ciano,
              fontSize: 8.2 * escala,
              fontWeight: FontWeight.w700,
              fontFamily: 'monospace'),
          maxWidth: r.width - margem * 2,
          espaco: escala,
          alinhamento: TextAlign.center);
      canvas.drawRect(
          Rect.fromLTWH(r.left + 40 * escala, r.bottom - 22 * escala,
              r.width - 80 * escala, 1),
          Paint()..color = _ciano.withValues(alpha: .22));
      canvas.drawCircle(Offset(r.center.dx, r.bottom - 21.5 * escala),
          1.6 * escala, Paint()..color = _ciano.withValues(alpha: .8));
    }
    _cantos(canvas, r, raio);
  }

  @override
  bool shouldRepaint(covariant _PintorPreviaIlha old) =>
      old.config.paraMapa().toString() != config.paraMapa().toString();
}
