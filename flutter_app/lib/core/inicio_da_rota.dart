/// Início da navegação depois de abrir a rota (roteiro, Fase 1, item 4.5).
///
/// O link de rota (`waze://?q=…&navigate=yes` ou `google.navigation:q=…`) abre o
/// app de mapa, mas o app ainda pode parar numa prévia com o botão «Iniciar».
/// Quem toca é o Android, pela acessibilidade (`JarvisInicioDeRota`). Aqui só se
/// lê a situação que ele devolve e se monta a frase — sem inventar sucesso.
///
/// Dart puro: sem Flutter, sem Android e sem relógio.
library;

import 'aparelho.dart' show ResultadoAparelho;
import 'texto_vivo.dart';

/// O que o Android viu ao tentar começar a navegação.
enum SituacaoDoInicioDaRota {
  /// O app pediu toque em «Iniciar» e a navegação começou.
  iniciada,

  /// O app já estava navegando; não houve toque.
  jaNavegando,

  /// O app abriu a rota, mas o botão «Iniciar» não apareceu na tela.
  semBotao,

  /// O botão apareceu, mas o app recusou o toque.
  toqueRecusado,

  /// O toque saiu, mas a tela não mostrou a navegação começando.
  semConfirmacao,

  /// O serviço de acessibilidade não está autorizado; nada foi tocado.
  semServico,

  /// O toque em «Iniciar» foi interrompido.
  interrompido,

  /// O app abriu só o mapa no destino (`geo:`), sem rota pronta.
  mapaSemRota,

  /// O Android nem abriu o app de rota.
  appNaoAbriu,

  /// O Android não informou a situação (versão antiga ou detalhe ausente).
  desconhecida,
}

/// Lê a situação da resposta do Android, sem inventar o que não veio.
SituacaoDoInicioDaRota situacaoDoInicioDaRota(ResultadoAparelho resultado) {
  final bruto = resultado.detalhes['situacao'];
  final chave = bruto is String ? bruto.trim().toLowerCase() : '';
  return switch (chave) {
    'iniciado' => SituacaoDoInicioDaRota.iniciada,
    'ja_navegando' => SituacaoDoInicioDaRota.jaNavegando,
    'sem_botao' => SituacaoDoInicioDaRota.semBotao,
    'recusado' => SituacaoDoInicioDaRota.toqueRecusado,
    'sem_confirmacao' => SituacaoDoInicioDaRota.semConfirmacao,
    'sem_servico' => SituacaoDoInicioDaRota.semServico,
    'interrompido' => SituacaoDoInicioDaRota.interrompido,
    'sem_rota' => SituacaoDoInicioDaRota.mapaSemRota,
    '' => resultado.ok
        ? SituacaoDoInicioDaRota.desconhecida
        : SituacaoDoInicioDaRota.appNaoAbriu,
    _ => SituacaoDoInicioDaRota.desconhecida,
  };
}

/// Só é verdadeiro quando a navegação foi observada: começou ou já andava.
bool rotaConfirmada(SituacaoDoInicioDaRota situacao) =>
    situacao == SituacaoDoInicioDaRota.iniciada ||
    situacao == SituacaoDoInicioDaRota.jaNavegando;

/// Frase curta da situação, sem ponto no fim, para entrar no meio do relato.
String explicacaoDoInicioDaRota(SituacaoDoInicioDaRota situacao) =>
    switch (situacao) {
      SituacaoDoInicioDaRota.iniciada =>
        'toquei em «Iniciar» e a navegação começou',
      SituacaoDoInicioDaRota.jaNavegando =>
        'a navegação já estava em andamento',
      SituacaoDoInicioDaRota.semBotao =>
        'não achei o botão «Iniciar» na tela',
      SituacaoDoInicioDaRota.toqueRecusado =>
        'achei «Iniciar», mas o app recusou o toque',
      SituacaoDoInicioDaRota.semConfirmacao =>
        'toquei em «Iniciar», mas a tela não confirmou a navegação',
      SituacaoDoInicioDaRota.semServico =>
        comPersona('o serviço de acessibilidade do JARVIS não está autorizado, ' 'então não toquei em «Iniciar»'),
      SituacaoDoInicioDaRota.interrompido =>
        'o toque em «Iniciar» foi interrompido',
      SituacaoDoInicioDaRota.mapaSemRota =>
        'o mapa abriu no destino, mas não veio com o link de rota',
      SituacaoDoInicioDaRota.appNaoAbriu => 'o Android não abriu o app de rota',
      SituacaoDoInicioDaRota.desconhecida =>
        'o Android não confirmou que a navegação começou',
    };

/// Dica de uma frase quando falta um toque ou uma autorização; vazia quando a
/// navegação já está confirmada.
String dicaParaComecarARota(SituacaoDoInicioDaRota situacao) =>
    switch (situacao) {
      SituacaoDoInicioDaRota.semServico =>
        comPersona('Autorize o serviço de acessibilidade do JARVIS para eu tocar em «Iniciar».'),
      SituacaoDoInicioDaRota.semBotao ||
      SituacaoDoInicioDaRota.semConfirmacao ||
      SituacaoDoInicioDaRota.interrompido =>
        'Confira a tela do app e toque em «Iniciar».',
      SituacaoDoInicioDaRota.toqueRecusado =>
        'Toque em «Iniciar» na tela do app.',
      SituacaoDoInicioDaRota.mapaSemRota =>
        'Toque em Rotas no mapa para começar a navegação.',
      _ => '',
    };

/// Frase completa dita ao usuário sobre o início da rota.
///
/// [recusa] é a mensagem do Android quando ele nem abriu o app: nesse caso a
/// frase devolve exatamente o que o Android respondeu, sem inventar motivo.
String relatarInicioDaRota({
  required SituacaoDoInicioDaRota situacao,
  required String app,
  required String destino,
  String recusa = '',
}) {
  final alvo = destino.trim().isEmpty ? 'o destino' : destino.trim();
  final nome = app.trim().isEmpty ? 'o app de mapa' : app.trim();
  if (situacao == SituacaoDoInicioDaRota.appNaoAbriu) {
    final dita = recusa.trim();
    return dita.isEmpty
        ? 'Não consegui abrir o app de rota para $alvo.'
        : dita;
  }
  final explicacao = explicacaoDoInicioDaRota(situacao);
  final dica = dicaParaComecarARota(situacao);
  final corpo = switch (situacao) {
    SituacaoDoInicioDaRota.iniciada =>
      'Abri a rota até $alvo no $nome, toquei em «Iniciar» e a navegação começou.',
    SituacaoDoInicioDaRota.jaNavegando =>
      'Abri a rota até $alvo no $nome; a navegação já estava em andamento.',
    _ => 'Abri a rota até $alvo no $nome, mas $explicacao.',
  };
  return dica.isEmpty ? corpo : '$corpo $dica';
}
