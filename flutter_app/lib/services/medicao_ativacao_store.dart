import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/medicao_ativacao.dart';
import '../core/persona.dart';

/// Guarda as tentativas da medição no aparelho.
///
/// Chave `jarvis.hotword.medicao`, JSON em lista. Registro corrompido é
/// descartado, não adivinhado: uma medição errada é pior que nenhuma.
class MedicaoAtivacaoStore {
  MedicaoAtivacaoStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chave = 'jarvis.hotword.medicao';

  final Future<SharedPreferences> Function() _prefs;

  Future<MedicaoDaAtivacao> carregar() async {
    try {
      final prefs = await _prefs();
      final bruto = prefs.getString(chave);
      if (bruto == null || bruto.trim().isEmpty) {
        return MedicaoDaAtivacao.vazia;
      }
      final lista = jsonDecode(bruto);
      if (lista is! List) return MedicaoDaAtivacao.vazia;
      final falas = <FalaMedida>[];
      for (final item in lista) {
        if (item is! Map) continue;
        final fala = FalaMedida.deJson(Map<String, Object?>.from(item));
        if (fala != null) falas.add(fala);
      }
      return MedicaoDaAtivacao(falas);
    } catch (_) {
      return MedicaoDaAtivacao.vazia;
    }
  }

  Future<MedicaoDaAtivacao> salvar(MedicaoDaAtivacao medicao) async {
    try {
      final prefs = await _prefs();
      final texto = jsonEncode(
          [for (final fala in medicao.falas) fala.paraJson()]);
      await prefs.setString(chave, texto);
      return medicao;
    } catch (_) {
      return medicao;
    }
  }

  /// Registra uma tentativa e devolve a medição nova.
  Future<MedicaoDaAtivacao> registrar(Persona persona, bool acordou,
      {DateTime? quando, String aparelho = ''}) async {
    final atual = await carregar();
    final nova = atual.comFala(FalaMedida(
      persona: persona,
      acordou: acordou,
      quando: quando ?? DateTime.now(),
      aparelho: aparelho,
    ));
    return salvar(nova);
  }

  /// Apaga a medição; útil para recomeçar as 50 falas do zero.
  Future<void> limpar() async {
    try {
      final prefs = await _prefs();
      await prefs.remove(chave);
    } catch (_) {
      // Sem preferência, não há o que apagar.
    }
  }
}
