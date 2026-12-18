/// Teste da máquina de estados de execução (Fase 1 do roteiro).
///
/// Roda com `dart run tool/execucao_test.dart` — Dart puro, sem emulador.
/// O que se prende aqui é a regra: ordem obrigatória, nenhuma etapa inventada e
/// sucesso só depois de verificar o efeito e relatar.
library;

// ignore_for_file: avoid_print

import 'dart:io';

import 'package:jarvis_nova/core/execucao.dart';

int falhas = 0;
int casos = 0;

void exigir(bool condicao, String mensagem) {
  casos++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void main() {
  // 1. As sete etapas existem, na ordem do roteiro.
  const ordemDoRoteiro = [
    Etapa.preparar,
    Etapa.acharAlvo,
    Etapa.abrir,
    Etapa.conferir,
    Etapa.tocar,
    Etapa.verificarEfeito,
    Etapa.relatar,
  ];
  exigir(Etapa.values.length == ordemDoRoteiro.length,
      'a máquina tem ${Etapa.values.length} etapas, o roteiro pede 7');
  for (var i = 0; i < ordemDoRoteiro.length; i++) {
    exigir(Etapa.values[i] == ordemDoRoteiro[i],
        'etapa ${i + 1} fora de ordem: ${Etapa.values[i].name}');
  }

  // 2. Plano de ligação: sem etapa de toque, porque quem disca é o Android.
  final planoLigacao = PlanoDeExecucao.ligacao(destino: 'Ana');
  exigir(!planoLigacao.temToque,
      'a ligação não tem botão para o app apertar; o plano não pode ter toque');
  exigir(planoLigacao.temConferencia == false,
      'a ligação não confere texto na tela');
  exigir(
      planoLigacao.ordem.map((e) => e.name).join(',') ==
          'preparar,acharAlvo,abrir,verificarEfeito,relatar',
      'ordem da ligação inesperada: '
      '${planoLigacao.ordem.map((e) => e.name).join(",")}');
  exigir(planoLigacao.passos.first.descricao.contains('Ana'),
      'o primeiro passo deveria dizer para quem é a ligação');

  // Sem contato para procurar (número já dito), a etapa some em vez de mentir.
  final planoNumero =
      PlanoDeExecucao.ligacao(destino: '11999998888', procurarContato: false);
  exigir(!planoNumero.ordem.contains(Etapa.acharAlvo),
      'número já dito não precisa de etapa de procura');

  // 3. Plano de mensagem: os dois caminhos, e o toque só em um deles.
  final porConversa = PlanoDeExecucao.mensagem(
      destino: 'Ana', app: 'WhatsApp', porNotificacao: false);
  exigir(porConversa.temToque, 'pela conversa o JARVIS toca em Enviar');
  exigir(porConversa.temConferencia, 'pela conversa o texto é conferido');
  exigir(
      porConversa.ordem.indexOf(Etapa.abrir) <
          porConversa.ordem.indexOf(Etapa.tocar),
      'o app precisa abrir antes do toque');

  final porNotificacao = PlanoDeExecucao.mensagem(
      destino: 'Ana', app: 'WhatsApp', porNotificacao: true);
  exigir(!porNotificacao.ordem.contains(Etapa.abrir),
      'responder pela notificação não abre o app');
  exigir(porNotificacao.temToque, 'responder a notificação é o toque');
  exigir(
      porNotificacao.ordem.indexOf(Etapa.conferir) <
          porNotificacao.ordem.indexOf(Etapa.tocar),
      'a notificação é conferida antes de responder');

  // 4. A execução anda em ordem e recusa pular etapa.
  final execucao = Execucao(planoLigacao, pedido: 'liga para a Ana');
  exigir(execucao.atual == Etapa.preparar, 'deveria começar em preparar');
  exigir(!execucao.concluir(Etapa.abrir),
      'pular para abrir sem preparar tinha de ser recusado');
  exigir(execucao.cumpridas.isEmpty,
      'uma etapa recusada não pode entrar no caminho');
  exigir(execucao.concluir(), 'preparar deveria ser concluído');
  exigir(execucao.atual == Etapa.acharAlvo, 'a vez é de achar o alvo');
  exigir(execucao.falharEm('não achei o contato'),
      'a falha deveria ser registrada');
  exigir(execucao.falhou, 'a execução deveria estar falhada');
  exigir(execucao.falhouEm == Etapa.acharAlvo,
      'a falha deveria ser na etapa atual');
  exigir(execucao.atual == null, 'falhou: não há próxima etapa');
  exigir(!execucao.concluir(), 'falhou: não se avança mais');
  exigir(execucao.caminho == 'preparar → achar o alvo (parou)',
      'caminho da falha inesperado: ${execucao.caminho}');
  exigir(execucao.resumo.contains('não achei o contato'),
      'o resumo deveria trazer o motivo');

  // 5. Sucesso exige efeito verificado E relato; "ok" não basta.
  final feliz = Execucao(planoLigacao);
  exigir(!feliz.podeRelatarSucesso, 'nada cumprido ainda não é sucesso');
  var voltas = 0;
  while (feliz.atual != Etapa.verificarEfeito && voltas < 10) {
    voltas++;
    exigir(feliz.concluir(), 'deveria avançar até verificar o efeito');
  }
  exigir(!feliz.podeRelatarSucesso,
      'sem verificar o efeito não se declara sucesso');
  exigir(feliz.concluir(), 'verificar o efeito deveria ser concluído');
  exigir(feliz.efeitoVerificado, 'o efeito foi observado');
  exigir(!feliz.podeRelatarSucesso,
      'falta relatar: ainda não pode declarar sucesso');
  exigir(feliz.concluir(), 'relatar deveria ser concluído');
  exigir(feliz.terminou, 'a execução deveria ter terminado');
  exigir(feliz.podeRelatarSucesso, 'com efeito e relato, pode declarar sucesso');
  exigir(feliz.caminho ==
          'preparar → achar o alvo → abrir → verificar o efeito → relatar',
      'caminho completo inesperado: ${feliz.caminho}');
  exigir(!feliz.concluir(), 'terminado: não se avança mais');

  // 6. Falha no meio do caminho não apaga o que já foi cumprido.
  final parcial = Execucao(execucao2Plano());
  parcial.concluir(Etapa.preparar);
  parcial.concluir(Etapa.abrir);
  parcial.concluir(Etapa.acharAlvo);
  parcial.concluir(Etapa.conferir);
  parcial.falharEm('o Android não confirmou o envio');
  exigir(parcial.caminho.endsWith('tocar (parou)'),
      'a falha deveria parar no toque: ${parcial.caminho}');
  exigir(!parcial.podeRelatarSucesso,
      'caminho sem toque e sem efeito não é sucesso');

  // 7. Etapa sem descrição não existe: todo passo do plano explica o que faz.
  for (final plano in [planoLigacao, porConversa, porNotificacao]) {
    for (final passo in plano.passos) {
      exigir(passo.descricao.trim().isNotEmpty,
          'passo ${passo.etapa.name} sem descrição');
    }
  }

  // 8. Música: mudar o player não tem toque; ler o que toca não tem abertura.
  final musica = PlanoDeExecucao.musica(acao: 'pausar o Spotify');
  exigir(!musica.temToque, 'a música é mudada pelo Android, não por toque do JARVIS');
  exigir(
      musica.ordem.map((e) => e.name).join(',') ==
          'preparar,acharAlvo,abrir,verificarEfeito,relatar',
      'ordem da música inesperada: '
      '${musica.ordem.map((e) => e.name).join(",")}');

  final leitura = PlanoDeExecucao.musica(
      acao: 'ver o que está tocando', soLeitura: true);
  exigir(!leitura.ordem.contains(Etapa.abrir),
      'só ler a sessão de mídia não abre nada');
  exigir(leitura.temConferencia, 'a leitura confere o que veio');
  exigir(leitura.ordem.last == Etapa.relatar, 'toda ação termina relatando');
  exigir(
      PlanoDeExecucao.musica(acao: 'tocar x', alvo: 'Tempo Perdido')
          .passos
          .any((p) => p.descricao.contains('Tempo Perdido')),
      'o plano deveria citar a faixa pedida');

  // 9. Rota: o app abre a navegação e o JARVIS toca em «Iniciar» se pedir.
  final rota = PlanoDeExecucao.rota(destino: 'mercado municipal', app: 'Waze');
  exigir(rota.temToque, 'rota tem o toque em «Iniciar» quando o app pede');
  exigir(
      rota.ordem.map((e) => e.name).join(',') ==
          'preparar,acharAlvo,abrir,tocar,verificarEfeito,relatar',
      'ordem da rota inesperada: ${rota.ordem.map((e) => e.name).join(",")}');
  exigir(rota.passos.any((p) => p.descricao.contains('Waze')),
      'o plano deveria dizer qual app de rota');
  exigir(
      rota.passos.any((p) => p.descricao.contains('Iniciar')),
      'o plano deveria citar o toque em «Iniciar»');
  exigir(
      rota.passos
          .any((p) => p.descricao.contains('navegação começou')),
      'o plano deveria confirmar que a navegação começou');

  // 10. Abrir app: procura o app, pede a abertura e confirma.
  final abrir = PlanoDeExecucao.abrirApp(
      nome: 'WhatsApp', alvo: 'na conversa da Ana');
  exigir(!abrir.temToque, 'abrir app não é toque de tela');
  exigir(abrir.ordem.indexOf(Etapa.acharAlvo) < abrir.ordem.indexOf(Etapa.abrir),
      'achar o app vem antes de abrir');
  exigir(abrir.passos.any((p) => p.descricao.contains('conversa da Ana')),
      'o plano deveria citar a tela pedida');

  // 11. concluirTudo avança o resto; execução falhada não avança.
  final tudo = Execucao(abrir);
  exigir(tudo.concluirTudo(), 'concluirTudo deveria andar');
  exigir(tudo.terminou && tudo.podeRelatarSucesso,
      'concluirTudo deveria completar o caminho');
  final travada = Execucao(abrir);
  travada.falharEm('nenhum app corresponde');
  exigir(!travada.concluirTudo(), 'falhada não avança com concluirTudo');

  // 12. Nome das etapas para o histórico é legível.
  exigir(rotuloDaEtapa(Etapa.verificarEfeito) == 'verificar o efeito',
      'rótulo da etapa mudou');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $casos verificações.');
    exit(1);
  }
  print('OK: execução — ${Etapa.values.length} etapas, $casos verificações, '
      'ordem, falha e sucesso presos.');
}

/// Plano de mensagem com todos os passos, para o caso da falha no toque.
PlanoDeExecucao execucao2Plano() => PlanoDeExecucao.mensagem(
      destino: 'Ana',
      app: 'WhatsApp',
      porNotificacao: false,
    );
