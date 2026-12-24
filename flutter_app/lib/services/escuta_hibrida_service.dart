import 'package:shared_preferences/shared_preferences.dart';

import '../core/persona.dart';

/// Escolha do detector híbrido do ULTRON — Fase 2, bloco 2D.
///
/// A preferência `jarvis.escuta.hibrida` fica no Flutter (o Android lê
/// `flutter.jarvis.escuta.hibrida`) e tem três valores:
/// - `desligado` (padrão): nada muda em relação ao 2A; o KWS segue sozinho;
/// - `ultron`: o híbrido só roda quando o modo em vigor é o ULTRON;
/// - `sempre`: o híbrido roda em qualquer modo.
///
/// Fora da lista fechada de backup (`backup.dart`): é ajuste local do
/// aparelho, não configuração para exportar.
class EscutaHibridaService {
  EscutaHibridaService({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chave = 'jarvis.escuta.hibrida';
  static const String chaveNativa = 'flutter.jarvis.escuta.hibrida';
  static const String desligado = 'desligado';
  static const String ultron = 'ultron';
  static const String sempre = 'sempre';
  static const String padrao = desligado;
  static const List<String> modos = <String>[desligado, ultron, sempre];

  /// Explica o custo de bateria do caminho híbrido.
  static const String custoBateria =
      'Ligado, o detector acorda o motor de reconhecimento local a cada fala '
      'para transcrever um trecho curto antes de checar as grafias do ULTRON. '
      'Isso custa mais CPU e bateria que o KWS sozinho. Meça em aparelho antes '
      'de deixar em "sempre". Nenhum áudio sai do aparelho.';

  static const String avisoTeste =
      'O teste de 20 s usa o caminho escolhido: com o híbrido ativo, é o '
      'detector híbrido que escuta; desligado, é o KWS do 2A.';

  final Future<SharedPreferences> Function() _prefs;

  static bool valido(String? valor) => valor != null && modos.contains(valor);

  static String seguro(String? valor) => valido(valor) ? valor! : padrao;

  /// O híbrido vale para esta combinação de escolha e persona?
  static bool ativaPara(String escolha, Persona persona) {
    final modo = seguro(escolha);
    if (modo == sempre) return true;
    return modo == ultron && persona == Persona.ultron;
  }

  /// Caminho de escuta que o serviço deve armar: `hibrido` ou `kws`.
  static String caminhoPara(String escolha, Persona persona) =>
      ativaPara(escolha, persona) ? 'hibrido' : 'kws';

  static String descricao(String escolha) {
    switch (seguro(escolha)) {
      case ultron:
        return 'Híbrido só no modo ULTRON. No JARVIS, o KWS segue como no 2A.';
      case sempre:
        return 'Híbrido em qualquer modo (JARVIS e ULTRON).';
      default:
        return 'Desligado: o KWS do 2A escuta sozinho, como antes.';
    }
  }

  Future<String> carregar() async {
    try {
      final prefs = await _prefs();
      return seguro(prefs.getString(chave));
    } catch (_) {
      return padrao;
    }
  }

  /// Grava a escolha; valor desconhecido vira `desligado`, nunca lança.
  Future<String> definir(String valor) async {
    final seguroValor = seguro(valor);
    try {
      final prefs = await _prefs();
      await prefs.setString(chave, seguroValor);
    } catch (_) {
      // Sem preferência, a escolha não persiste; a tela mostra o valor lido.
    }
    return seguroValor;
  }
}
