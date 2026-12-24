import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/google_resposta.dart';
import '../core/noticias_manchetes.dart';

/// Busca 3 manchetes no RSS do Google Notícias, com cache e deduplicação.
///
/// Reutiliza o mesmo endereço do palco e não pede chave nem conta. O cache
/// fica em `jarvis.noticias.cache` por 30 minutos; ao desconectar a conta
/// Google ele também é apagado.
class NoticiasService {
  NoticiasService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String chaveCache = 'jarvis.noticias.cache';
  static const Duration tempoLimite = Duration(seconds: 12);

  Future<CacheManchetes> _lerCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bruto = prefs.getString(chaveCache);
      return CacheManchetes.deJson(bruto);
    } catch (_) {
      return const CacheManchetes();
    }
  }

  Future<void> _gravarCache(CacheManchetes cache) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chaveCache, jsonEncode(cache.paraJson()));
    } catch (_) {
      // Sem armazenamento, a busca continua valendo para esta chamada.
    }
  }

  /// Devolve as manchetes; usa cache válido quando existe e não foi forçado.
  Future<RespostaGoogle> buscar({
    String consulta = '',
    bool forcar = false,
    DateTime? agora,
  }) async {
    final momento = agora ?? DateTime.now();
    final termo = consulta.trim();
    final cache = await _lerCache();
    if (!forcar &&
        cache.consulta == termo &&
        cache.valido(agoraMs: momento.millisecondsSinceEpoch)) {
      return RespostaGoogle.ok({
        'manchetes': [for (final m in cache.manchetes) m.paraJson()],
        'doCache': true,
        'quandoMs': cache.quandoMs,
      });
    }
    try {
      final resposta = await _client.get(
        Uri.parse(urlManchetes(termo)),
        headers: const {
          'Accept': 'application/rss+xml, application/xml, text/xml, */*',
          'User-Agent': 'JARVIS-Nova-Fase4',
        },
      ).timeout(tempoLimite);
      if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
        return _falhaHttp(resposta.statusCode, cache);
      }
      final manchetes = extrairManchetes(resposta.body, limite: 3);
      if (manchetes.isEmpty) {
        return const RespostaGoogle.erro(
          CodigoGoogle.naoEncontrado,
          'O Google Notícias respondeu, mas não devolveu manchetes agora.',
        );
      }
      final novo = CacheManchetes(
        consulta: termo,
        quandoMs: momento.millisecondsSinceEpoch,
        manchetes: manchetes,
      );
      await _gravarCache(novo);
      return RespostaGoogle.ok({
        'manchetes': [for (final m in manchetes) m.paraJson()],
        'doCache': false,
        'quandoMs': novo.quandoMs,
      });
    } on TimeoutException {
      return _falhaRede('O Google Notícias demorou mais de 12 segundos.', cache);
    } on http.ClientException {
      return _falhaRede(
          'Não foi possível alcançar o Google Notícias. Confira a conexão.', cache);
    } on ArgumentError {
      return const RespostaGoogle.erro(
          CodigoGoogle.invalido, 'A consulta de notícias ficou inválida.');
    }
  }

  RespostaGoogle _falhaHttp(int status, CacheManchetes cache) {
    if (status == 429) {
      return _falhaRede(
          'O Google Notícias recusou por excesso de pedidos (429).', cache);
    }
    return _falhaRede(
        'O Google Notícias respondeu HTTP $status.', cache);
  }

  /// Em falha de rede, devolve o cache mesmo vencido se houver, avisando.
  RespostaGoogle _falhaRede(String mensagem, CacheManchetes cache) {
    if (cache.manchetes.isNotEmpty) {
      return RespostaGoogle.ok({
        'manchetes': [for (final m in cache.manchetes) m.paraJson()],
        'doCache': true,
        'vencido': true,
        'aviso': '$mensagem Mostrando as manchetes guardadas.',
        'quandoMs': cache.quandoMs,
      });
    }
    return RespostaGoogle.erro(CodigoGoogle.rede, mensagem);
  }
}
