/// Portão do modo tático para as ações do aparelho — bloco 173.
///
/// O bloco 169 filtrou telas e catálogo. O relatório dele disse, sem enfeite,
/// que ligar, mandar mensagem e tocar música continuavam valendo em qualquer
/// modo. Este arquivo fecha essa porta: cada caminho do aparelho consulta o
/// modo antes de pedir qualquer coisa ao Android.
///
/// A regra é uma só: o grupo da ação precisa estar liberado no modo. Quando não
/// está, volta a frase que diz o modo, o grupo e como liberar (trocar para o
/// modo Livre no mapa da voz).
///
/// O que continua fora do portão: as ações que não passam por
/// `TarefasDaVoz` nem por `ExecutorComandosAndroid` — por exemplo, o toque
/// direto nas telas do app. O portão vale para a voz e para as rotinas que
/// usam esses mesmos executores.
///
/// Dart puro: dependências de núcleo, testável sem emulador.
library;

import 'comandos_android.dart';
import 'midia_voz.dart';
import 'modo_tatico.dart';

class PortaoTatico {
  PortaoTatico._();

  /// Ligar ou encerrar ligação.
  static String? daLigacao() => _bloqueio(
        GrupoDeFerramentas.comunicacao,
        'ligar ou encerrar ligação',
      );

  /// Mandar ou responder mensagem.
  static String? daMensagem() => _bloqueio(
        GrupoDeFerramentas.comunicacao,
        'mandar ou responder mensagem',
      );

  /// Pedir rota ao app de navegação.
  static String? daRota() => _bloqueio(
        GrupoDeFerramentas.aparelho,
        'traçar rota',
      );

  /// Tocar, pausar ou trocar de música.
  static String? daMusica() => _bloqueio(
        GrupoDeFerramentas.midia,
        'controlar a música',
      );

  /// Ler o que está tocando não muda nada, mas ainda é mídia: no modo
  /// Engenharia a resposta é a mesma recusa, dita com o motivo certo.
  static String? daMidia(TipoDeMidia tipo) {
    final rotulo = switch (tipo) {
      TipoDeMidia.estado => 'ver o que está tocando',
      TipoDeMidia.playlist => 'tocar uma playlist',
      TipoDeMidia.enfileirar => 'enfileirar música',
    };
    return _bloqueio(
      GrupoDeFerramentas.midia,
      rotulo,
    );
  }

  /// Ativar ou desativar o núcleo flutuante.
  static String? doNucleo() => _bloqueio(
        GrupoDeFerramentas.aparelho,
        'mexer no núcleo flutuante',
      );

  /// Comandos Android de baixo risco (lanterna, volume, app, alarme, local).
  static String? doComando(ComandoAndroid comando) {
    final rotulo = switch (comando) {
      ComandoLanterna() => 'ligar ou desligar a lanterna',
      ComandoVolume() => 'mudar o volume',
      ComandoAbrirApp() => 'abrir outro app',
      ComandoAlarme() => 'mexer no alarme',
      ComandoLocalizacao() => 'ver a localização',
    };
    return _bloqueio(GrupoDeFerramentas.aparelho, rotulo);
  }

  /// Bloqueio por grupo, com rótulo próprio; `null` quando o modo libera.
  static String? _bloqueio(GrupoDeFerramentas grupo, String rotulo) {
    if (ModoTaticoAtivo.modo.permite(grupo)) return null;
    return 'O modo ${ModoTaticoAtivo.modo.nome} não faz “$rotulo”: o grupo '
        '“${grupo.nome}” está fora deste modo. Troque para o modo Livre no mapa '
        'da voz.';
  }
}
