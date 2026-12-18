/// Encerrar a ligação por voz — bloco 178.
///
/// O roteiro (Fase 1, item 4.2) diz que falta “encerrar por voz”. O léxico já
/// reconhecia “desliga a ligação” desde o bloco 146, mas nenhuma parte do app
/// executava o pedido: a frase caía na conversa normal.
///
/// Este arquivo é Dart puro: decide **se** o texto pede para encerrar a
/// ligação. A execução fica em `services/aparelho_service.dart` e no Kotlin
/// (`JarvisAparelho.encerrarLigacao`). Nada aqui afirma que a chamada caiu:
/// quem confirma é o `TelecomManager` do Android.
library;

import 'lexico.dart';

class PedidoDeEncerrarLigacao {
  const PedidoDeEncerrarLigacao(this.forma);

  /// A forma do léxico que casou (“desliga a ligação”), para o histórico.
  final String forma;

  String get resumo => 'encerrar a ligação';
}

/// Palavras que transformam “desliga a …” em outra coisa.
///
/// “Desliga a ligação do wifi” passaria pelo léxico por causa do começo da
/// frase; não é ligação telefônica e nada deve ser encerrado.
const _alvosQueNaoSaoChamada = <String>{
  'wifi',
  'wi-fi',
  'internet',
  'dados',
  'bluetooth',
  'rede',
  'hotspot',
  'roteador',
  'modem',
};

/// Interpreta o pedido de encerrar a chamada. `null` quando não é isso.
PedidoDeEncerrarLigacao? interpretarEncerrarLigacao(String texto) {
  final achado = ReconhecedorDeIntencao.reconhecer(texto);
  if (achado == null || achado.intencao != Intencao.encerrarLigacao) {
    return null;
  }
  final alvo = achado.argumento.trim().toLowerCase();
  if (_alvosQueNaoSaoChamada.contains(alvo)) return null;
  return PedidoDeEncerrarLigacao(achado.forma);
}
