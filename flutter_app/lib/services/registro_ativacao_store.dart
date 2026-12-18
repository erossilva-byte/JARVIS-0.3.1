import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/registro_ativacao.dart';

/// Chave do registro nas preferências. Não é segredo: são os disparos locais.
const chaveRegistroAtivacao = 'jarvis.hotword.disparos';

/// Guarda os últimos 20 disparos no aparelho.
///
/// Falha de preferência não derruba a escuta: sem registro, `carregar` devolve
/// lista vazia e `registrar` devolve `false`. Nada é inventado.
class RegistroDeAtivacaoStore implements RegistroDaAtivacao {
  const RegistroDeAtivacaoStore();

  @override
  Future<List<DisparoDaAtivacao>> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bruto = prefs.getString(chaveRegistroAtivacao);
      if (bruto == null || bruto.trim().isEmpty) return const [];
      final decodificado = jsonDecode(bruto);
      if (decodificado is! List) return const [];
      return RegistroDeDisparos.sanear(decodificado);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<bool> registrar(DisparoDaAtivacao disparo) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final atuais = await carregar();
      final novos = RegistroDeDisparos.comNovo(atuais, disparo);
      await prefs.setString(
        chaveRegistroAtivacao,
        jsonEncode([for (final d in novos) d.paraMapa()]),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> limpar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(chaveRegistroAtivacao);
      return true;
    } catch (_) {
      return false;
    }
  }
}
