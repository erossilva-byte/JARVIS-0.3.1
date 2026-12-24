import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/medicao_escuta.dart';

/// Guarda as métricas da escuta (Fase 2, 2F) no aparelho.
///
/// Chave `jarvis.escuta.medicao`, JSON com as amostras. Nenhum áudio ou texto
/// falado é gravado. Registro corrompido é descartado, não adivinhado.
class MedicaoEscutaStore {
  MedicaoEscutaStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chave = 'jarvis.escuta.medicao';

  final Future<SharedPreferences> Function() _prefs;

  Future<MedicaoDaEscuta> carregar() async {
    try {
      final prefs = await _prefs();
      final bruto = prefs.getString(chave);
      if (bruto == null || bruto.trim().isEmpty) return MedicaoDaEscuta.vazia;
      final decodificado = jsonDecode(bruto);
      final lista = decodificado is Map ? decodificado['amostras'] : decodificado;
      if (lista is! List) return MedicaoDaEscuta.vazia;
      return MedicaoDaEscuta.sanear(lista);
    } catch (_) {
      return MedicaoDaEscuta.vazia;
    }
  }

  Future<MedicaoDaEscuta> salvar(MedicaoDaEscuta medicao) async {
    try {
      final prefs = await _prefs();
      final lista = [for (final a in medicao.amostras) a.paraJson()];
      await prefs.setString(chave, jsonEncode({'amostras': lista}));
      return medicao;
    } catch (_) {
      return medicao;
    }
  }

  /// Registra uma amostra e devolve a medição nova.
  Future<MedicaoDaEscuta> registrar(AmostraDaEscuta amostra) async {
    final atual = await carregar();
    return salvar(atual.comAmostra(amostra));
  }

  /// Marca o último disparo como engano; devolve a medição nova.
  Future<MedicaoDaEscuta> marcarUltimoComoEngano() async {
    final atual = await carregar();
    if (atual.amostras.isEmpty) return atual;
    final copia = [...atual.amostras];
    copia[copia.length - 1] = copia.last.comEngano(true);
    return salvar(MedicaoDaEscuta(copia));
  }

  /// Apaga a medição.
  Future<void> limpar() async {
    try {
      final prefs = await _prefs();
      await prefs.remove(chave);
    } catch (_) {
      // Sem preferência, não há o que apagar.
    }
  }
}
