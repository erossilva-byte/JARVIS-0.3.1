/// Teste da resposta pela última notificação — bloco 204.
///
/// Roda com `dart run --enable-asserts tool/responder_notificacao_test.dart`;
/// Dart puro, sem emulador. Prende o pedido de voz (“responde a última dizendo
/// que…”), o app citado, o texto, a falta de texto, perguntas preservadas e a
/// ação “Responder” da pílula.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/acoes_da_pilula.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/responder_notificacao.dart';

int verificacoes = 0;
int falhas = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

NotificacaoAparelho _notificacao(String app, String chave,
        {bool respondivel = true}) =>
    NotificacaoAparelho(
      app: app,
      titulo: app,
      texto: 'oi',
      hora: DateTime(2026, 12, 16, 10),
      chave: chave,
      pacote: app.toLowerCase(),
      respondivel: respondivel,
    );

void main() {
  // ------------------------------------------------------------- pedidos
  final ultima = interpretarRespostaNotificacao(
      'responde a última dizendo que já vou');
  exigir(ultima != null, '“responde a última dizendo que…” é pedido');
  iguais('já vou', ultima?.texto, 'o texto vem depois de “dizendo que”');
  iguais(null, ultima?.app, 'sem app citado vale a última respondível');
  iguais('', ultima?.pacote, 'sem app o pacote fica vazio');
  exigir(ultima?.pronto == true, 'com texto o pedido está pronto');
  iguais('responder a última notificação: "já vou"', ultima?.resumo,
      'resumo curto do pedido');

  final comApp = interpretarRespostaNotificacao(
      'responde a última no whatsapp dizendo que chego em 10');
  iguais('chego em 10', comApp?.texto, 'texto depois do app');
  iguais('com.whatsapp', comApp?.pacote, 'app citado vira pacote');
  iguais('responder a notificação do WhatsApp: "chego em 10"',
      comApp?.resumo, 'resumo com o nome do app');

  final comDoisPontos = interpretarRespostaNotificacao(
      'responde a notificação da Ana: já saí');
  iguais('já saí', comDoisPontos?.texto, 'dois-pontos separa o texto');

  final comQue = interpretarRespostaNotificacao('responde ela que chego às 9');
  iguais('chego às 9', comQue?.texto, '“responde ela que…” usa o texto depois');

  final semTexto = interpretarRespostaNotificacao('responde a última');
  exigir(semTexto != null, 'pedido sem texto continua sendo pedido');
  iguais('', semTexto?.texto, 'sem texto a resposta fica vazia');
  exigir(semTexto?.pronto == false, 'sem texto não está pronto');
  iguais('responder a última notificação', semTexto?.resumo,
      'resumo sem texto não inventa mensagem');

  final soApp = interpretarRespostaNotificacao('responde a última no whatsapp');
  iguais('com.whatsapp', soApp?.pacote, 'app sem texto ainda é lido');
  exigir(soApp?.pronto == false, 'app sem texto não está pronto');

  // ----------------------------------------------------- não é este pedido
  for (final frase in [
    'como respondo a notificação',
    'por que a notificação não sumiu',
    'manda mensagem para a Ana no WhatsApp dizendo que chego às 9',
    'responde para a Ana',
    'toca a música',
    '',
    '   ',
  ]) {
    iguais(null, interpretarRespostaNotificacao(frase),
        '«$frase» não é pedido de responder notificação');
  }

  // ------------------------------------------------------------- relatos
  iguais(semNotificacaoParaResponder, relatoDaRespostaNaPilula(null),
      'sem notificação respondível a frase diz isso');
  iguais('Abri o aparelho para responder a notificação do WhatsApp.',
      relatoDaRespostaNaPilula(_notificacao('WhatsApp', 'a')),
      'com notificação respondível o relato nomeia o app');
  exigir(faltaTextoParaResponder.contains('Diga o texto da resposta'),
      'a falta de texto pede o texto');
  exigir(falhaAoLerNotificacoes.contains('Não consegui ler'),
      'a falha ao ler é honesta');

  // --------------------------------------------------- pílula: Responder
  final acao = AcaoDaPilula.de(
    'responderUltima',
    lanternaAcesa: false,
    musicaTocando: false,
    mudo: false,
  );
  iguais(TipoDeAcaoDaPilula.responderUltima, acao.tipo,
      'id responderUltima vira responderUltima');
  iguais('responderUltima', acao.id, 'id preservado');
  exigir(acao.frase == null, 'Responder não vira frase de comando');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('responder notificação com $falhas falha(s)');
  }
  print('OK: responder notificação — $verificacoes verificações (pedido, '
      'texto, app, falta de texto, relatos e ação da pílula).');
}
