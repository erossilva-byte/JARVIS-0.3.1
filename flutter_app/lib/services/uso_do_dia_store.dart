import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/uso_do_dia.dart';

/// Guarda o uso de tokens de IA do dia em `SharedPreferences`.
///
/// Falha de armazenamento não quebra a resposta do provedor: o registro é
/// ignorado e a pílula não mostra número inventado.
class UsoDoDiaStore {
  UsoDoDiaStore({
    Future<SharedPreferences> Function()? prefs,
    DateTime Function()? relogio,
  })  : _prefs = prefs ?? SharedPreferences.getInstance,
        _relogio = relogio ?? DateTime.now;

  static const chave = 'jarvis.uso.ia.dia';

  final Future<SharedPreferences> Function() _prefs;
  final DateTime Function() _relogio;

  Future<UsoDoDia> ler() async {
    try {
      final p = await _prefs();
      final bruto = p.getString(chave);
      if (bruto == null || bruto.trim().isEmpty) {
        return UsoDoDia.deHoje(_relogio());
      }
      return UsoDoDia.deMapa(jsonDecode(bruto), agora: _relogio());
    } catch (_) {
      return UsoDoDia.deHoje(_relogio());
    }
  }

  /// Soma uma resposta concluída ao dia de hoje.
  Future<void> registrar({int entrada = 0, int saida = 0}) async {
    try {
      final p = await _prefs();
      final agora = _relogio();
      UsoDoDia atual;
      try {
        atual = UsoDoDia.deMapa(jsonDecode(p.getString(chave) ?? 'null'),
            agora: agora);
      } catch (_) {
        atual = UsoDoDia.deHoje(agora);
      }
      final novo = atual.registrar(
        entrada: entrada,
        saida: saida,
        agora: agora,
      );
      await p.setString(chave, jsonEncode(novo.paraMapa()));
    } catch (_) {
      // Sem armazenamento: o uso de hoje não é contado.
    }
  }

  Future<void> limpar() async {
    try {
      await (await _prefs()).remove(chave);
    } catch (_) {
      // Nada gravado, nada a apagar.
    }
  }
}
