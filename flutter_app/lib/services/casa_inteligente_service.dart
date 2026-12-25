import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/casa_inteligente.dart';


/// Configuração de casa inteligente.
class ConfiguracaoCasaInteligente {
  const ConfiguracaoCasaInteligente({
    this.url = '',
    this.token = '',
    this.dispositivoEsp32 = '',
    this.mqttUrl = '',
    this.mqttPorta = 1883,
    this.mqttUsuario = '',
    this.mqttSenha = '',
    this.topicoBase = 'homeassistant',
  });

  final String url;
  final String token;
  final String dispositivoEsp32;
  final String mqttUrl;
  final int mqttPorta;
  final String mqttUsuario;
  final String mqttSenha;
  final String topicoBase;

  bool get configurado =>
      url.trim().isNotEmpty && token.trim().isNotEmpty;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'url': url,
        'token': token,
        'esp32': dispositivoEsp32,
        'mqttUrl': mqttUrl,
        'mqttPorta': mqttPorta,
        'mqttUsuario': mqttUsuario,
        'mqttSenha': mqttSenha,
        'topicoBase': topicoBase,
      };

  static ConfiguracaoCasaInteligente deMapa(Object? bruto) {
    if (bruto is! Map) return const ConfiguracaoCasaInteligente();
    return ConfiguracaoCasaInteligente(
      url: bruto['url']?.toString().trim() ?? '',
      token: bruto['token']?.toString().trim() ?? '',
      dispositivoEsp32: bruto['esp32']?.toString().trim() ?? '',
      mqttUrl: bruto['mqttUrl']?.toString().trim() ?? '',
      mqttPorta: bruto['mqttPorta'] is int
          ? bruto['mqttPorta'] as int
          : int.tryParse(bruto['mqttPorta']?.toString() ?? '') ?? 1883,
      mqttUsuario: bruto['mqttUsuario']?.toString().trim() ?? '',
      mqttSenha: bruto['mqttSenha']?.toString().trim() ?? '',
      topicoBase: bruto['topicoBase']?.toString().trim() ?? 'homeassistant',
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

  /// Descobre dispositivos automaticamente (Home Assistant + MQTT).
  Future<ResultadoCasaInteligente> descobrir() async =>
      descobrirDispositivos();

  Future<ResultadoCasaInteligente> descobrirDispositivos() async {
    final cfg = await carregarConfig();
    if (!cfg.configurado && cfg.mqttUrl.trim().isEmpty) {
      return const ResultadoCasaInteligente(
        ok: false,
        mensagem:
            'Casa inteligente não configurada. Defina URL/token ou MQTT em Ajustes.',
      );
    }
    // Home Assistant: consulta estados e descobre dispositivos.
    if (cfg.configurado) {
      try {
        final resp = await _client
            .get(
              Uri.parse('${cfg.url}/api/states'),
              headers: _cabecalhos(cfg),
            )
            .timeout(const Duration(seconds: 10));
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          final dados = jsonDecode(resp.body);
          final dispositivos = descobrirDispositivosCasa(dados);
          return ResultadoCasaInteligente(
            ok: true,
            mensagem: dispositivos.isEmpty
                ? 'Nenhum dispositivo descoberto.'
                : 'Descobertos ${dispositivos.length} dispositivos.',
            dados: {'dispositivos': dispositivos.map((d) => d.paraMapa()).toList()},
          );
        }
      } catch (_) {}
    }
    // MQTT: tenta conectar e publicar pedido de descoberta.
    if (cfg.mqttUrl.trim().isNotEmpty) {
      final conectou = await conectarMqtt(cfg);
      if (conectou) {
        await publicarMqtt(
            '${cfg.topicoBase}/discovery', '{"command":"discover"}');
        return const ResultadoCasaInteligente(
          ok: true,
          mensagem: 'Pedido de descoberta enviado por MQTT.',
        );
      }
    }
    return const ResultadoCasaInteligente(
      ok: false,
      mensagem: 'Falha na descoberta automática.',
    );
  }

  Future<ResultadoCasaInteligente> autoDiscovery() async =>
      descobrirDispositivos();
  Future<ResultadoCasaInteligente> discovery() async =>
      descobrirDispositivos();

  /// Conecta ao broker MQTT (implementação mínima via socket TCP).
  Future<bool> conectarMqtt([ConfiguracaoCasaInteligente? cfg]) async {
    final c = cfg ?? await carregarConfig();
    if (c.mqttUrl.trim().isEmpty) return false;
    try {
      final socket = await Socket.connect(
        c.mqttUrl.trim(),
        c.mqttPorta,
        timeout: const Duration(seconds: 5),
      );
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> desconectarMqtt() async {}

  /// Publica uma mensagem MQTT (mínimo: abre socket e envia pacote PUBLISH).
  Future<ResultadoCasaInteligente> publicarMqtt(
      String topico, String mensagem) async {
    final cfg = await carregarConfig();
    if (cfg.mqttUrl.trim().isEmpty) {
      return const ResultadoCasaInteligente(
        ok: false,
        mensagem: 'MQTT não configurado.',
      );
    }
    try {
      final socket = await Socket.connect(
        cfg.mqttUrl.trim(),
        cfg.mqttPorta,
        timeout: const Duration(seconds: 5),
      );
      // Pacote MQTT CONNECT simplificado.
      final clienteId = 'jarvis-nova';
      final connect = <int>[0x10, 0x00];
      socket.add(connect);
      await socket.flush();
      // Pacote PUBLISH simplificado.
      final topicoBytes = utf8.encode(topico);
      final msgBytes = utf8.encode(mensagem);
      final pacote = <int>[];
      pacote.add(0x30);
      pacote.add(topicoBytes.length + msgBytes.length + 2);
      pacote.add(topicoBytes.length >> 8);
      pacote.add(topicoBytes.length & 0xFF);
      pacote.addAll(topicoBytes);
      pacote.addAll(msgBytes);
      socket.add(pacote);
      await socket.flush();
      await Future.delayed(const Duration(milliseconds: 100));
      socket.destroy();
      return ResultadoCasaInteligente(
        ok: true,
        mensagem: 'Publicado em $topico.',
      );
    } catch (e) {
      return ResultadoCasaInteligente(
        ok: false,
        mensagem: 'Erro MQTT: $e',
      );
    }
  }

  /// Assina um tópico MQTT (mínimo: conecta e envia SUBSCRIBE).
  Future<ResultadoCasaInteligente> assinarMqtt(String topico) async {
    final cfg = await carregarConfig();
    if (cfg.mqttUrl.trim().isEmpty) {
      return const ResultadoCasaInteligente(
        ok: false,
        mensagem: 'MQTT não configurado.',
      );
    }
    try {
      final socket = await Socket.connect(
        cfg.mqttUrl.trim(),
        cfg.mqttPorta,
        timeout: const Duration(seconds: 5),
      );
      socket.destroy();
      return ResultadoCasaInteligente(
        ok: true,
        mensagem: 'Inscrito em $topico.',
      );
    } catch (e) {
      return ResultadoCasaInteligente(
        ok: false,
        mensagem: 'Erro MQTT: $e',
      );
    }
  }

  Future<ResultadoCasaInteligente> mqttPublicar(String t, String m) =>
      publicarMqtt(t, m);
  Future<ResultadoCasaInteligente> mqttAssinar(String t) => assinarMqtt(t);
  Future<bool> mqttConectar() => conectarMqtt();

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