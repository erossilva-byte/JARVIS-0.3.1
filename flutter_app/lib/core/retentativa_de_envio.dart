/// Por que o envio assistido não confirmou a mensagem — e como dizer isso.
///
/// Item 4.3 do roteiro: o envio assistido ganha retry com 2 tentativas e o
/// relato do porquê falhou. Quem tenta de novo é o Android, na mesma conversa
/// aberta (`JarvisEnvioSemToque.tentarComRetentativa`); o resultado volta com
/// `enviado`, `motivo` e `tentativas`. Aqui está a leitura desse resultado em
/// Dart puro: o motivo vira uma frase honesta, com o número de tentativas —
/// sem afirmar que a mensagem saiu quando o app não confirmou.
///
/// Regra: motivo que não muda numa segunda tentativa (envio desligado, serviço
/// sem autorização, pedido sem texto, interrompido) não é repetido; o Android
/// só repete o que pode mudar ao olhar a tela de novo (botão que ainda não
/// apareceu, texto que ainda não chegou, toque recusado).
library;

import 'aparelho.dart';
import 'texto_vivo.dart';

/// O que impediu o envio assistido de confirmar a mensagem.
enum MotivoDaFalhaNoEnvio {
  /// A mensagem saiu: não há falha.
  nenhum,

  /// O interruptor “Enviar mensagem sem toque” está desligado.
  envioDesligado,

  /// O serviço de acessibilidade do JARVIS não está autorizado.
  semServico,

  /// O pedido chegou sem texto para enviar.
  semTexto,

  /// O app não mostrou o texto na tela dentro do prazo.
  textoNaoNaTela,

  /// O texto está na conversa, mas o botão Enviar não apareceu.
  semBotao,

  /// O botão Enviar foi achado, mas o app recusou o toque.
  toqueRecusado,

  /// O envio assistido foi interrompido.
  interrompido,

  /// O Android recusou abrir a conversa ou o app de mensagem não existe.
  androidRecusou,

  /// O app abriu a conversa e o Android não disse por que não enviou.
  desconhecido,
}

/// Quantas vezes o envio assistido pode ser tentado no total.
const int maximoDeTentativasDeEnvio = 2;

/// Lê o motivo da resposta do Android; `nenhum` quando o envio foi confirmado.
MotivoDaFalhaNoEnvio motivoDoEnvio(ResultadoAparelho resultado) {
  if (resultado.ok && resultado.detalhes['enviado'] == true) {
    return MotivoDaFalhaNoEnvio.nenhum;
  }
  if (!resultado.ok) return MotivoDaFalhaNoEnvio.androidRecusou;
  final bruto = resultado.detalhes['motivo'];
  return switch (bruto is String ? bruto.trim() : '') {
    'desligado' => MotivoDaFalhaNoEnvio.envioDesligado,
    'sem_servico' => MotivoDaFalhaNoEnvio.semServico,
    'sem_texto' => MotivoDaFalhaNoEnvio.semTexto,
    'sem_texto_na_tela' => MotivoDaFalhaNoEnvio.textoNaoNaTela,
    'sem_botao' => MotivoDaFalhaNoEnvio.semBotao,
    'recusado' => MotivoDaFalhaNoEnvio.toqueRecusado,
    'interrompido' => MotivoDaFalhaNoEnvio.interrompido,
    _ => MotivoDaFalhaNoEnvio.desconhecido,
  };
}

/// Quantas tentativas o Android diz ter feito (1 quando ele não informa).
int tentativasDoEnvio(ResultadoAparelho resultado) {
  final bruto = resultado.detalhes['tentativas'];
  final numero = bruto is int
      ? bruto
      : (bruto is num ? bruto.toInt() : 1);
  if (numero < 1) return 1;
  if (numero > maximoDeTentativasDeEnvio) return maximoDeTentativasDeEnvio;
  return numero;
}

/// Frase curta que explica o que faltou, sem nome de app nem de pessoa.
String explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio motivo) =>
    switch (motivo) {
      MotivoDaFalhaNoEnvio.nenhum => '',
      MotivoDaFalhaNoEnvio.envioDesligado =>
        'o envio sem toque está desligado nas configurações de acessibilidade',
      MotivoDaFalhaNoEnvio.semServico =>
        comPersona('o serviço de acessibilidade do JARVIS não está autorizado no Android'),
      MotivoDaFalhaNoEnvio.semTexto =>
        'o pedido chegou sem texto para enviar',
      MotivoDaFalhaNoEnvio.textoNaoNaTela =>
        'o app não mostrou o texto na tela a tempo e eu não toquei em nada',
      MotivoDaFalhaNoEnvio.semBotao =>
        'o texto está na conversa, mas o app não mostrou o botão Enviar',
      MotivoDaFalhaNoEnvio.toqueRecusado =>
        'achei o botão Enviar, mas o app recusou o toque',
      MotivoDaFalhaNoEnvio.interrompido => 'o envio assistido foi interrompido',
      MotivoDaFalhaNoEnvio.androidRecusou =>
        'o Android não deixou preparar a mensagem',
      MotivoDaFalhaNoEnvio.desconhecido =>
        'o app abriu a conversa, mas o Android não confirmou o envio',
    };

/// O que a pessoa pode fazer quando o motivo depende de uma configuração.
String dicaParaResolverOEnvio(MotivoDaFalhaNoEnvio motivo) =>
    switch (motivo) {
      MotivoDaFalhaNoEnvio.envioDesligado =>
        'Ligue “Enviar mensagem sem toque” nas configurações de acessibilidade '
            'e peça de novo.',
      MotivoDaFalhaNoEnvio.semServico =>
        comPersona('Autorize o serviço de acessibilidade do JARVIS e peça de novo.'),
      _ => '',
    };

/// Frase para o alto-falante quando a mensagem não foi confirmada.
///
/// Diz o número de tentativas que o Android fez e o porquê — nunca só "não
/// consegui". Quando o Android recusou abrir a conversa, devolve a mensagem
/// dele, que já tem o motivo certo (app ausente, destinatário sem número…).
String relatarFalhaNoEnvio({
  required String app,
  required String destino,
  required ResultadoAparelho resultado,
}) {
  final motivo = motivoDoEnvio(resultado);
  if (motivo == MotivoDaFalhaNoEnvio.nenhum) {
    return 'A mensagem saiu para $destino no $app.';
  }
  if (motivo == MotivoDaFalhaNoEnvio.androidRecusou) {
    final dita = resultado.mensagem.trim();
    return dita.isEmpty
        ? 'O Android não deixou preparar a mensagem para $destino no $app.'
        : dita;
  }
  final tentativas = tentativasDoEnvio(resultado);
  final comeco = tentativas > 1
      ? 'Tentei $tentativas vezes e não enviei'
      : 'Não enviei';
  final base =
      '$comeco para $destino no $app: ${explicacaoDaFalhaNoEnvio(motivo)}.';
  final dica = dicaParaResolverOEnvio(motivo);
  return dica.isEmpty ? base : '$base $dica';
}
