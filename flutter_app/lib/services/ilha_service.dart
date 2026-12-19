import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/ilha.dart';

/// Ponte com a ilha dinâmica do Android (`JarvisIlha.kt`).
///
/// A janela, a borda azul, a música, a notificação e o desenho dos glitches são
/// nativos: a ilha aparece por cima dos outros apps e não depende do motor
/// Flutter estar desenhando. Aqui ficam só o canal e as preferências.
class IlhaControle {
  IlhaControle._();

  static const canal = MethodChannel('com.jarvis.nova/ilha');

  static Future<EstadoDaIlha> estado() async =>
      EstadoDaIlha.deMapa(await canal.invokeMethod<Object?>('estado'));

  static Future<EstadoDaIlha> mostrar({ConfigIlha? config}) async =>
      EstadoDaIlha.deMapa(await canal.invokeMethod<Object?>(
          'mostrar', config == null ? null : {'config': config.paraMapa()}));

  static Future<EstadoDaIlha> esconder() async =>
      EstadoDaIlha.deMapa(await canal.invokeMethod<Object?>('esconder'));

  /// Reaplica posição, tamanho, borda azul, conteúdo e ritmo na ilha.
  static Future<EstadoDaIlha> aplicarConfig(ConfigIlha config) async =>
      EstadoDaIlha.deMapa(await canal.invokeMethod<Object?>(
          'aplicarConfig', {'config': config.paraMapa()}));

  /// Estado falado do JARVIS (`ouvindo`, `pensando`, `falando` ou vazio).
  static Future<void> informarVoz(String estado) =>
      canal.invokeMethod<void>('voz', {'voz': estado});

  /// Glitches vermelhos do ULTRON: 0 apaga, 1 e 2 avançam, 3 é a invasão
  /// dominando enquanto o modo é ativado.
  static Future<void> glitch(int nivel) =>
      canal.invokeMethod<void>('glitch', {'nivel': nivel.clamp(0, 3)});

  /// Abre ou fecha o terminal de reparo dentro da ilha.
  static Future<void> reparo({required bool ativo, int nivel = 0}) =>
      canal.invokeMethod<void>(
          'reparo', {'ativo': ativo, 'nivel': nivel.clamp(0, 3)});

  static Future<void> abrirAjusteSobreposicao() =>
      canal.invokeMethod<void>('abrirAjusteSobreposicao');
}

/// Se a ilha fica ligada entre aberturas do app e como ela é personalizada.
class IlhaConfigStore {
  IlhaConfigStore._();

  static const chaveIlhaAtivo = 'jarvis.ilha.ativo';
  static const chaveConfig = 'jarvis.ilha.config';

  static bool _carregada = false;
  static bool _ativo = false;
  static ConfigIlha _config = const ConfigIlha();

  static bool get carregada => _carregada;
  static bool get ativo => _ativo;
  static ConfigIlha get config => _config;

  static Future<void> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _ativo = prefs.getBool(chaveIlhaAtivo) ?? false;
      final texto = prefs.getString(chaveConfig);
      _config = texto == null || texto.trim().isEmpty
          ? const ConfigIlha()
          : ConfigIlha.deMapa(jsonDecode(texto));
    } catch (_) {
      _ativo = false;
      _config = const ConfigIlha();
    }
    _carregada = true;
  }

  /// Grava a escolha de ligar/desligar e volta na hora.
  static Future<void> definir(bool ativo) async {
    _ativo = ativo;
    _carregada = true;
    unawaited(_gravar(ativo));
  }

  static Future<void> _gravar(bool ativo) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(chaveIlhaAtivo, ativo);
    } catch (_) {
      // Sem armazenamento a ilha vale só nesta sessão.
    }
  }

  /// Guarda a personalização no disco para a próxima abertura.
  static Future<void> salvarConfig(ConfigIlha nova) async {
    final limpa = nova.normalizada();
    _config = limpa;
    _carregada = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chaveConfig, jsonEncode(limpa.paraMapa()));
    } catch (_) {
      // Sem armazenamento a escolha vale só nesta sessão.
    }
  }

  /// Salva e reaplica no Android; `false` quando a ponte nativa não respondeu.
  static Future<bool> salvarEAplicar(ConfigIlha nova) async {
    await salvarConfig(nova);
    try {
      await IlhaControle.aplicarConfig(nova.normalizada());
      return true;
    } catch (_) {
      return false;
    }
  }

  static void reiniciarParaTeste() {
    _carregada = false;
    _ativo = false;
    _config = const ConfigIlha();
  }
}
