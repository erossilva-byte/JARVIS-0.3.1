/// Estado de áudio da pílula do topo — bloco 205 (Fase 4 do roteiro).
///
/// O roteiro pede, no conteúdo da pílula, o **estado de áudio**: falando,
/// ouvindo, tocando música ou quieto. Até o bloco 194 a leitura só sabia dizer
/// “tocando” (sessão de mídia) ou “quieto”: os estados `falando` e `ouvindo`
/// existiam no enum e nunca eram produzidos.
///
/// Aqui mora a regra de qual estado aparece quando mais de uma coisa acontece
/// ao mesmo tempo (música tocando e o JARVIS falando por cima, por exemplo).
/// A ordem é a do que a pessoa percebe primeiro:
///
/// 1. **falando** — o JARVIS está falando agora (voz externa ou do aparelho);
/// 2. **ouvindo** — o microfone está aberto para captar o pedido;
/// 3. **tocando** — uma sessão de mídia está tocando;
/// 4. **silêncio** — nada disso (a pílula escreve “quieto”).
///
/// Dart puro: quem conhece a fala é `services/fala_jarvis.dart`, quem conhece a
/// captura é `services/kws_controller.dart`, e quem lê a sessão de mídia é
/// `services/pilula_service.dart`.
library;

import 'ilha.dart';

/// Escolhe o estado de áudio da pílula pelas fontes do momento.
///
/// Nada é inventado: só devolve `falando` ou `ouvindo` quando a fonte disse
/// que a fala ou a captura está ativa agora.
EstadoDeAudio audioDaPilula({
  required bool falando,
  required bool ouvindo,
  required bool tocando,
}) {
  if (falando) return EstadoDeAudio.falando;
  if (ouvindo) return EstadoDeAudio.ouvindo;
  if (tocando) return EstadoDeAudio.tocando;
  return EstadoDeAudio.silencio;
}
