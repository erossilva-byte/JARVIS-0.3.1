/// Eco da fala: calar o JARVIS quando o microfone reabre — bloco 206.
///
/// O roteiro (Fase 3) pede: “Eco: cancelar o TTS quando o microfone reabre
/// (barge-in já existe; amarrar ao foco)”. O anti-eco que existia só olhava o
/// microfone **antes** de falar (`planejarFala` espera o microfone fechar).
/// Se a palavra de ativação acorda no meio de uma resposta, a voz continuava
/// falando por cima da captura do comando — e o JARVIS ouvia a si mesmo.
///
/// A regra é curta: quando a captura passa de fechada para aberta e existe
/// fala em andamento, a fala é interrompida. Acordar de novo com a captura já
/// aberta (o status “Ouvindo…” que repete o acordar) não interrompe outra vez:
/// cada transição cala uma vez só.
///
/// Dart puro: quem conhece a fala é `services/fala_jarvis.dart`, quem conhece
/// a captura é `services/kws_controller.dart`.
library;

/// A captura abriu agora? Devolve `true` só na transição fechada → aberta.
bool capturaAbriu({
  required bool antesCapturando,
  required bool capturando,
}) =>
    !antesCapturando && capturando;

/// A captura abriu com o JARVIS falando: a fala precisa parar agora.
///
/// [antesCapturando] é o estado antes do evento; [capturando] é o novo;
/// [falando] diz se há fala ativa neste instante.
bool deveCalarFalaNaCaptura({
  required bool falando,
  required bool capturando,
  required bool jaEstavaCapturando,
}) =>
    falando && capturaAbriu(antesCapturando: jaEstavaCapturando, capturando: capturando);
