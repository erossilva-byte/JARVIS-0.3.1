import 'package:shared_preferences/shared_preferences.dart';

import '../core/cadastro_voz.dart';

/// Armazena perfis de voz cadastrados (fora do backup).
class CadastroVozService {
  CadastroVozService({SharedPreferences? prefs}) : _prefs = prefs;

  static const String chavePerfis = 'jarvis.cadastro_voz.perfis';

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _instancia() async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<List<PerfilVoz>> carregar() async {
    try {
      final prefs = await _instancia();
      final bruto = prefs.getString(chavePerfis);
      if (bruto == null || bruto.trim().isEmpty) return const [];
      // Formato simples: perfis separados por linha, cada um em JSON.
      final saida = <PerfilVoz>[];
      for (final linha in bruto.split('\n')) {
        if (linha.trim().isEmpty) continue;
        try {
          final dados = Uri.splitQueryString(linha); // not ideal but safe
          // Fallback: tenta parse direto via deMapa com json não disponível aqui.
          // Usamos um formato minimal: id|nome|ativo|amostras (vírgula)
          final partes = linha.split('|');
          if (partes.length < 3) continue;
          final amostras = partes.length >= 4 && partes[3].trim().isNotEmpty
              ? partes[3].split(',')
              : const <String>[];
          saida.add(PerfilVoz(
            id: partes[0].trim(),
            nome: partes[1].trim(),
            ativo: partes[2].trim() == '1',
            amostras: List.unmodifiable(amostras.map((a) => a.trim()).where((a) => a.isNotEmpty)),
          ));
        } catch (_) {
          // ignora linha inválida
        }
      }
      return saida;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> salvar(List<PerfilVoz> perfis) async {
    try {
      final prefs = await _instancia();
      final linhas = perfis.map((p) =>
          '${p.id}|${p.nome}|${p.ativo ? 1 : 0}|${p.amostras.join(',')}').join('\n');
      return await prefs.setString(chavePerfis, linhas);
    } catch (_) {
      return false;
    }
  }

  Future<PerfilVoz?> perfilAtivo() async {
    final perfis = await carregar();
    return perfilVozAtivo(perfis);
  }
}
