import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';


/// Configuração de casa inteligente.
class ConfiguracaoCasaInteligente {
  const ConfiguracaoCasaInteligente({
    this.url = '',
    this.token = '',
    this.dispositivoEsp32 = '',
  });

  final String url;
  final String token;
  final String dispositivoEsp32;

  bool get configurado =>
      url.trim().isNotEmpty && token.trim().isNotEmpty;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'url': url,
        'token': token,
        'esp32': dispositivoEsp32,
      };

  static ConfiguracaoCasaInteligente deMapa(Object? bruto) {
    if (bruto is! Map) return const ConfiguracaoCasaInteligente();
    return ConfiguracaoCasaInteligente(
      url: bruto['url']?.toString().trim() ?? '',
      token: bruto['token']?.toString().trim() ?? '',
      dispositivoEsp32: bruto['esp32']?.toString().trim() ?? '',
    );
  }
}

/// Resultado de uma ação na casa.
class ResultadoCasaInteligente {
  const ResultadoCasaInteligente({
    required this.ok,
    required this.mensagem,
    this.dados = const {},
  });

  final bool ok;
  final String mensagem;
  final Map<String, Object?> dados;
}

/// Serviço de casa inteligente (Home Assistant + ESP32 via HTTP).
class CasaInteligenteService {
  CasaInteligenteService({SharedPreferences? prefs, http.Client? client})
      : _prefs = prefs,
        _client = client ?? http.Client();

  static const String chaveConfig = 'jarvis.casa_inteligente.config';

  final SharedPreferences? _prefs;
  final http.Client _client;

  Future<SharedPreferences> _instancia() async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<ConfiguracaoCasaInteligente> carregarConfig() async {
    try {
      final prefs = await _instancia();
      final bruto = prefs.getString(chaveConfig);
      if (bruto == null || bruto.trim().isEmpty) {
        return const ConfiguracaoCasaInteligente();
      }
      return ConfiguracaoCasaInteligente.deMapa(jsonDecode(bruto));
    } catch (_) {
      return const ConfiguracaoCasaInteligente();
    }
  }

  Future<bool> salvarConfig(ConfiguracaoCasaInteligente config) async {
    try {
      final prefs = await _instancia();
      return await prefs.setString(
          chaveConfig, jsonEncode(config.paraMapa()));
    } catch (_) {
      return false;
    }
  }

  Map<String, String> _cabecalhos(ConfiguracaoCasaInteligente cfg) => {
        'Authorization': 'Bearer ${cfg.token}',
        'Content-Type': 'application/json',
      };

  /// Liga um dispositivo (light/switch) pelo nome (entity_id ou friendly name).
  Future<ResultadoCasaInteligente> ligar(String alvo) async {
    final cfg = await carregarConfig();
    if (!cfg.configurado) {
      return const ResultadoCasaInteligente(
        ok: false,
        mensagem:
            'Casa inteligente não configurada. Defina a URL e o token do Home Assistant em Ajustes.',
      );
    }
    final entityId = _resolverEntidade(alvo);
    final dominio = entityId.split('.').first;
    final servico = dominio == 'light' ? 'turn_on' : 'turn_on';
    try {
      final resp = await _client
          .post(
            Uri.parse('${cfg.url}/api/services/$dominio/$servico'),
            headers: _cabecalhos(cfg),
            body: jsonEncode({'entity_id': entityId}),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return ResultadoCasaInteligente(
          ok: true,
          mensagem: '“$alvo” ligado.',
          dados: {'entity_id': entityId},
        );
      }
      return ResultadoCasaInteligente(
        ok: false,
        mensagem: 'Falha ao ligar “$alvo” (HTTP ${resp.statusCode}).',
      );
    } catch (e) {
      return ResultadoCasaInteligente(ok: false, mensagem: 'Erro de rede: $e');
    }
  }

  /// Desliga um dispositivo.
  Future<ResultadoCasaInteligente> desligar(String alvo) async {
    final cfg = await carregarConfig();
    if (!cfg.configurado) {
      return const ResultadoCasaInteligente(
        ok: false,
        mensagem:
            'Casa inteligente não configurada. Defina a URL e o token do Home Assistant em Ajustes.',
      );
    }
    final entityId = _resolverEntidade(alvo);
    final dominio = entityId.split('.').first;
    try {
      final resp = await _client
          .post(
            Uri.parse('${cfg.url}/api/services/$dominio/turn_off'),
            headers: _cabecalhos(cfg),
            body: jsonEncode({'entity_id': entityId}),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return ResultadoCasaInteligente(
          ok: true,
          mensagem: '“$alvo” desligado.',
          dados: {'entity_id': entityId},
        );
      }
      return ResultadoCasaInteligente(
        ok: false,
        mensagem: 'Falha ao desligar “$alvo” (HTTP ${resp.statusCode}).',
      );
    } catch (e) {
      return ResultadoCasaInteligente(ok: false, mensagem: 'Erro de rede: $e');
    }
  }

  /// Status geral (lista de estados).
  Future<ResultadoCasaInteligente> status() async {
    final cfg = await carregarConfig();
    if (!cfg.configurado) {
      return const ResultadoCasaInteligente(
        ok: false,
        mensagem:
            'Casa inteligente não configurada. Defina a URL e o token do Home Assistant em Ajustes.',
      );
    }
    try {
      final resp = await _client
          .get(
            Uri.parse('${cfg.url}/api/states'),
            headers: _cabecalhos(cfg),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final dados = jsonDecode(resp.body);
        final total = dados is List ? dados.length : 0;
        return ResultadoCasaInteligente(
          ok: true,
          mensagem: 'Casa conectada. $total dispositivos encontrados.',
        );
      }
      return ResultadoCasaInteligente(
        ok: false,
        mensagem: 'Falha ao consultar a casa (HTTP ${resp.statusCode}).',
      );
    } catch (e) {
      return ResultadoCasaInteligente(ok: false, mensagem: 'Erro de rede: $e');
    }
  }

  /// Lista dispositivos (nome + estado).
  Future<ResultadoCasaInteligente> listar() async {
    final cfg = await carregarConfig();
    if (!cfg.configurado) {
      return const ResultadoCasaInteligente(
        ok: false,
        mensagem:
            'Casa inteligente não configurada. Defina a URL e o token do Home Assistant em Ajustes.',
      );
    }
    try {
      final resp = await _client
          .get(
            Uri.parse('${cfg.url}/api/states'),
            headers: _cabecalhos(cfg),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final dados = jsonDecode(resp.body);
        if (dados is! List) {
          return const ResultadoCasaInteligente(
              ok: false, mensagem: 'Resposta inválida do Home Assistant.');
        }
        final linhas = <String>[];
        for (final item in dados.take(20)) {
          if (item is Map) {
            final id = item['entity_id']?.toString() ?? '';
            final estado = item['state']?.toString() ?? '';
            if (id.isNotEmpty) linhas.add('$id: $estado');
          }
        }
        return ResultadoCasaInteligente(
          ok: true,
          mensagem: linhas.isEmpty
              ? 'Nenhum dispositivo encontrado.'
              : 'Dispositivos:\\n${linhas.join('\\n')}',
        );
      }
      return ResultadoCasaInteligente(
        ok: false,
        mensagem: 'Falha ao listar (HTTP ${resp.statusCode}).',
      );
    } catch (e) {
      return ResultadoCasaInteligente(ok: false, mensagem: 'Erro de rede: $e');
    }
  }

  /// Liga/desliga direto num ESP32 por HTTP (endpoint /relay?state=on|off).
  Future<ResultadoCasaInteligente> esp32(String ip, bool ligar) async {
    if (ip.trim().isEmpty) {
      return const ResultadoCasaInteligente(
        ok: false,
        mensagem: 'IP do ESP32 não configurado.',
      );
    }
    try {
      final uri = Uri.parse(
          'http://$ip/relay?state=${ligar ? 'on' : 'off'}');
      final resp = await _client.get(uri).timeout(const Duration(seconds: 5));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return ResultadoCasaInteligente(
          ok: true,
          mensagem: 'ESP32 ${ligar ? 'ligado' : 'desligado'}.',
        );
      }
      return ResultadoCasaInteligente(
        ok: false,
        mensagem: 'ESP32 respondeu HTTP ${resp.statusCode}.',
      );
    } catch (e) {
      return ResultadoCasaInteligente(ok: false, mensagem: 'Erro de rede: $e');
    }
  }

  /// Converte um nome amigável em entity_id (heurística simples).
  String _resolverEntidade(String alvo) {
    final limpo = alvo.trim().toLowerCase();
    // Se já parece entity_id (domínio.id), usa direto.
    if (limpo.contains('.')) return limpo.replaceAll(' ', '_');
    // Mapeia palavras comuns para domínios.
    if (limpo.contains('luz') || limpo.contains('lampada') || limpo.contains('lâmpada')) {
      return 'light.${_slug(limpo)}';
    }
    if (limpo.contains('tv') || limpo.contains('televisão') || limpo.contains('televisao')) {
      return 'switch.${_slug(limpo)}';
    }
    return 'switch.${_slug(limpo)}';
  }

  String _slug(String texto) {
    return texto
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }
}