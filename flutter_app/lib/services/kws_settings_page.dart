import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../core/ativacao_sensibilidade.dart';
import '../core/calibracao_ativacao.dart';
import '../core/estado_voz.dart';
import '../core/hotword_portugues.dart';
import '../core/hotword_ultron.dart';
import '../core/persona.dart';
import '../ui_common.dart' show jarvisPalmaController;
import 'hotword_store.dart';
import 'kws_controller.dart';
import 'palma_service.dart';
import 'persona_store.dart';
import 'kws_bridge.dart';
import 'voz_externa_page.dart';
import 'voz_jarvis.dart';

class KwsSettingsPage extends StatefulWidget {
  const KwsSettingsPage(
      {super.key,
      this.controller,
      this.hotwordStore,
      this.persona,
      this.palma});
  final KwsController? controller;
  final PreferenciasHotword? hotwordStore;

  /// Controlador da palma; nulo usa o controlador único do app.
  final PalmaController? palma;

  /// Persona das frases; nulo segue a persona ativa do app.
  final Persona? persona;

  @override
  State<KwsSettingsPage> createState() => _KwsSettingsPageState();
}

class _KwsSettingsPageState extends State<KwsSettingsPage> {
  late final KwsController controller;
  late final bool ownsController;
  late PreferenciasHotword hotwordStore;
  late final PalmaController palma;
  late Persona _persona;
  Set<String> _hotword = <String>{};
  bool _hotwordCarregada = false;
  double? _sensibilidadeLocal;

  /// Calibração em andamento; nulo quando ninguém está calibrando.
  CalibracaoAtivacao? _calibracao;
  StreamSubscription<KwsCommandEvent>? _calibracaoSub;
  Timer? _janelaCalibracao;

  /// Estado do motor de síntese lido do Android, para dizer se a voz existe.
  Map<Object?, Object?> _vozStatus = const {};
  bool _vozLida = false;

  int get _sensibilidade =>
      _sensibilidadeLocal?.round() ??
      AtivacaoSensibilidade.comPasso(controller.sensibilidade);

  bool get _ehUltron => _persona == Persona.ultron;

  List<VarianteHotword> get _variantes =>
      _ehUltron ? HotwordUltron.variantes : HotwordPortugues.variantes;

  Map<String, String> get _grupos =>
      _ehUltron ? HotwordUltron.grupos : HotwordPortugues.grupos;

  Set<String> get _padrao =>
      _ehUltron ? HotwordUltron.idsPadrao : HotwordPortugues.idsPadrao;

  int get _limite => HotwordPortugues.limite;

  String get _nomeAssistente => _ehUltron ? 'ULTRON' : 'JARVIS';

  String get _fraseAtivacao => _ehUltron ? 'Ultron' : 'Jarvis';

  Set<String> _seguras(Iterable<String> ids) =>
      _ehUltron ? HotwordUltron.seguras(ids) : HotwordPortugues.seguras(ids);

  String _resumo(Set<String> ids) =>
      _ehUltron ? HotwordUltron.resumo(ids) : HotwordPortugues.resumo(ids);

  @override
  void initState() {
    super.initState();
    ownsController = widget.controller == null;
    controller = widget.controller ?? KwsController();
    palma = widget.palma ?? jarvisPalmaController;
    _persona = widget.persona ?? PersonaAtual.atual;
    hotwordStore = widget.hotwordStore ?? HotwordStore(persona: _persona);
    _hotword = _padrao;
    controller.addListener(_refresh);
    palma.addListener(_refresh);
    if (widget.persona == null) {
      PersonaAtual.mudancas.addListener(_aoMudarPersona);
    }
    if (ownsController) unawaited(controller.initialize());
    unawaited(palma.carregar());
    unawaited(_carregarHotword());
    unawaited(_lerVoz());
  }

  /// Troca a lista de frases quando a persona muda com a tela aberta.
  void _aoMudarPersona() {
    if (!mounted) return;
    final nova = PersonaAtual.atual;
    if (nova == _persona) return;
    setState(() {
      _persona = nova;
      _hotword = _padrao;
      _hotwordCarregada = false;
    });
    if (widget.hotwordStore == null) {
      hotwordStore = HotwordStore(persona: _persona);
    }
    unawaited(_carregarHotword());
  }

  Future<void> _carregarHotword() async {
    final ids = await hotwordStore.carregar();
    if (!mounted) return;
    setState(() {
      _hotword = ids;
      _hotwordCarregada = true;
    });
  }

  /// Liga/desliga uma frase e aplica na hora no detector.
  Future<void> _alternarHotword(VarianteHotword variante, bool ligada) async {
    final nova = {..._hotword};
    if (ligada) {
      nova.add(variante.id);
    } else {
      nova.remove(variante.id);
    }
    if (nova.isEmpty) {
      // Sem nenhuma frase o motor volta ao conjunto empacotado no APK; a tela
      // não finge que a escuta ficou muda.
      _avisar('Deixe pelo menos uma frase ligada para o $_nomeAssistente continuar ouvindo.');
      return;
    }
    if (nova.length > _limite) {
      _avisar('O detector aceita até $_limite frases ao mesmo tempo.');
      return;
    }
    setState(() => _hotword = _seguras(nova));
    final gravadas = await hotwordStore.gravar(_hotword);
    if (!mounted) return;
    setState(() => _hotword = gravadas);
    await controller.aplicarHotword();
    if (!mounted) return;
    setState(() {});
    final status = controller.status;
    _avisar(status.hotword > 0
        ? '${_resumo(gravadas)} · detector religado com ${status.hotword} frases.'
        : 'Frases gravadas. O detector as usa na próxima escuta.');
  }

  /// Liga/desliga "Acordar com uma palma" e arma na hora se não houver conflito.
  Future<void> _alternarPalma(bool valor) async {
    await palma.definirLigada(valor);
    if (!mounted) return;
    final status = controller.status;
    await palma.atualizar(
      ocupado: false,
      wakeLigado: status.listening,
      escutaGroqLigada: false,
      mudo: status.mudo,
    );
    if (!mounted) return;
    setState(() {});
    _avisar(valor
        ? (palma.armada
            ? 'Palma ligada: microfone em espera de uma palma.'
            : 'Palma ligada. Ela espera a palavra de ativação e a escuta pela Groq pararem.')
        : 'Palma desligada.');
  }

  void _avisar(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensagem)));
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    // O KWS ou o mudo mudou: a palma solta ou volta a esperar na hora.
    final status = controller.status;
    unawaited(palma.atualizar(
      ocupado: false,
      wakeLigado: status.listening,
      escutaGroqLigada: false,
      mudo: status.mudo,
    ));
  }

  @override
  void dispose() {
    _janelaCalibracao?.cancel();
    _calibracaoSub?.cancel();
    if (widget.persona == null) {
      PersonaAtual.mudancas.removeListener(_aoMudarPersona);
    }
    controller.removeListener(_refresh);
    palma.removeListener(_refresh);
    if (ownsController) controller.dispose();
    super.dispose();
  }

  /// Lê o motor de síntese uma vez e deixa o plano de fala sabendo.
  ///
  /// É o que impede a resposta de ser “engolida” em silêncio: com `ready`
  /// falso, o plano explica que falta motor/voz em vez de devolver nada.
  Future<void> _lerVoz() async {
    final status = await const VozJarvis().status();
    if (!mounted) return;
    setState(() {
      _vozStatus = status;
      _vozLida = true;
    });
    final erro = (status['error'] ?? '').toString();
    final disponivel = status['available'] == true;
    // "Disponível" sem erro conta como pronto: a síntese inicia na primeira
    // fala. "Indisponível" ou com erro é o caso em que o plano precisa avisar.
    EstadoVoz.aplicar(EstadoVoz.atual.copiarCom(
      motorPronto: status['ready'] == true || (disponivel && erro.isEmpty),
      motorErro: erro,
    ));
  }

  /// Calibração guiada: três tentativas falando “Jarvis”.
  ///
  /// O detector é um modelo inglês lendo português; o limiar bom depende da
  /// voz de cada um. Aqui a tela conta quantas tentativas o detector acordou e
  /// sugere o valor — sem prometer acerto que o microfone não deu.
  Future<void> _iniciarCalibracao() async {
    if (_calibracao != null) return;
    final antes = controller.status;
    if (!antes.available || !antes.ok) {
      // Sem detector funcionando, três tentativas falhariam e a tela ainda
      // mandaria subir a sensibilidade — conselho errado para quem está sem
      // permissão, sem plugin ou com falha de JNI.
      final motivo = antes.error.isNotEmpty ? antes.error : antes.detail;
      _avisar('O detector de palavra de ativação não está disponível: $motivo');
      return;
    }
    await _run(controller.start);
    if (!mounted) return;
    if (!controller.status.listening) {
      final motivo = controller.status.error.isNotEmpty
          ? controller.status.error
          : controller.status.detail;
      _avisar('Não foi possível iniciar o detector para calibrar: $motivo');
      return;
    }
    setState(() {
      _calibracao = CalibracaoAtivacao(
        sensibilidade: _sensibilidade,
        frase: _fraseAtivacao,
      );
    });
    _escutarTentativa();
  }

  void _escutarTentativa() {
    _janelaCalibracao?.cancel();
    _calibracaoSub?.cancel();
    final calibracao = _calibracao;
    if (calibracao == null || calibracao.concluida) return;
    _calibracaoSub = KwsController.commandBus.listen((evento) {
      if (evento.type == 'wake') _registrarTentativa(true);
    });
    _janelaCalibracao =
        Timer(const Duration(seconds: 8), () => _registrarTentativa(false));
  }

  void _registrarTentativa(bool detectado) {
    final calibracao = _calibracao;
    if (calibracao == null || calibracao.concluida) return;
    _janelaCalibracao?.cancel();
    _janelaCalibracao = null;
    _calibracaoSub?.cancel();
    _calibracaoSub = null;
    if (!calibracao.registrar(detectado: detectado)) return;
    if (!mounted) return;
    setState(() {});
    if (!calibracao.concluida) _escutarTentativa();
  }

  void _cancelarCalibracao() {
    _janelaCalibracao?.cancel();
    _calibracaoSub?.cancel();
    _janelaCalibracao = null;
    _calibracaoSub = null;
    if (!mounted) return;
    setState(() => _calibracao = null);
  }

  /// Grava a sensibilidade sugerida — só depois de o Android confirmar.
  Future<void> _aplicarSugestao() async {
    final valor = _calibracao?.sugerida;
    if (valor == null) return;
    final salvo = await controller.definirSensibilidade(valor);
    if (!mounted) return;
    setState(() {
      _sensibilidadeLocal = null;
      _calibracao = null;
    });
    _avisar(salvo.sensibilidade == AtivacaoSensibilidade.comPasso(valor)
        ? 'Sensibilidade ${salvo.sensibilidade}% gravada no detector.'
        : 'Não foi possível gravar a sensibilidade: ${salvo.detail}');
  }

  /// Cartão da calibração: convite, tentativa em andamento e resultado.
  Widget _calibracaoCard(ColorScheme colors) {
    final calibracao = _calibracao;
    return Container(
      key: const ValueKey('calibracao-ativacao'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: colors.surfaceContainerHighest.withValues(alpha: .32),
        border: Border.all(color: colors.primary.withValues(alpha: .28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.record_voice_over_rounded,
                size: 20, color: colors.primary),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Calibrar falando',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ]),
          const SizedBox(height: 6),
          if (calibracao == null) ...[
            Text(
              'Três tentativas falando “$_fraseAtivacao” do lugar de onde você costuma '
              'chamar. No fim, a sugestão aparece com o porquê — e nada é '
              'gravado sem você tocar em gravar.',
              style:
                  Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const ValueKey('calibracao-iniciar'),
              onPressed: controller.busy ? null : _iniciarCalibracao,
              icon: const Icon(Icons.mic_none_rounded, size: 18),
              label: const Text('Começar calibração'),
            ),
          ] else ...[
            Text(
              calibracao.titulo,
              key: const ValueKey('calibracao-etapa'),
              style: TextStyle(
                  color: colors.primary, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              calibracao.explicacao,
              key: const ValueKey('calibracao-resultado'),
              style:
                  Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
            ),
            if (!calibracao.concluida) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.graphic_eq_rounded, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Fale agora: “$_fraseAtivacao”.',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 12)),
                ),
                TextButton(
                  key: const ValueKey('calibracao-cancelar'),
                  onPressed: _cancelarCalibracao,
                  child: const Text('Cancelar'),
                ),
              ]),
            ] else ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (calibracao.mudaAlgo)
                  FilledButton.icon(
                    key: const ValueKey('calibracao-aplicar'),
                    onPressed: controller.busy ? null : _aplicarSugestao,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text('Gravar '
                        '${AtivacaoSensibilidade.segura(calibracao.sugerida!)}%'),
                  ),
                OutlinedButton.icon(
                  key: const ValueKey('calibracao-repetir'),
                  onPressed: controller.busy
                      ? null
                      : () {
                          _cancelarCalibracao();
                          unawaited(_iniciarCalibracao());
                        },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Repetir'),
                ),
                TextButton(
                  key: const ValueKey('calibracao-fechar'),
                  onPressed: _cancelarCalibracao,
                  child: const Text('Fechar'),
                ),
              ]),
            ],
          ],
        ],
      ),
    );
  }

  /// Diagnóstico curto da voz do aparelho, lido do Android.
  Widget _vozStatusCard(ColorScheme colors) {
    final pronto = _vozStatus['ready'] == true;
    final motor = (_vozStatus['engine'] ?? '').toString();
    final voz = (_vozStatus['voice'] ?? '').toString();
    final erro = (_vozStatus['error'] ?? '').toString();
    final cor = pronto ? const Color(0xFF54D6A0) : colors.error;
    return Container(
      key: const ValueKey('diagnostico-voz'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: colors.surfaceContainerHighest.withValues(alpha: .28),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(pronto ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              color: cor, size: 18),
          const SizedBox(width: 9),
          Text(
            pronto ? 'Voz do aparelho pronta' : 'Voz do aparelho indisponível',
            style: TextStyle(color: cor, fontWeight: FontWeight.w600),
          ),
        ]),
        const SizedBox(height: 5),
        Text(
          motor.isEmpty ? 'motor de síntese não informado' : 'motor: $motor',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (voz.isNotEmpty)
          Text('voz: $voz', style: Theme.of(context).textTheme.bodySmall),
        if (!pronto) ...[
          if (erro.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(erro, style: TextStyle(color: colors.error, fontSize: 12)),
          ],
          const SizedBox(height: 5),
          Text(
            'Sem motor de síntese a resposta fica na tela, em vez de sair muda. '
            'Instale ou atualize a síntese de voz do Android (Google TTS) e '
            'baixe a voz em português do Brasil.',
            style:
                Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
          ),
        ],
      ]),
    );
  }

  Future<void> _run(Future<KwsStatus> Function() action) async {
    await action();
    if (mounted) setState(() {});
  }

  Color _stateColor(ColorScheme colors) {
    switch (controller.phase) {
      case KwsPhase.listening:
        return const Color(0xFF54D6A0);
      case KwsPhase.error:
        return colors.error;
      case KwsPhase.unavailable:
        return const Color(0xFFFFC66D);
      default:
        return colors.primary;
    }
  }

  String _stateLabel() {
    switch (controller.phase) {
      case KwsPhase.unknown:
        return 'DIAGNÓSTICO PENDENTE';
      case KwsPhase.unavailable:
        return 'PLUGIN INDISPONÍVEL';
      case KwsPhase.idle:
        return 'PRONTO · EM ESPERA';
      case KwsPhase.starting:
        return 'INICIANDO DETECTOR';
      case KwsPhase.listening:
        return 'ESCUTANDO LOCALMENTE';
      case KwsPhase.stopping:
        return 'ENCERRANDO';
      case KwsPhase.error:
        return 'FALHA NO DETECTOR';
    }
  }

  Future<void> _gravarSensibilidade(double valor) async {
    final alvo = AtivacaoSensibilidade.comPasso(valor.round());
    await controller.definirSensibilidade(alvo);
    if (!mounted) return;
    setState(() => _sensibilidadeLocal = null);
    final status = controller.status;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(status.ok
          ? 'Sensibilidade ${status.sensibilidade}% gravada no detector.'
          : 'Não foi possível gravar a sensibilidade: ${status.detail}'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final stateColor = _stateColor(colors);
    final status = controller.status;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Voz e palavra de ativação'),
        actions: [
          // A voz por ID morava só dentro de outro módulo; aqui é o lugar em
          // que a pessoa procura voz. Fica na barra para não empurrar o
          // controle de sensibilidade para fora da tela.
          IconButton(
            key: const ValueKey('abrir-voz-externa'),
            tooltip: 'Voz externa (ID e chave do Fish Audio)',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const VozExternaPage())),
            icon: const Icon(Icons.key_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: colors.surfaceContainerHighest.withValues(alpha: .45),
              border: Border.all(color: stateColor.withValues(alpha: .45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.graphic_eq_rounded, color: stateColor, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _stateLabel(),
                        style: TextStyle(
                          color: stateColor,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    if (controller.busy)
                      const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  status.engine.isEmpty ? 'sherpa-onnx KWS' : status.engine,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  status.detail,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(height: 1.45),
                ),
                if (controller.lastWake != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Última ativação recebida: '
                    '${_persona == Persona.ultron ? HotwordUltron.nomeAmigavel(controller.lastWake!) : HotwordPortugues.nomeAmigavel(controller.lastWake!)}',
                    style:
                        const TextStyle(color: Color(0xFF54D6A0), fontSize: 12),
                  ),
                ],
                if (controller.error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    controller.error!,
                    style: TextStyle(color: colors.error, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: controller.busy ? null : () => _run(controller.start),
            icon: const Icon(Icons.mic_rounded),
            label: const Text('Ativar palavra de ativação'),
          ),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            onPressed: controller.busy ? null : () => _run(controller.stop),
            icon: const Icon(Icons.mic_off_rounded),
            label: const Text('Parar escuta'),
          ),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            onPressed: controller.busy
                ? null
                : () => _run(() => controller.startTest(seconds: 20)),
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Teste de ativação · 20 segundos'),
          ),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            key: const ValueKey('testar-voz-jarvis'),
            onPressed: () async {
              final falou = await const VozJarvis().falar(
                  'Olá. Eu sou o JARVIS. Estou pronto para ajudar, senhor.');
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(falou
                      ? 'Voz de resposta iniciada.'
                      : 'A síntese de voz do Android não está disponível neste aparelho.')));
            },
            icon: const Icon(Icons.volume_up_rounded),
            label: const Text('Testar voz do JARVIS'),
          ),
          if (_vozLida) ...[
            const SizedBox(height: 9),
            _vozStatusCard(Theme.of(context).colorScheme),
          ],
          const SizedBox(height: 9),
          TextButton.icon(
            onPressed: controller.busy ? null : () => _run(controller.refresh),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Atualizar diagnóstico'),
          ),
          const SizedBox(height: 18),
          _SensibilidadeCard(
            valor: _sensibilidade,
            busy: controller.busy,
            onChanged: (valor) =>
                setState(() => _sensibilidadeLocal = valor.roundToDouble()),
            onChangeEnd: _gravarSensibilidade,
          ),
          const SizedBox(height: 14),
          _calibracaoCard(Theme.of(context).colorScheme),
          const SizedBox(height: 14),
          _HotwordCard(
            carregada: _hotwordCarregada,
            ativos: _hotword,
            busy: controller.busy,
            onChanged: _alternarHotword,
            titulo: _ehUltron
                ? 'Palavras que acordam o ULTRON'
                : 'Palavras que acordam o JARVIS',
            variantes: _variantes,
            grupos: _grupos,
            limite: _limite,
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            key: const ValueKey('palma-ativar'),
            value: palma.ligada,
            onChanged: controller.busy ? null : _alternarPalma,
            title: const Text('Acordar com uma palma'),
            subtitle: const Text(
                'Com o aplicativo aberto e em espera, o microfone fica aberto e procura o som de uma palma: silêncio antes, subida forte e queda rápida, sem confundir tom contínuo com palma. Desligado por padrão; consome bateria enquanto armado e não funciona junto com a palavra de ativação nem com a escuta pela Groq. Nenhum áudio é gravado nem enviado.'),
          ),
          if (palma.erro != null) ...[
            const SizedBox(height: 4),
            Text(palma.erro!,
                style: TextStyle(color: colors.error, fontSize: 12)),
          ],
          const SizedBox(height: 20),
          const _InfoCard(
            icon: Icons.lock_outline_rounded,
            title: 'Processamento local',
            description:
                'O microfone é processado no aparelho pelo sherpa-onnx. O detector não envia áudio para a nuvem.',
          ),
          const SizedBox(height: 10),
          const _InfoCard(
            icon: Icons.all_inclusive_rounded,
            title: 'Sempre ativa',
            description:
                'Ao abrir o app, o serviço em primeiro plano volta a ouvir. Depois de cada comando ele é rearmado automaticamente, inclusive com o app em segundo plano.',
          ),
          const SizedBox(height: 10),
          const _InfoCard(
            icon: Icons.record_voice_over_rounded,
            title: 'Voz de resposta',
            description:
                'As respostas são faladas em português do Brasil com timbre grave e ritmo pausado, uma aproximação do JARVIS dublado. O áudio é sintetizado no aparelho; use o ícone de alto-falante no topo da conversa para silenciar ou repetir.',
          ),
          const SizedBox(height: 10),
          const _InfoCard(
            icon: Icons.translate_rounded,
            title: 'Limitação do modelo atual',
            description:
                'O modelo KWS foi treinado em inglês. As frases em português da lista acima são pronúncias aceitas pelo modelo, não um modelo brasileiro: “Ei Jarvis” e “Olá Jarvis” chegam ao detector como sons parecidos com palavras inglesas. A precisão de cada pronúncia só pode ser medida no seu aparelho, com a sua voz.',
          ),
          const SizedBox(height: 10),
          const _InfoCard(
            icon: Icons.record_voice_over_rounded,
            title: 'Comando após a ativação',
            description:
                'Depois de detectar Jarvis, o Android tenta iniciar reconhecimento de fala offline pt-BR. O texto reconhecido abre uma conversa automaticamente. Se o pacote offline não estiver disponível, o sistema informa o erro e não envia áudio para a nuvem.',
          ),
          const SizedBox(height: 10),
          const _InfoCard(
            icon: Icons.do_not_disturb_on_outlined,
            title: 'Sem Picovoice',
            description:
                'Esta integração utiliza sherpa-onnx. Não há dependência do Picovoice nem fallback de reconhecimento por nuvem.',
          ),
          const SizedBox(height: 12),
          Text(
            'A escuta contínua usa um serviço Android em primeiro plano e exibe uma notificação enquanto estiver ativa.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _HotwordCard extends StatelessWidget {
  const _HotwordCard({
    required this.carregada,
    required this.ativos,
    required this.busy,
    required this.onChanged,
    required this.titulo,
    required this.variantes,
    required this.grupos,
    required this.limite,
  });

  final bool carregada;
  final Set<String> ativos;
  final bool busy;
  final void Function(VarianteHotword variante, bool ligada) onChanged;
  final String titulo;
  final List<VarianteHotword> variantes;
  final Map<String, String> grupos;
  final int limite;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final porGrupo = <String, List<VarianteHotword>>{};
    for (final variante in variantes) {
      porGrupo.putIfAbsent(variante.grupo, () => []).add(variante);
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: colors.surfaceContainerHighest.withValues(alpha: .32),
        border: Border.all(color: colors.primary.withValues(alpha: .28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.record_voice_over_rounded,
                  size: 20, color: colors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(titulo,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            carregada
                ? '${ativos.length} de ${variantes.length} ligadas. '
                    'O detector aceita até $limite ao mesmo tempo.'
                : 'Lendo as frases gravadas no aparelho…',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
          ),
          const SizedBox(height: 4),
          Text(
            'O nome e as pronúncias que já existiam ficam ligados. As frases com '
            '“ei”, “oi”, “alô” e “olá” vêm desligadas: cada palavra extra custa '
            'processamento e pode acordar o JARVIS por engano. Ligue só a que você '
            'usa de verdade.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colors.onSurfaceVariant, height: 1.4),
          ),
          for (final entrada in porGrupo.entries) ...[
            const SizedBox(height: 10),
            Text(
              grupos[entrada.key] ?? entrada.key,
              style: TextStyle(
                color: colors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: .8,
              ),
            ),
            for (final variante in entrada.value)
              InkWell(
                onTap: busy || !carregada
                    ? null
                    : () => onChanged(variante, !ativos.contains(variante.id)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Checkbox(
                        key: ValueKey('hotword-${variante.id}'),
                        value: ativos.contains(variante.id),
                        onChanged: busy || !carregada
                            ? null
                            : (valor) =>
                                onChanged(variante, valor ?? false),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(variante.frase,
                                style: const TextStyle(fontSize: 13)),
                            Text(
                              variante.dica,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SensibilidadeCard extends StatelessWidget {
  const _SensibilidadeCard({
    required this.valor,
    required this.busy,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final int valor;
  final bool busy;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: colors.surfaceContainerHighest.withValues(alpha: .32),
        border: Border.all(color: colors.primary.withValues(alpha: .28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, size: 20, color: colors.primary),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Sensibilidade da palavra de ativação',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            AtivacaoSensibilidade.descricao(valor),
            style:
                Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          Slider(
            key: const ValueKey('sensibilidade-ativacao'),
            value: valor.toDouble(),
            min: AtivacaoSensibilidade.minima.toDouble(),
            max: AtivacaoSensibilidade.maxima.toDouble(),
            divisions:
                (AtivacaoSensibilidade.maxima - AtivacaoSensibilidade.minima) ~/
                    AtivacaoSensibilidade.passo,
            label: '$valor%',
            onChanged: busy ? null : onChanged,
            onChangeEnd: busy ? null : onChangeEnd,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Mínima',
                  style: Theme.of(context).textTheme.bodySmall),
              Text(
                '$valor% · ${AtivacaoSensibilidade.rotulo(valor)}',
                key: const ValueKey('sensibilidade-ativacao-valor'),
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              Text('Máxima', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Limiar do modelo: ${AtivacaoSensibilidade.limiar(valor).toStringAsFixed(2)}. '
            'Mais sensível acorda com pronúncia mais distante — inclusive falando '
            'baixo —, ao custo de mais disparos por engano.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colors.onSurfaceVariant, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: .28),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(description,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
