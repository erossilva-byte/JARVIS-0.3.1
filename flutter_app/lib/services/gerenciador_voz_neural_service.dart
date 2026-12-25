import '../core/gerenciador_download_voz_neural.dart';
import '../core/persona.dart';
import 'voz_neural_service.dart';

/// Gerencia a fila e o progresso dos downloads de modelos de voz neural,
/// usando a ponte nativa (VozNeural) e o núcleo puro.
class GerenciadorVozNeuralService {
  GerenciadorVozNeuralService({
    VozNeural? vozNeural,
  })  : _vozNeural = vozNeural ?? VozNeural();

  final VozNeural _vozNeural;

  FilaDownloadVoz _fila = const FilaDownloadVoz();
  final Map<String, ProgressoDownloadVoz> _progressos = {};

  FilaDownloadVoz get fila => _fila;
  Map<String, ProgressoDownloadVoz> get progressos =>
      Map.unmodifiable(_progressos);

  /// Enfileira modelos para download.
  void enfileirar(List<String> ids, {int maxTentativas = 3}) {
    _fila = criarFilaDownloadVoz(ids, maxTentativas: maxTentativas);
    for (final id in ids) {
      _progressos[id] = ProgressoDownloadVoz(modeloId: id);
    }
  }

  /// Baixa o modelo atual da fila, com retry até maxTentativas.
  Future<ProgressoDownloadVoz?> baixarAtual() async {
    final id = _fila.atual;
    if (id == null) return null;
    var progresso = iniciarDownloadVoz(id);
    _progressos[id] = progresso;

    for (var tentativa = 0; tentativa < _fila.maxTentativas; tentativa++) {
      try {
        // Baixa via canal nativo (bloqueia até terminar).
        await _vozNeural.baixar(id);
        // Atualiza progresso consultando status.
        final status = await _vozNeural.status();
        final modelo = status.porId(id);
        if (modelo != null && modelo.instalado) {
          progresso = concluirDownloadVoz(progresso);
          _progressos[id] = progresso;
          return progresso;
        }
        progresso = falharDownloadVoz(progresso, 'Modelo não ficou instalado.');
        _progressos[id] = progresso;
        if (!podeTentarNovamente(progresso, _fila.maxTentativas)) break;
      } catch (e) {
        progresso = falharDownloadVoz(progresso, e.toString());
        _progressos[id] = progresso;
        if (!podeTentarNovamente(progresso, _fila.maxTentativas)) break;
      }
    }
    return _progressos[id];
  }

  /// Processa toda a fila.
  Future<void> processarFila() async {
    while (!_fila.terminou) {
      await baixarAtual();
      _fila = avancarFilaDownloadVoz(_fila);
    }
  }

  /// Cancela o download atual (melhor esforço).
  Future<void> cancelarAtual() async {
    final id = _fila.atual;
    if (id == null) return;
    await _vozNeural.cancelar(id);
    final p = _progressos[id];
    if (p != null) {
      _progressos[id] = cancelarDownloadVoz(p);
    }
  }

  /// Remove um modelo instalado.
  Future<bool> remover(String id) => _vozNeural.remover(id);

  /// Define o modelo escolhido para uma persona.
  Future<void> definirModelo(Persona persona, String id) =>
      VozNeuralConfig.definirModelo(persona, id);

  /// Status atual do motor neural.
  Future<VozNeuralStatus> status() => _vozNeural.status();
}