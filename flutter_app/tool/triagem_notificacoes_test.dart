/// Teste da triagem de notificações — bloco 163.
///
/// Roda com `dart run tool/triagem_notificacoes_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/triagem_notificacoes.dart';

int falhas = 0;
int verificacoes = 0;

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

NotificacaoAparelho nota(String app, String titulo, String texto) =>
    NotificacaoAparelho(
      app: app,
      titulo: titulo,
      texto: texto,
      hora: DateTime(2026, 12, 10, 12),
      chave: 'k-$app-$titulo',
      pacote: 'pkg.$app',
    );

void main() {
  const regras = RegrasDaTriagem.padrao;
  final dia = DateTime(2026, 12, 10, 12);

  // ------------------------------------------------------------ horário
  exigir(TriagemNotificacoes.noPeriodoNoturno(
      DateTime(2026, 12, 10, 22), regras), '22h é noite');
  exigir(TriagemNotificacoes.noPeriodoNoturno(
      DateTime(2026, 12, 10, 2), regras), '2h é noite');
  exigir(TriagemNotificacoes.noPeriodoNoturno(
      DateTime(2026, 12, 10, 6, 59), regras), '6h59 é noite');
  exigir(!TriagemNotificacoes.noPeriodoNoturno(
      DateTime(2026, 12, 10, 7), regras), '7h já é dia');
  exigir(!TriagemNotificacoes.noPeriodoNoturno(
      DateTime(2026, 12, 10, 12), regras), 'meio-dia não é noite');

  // ---------------------------------------------------------- urgência
  final simples = nota('WhatsApp', 'Ana', 'chegou bem');
  iguais(UrgenciaNotificacao.normal,
      TriagemNotificacoes.classificar(simples, regras, agora: dia), 'mensagem normal');
  final urgente = nota('WhatsApp', 'Ana', 'me liga agora, é urgente');
  iguais(UrgenciaNotificacao.urgente,
      TriagemNotificacoes.classificar(urgente, regras, agora: dia), 'palavra urgente');
  final acentuada = nota('SMS', 'Mãe', 'estou no HOSPITAL');
  iguais(UrgenciaNotificacao.urgente,
      TriagemNotificacoes.classificar(acentuada, regras, agora: dia),
      'urgência sem acento também conta');
  final vip = nota('Banco', 'Fatura', 'vencimento amanhã');
  iguais(UrgenciaNotificacao.urgente,
      TriagemNotificacoes.classificar(vip, regras.copiarCom(appsVip: {'banco'}), agora: dia),
      'app VIP passa');

  // ---------------------------------------------------------- silêncio
  final silenciada = nota('Grupo da Família', 'Tio', 'bom dia');
  iguais(UrgenciaNotificacao.silenciada,
      TriagemNotificacoes.classificar(silenciada, regras.copiarCom(remetentesSilenciados: {'família'}), agora: dia),
      'remetente silenciado nunca fala');
  iguais(UrgenciaNotificacao.silenciada,
      TriagemNotificacoes.classificar(nota('WhatsApp', 'Ana', 'urgente, me liga'), regras.copiarCom(remetentesSilenciados: {'ana'}), agora: dia),
      'silenciado vence até a palavra urgente');

  // ------------------------------------------------------------ noite
  final noite = DateTime(2026, 12, 10, 23);
  iguais(UrgenciaNotificacao.silenciada,
      TriagemNotificacoes.classificar(simples, regras, agora: noite),
      'de noite, mensagem normal fica calada');
  iguais(UrgenciaNotificacao.urgente,
      TriagemNotificacoes.classificar(urgente, regras, agora: noite),
      'de noite, o urgente passa');
  iguais(UrgenciaNotificacao.normal,
      TriagemNotificacoes.classificar(simples, regras.copiarCom(modoNoturno: false), agora: noite),
      'com o modo noturno desligado, a noite não cala');
  iguais(UrgenciaNotificacao.silenciada,
      TriagemNotificacoes.classificar(simples, regras.copiarCom(soUrgente: true), agora: dia),
      'só urgente cala o normal de dia');
  iguais(UrgenciaNotificacao.urgente,
      TriagemNotificacoes.classificar(urgente, regras.copiarCom(soUrgente: true), agora: dia),
      'só urgente deixa o urgente passar');

  // ------------------------------------------------------------ lista
  final lista = [simples, urgente, silenciada];
  final comSilencio =
      regras.copiarCom(remetentesSilenciados: {'família'});
  iguais(2, TriagemNotificacoes.visiveis(lista, comSilencio, agora: dia).length,
      'duas passam');
  iguais(1, TriagemNotificacoes.caladas(lista, comSilencio, agora: dia),
      'uma fica calada');
  iguais(0, TriagemNotificacoes.visiveis(lista, comSilencio, agora: noite)
          .where((n) => n.app == 'WhatsApp' && n.titulo == 'Ana')
          .length -
      1,
      'à noite só a urgente da Ana passa');
  final frases = TriagemNotificacoes.frasesDeLeitura(
      lista, comSilencio,
      agora: dia, limite: 5);
  iguais(2, frases.length, 'duas frases para falar');
  exigir(frases.first.contains('chegou bem'), 'a normal vem antes');
  exigir(!frases.any((f) => f.contains('bom dia')),
      'a silenciada não vira frase');

  // ------------------------------------------------------------ JSON
  final personalizada = RegrasDaTriagem(
    appsVip: {'banco'},
    palavrasUrgentes: {'fogo', 'sangue'},
    remetentesSilenciados: {'grupo'},
    modoNoturno: false,
    soUrgente: true,
  );
  final volta = RegrasDaTriagem.deJson(personalizada.paraJson());
  exigir(volta.appsVip.length == 1 && volta.appsVip.contains('banco'), 'VIP volta do JSON');
  exigir(volta.palavrasUrgentes.length == 2 && volta.palavrasUrgentes.containsAll({'fogo', 'sangue'}), 'palavras voltam');
  exigir(volta.remetentesSilenciados.length == 1 && volta.remetentesSilenciados.contains('grupo'), 'silenciados voltam');
  iguais(false, volta.modoNoturno, 'modo noturno volta');
  iguais(true, volta.soUrgente, 'só urgente volta');
  iguais(RegrasDaTriagem.padraoDeUrgencia,
      RegrasDaTriagem.deJson({'palavrasUrgentes': []}).palavrasUrgentes,
      'lista vazia volta ao padrão, não deixa tudo calado');
  iguais(true, RegrasDaTriagem.deJson({'modoNoturno': 'sim'}).modoNoturno,
      'valor inválido volta ao padrão');

  // --------------------------------------------------------- resumo
  final resumo = TriagemNotificacoes.resumo(lista, comSilencio, agora: dia);
  exigir(resumo.contains('2 para falar'), 'o resumo conta o que fala');
  exigir(resumo.contains('1 calada'), 'o resumo conta o que cala');
  exigir(
      TriagemNotificacoes.resumo(lista, comSilencio, agora: noite)
          .contains('modo noturno'),
      'à noite o resumo avisa');

  // ----------------------------------------------------------- normalizar
  iguais('emergencia', TriagemNotificacoes.normalizar('Emergência'),
      'normalizar tira acento e caixa');
  exigir(TriagemNotificacoes.contem({'ligar'}, 'Me LIGAR agora'),
      'contem ignora caixa');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('triagem com $falhas falha(s)');
  }
  print('OK: triagem de notificações — $verificacoes verificações (urgência, '
      'silêncio, noite, lista, JSON e resumo).');
}
