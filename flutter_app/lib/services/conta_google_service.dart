import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/conta_google.dart';
import '../core/google_resposta.dart';

/// Acesso à conta Google (Fase 4) pela ponte nativa.
///
/// O token nunca passa pelo Flutter: a ponte devolve estado e dados. Sem o
/// canal Android (testes, PC) a resposta é honesta: não conectado e sem
/// inventar disponibilidade.
class ContaGoogleService {
  ContaGoogleService({MethodChannel? canal})
      : _canal = canal ?? const MethodChannel('com.jarvis.nova/google');

  final MethodChannel _canal;

  /// Chave de cache local de respostas do Gmail/Agenda (limpa ao desconectar).
  static const String chaveCacheRespostas = 'jarvis.google.cache';
  static const String chaveCacheNoticias = 'jarvis.noticias.cache';

  Future<Map<String, Object?>> _chamar(
    String metodo, [
    Map<String, Object?>? args,
  ]) async {
    try {
      final dados =
          await _canal.invokeMapMethod<Object?, Object?>(metodo, args);
      if (dados == null) return const {};
      return {
        for (final e in dados.entries) '${e.key}': e.value,
      };
    } on MissingPluginException {
      return const {
        'ok': false,
        'codigo': CodigoGoogle.naoConfigurado,
        'erro': 'Ponte da conta Google indisponível neste aparelho.',
      };
    } on PlatformException catch (erro) {
      return {
        'ok': false,
        'codigo': CodigoGoogle.desconhecido,
        'erro': erro.message ?? 'Falha da ponte da conta Google.',
      };
    }
  }

  Future<ContaGoogleInfo> estado() async {
    final bruto = await _chamar('estado');
    final dados = bruto['dados'];
    return ContaGoogleInfo.deJson(dados);
  }

  Future<bool> configurado() async {
    final bruto = await _chamar('estado');
    final dados = bruto['dados'];
    return dados is Map && dados['configurado'] == true;
  }

  Future<String> motivoIndisponivel() async {
    final bruto = await _chamar('estado');
    final dados = bruto['dados'];
    final motivo = dados is Map ? (dados['motivo'] ?? '').toString() : '';
    return motivo.isEmpty ? ContaGoogleRegras.avisoSemCliente : motivo;
  }

  /// Abre o consentimento no navegador. Devolve a resposta estruturada.
  Future<RespostaGoogle> iniciar() async {
    final bruto = await _chamar('iniciar');
    return RespostaGoogle.deJson(bruto);
  }

  /// Conclui o retorno do OAuth; se o código não vier, lê o pendente nativo.
  Future<RespostaGoogle> concluir({String codigo = '', String state = ''}) async {
    if (codigo.trim().isEmpty) {
      final pendente = await _chamar('retornoPendente');
      final dados = pendente['dados'];
      if (dados is Map && dados['pendente'] == true) {
        codigo = (dados['codigo'] ?? '').toString();
        state = (dados['state'] ?? '').toString();
      }
    }
    if (codigo.trim().isEmpty) {
      return const RespostaGoogle.erro(
        CodigoGoogle.invalido,
        'Nenhum retorno do Google para concluir. Toque em conectar para iniciar.',
      );
    }
    final bruto = await _chamar('concluir', {
      'codigo': codigo,
      'state': state,
    });
    return RespostaGoogle.deJson(bruto);
  }

  Future<ContaGoogleInfo> desconectar() async {
    final bruto = await _chamar('desconectar');
    await limparCacheLocal();
    final dados = bruto['dados'];
    return dados is Map
        ? ContaGoogleInfo.deJson(dados)
        : const ContaGoogleInfo();
  }

  /// Apaga os caches locais que guardam dados de e-mail/agenda/notícias.
  static Future<void> limparCacheLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(chaveCacheRespostas);
      await prefs.remove(chaveCacheNoticias);
    } catch (_) {
      // Sem preferências disponíveis não há cache para apagar.
    }
  }

  Future<bool> renovar() async {
    final bruto = await _chamar('renovar');
    final dados = bruto['dados'];
    return bruto['ok'] == true && dados is Map && dados['renovado'] == true;
  }
}
