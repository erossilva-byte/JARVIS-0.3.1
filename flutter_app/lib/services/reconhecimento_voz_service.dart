import 'package:shared_preferences/shared_preferences.dart';

import '../core/reconhecimento_voz.dart';

/// Armazena o idioma escolhido para o reconhecimento de voz.
///
/// Chave fora do backup: é preferência do aparelho.
class ReconhecimentoVozService {
  ReconhecimentoVozService({SharedPreferences? prefs}) : _prefs = prefs;

  static const String chaveIdioma = 'jarvis.reconhecimento.idioma';
  static const String chaveIdiomaVoz = chaveIdioma;
  static const String chaveIdiomaFala = chaveIdioma;
  static const String chaveIdiomaStt = chaveIdioma;

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _instancia() async =>
      _prefs ?? await SharedPreferences.getInstance();

  /// Idioma salvo; padrão quando nada foi escolhido ou a preferência quebrou.
  Future<String> carregarIdioma() async {
    try {
      final prefs = await _instancia();
      final salvo = prefs.getString(chaveIdioma);
      if (salvo == null || salvo.trim().isEmpty) {
        return idiomaPadraoReconhecimento;
      }
      return idiomaDeReconhecimento(salvo).id;
    } catch (_) {
      return idiomaPadraoReconhecimento;
    }
  }

  /// Alias: carregar idioma de voz/fala/STT/speech.
  Future<String> carregarIdiomaVoz() => carregarIdioma();
  Future<String> carregarIdiomaFala() => carregarIdioma();
  Future<String> carregarIdiomaStt() => carregarIdioma();
  Future<String> carregarIdiomaSpeech() => carregarIdioma();

  /// Grava o idioma escolhido. Devolve `true` quando persistiu.
  Future<bool> salvarIdioma(String id) async {
    try {
      final prefs = await _instancia();
      final valido = idiomaDeReconhecimento(id).id;
      return await prefs.setString(chaveIdioma, valido);
    } catch (_) {
      return false;
    }
  }

  /// Alias: salvar idioma de voz/fala/STT/speech.
  Future<bool> salvarIdiomaVoz(String id) => salvarIdioma(id);
  Future<bool> salvarIdiomaFala(String id) => salvarIdioma(id);
  Future<bool> salvarIdiomaStt(String id) => salvarIdioma(id);
  Future<bool> salvarIdiomaSpeech(String id) => salvarIdioma(id);

  /// Idioma efetivo (objeto) a partir do armazenamento.
  Future<IdiomaReconhecimento> idiomaEfetivo() async {
    final id = await carregarIdioma();
    return idiomaDeReconhecimento(id);
  }
}

/// Alias da classe.
typedef ReconhecimentoDeVozService = ReconhecimentoVozService;
typedef VozReconhecimentoService = ReconhecimentoVozService;
typedef SttService = ReconhecimentoVozService;
typedef SpeechRecognitionService = ReconhecimentoVozService;
