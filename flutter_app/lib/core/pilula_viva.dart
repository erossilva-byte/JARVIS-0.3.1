/// O retrato vivo da pílula — montado a partir da persona em vigor.
///
/// A pílula do topo só mostra o que o Dart manda. Aqui fica a regra de montagem:
/// hora do aparelho, cor e rótulo do modo (a persona), estado da escuta, áudio,
/// bateria e privacidade. Nada é inventado: bateria desconhecida fica `?`,
/// áudio parado fica "quieto", e a pessoa escolhida no topo entra no retrato.
///
/// Dart puro: quem fala com o Android é `services/pilula_service.dart`.
library;

import 'ilha.dart';
import 'persona.dart';
import 'proximo_alarme.dart';
import 'troca_ilha.dart';
import 'uso_do_dia.dart';

/// Regras do retrato vivo e da decisão de atualizar.
class PilulaViva {
  const PilulaViva._();

  /// Traduz a fase do detector de palavra de ativação para o estado da pílula.
  ///
  /// A fase vem de `KwsPhase.name`; a tradução mora aqui para o núcleo não
  /// depender do controlador de voz.
  static EstadoDoJarvis estadoDe(String fase) => switch (fase.trim()) {
        'listening' => EstadoDoJarvis.ouvindo,
        'starting' || 'stopping' => EstadoDoJarvis.pensando,
        'error' || 'unavailable' => EstadoDoJarvis.erro,
        'idle' => EstadoDoJarvis.esperando,
        // Antes de verificar, a pílula não afirma que está ouvindo.
        _ => EstadoDoJarvis.pausado,
      };

  /// Monta o retrato com a persona em vigor.
  static RetratoDaIlha montar({
    required DateTime agora,
    Persona? persona,
    String faseEscuta = 'unknown',
    EstadoDoJarvis? estado,
    EstadoDeAudio audio = EstadoDeAudio.silencio,
    FaixaNaIlha? faixa,
    int? bateria,
    bool carregando = false,
    bool telaBloqueada = false,
    bool modoDiscreto = false,
    String appEmFoco = '',
    bool microfoneEmUso = false,
    bool cameraEmUso = false,
    bool lanternaAcesa = false,
    bool musicaTocando = false,
    bool mudo = false,
    ProximoAlarme? proximoAlarme,
    List<String> ultimosComandos = const [],
    UsoDoDia? usoDoDia,
  }) {
    final atual = persona ?? PersonaAtiva.atual;
    final alarme = proximoAlarme ?? const ProximoAlarme();
    return RetratoDaIlha(
      momento: agora,
      modo: TrocaPelaIlha.modoDe(atual),
      jarvis: estado ?? estadoDe(faseEscuta),
      audio: audio,
      faixa: faixa,
      bateria: bateria,
      carregando: carregando,
      telaBloqueada: telaBloqueada,
      modoDiscreto: modoDiscreto,
      appEmFoco: appEmFoco,
      microfoneEmUso: microfoneEmUso,
      cameraEmUso: cameraEmUso,
      lanternaAcesa: lanternaAcesa,
      musicaTocando: musicaTocando,
      mudo: mudo,
      proximoAlarme: alarme.texto(agora),
      ultimosComandos: ultimosComandos,
      usoDoDia: usoDoDia?.texto() ?? '',
    );
  }

  /// O retrato mudou o suficiente para valer uma atualização?
  ///
  /// Compara o que o Android desenha, não o objeto: o minuto da hora, o modo, a
  /// cor, o estado, o áudio, a faixa, a bateria, a privacidade e a visibilidade.
  /// Atualizar a cada tique sem mudança gastaria a ponte à toa.
  static bool mudou(RetratoDaIlha? anterior, RetratoDaIlha agora) {
    if (anterior == null) return true;
    final a = anterior.paraMapa();
    final b = agora.paraMapa();
    for (final chave in const [
      'modo',
      'corModo',
      'hora',
      'jarvis',
      'audio',
      'tituloFaixa',
      'tempoDaFaixa',
      'bateriaTexto',
      'privacidade',
      'proximoAlarme',
      'usoDoDia',
      'visivel',
      'discreto',
    ]) {
      if (a[chave] != b[chave]) return true;
    }
    // O estado dos botões muda o rótulo do toque: se mudou, o retrato muda.
    if (anterior.lanternaAcesa != agora.lanternaAcesa ||
        anterior.musicaTocando != agora.musicaTocando ||
        anterior.mudo != agora.mudo) {
      return true;
    }
    // Lista de comandos: compara o conteúdo, não a identidade da lista.
    if (anterior.ultimosComandos.join('\n') !=
        agora.ultimosComandos.join('\n')) {
      return true;
    }
    return false;
  }

  /// Modo da pílula como texto, para a tela de ajustes e o contrato.
  static String rotuloDoModo(Persona persona) =>
      TrocaPelaIlha.modoDe(persona).rotulo;
}
