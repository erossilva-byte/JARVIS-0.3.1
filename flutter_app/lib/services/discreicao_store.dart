import 'package:shared_preferences/shared_preferences.dart';

import '../core/discreicao.dart';

/// Guarda o modo discrição no aparelho.
///
/// Chave `jarvis.discreicao.ativa`, booleano. Ler aplica o valor em
/// [Discreicao]; gravar também, para a fala e a pílula mudarem na hora.
/// Preferência ausente ou ilegível vale como desligado — nunca como ligado por
/// engano, porque o padrão do app é falar.
class DiscreicaoStore {
  DiscreicaoStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chave = Discreicao.chave;

  final Future<SharedPreferences> Function() _prefs;

  /// Lê a preferência, aplica no estado e devolve o valor.
  Future<bool> carregar() async {
    try {
      final prefs = await _prefs();
      final valor = prefs.getBool(chave) ?? false;
      Discreicao.definir(valor);
      return valor;
    } catch (_) {
      Discreicao.definir(false);
      return false;
    }
  }

  /// Grava e aplica; devolve o que ficou valendo.
  Future<bool> salvar(bool ativo) async {
    Discreicao.definir(ativo);
    try {
      final prefs = await _prefs();
      await prefs.setBool(chave, ativo);
    } catch (_) {
      // Sem preferência o modo vale nesta sessão, mas não sobrevive ao app.
    }
    return ativo;
  }

  /// Inverte o valor atual (já aplicado) e grava.
  Future<bool> alternar() => salvar(!Discreicao.ativa);
}
