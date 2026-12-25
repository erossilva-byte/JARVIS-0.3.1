import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/fundo_conversa.dart';

/// Armazena o histórico curto da conversa em segundo plano.
class FundoConversaService {
  FundoConversaService({SharedPreferences? prefs}) : _prefs = prefs;

  static const String chaveHistorico = 'jarvis.fundo.conversa.v1';
  static const String chaveHistoricoFundo = chaveHistorico;
  static const String chaveConversaFundo = chaveHistorico;

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _instancia() async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<HistoricoFundo> carregar() async {
    try {
      final prefs = await _instancia();
      final bruto = prefs.getString(chaveHistorico);
      if (bruto == null || bruto.trim().isEmpty) {
        return HistoricoFundo();
      }
      final lista = jsonDecode(bruto);
      return HistoricoFundo.deLista(lista);
    } catch (_) {
      return HistoricoFundo();
    }
  }

  Future<bool> salvar(HistoricoFundo historico) async {
    try {
      final prefs = await _instancia();
      final texto = jsonEncode(historico.paraLista());
      return await prefs.setString(chaveHistorico, texto);
    } catch (_) {
      return false;
    }
  }

  Future<bool> limpar() async {
    try {
      final prefs = await _instancia();
      return await prefs.remove(chaveHistorico);
    } catch (_) {
      return false;
    }
  }

  /// Alias: registrar um turno e salvar.
  Future<bool> registrar(TurnoFundo turno, {HistoricoFundo? historico}) async {
    final h = historico ?? await carregar();
    h.adicionar(turno);
    return salvar(h);
  }
}

/// Alias da classe.
typedef ConversaFundoService = FundoConversaService;
typedef FundoComandosService = FundoConversaService;
typedef ComandosFundoService = FundoConversaService;
