import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/ativacao_sensibilidade.dart';
import 'kws_bridge.dart';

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
  KwsController({KwsGateway? gateway})
      : _gateway = gateway ?? JarvisKwsBridge();

  static final StreamController<KwsCommandEvent> _commandBus =
      StreamController<KwsCommandEvent>.broadcast();
  static Stream<KwsCommandEvent> get commandBus => _commandBus.stream;

  final KwsGateway _gateway;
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
  bool _busy = false;
  bool _disposed = false;
  /// Pedido de hotword que chegou durante outra operação: aplica ao terminar.
  bool _hotwordPendente = false;

  KwsPhase get phase => _phase;
  KwsStatus get status => _status;
  String? get lastWake => _lastWake;
  String? get lastCommand => _lastCommand;
  String? get commandMessage => _commandMessage;
  String? get error => _error;
  bool get busy => _busy;
  int get sensibilidade => _status.sensibilidade;
  int get hotword => _status.hotword;
  bool get mudo => _status.mudo;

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

  Future<KwsStatus> start() async {
    if (_status.mudo) return refresh();
    return _run(transitional: KwsPhase.starting, action: _gateway.start);
  }
  Future<KwsStatus> stop() =>
      _run(transitional: KwsPhase.stopping, action: _gateway.stop);
  Future<KwsStatus> startTest({int seconds = 20}) async {
    if (_status.mudo) return refresh();
    return _run(
      transitional: KwsPhase.starting,
      action: () => _gateway.startTest(seconds: seconds),
    );
  }

  /// Muda o mudo do microfone e devolve o estado confirmado pelo Android.
  /// Enquanto o mudo estiver ligado, iniciar a escuta não faz nada.
  Future<KwsStatus> definirMudo(bool mudo) => _run(
        transitional: mudo ? KwsPhase.stopping : KwsPhase.starting,
        action: () => _gateway.definirMudo(mudo),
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
  ///
  /// Se outra operação estiver em curso (por exemplo, o comando que acabou de
  /// trocar a persona), guarda o pedido e reaplica logo que ela terminar. Sem
  /// isso, a troca para o ULTRON podia ser descartada e o detector continuava
  /// ouvindo só as frases do JARVIS.
  Future<KwsStatus> aplicarHotword() async {
    if (_disposed) return _status;
    if (_busy) {
      _hotwordPendente = true;
      return _status;
    }
    return _run(
      transitional: KwsPhase.starting,
      action: _gateway.aplicarHotword,
    );
  }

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
      if (_hotwordPendente && !_disposed) {
        _hotwordPendente = false;
        unawaited(aplicarHotword());
      }
    }
  }

  Future<void> _listenForEvents() async {
    _wakeSubscription ??= _gateway.wakeEvents.listen((keyword) {
      if (_disposed || _status.mudo) return;
      _lastWake = keyword;
      // A tela também fica sabendo da ativação para mostrar que o Jarvis
      // acordou e que o microfone está aberto.
      _commandBus
          .add(KwsCommandEvent(type: 'wake', text: keyword, message: keyword));
      _notify();
    }, onError: (Object error) {
      if (_disposed) return;
      _error = 'Falha no fluxo de eventos KWS: $error';
      _notify();
    });

    _commandSubscription ??= _gateway.commandEvents.listen((event) {
      if (_disposed || _status.mudo) return;
      if (event.type == 'command_result' && event.text.trim().isNotEmpty) {
        _lastCommand = event.text.trim();
        _commandMessage = null;
      } else if (event.type == 'command_partial' &&
          event.text.trim().isNotEmpty) {
        _commandMessage = 'Reconhecendo: ${event.text.trim()}';
      } else if (event.type == 'command_status') {
        _commandMessage = event.message;
      } else if (event.type == 'command_error') {
        _commandMessage = event.message;
      }
      _commandBus.add(event);
      _notify();
    }, onError: (Object error) {
      if (_disposed) return;
      _commandMessage = 'Falha no fluxo de transcrição: $error';
      _notify();
    });
  }

  void _apply(KwsStatus value) {
    _status = value;
    if (value.mudo) {
      _error = null;
      _phase = value.available ? KwsPhase.idle : KwsPhase.unavailable;
      _notify();
      return;
    }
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
    _error = error.toString();
    _phase = KwsPhase.error;
    _status = KwsStatus(
      available: _status.available,
      listening: false,
      engine: _status.engine,
      detail: _error!,
      ok: false,
      error: _error!,
      // A falha não pode zerar o que a tela já sabia: sem estes campos, um
      // erro passageiro mostrava sensibilidade 75 e 0 frases, como se o ajuste
      // do aparelho tivesse sumido.
      comandoAtivo: _status.comandoAtivo,
      sensibilidade: _status.sensibilidade,
      limiar: _status.limiar,
      hotword: _status.hotword,
      mudo: _status.mudo,
    );
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _wakeSubscription?.cancel();
    _commandSubscription?.cancel();
    super.dispose();
  }
}
