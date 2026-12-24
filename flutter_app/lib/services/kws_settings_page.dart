import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../core/ativacao_sensibilidade.dart';
import '../core/calibracao_ativacao.dart';
import '../core/estado_voz.dart';
import '../core/hotword_portugues.dart';
import '../core/motor_escuta.dart';
import '../core/persona.dart';
import 'diagnostico_escuta_card.dart';
import 'disparos_ativacao_card.dart';
import 'escuta_config_service.dart';
import 'escuta_hibrida_service.dart';
import 'hotword_store.dart';
import 'hotword_ultron_card.dart';
import 'entrada_audio_card.dart';
import 'medicao_ativacao_card.dart';
import 'minha_voz_page.dart';
import 'wakelog_aparelhos_card.dart';
import 'kws_controller.dart';
import 'kws_bridge.dart';
import 'voz_externa_page.dart';
import 'voz_jarvis.dart';
import '../core/texto_vivo.dart';

class KwsSettingsPage extends StatefulWidget {
  const KwsSettingsPage({super.key, this.controller, this.hotwordStore});
  final KwsController? controller;
  final PreferenciasHotword? hotwordStore;

  @override
  State<KwsSettingsPage> createState() => _KwsSettingsPageState();
}

class _KwsSettingsPageState extends State<KwsSettingsPage> {
  late final KwsController controller;
  late final bool ownsController;
  late final PreferenciasHotword hotwordStore;
  Set<String> _hotword = HotwordPortugues.idsPadrao;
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

  @override
  void initState() {
    super.initState();
    ownsController = widget.controller == null;
    controller = widget.controller ?? KwsController();
    hotwordStore = widget.hotwordStore ?? HotwordStore();
    controller.addListener(_refresh);
    if (ownsController) unawaited(controller.initialize());
    unawaited(_carregarHotword());
    unawaited(_lerVoz());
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
      _avisar(comPersona('Deixe pelo menos uma frase ligada para o JARVIS continuar ouvindo.'));
      return;
    }
    if (nova.length > HotwordPortugues.limite) {
      _avisar('O detector aceita até ${HotwordPortugues.limite} frases ao mesmo tempo.');
      return;
    }
    setState(() => _hotword = HotwordPortugues.seguras(nova));
    final gravadas = await hotwordStore.gravar(_hotword);
    if (!mounted) return;
    setState(() => _hotword = gravadas);
    await controller.aplicarHotword();
    if (!mounted) return;
    setState(() {});
    final status = controller.status;
    _avisar(status.hotword > 0
        ? '${HotwordPortugues.resumo(gravadas)} · detector religado com ${status.hotword} frases.'
        : 'Frases gravadas. O detector as usa na próxima escuta.');
  }

  void _avisar(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensagem)));
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _janelaCalibracao?.cancel();
    _calibracaoSub?.cancel();
    controller.removeListener(_refresh);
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
    await _run(controller.start);
    if (!mounted) return;
    setState(() {
      _calibracao = CalibracaoAtivacao(sensibilidade: _sensibilidade);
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
              'Três tentativas falando “Jarvis” do lugar de onde você costuma '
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
                const Expanded(
                  child: Text('Fale agora: “Jarvis”.',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                const SizedBox(height: 6),
                Text(
                  'Pontuação das palavras: '
                  '${status.pontuacao.toStringAsFixed(1)}'
                  ' · reciclagens do detector: ${status.reciclagens}'
                  '${status.ultimaReciclagem > 0 ? ' · última reciclagem aos '
                      '${(status.ultimaReciclagem / 1000).round()} s de uso' : ''}',
                  key: const ValueKey('diagnostico-escuta-kws'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (controller.lastWake != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Última ativação recebida: '
                    '${HotwordPortugues.nomeAmigavel(controller.lastWake!)}',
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
                  comPersona('Olá. Eu sou o JARVIS. Estou pronto para ajudar, senhor.'));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(falou
                      ? 'Voz de resposta iniciada.'
                      : 'A síntese de voz do Android não está disponível neste aparelho.')));
            },
            icon: const Icon(Icons.volume_up_rounded),
            label: Text(comPersona('Testar voz do JARVIS')),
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
          const DisparosDaAtivacaoCard(),
          const SizedBox(height: 16),
          EscutaHibridaCard(controller: controller),
          const SizedBox(height: 16),
          EscutaMotorCard(controller: controller),
          const SizedBox(height: 16),
          _MinhaVozCard(),
          const SizedBox(height: 16),
          const HotwordUltronCard(),
          const SizedBox(height: 14),
          const MedicaoAtivacaoCard(),
          const SizedBox(height: 14),
          // Fase 2 (2F): métricas da escuta e diagnóstico.
          const DiagnosticoEscutaCard(),
          const SizedBox(height: 14),
          // Fase 7: taxa de erro medida em dois aparelhos.
          const WakelogAparelhosCard(),
          const SizedBox(height: 16),
          // Fase 7: de onde o detector ouve (aparelho, fone, Bluetooth).
          const EntradaAudioCard(),
          const SizedBox(height: 16),
          _HotwordCard(
            carregada: _hotwordCarregada,
            ativos: _hotword,
            busy: controller.busy,
            onChanged: _alternarHotword,
          ),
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
          _InfoCard(
            icon: Icons.record_voice_over_rounded,
            title: 'Voz de resposta',
            description:
                comPersona('As respostas são faladas em português do Brasil com timbre grave e ritmo pausado, uma aproximação do JARVIS dublado. O áudio é sintetizado no aparelho; use o ícone de alto-falante no topo da conversa para silenciar ou repetir.'),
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
  });

  final bool carregada;
  final Set<String> ativos;
  final bool busy;
  final void Function(VarianteHotword variante, bool ligada) onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final grupos = <String, List<VarianteHotword>>{};
    for (final variante in HotwordPortugues.variantes) {
      grupos.putIfAbsent(variante.grupo, () => []).add(variante);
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
                child: Text(comPersona('Palavras que acordam o JARVIS'),
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            carregada
                ? '${ativos.length} de ${HotwordPortugues.variantes.length} ligadas. '
                    'O detector aceita até ${HotwordPortugues.limite} ao mesmo tempo.'
                : 'Lendo as frases gravadas no aparelho…',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
          ),
          const SizedBox(height: 4),
          Text(
            comPersona('O nome e as pronúncias que já existiam ficam ligados. As frases com ' '“ei”, “oi”, “alô” e “olá” vêm desligadas: cada palavra extra custa ' 'processamento e pode acordar o JARVIS por engano. Ligue só a que você ' 'usa de verdade.'),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colors.onSurfaceVariant, height: 1.4),
          ),
          for (final entrada in grupos.entries) ...[
            const SizedBox(height: 10),
            Text(
              HotwordPortugues.grupos[entrada.key] ?? entrada.key,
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

class _MinhaVozCard extends StatelessWidget {
  const _MinhaVozCard();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('cartao-minha-voz'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: colors.surfaceContainerHighest.withValues(alpha: .45),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.record_voice_over_rounded,
                  size: 20, color: colors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Minha voz',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Reconhecimento de locutor local: só o dono acorda. O vetor fica '
            'cifrado no aparelho, com consentimento, e pode ser esquecido. '
            'Não é autenticação e não substitui o modelo KWS em inglês.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const ValueKey('abrir-minha-voz'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const MinhaVozPage()),
            ),
            icon: const Icon(Icons.mic_rounded, size: 18),
            label: const Text('Configurar minha voz'),
          ),
        ],
      ),
    );
  }
}


/// Cartão da escuta híbrida do ULTRON — Fase 2, bloco 2D.
///
/// Liga/desliga o detector alternativo (portão de voz + ASR local + grafias +
/// locutor), explica o custo de bateria e mostra o caminho armado, o último
/// candidato e o tempo de decisão. A escolha vale no próximo rearme; ao
/// trocar, o cartão pede ao detector que releia as preferências.
class EscutaHibridaCard extends StatefulWidget {
  const EscutaHibridaCard({super.key, required this.controller, this.service});

  final KwsController controller;
  final EscutaHibridaService? service;

  @override
  State<EscutaHibridaCard> createState() => _EscutaHibridaCardState();
}

class _EscutaHibridaCardState extends State<EscutaHibridaCard> {
  late final EscutaHibridaService _service =
      widget.service ?? EscutaHibridaService();
  String _modo = EscutaHibridaService.padrao;
  bool _lido = false;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  Future<void> _carregar() async {
    final modo = await _service.carregar();
    if (!mounted) return;
    setState(() {
      _modo = modo;
      _lido = true;
    });
  }

  Future<void> _escolher(String valor) async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _modo = valor;
    });
    final salvo = await _service.definir(valor);
    try {
      await widget.controller.aplicarHotword();
    } catch (_) {
      // Sem serviço ativo: a escolha fica gravada para o próximo rearme.
    }
    if (!mounted) return;
    setState(() {
      _modo = salvo;
      _ocupado = false;
    });
  }

  static String _rotulo(String modo) {
    switch (modo) {
      case EscutaHibridaService.ultron:
        return 'Só ULTRON';
      case EscutaHibridaService.sempre:
        return 'Sempre';
      default:
        return 'Desligado';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final status = widget.controller.status;
    final persona = PersonaAtiva.atual;
    final caminho = status.hibridaCaminho == 'hibrido'
        ? 'hibrido'
        : EscutaHibridaService.caminhoPara(_modo, persona);
    final ativo = caminho == 'hibrido';
    return Container(
      key: const ValueKey('escuta-hibrida-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: cores.surfaceContainerHighest.withValues(alpha: .45),
        border: Border.all(color: cores.outlineVariant.withValues(alpha: .6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.graphic_eq_rounded, size: 20, color: cores.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Escuta híbrida do ULTRON',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Detector alternativo: portão de voz → trecho curto → '
            'reconhecimento local → grafias do ULTRON → locutor. Só funciona '
            'para o modo escolhido e nunca envia áudio à nuvem.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 6),
          Text(
            EscutaHibridaService.custoBateria,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant, height: 1.45),
          ),
          const SizedBox(height: 10),
          if (!_lido)
            const Text('Lendo a escolha da escuta híbrida…',
                style: TextStyle(fontSize: 12))
          else
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final modo in EscutaHibridaService.modos)
                ChoiceChip(
                  key: ValueKey('escuta-hibrida-$modo'),
                  label: Text(_rotulo(modo)),
                  selected: _modo == modo,
                  onSelected: _ocupado
                      ? null
                      : (selecionado) {
                          if (selecionado) unawaited(_escolher(modo));
                        },
                ),
            ]),
          const SizedBox(height: 8),
          Text(
            EscutaHibridaService.descricao(_modo),
            key: const ValueKey('escuta-hibrida-descricao'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Caminho armado agora: ${ativo ? "híbrido" : "KWS"} '
            '(modo ${persona.curto})',
            key: const ValueKey('escuta-hibrida-caminho'),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            status.hibridaCandidato.isEmpty
                ? 'Último candidato: nenhum ainda.'
                : 'Último candidato: ${status.hibridaCandidato}',
            key: const ValueKey('escuta-hibrida-ultimo'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Text(
            status.hibridaDecisaoMs > 0
                ? 'Tempo de decisão: ${status.hibridaDecisaoMs} ms'
                : 'Tempo de decisão: sem medição',
            key: const ValueKey('escuta-hibrida-tempo'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (status.hibridaAviso.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              status.hibridaAviso,
              key: const ValueKey('escuta-hibrida-aviso'),
              style: TextStyle(fontSize: 12, color: cores.error),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            EscutaHibridaService.avisoTeste,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Motor de transcrição do comando falado — Fase 2, bloco 2E.
///
/// Mostra os três motores como escolha explícita, com o estado real de cada
/// um (pacote offline do Android, modelo local no APK, nuvem) e o motivo
/// quando não pode rodar. Não existe fallback silencioso: se o motor escolhido
/// não está disponível, o cartão diz por quê.
class EscutaMotorCard extends StatefulWidget {
  const EscutaMotorCard({super.key, required this.controller, this.service});

  final KwsController controller;
  final EscutaConfigService? service;

  @override
  State<EscutaMotorCard> createState() => _EscutaMotorCardState();
}

class _EscutaMotorCardState extends State<EscutaMotorCard> {
  late final EscutaConfigService _service =
      widget.service ?? EscutaConfigService();
  String _motor = EscutaConfigService.padrao;
  bool _lido = false;
  bool _ocupado = false;
  bool _nuvemAceita = false;
  bool _chaveGroq = false;

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  Future<void> _carregar() async {
    String motor = EscutaConfigService.padrao;
    bool aceita = false;
    bool chave = false;
    try {
      motor = await Future.any([
        _service.carregar(),
        Future.value(EscutaConfigService.padrao),
      ]);
    } catch (_) {
      motor = EscutaConfigService.padrao;
    }
    try {
      aceita = await Future.any([
        _service.nuvemAceita(),
        Future.value(false),
      ]);
    } catch (_) {
      aceita = false;
    }
    try {
      chave = await Future.any([
        _service.chaveGroqConfigurada(),
        Future.value(false),
      ]);
    } catch (_) {
      chave = false;
    }
    if (!mounted) return;
    setState(() {
      _motor = motor;
      _nuvemAceita = aceita;
      _chaveGroq = chave;
      _lido = true;
    });
  }

  String _motivoDoMotor(String id, KwsStatus status) =>
      EscutaConfigService.motivoIndisponivel(
        id,
        status,
        nuvemAceita: _nuvemAceita,
        chaveNuvem: _chaveGroq,
      );

  Future<void> _alternarAceite(bool valor) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    await _service.aceitarNuvem(valor);
    final aceita = await _service.nuvemAceita();
    if (!mounted) return;
    setState(() {
      _nuvemAceita = aceita;
      _ocupado = false;
    });
    if (!valor && _motor == MotoresDeEscuta.nuvem) {
      // O aceite foi retirado pelo usuário: o motor não muda sozinho e a
      // nuvem fica bloqueada com erro explícito até o aceite voltar.
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Aceite retirado: a nuvem fica bloqueada até você aceitar de '
              'novo. O motor escolhido não mudou.')));
    }
  }

  Future<void> _escolher(String id) async {
    if (_ocupado) return;
    final status = widget.controller.status;
    final motivo = _motivoDoMotor(id, status);
    if (motivo.isNotEmpty) {
      // Motor indisponível: explica e não grava. Nunca troca para outro em silêncio.
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(motivo)));
      }
      return;
    }
    setState(() {
      _ocupado = true;
      _motor = id;
    });
    final salvo = await _service.definir(id, avisoNuvemAceito: _nuvemAceita);
    try {
      await widget.controller.aplicarHotword();
    } catch (_) {
      // Sem serviço ativo: a escolha fica gravada para o próximo comando.
    }
    if (!mounted) return;
    setState(() {
      _motor = salvo;
      _ocupado = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final status = widget.controller.status;
    final ativo = status.motorEscuta.isEmpty
        ? _motor
        : MotoresDeEscuta.seguro(status.motorEscuta);
    return Card(
      key: const ValueKey('motor-escuta-card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.translate_rounded, size: 20, color: cores.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Transcrição do comando',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Escolha explícita de quem transcreve a fala depois da palavra '
              'de ativação. Não existe troca silenciosa de motor.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
            ),
            const SizedBox(height: 10),
            if (!_lido)
              const Text('Lendo o motor de transcrição…',
                  style: TextStyle(fontSize: 12))
            else
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final id in EscutaConfigService.motores)
                  ChoiceChip(
                    key: ValueKey('motor-escuta-$id'),
                    label: Text(EscutaConfigService.rotulo(id)),
                    selected: _motor == id,
                    onSelected: _ocupado
                        ? null
                        : (selecionado) {
                            if (selecionado) unawaited(_escolher(id));
                          },
                  ),
              ]),
            const SizedBox(height: 8),
            Text(
              'Motor em uso: ${EscutaConfigService.rotulo(ativo)}',
              key: const ValueKey('motor-escuta-em-uso'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            for (final id in EscutaConfigService.motores) ...[
              Text(
                () {
                  final motivo = _motivoDoMotor(id, status);
                  return motivo.isEmpty
                      ? '${EscutaConfigService.rotulo(id)}: disponível'
                      : '${EscutaConfigService.rotulo(id)}: $motivo';
                }(),
                key: ValueKey('motor-escuta-estado-$id'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 2),
            ],
            const SizedBox(height: 6),
            Text(
              EscutaConfigService.descricao(_motor),
              key: const ValueKey('motor-escuta-descricao'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            Text(
              EscutaConfigService.aviso(_motor),
              key: const ValueKey('motor-escuta-aviso'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _motor == MotoresDeEscuta.nuvem
                        ? cores.error
                        : cores.onSurfaceVariant,
                    height: 1.45,
                  ),
            ),
            const SizedBox(height: 4),
            CheckboxListTile(
              key: const ValueKey('motor-escuta-nuvem-aceite'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: _nuvemAceita,
              onChanged: _ocupado
                  ? null
                  : (valor) => unawaited(_alternarAceite(valor ?? false)),
              title: const Text(
                'Aceito enviar o áudio à nuvem (Groq) para transcrever',
                style: TextStyle(fontSize: 12),
              ),
            ),
            Text(
              _chaveGroq
                  ? 'Chave da Groq: configurada em Provedores de IA.'
                  : 'Chave da Groq: não configurada em Provedores de IA.',
              key: const ValueKey('motor-escuta-nuvem-chave'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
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
