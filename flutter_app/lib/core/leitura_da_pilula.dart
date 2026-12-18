/// O que vem do aparelho para o retrato da pílula — bloco 194.
///
/// Até aqui o retrato só tinha hora e persona: bateria ficava `?`, áudio ficava
/// “quieto” e os botões mostravam sempre o rótulo de ligar. Este arquivo
/// traduz o que o Android informa (estado do aparelho e sessão de mídia) no que
/// a pílula desenha — sem inventar nada: sem leitura, bateria continua nula
/// (`?`), música continua parada e o mudo fica falso.
///
/// Dart puro: quem lê os canais é `services/pilula_service.dart`.
library;

import 'ambiente_da_pilula.dart';
import 'aparelho.dart';
import 'audio_da_pilula.dart';
import 'historico_voz.dart';
import 'ilha.dart';
import 'proximo_alarme.dart';
import 'ultimos_comandos.dart';
import 'uso_do_dia.dart';

/// Retrato lido das fontes reais do aparelho, antes de virar `RetratoDaIlha`.
class LeituraDaPilula {
  const LeituraDaPilula({
    this.bateria,
    this.carregando = false,
    this.audio = EstadoDeAudio.silencio,
    this.faixa,
    this.lanternaAcesa = false,
    this.musicaTocando = false,
    this.mudo = false,
    this.telaBloqueada = false,
    this.appEmFoco = '',
    this.microfoneEmUso = false,
    this.cameraEmUso = false,
    this.proximoAlarme = const ProximoAlarme(),
    this.ultimosComandos = const [],
    this.usoDoDia,
  });

  final int? bateria;
  final bool carregando;
  final EstadoDeAudio audio;
  final FaixaNaIlha? faixa;

  /// Lanterna acesa, lida do estado dos comandos do Android.
  final bool lanternaAcesa;

  /// Alguma sessão de mídia está tocando agora.
  final bool musicaTocando;

  /// Volume de mídia em zero.
  final bool mudo;

  /// Tela de senha na frente: a pílula não desenha.
  final bool telaBloqueada;

  /// Pacote do app em foco (para esconder em vídeo/jogo).
  final String appEmFoco;

  /// Indicador de privacidade do sistema: microfone/câmera em uso.
  final bool microfoneEmUso;
  final bool cameraEmUso;

  /// Próximo alarme do aparelho (bloco 199).
  final ProximoAlarme proximoAlarme;

  /// Linhas dos 3 últimos comandos (bloco 200); vazia quando não houve leitura.
  final List<String> ultimosComandos;

  /// Uso de tokens de IA do dia (bloco 203); `null` quando não houve leitura.
  final UsoDoDia? usoDoDia;

  /// Traduz as fontes do aparelho no que a pílula mostra.
  ///
  /// - `aparelho` nulo (sem resposta do Android) deixa bateria nula e volume
  ///   desconhecido, e por isso o mudo fica falso;
  /// - `midia` é o mapa da sessão de mídia: só é “tocando” com `tocando: true`;
  ///   faixa só existe quando há título, e a duração só entra se o Android
  ///   informar — título sem artista aparece sem o traço, sem número inventado;
  /// - `bateria` fora de 0–100 é ignorada (fica nula, vira `?`);
  /// - `lanternaAcesa` vem do estado dos comandos, não da sessão de mídia.
  static LeituraDaPilula deFontes({
    EstadoAparelho? aparelho,
    Map<Object?, Object?>? midia,
    bool lanternaAcesa = false,
    AmbienteDaPilula? ambiente,
    List<RegistroExecucao>? registros,
    UsoDoDia? usoDoDia,
    bool falando = false,
    bool ouvindo = false,
  }) {
    final tocando = midia?['tocando'] == true;
    final titulo = '${midia?['titulo'] ?? ''}'.trim();
    final artista = '${midia?['artista'] ?? ''}'.trim();
    final posicao = midia?['posicao'];
    final duracao = midia?['duracao'];
    FaixaNaIlha? faixa;
    if (tocando && titulo.isNotEmpty) {
      faixa = FaixaNaIlha(
        titulo: titulo,
        artista: artista,
        posicao: posicao is num
            ? Duration(milliseconds: posicao.toInt().clamp(0, 86400000))
            : Duration.zero,
        duracao: duracao is num
            ? Duration(milliseconds: duracao.toInt().clamp(0, 86400000))
            : Duration.zero,
      );
    }
    final bruta = aparelho?.bateria;
    final bateria =
        bruta != null && bruta >= 0 && bruta <= 100 ? bruta : null;
    final volume = aparelho?.volume;
    final leitura = LeituraDaPilula(
      bateria: bateria,
      carregando: aparelho?.carregando ?? false,
      audio: tocando ? EstadoDeAudio.tocando : EstadoDeAudio.silencio,
      faixa: faixa,
      lanternaAcesa: lanternaAcesa,
      musicaTocando: tocando,
      mudo: volume != null && volume <= 0,
      telaBloqueada: ambiente?.telaBloqueada ?? false,
      appEmFoco: ambiente?.appEmFoco ?? '',
      microfoneEmUso: ambiente?.microfoneEmUso ?? false,
      cameraEmUso: ambiente?.cameraEmUso ?? false,
      proximoAlarme: ambiente?.proximoAlarme ?? const ProximoAlarme(),
      ultimosComandos: linhasDosUltimosComandos(registros),
      usoDoDia: usoDoDia,
    );
    // Bloco 205: fala e captura vêm por cima da sessão de mídia.
    final audio = audioDaPilula(
      falando: falando,
      ouvindo: ouvindo,
      tocando: tocando,
    );
    return audio == leitura.audio ? leitura : leitura.trocarAudio(audio);
  }

  /// Cópia com outro estado de áudio, mantendo o resto da leitura igual.
  LeituraDaPilula trocarAudio(EstadoDeAudio novo) => LeituraDaPilula(
        bateria: bateria,
        carregando: carregando,
        audio: novo,
        faixa: faixa,
        lanternaAcesa: lanternaAcesa,
        musicaTocando: musicaTocando,
        mudo: mudo,
        telaBloqueada: telaBloqueada,
        appEmFoco: appEmFoco,
        microfoneEmUso: microfoneEmUso,
        cameraEmUso: cameraEmUso,
        proximoAlarme: proximoAlarme,
        ultimosComandos: ultimosComandos,
        usoDoDia: usoDoDia,
      );
}
