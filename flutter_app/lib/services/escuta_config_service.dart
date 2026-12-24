import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/motor_escuta.dart';
import 'kws_bridge.dart';

/// Escolha do motor de transcrição do comando — Fase 2, bloco 2E.
///
/// A preferência `jarvis.escuta.motor` fica no Flutter (o Android lê
/// `flutter.jarvis.escuta.motor`). O aceite do aviso de nuvem fica em
/// `jarvis.escuta.nuvem.aceita`. Nenhuma das duas entra no backup: são ajustes
/// locais do aparelho.
///
/// O serviço nunca troca de motor em silêncio: cada motor tem estado real
/// (pacote offline do Android, modelo local no APK, nuvem com aviso aceito e
/// chave da Groq) e um motivo explícito quando não pode rodar.
class EscutaConfigService implements ArmazenamentoDeMotor {
  EscutaConfigService({
    Future<SharedPreferences> Function()? prefs,
    ArmazenamentoDeMotor? armazenamento,
    Future<bool> Function()? chaveGroq,
  })  : _prefs = prefs ?? SharedPreferences.getInstance,
        _armazenamento = armazenamento,
        _chaveGroq = chaveGroq ?? _lerChaveGroqPadrao;

  static const String chave = MotoresDeEscuta.chave;
  static const String chaveNativa = MotoresDeEscuta.chaveNativa;
  static const String chaveNuvemAceita = MotoresDeEscuta.chaveNuvemAceita;
  static const String padrao = MotoresDeEscuta.padrao;
  static const List<String> motores = MotoresDeEscuta.ids;

  final Future<SharedPreferences> Function() _prefs;
  final ArmazenamentoDeMotor? _armazenamento;
  final Future<bool> Function() _chaveGroq;

  /// Mesma chave do cofre de provedores (`jarvis.ai.groq`), só para saber se
  /// existe. A transcrição lê o segredo pelo serviço de transcrição.
  static Future<bool> _lerChaveGroqPadrao() async {
    try {
      final valor = await const FlutterSecureStorage().read(key: 'jarvis.ai.groq');
      return valor != null && valor.trim().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  MotorEscutaGuardado get _guardado =>
      MotorEscutaGuardado(_armazenamento ?? this);

  @override
  Future<String?> ler(String chave) async {
    try {
      final prefs = await _prefs();
      return prefs.getString(chave);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> gravar(String chave, String valor) async {
    try {
      final prefs = await _prefs();
      await prefs.setString(chave, valor);
    } catch (_) {
      // Sem preferência, a escolha não persiste; a tela mostra o valor lido.
    }
  }

  Future<String> carregar() => _guardado.carregar();

  Future<String> definir(String id, {bool avisoNuvemAceito = false}) =>
      _guardado.definir(id, avisoNuvemAceito: avisoNuvemAceito);

  Future<bool> nuvemAceita() => _guardado.nuvemAceita();

  Future<bool> aceitarNuvem(bool aceito) => _guardado.aceitarNuvem(aceito);

  /// Existe chave da Groq no cofre do app?
  Future<bool> chaveGroqConfigurada() async {
    try {
      return await _chaveGroq();
    } catch (_) {
      return false;
    }
  }

  static String rotulo(String id) => MotoresDeEscuta.rotulo(id);
  static String descricao(String id) => MotoresDeEscuta.descricao(id);
  static String aviso(String id) => MotoresDeEscuta.aviso(id);

  /// Por que este motor não pode rodar agora? Vazio = disponível.
  ///
  /// Usa o estado real informado pelo Android ([KwsStatus]) e, para nuvem, o
  /// aceite do aviso e a existência de chave. Nunca presume disponibilidade.
  static String motivoIndisponivel(
    String id,
    KwsStatus status, {
    bool nuvemAceita = false,
    bool chaveNuvem = false,
  }) {
    switch (MotoresDeEscuta.seguro(id)) {
      case MotoresDeEscuta.local:
        if (status.localDisponivel) return '';
        return status.localMotivo.trim().isNotEmpty
            ? status.localMotivo.trim()
            : MotoresDeEscuta.modeloLocalAusente;
      case MotoresDeEscuta.nuvem:
        if (!status.nuvemDisponivel) {
          return status.nuvemMotivo.trim().isNotEmpty
              ? status.nuvemMotivo.trim()
              : MotoresDeEscuta.semCaminhoNuvem;
        }
        if (!nuvemAceita) return MotoresDeEscuta.avisoNuvemNaoAceito;
        if (!chaveNuvem) return MotoresDeEscuta.semChaveGroq;
        if (!MotoresDeEscuta.podeNuvem(
            avisoAceito: nuvemAceita, chaveGroq: chaveNuvem)) {
          return MotoresDeEscuta.avisoNuvem;
        }
        return '';
      default:
        if (status.offlineDisponivel) return '';
        return status.offlineMotivo.trim().isNotEmpty
            ? status.offlineMotivo.trim()
            : MotoresDeEscuta.pacoteOfflineAusente;
    }
  }
}
