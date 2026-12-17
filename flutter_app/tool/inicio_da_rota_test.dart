/// Teste do início da navegação — bloco 180 (roteiro, item 4.5).
///
/// Roda com `dart run tool/inicio_da_rota_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/inicio_da_rota.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

ResultadoAparelho resposta({
  bool ok = true,
  String? situacao,
  String mensagem = 'Abri o mapa.',
}) =>
    ResultadoAparelho(
      ok: ok,
      mensagem: mensagem,
      detalhes: {
        'ok': ok,
        if (situacao != null) 'situacao': situacao,
      },
    );

void main() {
  // -------------------------------------------------- leitura da situação
  final esperado = <String, SituacaoDoInicioDaRota>{
    'iniciado': SituacaoDoInicioDaRota.iniciada,
    'ja_navegando': SituacaoDoInicioDaRota.jaNavegando,
    'sem_botao': SituacaoDoInicioDaRota.semBotao,
    'recusado': SituacaoDoInicioDaRota.toqueRecusado,
    'sem_confirmacao': SituacaoDoInicioDaRota.semConfirmacao,
    'sem_servico': SituacaoDoInicioDaRota.semServico,
    'interrompido': SituacaoDoInicioDaRota.interrompido,
    'sem_rota': SituacaoDoInicioDaRota.mapaSemRota,
  };
  esperado.forEach((chave, situacao) {
    exigir(
      situacaoDoInicioDaRota(resposta(situacao: chave)) == situacao,
      'situação «$chave» deveria virar ${situacao.name}',
    );
  });

  exigir(
    situacaoDoInicioDaRota(resposta()) == SituacaoDoInicioDaRota.desconhecida,
    'ok sem situação (Android antigo) é desconhecida, nunca sucesso',
  );
  exigir(
    situacaoDoInicioDaRota(resposta(ok: false)) ==
        SituacaoDoInicioDaRota.appNaoAbriu,
    'ok falso sem situação é app que não abriu',
  );
  exigir(
    situacaoDoInicioDaRota(resposta(ok: false, situacao: 'sem_servico')) ==
        SituacaoDoInicioDaRota.semServico,
    'situação presente vale mesmo com ok falso',
  );
  exigir(
    situacaoDoInicioDaRota(resposta(situacao: '  INICIADO ')) ==
        SituacaoDoInicioDaRota.iniciada,
    'situação com espaço e maiúscula é lida',
  );
  exigir(
    situacaoDoInicioDaRota(resposta(situacao: 'qualquer_outra')) ==
        SituacaoDoInicioDaRota.desconhecida,
    'situação desconhecida não vira sucesso',
  );
  exigir(
    situacaoDoInicioDaRota(resposta(ok: false, situacao: 'sem_botao')) ==
        SituacaoDoInicioDaRota.semBotao,
    'sem_botao com ok falso continua sem_botao',
  );

  // -------------------------------------------------- o que confirma a rota
  for (final situacao in SituacaoDoInicioDaRota.values) {
    final confirmada = situacao == SituacaoDoInicioDaRota.iniciada ||
        situacao == SituacaoDoInicioDaRota.jaNavegando;
    exigir(
      rotaConfirmada(situacao) == confirmada,
      'rotaConfirmada(${situacao.name}) deveria ser $confirmada',
    );
  }
  exigir(rotaConfirmada(SituacaoDoInicioDaRota.iniciada),
      'iniciada confirma a navegação');
  exigir(rotaConfirmada(SituacaoDoInicioDaRota.jaNavegando),
      'já navegando confirma a navegação');
  exigir(!rotaConfirmada(SituacaoDoInicioDaRota.semBotao),
      'sem botão não confirma');
  exigir(!rotaConfirmada(SituacaoDoInicioDaRota.semConfirmacao),
      'toque sem confirmação não confirma');
  exigir(!rotaConfirmada(SituacaoDoInicioDaRota.desconhecida),
      'situação ausente não confirma');

  // -------------------------------------------------- explicações e dicas
  for (final situacao in SituacaoDoInicioDaRota.values) {
    final explicacao = explicacaoDoInicioDaRota(situacao);
    exigir(explicacao.trim().isNotEmpty,
        '${situacao.name} precisa de explicação');
    exigir(!explicacao.endsWith('.'),
        '${situacao.name}: explicação entra no meio da frase, sem ponto final');
  }
  exigir(
    explicacaoDoInicioDaRota(SituacaoDoInicioDaRota.semBotao)
        .contains('«Iniciar»'),
    'sem botão cita o botão que faltou',
  );
  exigir(
    explicacaoDoInicioDaRota(SituacaoDoInicioDaRota.semServico)
        .contains('acessibilidade'),
    'sem serviço cita a acessibilidade',
  );
  exigir(
    explicacaoDoInicioDaRota(SituacaoDoInicioDaRota.semConfirmacao)
        .contains('não confirmou'),
    'sem confirmação diz que a tela não confirmou',
  );
  exigir(
    explicacaoDoInicioDaRota(SituacaoDoInicioDaRota.toqueRecusado)
        .contains('recusou'),
    'toque recusado diz quem recusou',
  );
  exigir(
    explicacaoDoInicioDaRota(SituacaoDoInicioDaRota.mapaSemRota)
        .contains('link de rota'),
    'fallback do mapa diz que não veio rota',
  );

  for (final situacao in const [
    SituacaoDoInicioDaRota.iniciada,
    SituacaoDoInicioDaRota.jaNavegando,
    SituacaoDoInicioDaRota.appNaoAbriu,
    SituacaoDoInicioDaRota.desconhecida,
  ]) {
    exigir(dicaParaComecarARota(situacao).isEmpty,
        '${situacao.name} não precisa de dica de toque');
  }
  for (final situacao in const [
    SituacaoDoInicioDaRota.semServico,
    SituacaoDoInicioDaRota.semBotao,
    SituacaoDoInicioDaRota.toqueRecusado,
    SituacaoDoInicioDaRota.semConfirmacao,
    SituacaoDoInicioDaRota.interrompido,
    SituacaoDoInicioDaRota.mapaSemRota,
  ]) {
    exigir(dicaParaComecarARota(situacao).isNotEmpty,
        '${situacao.name} precisa dizer o que fazer');
  }
  exigir(
    dicaParaComecarARota(SituacaoDoInicioDaRota.semServico)
        .contains('acessibilidade'),
    'dica de sem serviço aponta a autorização',
  );
  exigir(
    dicaParaComecarARota(SituacaoDoInicioDaRota.mapaSemRota).contains('Rotas'),
    'dica do mapa sem rota aponta o botão Rotas',
  );

  // -------------------------------------------------- relato completo
  final iniciada = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.iniciada,
    app: 'Waze',
    destino: 'o mercado',
  );
  exigir(iniciada.contains('o mercado') && iniciada.contains('Waze'),
      'relato de início cita destino e app');
  exigir(iniciada.contains('«Iniciar»') && iniciada.contains('começou'),
      'relato de início diz que tocou em «Iniciar» e a navegação começou');
  exigir(!iniciada.contains('não'), 'iniciada não contém negativa');

  final jaNavegando = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.jaNavegando,
    app: 'Google Maps',
    destino: 'o centro',
  );
  exigir(jaNavegando.contains('já estava em andamento'),
      'já navegando diz que não precisou tocar');
  exigir(!jaNavegando.contains('Toquei'), 'já navegando não finge toque');

  final semBotao = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.semBotao,
    app: 'Waze',
    destino: 'o mercado',
  );
  exigir(semBotao.contains('não achei o botão «Iniciar»'),
      'sem botão diz que não achou «Iniciar»');
  exigir(!semBotao.contains('começou.'), 'sem botão não afirma sucesso');
  exigir(semBotao.contains('toque em «Iniciar»'), 'sem botão diz o que fazer');

  final recusado = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.toqueRecusado,
    app: 'Waze',
    destino: 'o mercado',
  );
  exigir(recusado.contains('recusou o toque'), 'recusado diz que o app recusou');

  final semConfirmacao = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.semConfirmacao,
    app: 'Google Maps',
    destino: 'o centro',
  );
  exigir(semConfirmacao.contains('a tela não confirmou'),
      'sem confirmação diz que a tela não confirmou');
  exigir(!semConfirmacao.contains('começou.'), 'sem confirmação não afirma início');

  final semServico = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.semServico,
    app: 'Waze',
    destino: 'o mercado',
  );
  exigir(semServico.contains('acessibilidade'), 'sem serviço cita a acessibilidade');
  exigir(semServico.contains('não toquei'), 'sem serviço diz que não tocou');
  exigir(semServico.contains('Autorize'), 'sem serviço diz o que autorizar');

  final interrompido = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.interrompido,
    app: 'Waze',
    destino: 'o mercado',
  );
  exigir(interrompido.contains('interrompido'), 'interrompido diz o motivo');

  final mapaSemRota = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.mapaSemRota,
    app: 'Google Maps',
    destino: 'o centro',
  );
  exigir(mapaSemRota.contains('não veio com o link de rota'),
      'mapa sem rota diz que só abriu o mapa');
  exigir(mapaSemRota.contains('Rotas'), 'mapa sem rota aponta o botão Rotas');

  final desconhecida = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.desconhecida,
    app: 'Waze',
    destino: 'o mercado',
  );
  exigir(desconhecida.contains('não confirmou que a navegação começou'),
      'desconhecida é honesta sobre a falta de confirmação');

  const recusaDoAndroid = 'O Android não aceitou abrir o o Waze.';
  final naoAbriu = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.appNaoAbriu,
    app: 'Waze',
    destino: 'o mercado',
    recusa: recusaDoAndroid,
  );
  exigir(naoAbriu == recusaDoAndroid,
      'recusa do Android devolve exatamente a mensagem dele');

  final naoAbriuSemMensagem = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.appNaoAbriu,
    app: 'Waze',
    destino: 'o mercado',
  );
  exigir(naoAbriuSemMensagem.contains('Não consegui abrir o app de rota'),
      'sem mensagem do Android, a frase é própria e honesta');

  final vazio = relatarInicioDaRota(
    situacao: SituacaoDoInicioDaRota.iniciada,
    app: '',
    destino: '  ',
  );
  exigir(vazio.contains('o destino') && vazio.contains('o app de mapa'),
      'destino e app vazios usam o padrão');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) {
    throw StateError('inicio da rota: $falhas falha(s)');
  }
}
