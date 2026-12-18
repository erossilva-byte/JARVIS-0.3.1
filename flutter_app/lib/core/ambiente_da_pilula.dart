/// O que o Android informa sobre o ambiente da tela — bloco 195.
///
/// O bloco 194 fez a pílula ler bateria, mídia, lanterna e escuta. Faltavam
/// três coisas para cumprir as regras de convivência da Fase 4 do roteiro:
/// tela bloqueada (esconder), app em foco (esconder em vídeo/jogo) e
/// microfone/câmera em uso (indicador de privacidade).
///
/// Dart puro: quem lê o Android é `services/ilha_service.dart` (método
/// `ambiente` do canal `com.jarvis.nova/ilha`), que chama `JarvisAmbiente.kt`.
/// Nada é inventado: sem resposta do Android tudo fica falso/vazio.
library;

import 'proximo_alarme.dart';

/// Estado do ambiente da tela lido do Android.
class AmbienteDaPilula {
  const AmbienteDaPilula({
    this.telaBloqueada = false,
    this.appEmFoco = '',
    this.microfoneEmUso = false,
    this.cameraEmUso = false,
    this.privacidadeDisponivel = false,
    this.proximoAlarme = const ProximoAlarme(),
  });

  /// A tela de senha está na frente: a pílula não desenha.
  final bool telaBloqueada;

  /// Pacote do app em foco, quando o serviço de acessibilidade viu algum.
  final String appEmFoco;

  /// Outro app está usando o microfone agora (indicador do sistema).
  final bool microfoneEmUso;

  /// Outro app está usando a câmera agora (indicador do sistema).
  final bool cameraEmUso;

  /// O Android conseguiu vigiar microfone e câmera (API 29+).
  ///
  /// Falso não quer dizer “ninguém usando”: quer dizer “este Android não
  /// informou”. A pílula não acende indicador que não veio do sistema.
  final bool privacidadeDisponivel;

  /// Próximo alarme do aparelho, lido no mesmo método `ambiente` (bloco 199).
  final ProximoAlarme proximoAlarme;

  static AmbienteDaPilula deMapa(Object? dados) {
    if (dados is! Map) return const AmbienteDaPilula();
    final pacote = '${dados['appEmFoco'] ?? ''}'.trim();
    return AmbienteDaPilula(
      telaBloqueada: dados['telaBloqueada'] == true,
      appEmFoco: pacote,
      microfoneEmUso: dados['microfoneEmUso'] == true,
      cameraEmUso: dados['cameraEmUso'] == true,
      privacidadeDisponivel: dados['privacidadeDisponivel'] == true,
      proximoAlarme: ProximoAlarme.deMapa(dados['proximoAlarme']),
    );
  }

  Map<String, Object?> paraMapa() => {
        'telaBloqueada': telaBloqueada,
        'appEmFoco': appEmFoco,
        'microfoneEmUso': microfoneEmUso,
        'cameraEmUso': cameraEmUso,
        'privacidadeDisponivel': privacidadeDisponivel,
        'proximoAlarme': proximoAlarme.paraMapa(),
      };
}
