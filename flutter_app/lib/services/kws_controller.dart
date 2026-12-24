import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/ativacao_sensibilidade.dart';
import '../core/eco_da_fala.dart';
import '../core/estado_voz.dart';
import '../core/hotword_por_modo.dart';
import '../core/medicao_escuta.dart';
import '../core/persona.dart';
import '../core/registro_ativacao.dart';
import 'fala_jarvis.dart';
import 'identificar_pessoas_store.dart';
import 'kws_bridge.dart';
import 'medicao_escuta_store.dart';
import 'registro_ativacao_store.dart';

enum KwsPhase {
  unknown,
  unavailable,
  idle,
  starting,
  listening,
  stopping,
  error
}

class KwsController extends ChangeNotifier {
  KwsController({
    KwsGateway? gateway,
    RegistroDaAtivacao? registro,
    MedicaoEscutaStore? medicao,
    Future<void> Function()? pararFala,
  })  : _gateway = gateway ?? JarvisKwsBridge(),
        _registro = registro ?? const RegistroDeAtivacaoStore(),
        _medicao = medicao ?? MedicaoEscutaStore(),
        _pararFala = pararFala ?? _pararFalaPadrao;

  final Future<void> Function() _pararFala;

  /// Eco (bloco 206): a captura abrindo com o JARVIS falando cala a fala.
  static Future<void> _pararFalaPadrao() async {
    try {
      await FalaJarvis().parar();
    } catch (_) {
      // Sem canal de voz: não há fala para parar.
    }
  }

  static final StreamController<KwsCommandEvent> _commandBus =
      StreamController<KwsCommandEvent>.broadcast();
  static Stream<KwsCommandEvent> get commandBus => _commandBus.stream;

  final KwsGateway _gateway;
  final RegistroDaAtivacao _registro;
  final MedicaoEscutaStore _medicao;
  DateTime? _inicioEscuta;
  StreamSubscription<String>? _wakeSubscription;
  StreamSubscription<KwsCommandEvent>? _commandSubscription;
  KwsPhase _phase = KwsPhase.unknown;
  KwsStatus _status = const KwsStatus(
      available: false,
      listening: false,
      engine: '',
      detail: 'Diagnóstico ainda não executado.');
  String? _lastWake;
  String? _lastCommand;
  String? _commandMessage;
  String? _error;
  bool _capturando = false;
  bool _busy = false;
  bool _disposed = false;

  KwsPhase get phase => _phase;
  KwsStatus get status => _status;
  String? get lastWake => _lastWake;
  String? get lastCommand => _lastCommand;
  String? get commandMessage => _commandMessage;
  String? get error => _error;
  bool get busy => _busy;

  /// O microfone está aberto para captar o comando agora (bloco 205).
  ///
  /// Vira verdadeiro no acordar da palavra de ativação e falso quando o
  /// reconhecimento termina (resultado, erro ou pedido de repetição). O mesmo
  /// valor alimenta [EstadoVoz.microfoneAberto], que segura a fala para o
  /// JARVIS não se ouvir.
  bool get capturando => _capturando;

  void _definirCaptura(bool valor) {
    final antes = _capturando;
    _capturando = valor;
    EstadoVoz.microfoneAberto = valor;
    // Eco (bloco 206): o microfone reabriu com o JARVIS falando → cala a fala.
    if (deveCalarFalaNaCaptura(
      falando: FalaJarvis.falando,
      capturando: valor,
      jaEstavaCapturando: antes,
    )) {
      unawaited(_pararFala());
    }
  }
  int get sensibilidade => _status.sensibilidade;
  int get hotword => _status.hotword;

  Future<KwsStatus> initialize() async {
    if (_disposed) return _status;
    try {
      await _listenForEvents();
    } catch (e) {
      _fail(e);
      return _status;
    }
    return refresh();
  }

  Future<KwsStatus> refresh() async {
    if (_disposed) return _status;
    try {
      _apply(await _gateway.status());
    } catch (e) {
      _fail(e);
    }
    return _status;
  }

  Future<KwsStatus> start() =>
      _run(transitional: KwsPhase.starting, action: _gateway.start);
  Future<KwsStatus> stop() =>
      _run(transitional: KwsPhase.stopping, action: _gateway.stop);
  Future<KwsStatus> startTest({int seconds = 20}) => _run(
        transitional: KwsPhase.starting,
        action: () => _gateway.startTest(seconds: seconds),
      );

  /// Ajusta a sensibilidade da palavra de ativação (0–100). O serviço Android
  /// religa o detector com o limiar novo e o estado volta já confirmado.
  Future<KwsStatus> definirSensibilidade(int valor) async {
    if (_disposed) return _status;
    try {
      _apply(await _gateway
          .definirSensibilidade(AtivacaoSensibilidade.segura(valor)));
    } catch (e) {
      _fail(e);
    }
    return _status;
  }

  /// Relê as frases escolhidas e religa o detector com elas.
  Future<KwsStatus> aplicarHotword() => _run(
        transitional: KwsPhase.starting,
        action: _gateway.aplicarHotword,
      );

  Future<KwsStatus> _run(
      {required KwsPhase transitional,
      required Future<KwsStatus> Function() action}) async {
    if (_disposed || _busy) return _status;
    _busy = true;
    _error = null;
    _phase = transitional;
    _notify();
    try {
      if (transitional == KwsPhase.starting) await _listenForEvents();
      final result = await action();
      _apply(result);
      return _status;
    } catch (e) {
      _fail(e);
      return _status;
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> _listenForEvents() async {
    _wakeSubscription ??= _gateway.wakeEvents.listen((keyword) {
      if (_disposed) return;
      _lastWake = keyword;
      // Fase 2 (2F): marca o acordar para medir o tempo até a transcrição.
      _inicioEscuta = DateTime.now();
      // Fase 6/2C: cada disparo entra no registro local (últimos 20), com a
      // palavra legível e o conjunto armado. Quando "identificar pessoas" está
      // ligado, o registro também diz quem falou e com que margem, se o
      // Android reconheceu alguém; desligado, nenhum nome entra.
      unawaited(_registrarDisparo(keyword));
      // A tela também fica sabendo da ativação para mostrar que o Jarvis
      // acordou e que o microfone está aberto.
      _definirCaptura(true);
      _commandBus
          .add(KwsCommandEvent(type: 'wake', text: keyword, message: keyword));
      _notify();
    }, onError: (Object error) {
      if (_disposed) return;
      _error = 'Falha no fluxo de eventos KWS: $error';
      _notify();
    });

    _commandSubscription ??= _gateway.commandEvents.listen((event) {
      if (_disposed) return;
      if (event.type == 'command_result' && event.text.trim().isNotEmpty) {
        _lastCommand = event.text.trim();
        _commandMessage = null;
        unawaited(_registrarEscuta(resultado: 'ok'));
        _definirCaptura(false);
      } else if (event.type == 'command_partial' &&
          event.text.trim().isNotEmpty) {
        _commandMessage = 'Reconhecendo: ${event.text.trim()}';
      } else if (event.type == 'command_status') {
        _commandMessage = event.message;
        // “Ouvindo…” é a captura aberta; “Processando…” e “Não entendi” são
        // a captura já fechada.
        _definirCaptura(event.message.toLowerCase().contains('ouvindo'));
      } else if (event.type == 'command_error') {
        _commandMessage = event.message;
        unawaited(_registrarEscuta(resultado: 'erro'));
        _definirCaptura(false);
      } else if (event.type == 'locutor_rejeitado') {
        // Fase 2 (2B): disparo descartado pelo locutor antes do tom e do
        // acordar. Entra nas métricas como tentativa sem comando.
        unawaited(_registrarEscuta(
            resultado: 'sem_comando', locutor: event.message.trim()));
      }
      _commandBus.add(event);
      _notify();
    }, onError: (Object error) {
      if (_disposed) return;
      _commandMessage = 'Falha no fluxo de transcrição: $error';
      _notify();
    });
  }

  /// Registra o disparo com "quem falou" quando a identificação entre pessoas
  /// está ligada (Fase 2, 2C). Desligada, grava sem nome, sem consultar o canal.
  Future<void> _registrarDisparo(String keyword) async {
    var locutor = '';
    double? margem;
    if (IdentificarPessoasStore.ativoAgora) {
      try {
        final atual = await _gateway.status();
        if (IdentificarPessoasStore.ativoAgora) {
          final pessoa = atual.locutorPessoa.trim();
          if (pessoa.isNotEmpty) {
            locutor = pessoa;
            final m = atual.locutorMargem;
            margem = m > 0 && !m.isNaN ? m : null;
          }
        }
      } catch (_) {
        // Sem diagnóstico: registra sem nome, sem inventar.
      }
    }
    if (_disposed) return;
    await _registro.registrar(DisparoDaAtivacao(
      momento: DateTime.now(),
      palavra: HotwordDoModo.nomeAmigavel(keyword),
      conjunto: PersonaAtiva.atual,
      locutor: locutor,
      margem: margem,
    ));
  }

  /// Grava uma amostra das métricas da escuta (Fase 2, 2F).
  ///
  /// Só números: duração, persona, motor, sensibilidade/limiar/pontuação em
  /// uso e reciclagens. Nenhum texto falado entra aqui.
  Future<void> _registrarEscuta({required String resultado, String? locutor}) async {
    final inicio = _inicioEscuta;
    _inicioEscuta = null;
    final agora = DateTime.now();
    final duracao = inicio == null
        ? null
        : agora
            .difference(inicio)
            .inMilliseconds
            .clamp(0, 86400000)
            .toInt();
    try {
      await _medicao.registrar(AmostraDaEscuta(
        momento: agora,
        persona: PersonaAtiva.atual,
        motor: 'androidOffline',
        duracaoMs: duracao,
        resultado: resultado,
        sensibilidade: _status.sensibilidade,
        limiar: _status.limiar,
        pontuacao: _status.pontuacao,
        reciclagens: _status.reciclagens,
        locutor: locutor ?? _status.locutor,
      ));
    } catch (_) {
      // Sem preferência ou disco cheio: a escuta segue sem métrica.
    }
  }

  void _apply(KwsStatus value) {
    _status = value;
    if (!value.available) {
      _error = value.detail.isEmpty ? null : value.detail;
      _phase = KwsPhase.unavailable;
    } else if (!value.ok || value.error.isNotEmpty) {
      // O serviço pode estar vivo e ainda assim ter falhado na inicialização
      // do JNI. "Disponível e não escutando" não significa "pronto".
      _error = value.error.isNotEmpty
          ? value.error
          : (value.detail.isEmpty
              ? 'O detector KWS não iniciou.'
              : value.detail);
      _phase = KwsPhase.error;
    } else {
      _error = null;
      _phase = value.listening ? KwsPhase.listening : KwsPhase.idle;
    }
    _notify();
  }

  void _fail(Object error) {
    _definirCaptura(false);
    _error = error.toString();
    _phase = KwsPhase.error;
    _status = KwsStatus(
      available: _status.available,
      listening: false,
      engine: _status.engine,
      detail: _error!,
      ok: false,
      error: _error!,
    );
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _definirCaptura(false);
    _wakeSubscription?.cancel();
    _commandSubscription?.cancel();
    super.dispose();
  }
}
