/// Teste do retry e do relato de falha no envio — bloco 179.
///
/// Roda com `dart run tool/retentativa_de_envio_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/retentativa_de_envio.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

ResultadoAparelho naoEnviado({
  String? motivo,
  int? tentativas,
  String mensagem = 'Abri o WhatsApp para a Ana com o texto exato.',
}) =>
    ResultadoAparelho(
      ok: true,
      mensagem: mensagem,
      detalhes: {
        'ok': true,
        'enviado': false,
        if (motivo != null) 'motivo': motivo,
        if (tentativas != null) 'tentativas': tentativas,
      },
    );

void main() {
  // -------------------------------------------------- motivo do resultado
  final enviou = const ResultadoAparelho(
    ok: true,
    mensagem: 'Mensagem enviada.',
    detalhes: {'ok': true, 'enviado': true},
  );
  exigir(motivoDoEnvio(enviou) == MotivoDaFalhaNoEnvio.nenhum,
      'enviado: true é sucesso, sem falha');
  exigir(tentativasDoEnvio(enviou) == 1,
      'sem o campo tentativas, conta uma tentativa');

  exigir(motivoDoEnvio(naoEnviado(motivo: 'desligado')) ==
          MotivoDaFalhaNoEnvio.envioDesligado,
      '«desligado» vira envioDesligado');
  exigir(motivoDoEnvio(naoEnviado(motivo: 'sem_servico')) ==
          MotivoDaFalhaNoEnvio.semServico,
      '«sem_servico» vira semServico');
  exigir(motivoDoEnvio(naoEnviado(motivo: 'sem_texto')) ==
          MotivoDaFalhaNoEnvio.semTexto,
      '«sem_texto» vira semTexto');
  exigir(motivoDoEnvio(naoEnviado(motivo: 'sem_texto_na_tela')) ==
          MotivoDaFalhaNoEnvio.textoNaoNaTela,
      '«sem_texto_na_tela» vira textoNaoNaTela');
  exigir(motivoDoEnvio(naoEnviado(motivo: 'sem_botao')) ==
          MotivoDaFalhaNoEnvio.semBotao,
      '«sem_botao» vira semBotao');
  exigir(motivoDoEnvio(naoEnviado(motivo: 'recusado')) ==
          MotivoDaFalhaNoEnvio.toqueRecusado,
      '«recusado» vira toqueRecusado');
  exigir(motivoDoEnvio(naoEnviado(motivo: 'interrompido')) ==
          MotivoDaFalhaNoEnvio.interrompido,
      '«interrompido» vira interrompido');
  exigir(motivoDoEnvio(naoEnviado()) ==
          MotivoDaFalhaNoEnvio.desconhecido,
      'sem motivo informado, não pode inventar por quê');
  exigir(motivoDoEnvio(naoEnviado(motivo: 'outro_qualquer')) ==
          MotivoDaFalhaNoEnvio.desconhecido,
      'motivo desconhecido não vira um dos conhecidos');
  exigir(motivoDoEnvio(naoEnviado(motivo: '  sem_botao  ')) ==
          MotivoDaFalhaNoEnvio.semBotao,
      'espaço em volta do motivo não atrapalha');

  const recusou = ResultadoAparelho.erro(
      'O Android não deixou preparar a mensagem.');
  exigir(motivoDoEnvio(recusou) == MotivoDaFalhaNoEnvio.androidRecusou,
      'ok: false é recusa do Android');
  exigir(
      motivoDoEnvio(const ResultadoAparelho(
              ok: false,
              mensagem: 'não abriu',
              detalhes: {'enviado': false}))
          ==
          MotivoDaFalhaNoEnvio.androidRecusou,
      'recusa do Android vem antes de qualquer motivo');

  // -------------------------------------------------- número de tentativas
  exigir(tentativasDoEnvio(naoEnviado(tentativas: 2)) == 2,
      'duas tentativas são lidas do Android');
  exigir(tentativasDoEnvio(naoEnviado(tentativas: 1)) == 1,
      'uma tentativa continua sendo uma');
  exigir(tentativasDoEnvio(naoEnviado(tentativas: 0)) == 1,
      'zero tentativas não pode aparecer na fala');
  exigir(tentativasDoEnvio(naoEnviado(tentativas: 9)) ==
          maximoDeTentativasDeEnvio,
      'o total não passa de 2, que é o máximo do envio');
  exigir(tentativasDoEnvio(naoEnviado(tentativas: 2)) <=
          maximoDeTentativasDeEnvio,
      'o máximo é 2 tentativas');
  exigir(tentativasDoEnvio(const ResultadoAparelho(
          ok: true, mensagem: 'x', detalhes: {'enviado': false, 'tentativas': '2'})) ==
      1, 'tentativa em texto não vira número');

  // -------------------------------------------------- explicação por motivo
  exigir(explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.nenhum).isEmpty,
      'sem falha não há explicação');
  exigir(
      explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.envioDesligado)
          .contains('desligado'),
      'envio desligado diz que está desligado');
  exigir(
      explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.semServico)
          .contains('acessibilidade'),
      'sem serviço diz que falta autorizar a acessibilidade');
  exigir(
      explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.semTexto)
          .contains('sem texto'),
      'pedido sem texto é dito assim');
  exigir(
      explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.textoNaoNaTela)
          .contains('não mostrou o texto'),
      'texto que não apareceu diz o que faltou');
  exigir(
      explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.semBotao)
          .contains('botão Enviar'),
      'botão ausente é dito com o nome do botão');
  exigir(
      explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.toqueRecusado)
          .contains('recusou o toque'),
      'toque recusado é dito assim');
  exigir(
      explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.interrompido)
          .contains('interrompido'),
      'envio interrompido é dito assim');
  exigir(
      explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.desconhecido)
          .contains('não confirmou o envio'),
      'motivo desconhecido não finge saber o que houve');
  exigir(
      explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio.androidRecusou)
          .contains('não deixou preparar'),
      'recusa do Android é dita pelo que ele recusou');

  for (final motivo in MotivoDaFalhaNoEnvio.values) {
    if (motivo == MotivoDaFalhaNoEnvio.nenhum) continue;
    exigir(explicacaoDaFalhaNoEnvio(motivo).isNotEmpty,
        'todo motivo tem explicação ($motivo)');
    exigir(!explicacaoDaFalhaNoEnvio(motivo).endsWith('.'),
        'a explicação entra no meio da frase, sem ponto ($motivo)');
  }

  // -------------------------------------------------- dicas de correção
  exigir(
      dicaParaResolverOEnvio(MotivoDaFalhaNoEnvio.envioDesligado)
          .contains('“Enviar mensagem sem toque”'),
      'envio desligado ensina onde ligar');
  exigir(
      dicaParaResolverOEnvio(MotivoDaFalhaNoEnvio.semServico)
          .contains('Autorize'),
      'sem serviço ensina a autorizar');
  exigir(dicaParaResolverOEnvio(MotivoDaFalhaNoEnvio.semBotao).isEmpty,
      'botão ausente não ganha dica que não ajuda');
  exigir(dicaParaResolverOEnvio(MotivoDaFalhaNoEnvio.desconhecido).isEmpty,
      'motivo desconhecido não ganha dica inventada');

  // -------------------------------------------------- frase final
  final duas = relatarFalhaNoEnvio(
    app: 'WhatsApp',
    destino: 'Ana',
    resultado: naoEnviado(motivo: 'sem_botao', tentativas: 2),
  );
  exigir(duas.contains('Tentei 2 vezes'), 'duas tentativas aparecem na frase');
  exigir(duas.contains('Ana') && duas.contains('WhatsApp'),
      'a frase diz para quem e em qual app');
  exigir(duas.contains('botão Enviar'), 'a frase diz por que falhou');
  exigir(!duas.contains('Mensagem enviada'),
      'falha nunca afirma que a mensagem saiu');

  final uma = relatarFalhaNoEnvio(
    app: 'WhatsApp',
    destino: 'Ana',
    resultado: naoEnviado(motivo: 'desligado', tentativas: 1),
  );
  exigir(uma.startsWith('Não enviei'), 'uma tentativa não vira duas');
  exigir(!uma.contains('Tentei 2 vezes'),
      'motivo que não repete não anuncia duas tentativas');
  exigir(uma.contains('desligado'),
      'a frase diz que o envio sem toque está desligado');
  exigir(uma.contains('configurações de acessibilidade'),
      'a frase ensina a resolver');
  exigir(uma.contains('Enviar mensagem sem toque'),
      'a dica usa o nome do interruptor');

  final recusado = relatarFalhaNoEnvio(
    app: 'WhatsApp',
    destino: 'Ana',
    resultado: naoEnviado(motivo: 'recusado', tentativas: 2),
  );
  exigir(recusado.contains('Tentei 2 vezes'),
      'toque recusado repetido diz que tentou duas vezes');
  exigir(recusado.contains('recusou o toque'),
      'toque recusado diz o que aconteceu');

  final semServico = relatarFalhaNoEnvio(
    app: 'Telegram',
    destino: 'Bia',
    resultado: naoEnviado(motivo: 'sem_servico', tentativas: 1),
  );
  exigir(semServico.contains('acessibilidade'),
      'sem serviço fala da acessibilidade');
  exigir(semServico.contains('Autorize'), 'sem serviço ensina a autorizar');
  exigir(!semServico.contains('Tentei'), 'sem serviço não anuncia retry');

  final desconhecido = relatarFalhaNoEnvio(
    app: 'WhatsApp',
    destino: 'Ana',
    resultado: naoEnviado(tentativas: 1),
  );
  exigir(desconhecido.contains('não confirmou o envio'),
      'sem motivo, a frase é honesta sobre não confirmar');

  final doAndroid = relatarFalhaNoEnvio(
    app: 'WhatsApp',
    destino: 'Ana',
    resultado: recusou,
  );
  exigir(doAndroid == 'O Android não deixou preparar a mensagem.',
      'recusa do Android devolve a mensagem dele');

  final sucesso = relatarFalhaNoEnvio(
    app: 'WhatsApp',
    destino: 'Ana',
    resultado: enviou,
  );
  exigir(sucesso.contains('A mensagem saiu'),
      'com enviado: true, a frase é de sucesso');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) {
    throw StateError('retentativa de envio: $falhas falha(s)');
  }
}
