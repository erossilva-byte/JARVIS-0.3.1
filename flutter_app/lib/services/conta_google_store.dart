import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/conta_google.dart';

/// Cofre do token do Google. Injetável para teste.
abstract interface class CofreGoogle {
  Future<String?> ler();
  Future<void> gravar(String valor);
  Future<void> apagar();
}

/// Cofre seguro do aparelho (mesmo cofre das chaves de IA).
///
/// Os tokens ficam fora das preferências e fora do backup: backup nenhum leva
/// o acesso à conta Google para outro lugar.
class CofreGoogleSeguro implements CofreGoogle {
  CofreGoogleSeguro({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> ler() => _storage.read(key: ContaGoogleStore.chave);

  @override
  Future<void> gravar(String valor) =>
      _storage.write(key: ContaGoogleStore.chave, value: valor);

  @override
  Future<void> apagar() => _storage.delete(key: ContaGoogleStore.chave);
}

/// Guarda e lê a conexão Google (`jarvis.google.tokens.v1`) no cofre seguro.
///
/// Falha ou demora do cofre vira “não conectada” — nunca trava a conversa nem
/// a tela. Nada aqui sai do aparelho.
class ContaGoogleStore {
  ContaGoogleStore({CofreGoogle? cofre, DateTime Function()? agora})
      : _cofre = cofre ?? CofreGoogleSeguro(),
        _agora = agora ?? DateTime.now;

  /// Chave única da conexão; fica no cofre seguro, fora do backup.
  static const chave = 'jarvis.google.tokens.v1';

  /// Espera máxima pelo cofre antes de seguir como não conectada.
  static const esperaMaxima = Duration(milliseconds: 500);

  final CofreGoogle _cofre;
  final DateTime Function() _agora;

  DateTime get agora => _agora();

  Future<ConexaoGoogle?> ler() async {
    try {
      final bruto = await _cofre.ler().timeout(esperaMaxima);
      return ConexaoGoogle.deJson(bruto);
    } catch (_) {
      return null;
    }
  }

  Future<bool> salvar(ConexaoGoogle conexao) async {
    try {
      await _cofre
          .gravar(jsonEncode(conexao.paraJson()))
          .timeout(esperaMaxima);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> apagar() async {
    try {
      await _cofre.apagar().timeout(esperaMaxima);
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// ID do cliente OAuth (público, não é segredo) guardado nas preferências.
///
/// Pode vir do build (`--dart-define=GOOGLE_CLIENT_ID=...`) ou ser colado na
/// tela de conexão. Nunca vai para o backup.
class ConfiguracaoGoogle {
  ConfiguracaoGoogle({SharedPreferences? prefs, String? clienteIdAmbiente})
      : _prefs = prefs,
        _ambiente = clienteIdAmbiente;

  static const chave = 'jarvis.google.cliente.v1';

  static const String _ambientePadrao =
      String.fromEnvironment('GOOGLE_CLIENT_ID');

  SharedPreferences? _prefs;
  final String? _ambiente;

  /// Carrega as preferências uma vez; falha vira “sem ID configurado”.
  Future<void> preparar() async {
    if (_prefs != null) return;
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }
  }

  String get clienteId {
    final salvo = _prefs?.getString(chave)?.trim() ?? '';
    if (salvo.isNotEmpty) return salvo;
    return (_ambiente ?? _ambientePadrao).trim();
  }

  bool get configurado => clienteId.isNotEmpty;

  Future<bool> salvarClienteId(String bruto) async {
    final id = bruto.trim();
    if (erroDeClienteId(id) != null) return false;
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      return await prefs.setString(chave, id);
    } catch (_) {
      return false;
    }
  }
}
