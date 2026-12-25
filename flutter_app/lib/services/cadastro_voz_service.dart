import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/cadastro_voz.dart';

/// Armazena perfis de voz cadastrados (fora do backup).
class CadastroVozService {
  CadastroVozService({SharedPreferences? prefs}) : _prefs = prefs;

  static const String chavePerfis = 'jarvis.cadastro_voz.perfis';

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _instancia() async =>
      _prefs ?? await SharedPreferences.getInstance();

  /// Carrega os perfis salvos. Devolve lista vazia em caso de falha.
  Future<List<PerfilVoz>> carregar() async {
    try {
      final prefs = await _instancia();
      final bruto = prefs.getString(chavePerfis);
      if (bruto == null || bruto.trim().isEmpty) return const [];
      final dados = jsonDecode(bruto);
      if (dados is! List) return const [];
      final saida = <PerfilVoz>[];
      for (final item in dados) {
        final perfil = PerfilVoz.deMapa(item);
        if (perfil != null) saida.add(perfil);
      }
      return saida;
    } catch (_) {
      return const [];
    }
  }

  /// Salva a lista de perfis. Devolve `true` quando persistiu.
  Future<bool> salvar(List<PerfilVoz> perfis) async {
    try {
      final prefs = await _instancia();
      final json = jsonEncode(perfis.map((p) => p.paraMapa()).toList());
      return await prefs.setString(chavePerfis, json);
    } catch (_) {
      return false;
    }
  }

  /// Atalho: carrega e devolve o perfil ativo (ou null).
  Future<PerfilVoz?> perfilAtivo() async {
    final perfis = await carregar();
    return perfilVozAtivo(perfis);
  }

  /// Adiciona ou atualiza um perfil e persiste.
  Future<bool> salvarPerfil(PerfilVoz perfil) async {
    final perfis = await carregar();
    final novos = adicionarPerfilVoz(perfis, perfil);
    // Se já existia, substitui.
    final idx = novos.indexWhere((p) => p.id == perfil.id);
    if (idx >= 0) {
      final copia = List<PerfilVoz>.of(novos);
      copia[idx] = perfil;
      return salvar(copia);
    }
    return salvar(novos);
  }
}

/// Alias da classe.
typedef CadastroDeVozService = CadastroVozService;
typedef VoiceProfileService = CadastroVozService;