// Teste puro do roteador e dos comandos de voz da Fase 4.
// Rodar: dart --enable-asserts tool/ferramentas_fase4_test.dart
import '../lib/core/conta_google.dart';
import '../lib/core/ferramentas_fase4.dart';
import '../lib/core/gmail.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // "o que tenho de importante no e-mail?"
  final email = interpretarComandoFase4('O que tenho de importante no e-mail?');
  check(email?.ferramenta == FerramentaFase4.emailListar,
      'e-mail importante vira listar');
  check(email?.parametros['importantes'] == true, 'marca importantes');
  check((email?.parametros['consulta'] ?? '').toString().contains('is:important'),
      'consulta inclui is:important');
  check(email?.exigeConfirmacao == false, 'listar não pede confirmação');

  // "responde pro João que chego às 14h"
  final resp = interpretarComandoFase4('Responde pro João que chego às 14h');
  check(resp?.ferramenta == FerramentaFase4.emailResponder,
      'responder vira rascunho de resposta');
  check(resp?.parametros['destinatario'] == 'João', 'destinatário preservado');
  check(resp?.parametros['corpo'] == 'chego às 14h', 'corpo preservado');
  check(resp?.exigeConfirmacao == true, 'resposta pede confirmação');

  // "manda um e-mail pro João dizendo que chego às 14h"
  final env = interpretarComandoFase4(
      'Manda um e-mail pro João dizendo que chego às 14h');
  check(env?.ferramenta == FerramentaFase4.emailEnviar, 'envio reconhecido');
  check(env?.exigeConfirmacao == true, 'envio pede confirmação');
  check(confirmacaoDaFerramenta(env!).contains('Enviar e-mail para João'),
      'confirmação diz para quem');

  // "leia o e-mail do João"
  final ler = interpretarComandoFase4('Leia o e-mail do João');
  check(ler?.ferramenta == FerramentaFase4.emailLer, 'ler e-mail reconhecido');
  check(ler?.parametros['texto'] == 'joao', 'alvo normalizado');

  // "o que tenho na agenda hoje?"
  final agenda = interpretarComandoFase4('O que tenho na agenda hoje?');
  check(agenda?.ferramenta == FerramentaFase4.agendaListar,
      'agenda reconhecida');
  check(agenda?.parametros['dias'] == 1, 'hoje pede 1 dia');
  final agendaSemana = interpretarComandoFase4('Quais meus próximos compromissos?');
  check(agendaSemana?.ferramenta == FerramentaFase4.agendaListar,
      'compromissos reconhecidos');
  check(agendaSemana?.parametros['dias'] == 7, 'sem hoje pede 7 dias');

  // "quais minhas tarefas?"
  final tarefas = interpretarComandoFase4('Quais são minhas tarefas?');
  check(tarefas?.ferramenta == FerramentaFase4.tarefasListar,
      'tarefas reconhecidas');

  // "últimas notícias"
  final noticias = interpretarComandoFase4('Quais as últimas notícias?');
  check(noticias?.ferramenta == FerramentaFase4.noticiasManchetes,
      'manchetes reconhecidas');
  check(noticias?.parametros['limite'] == 3, 'limite de 3 manchetes');

  // "cria um evento reunião com João amanhã às 10h"
  final agora = DateTime(2026, 12, 24, 9);
  final evento = interpretarComandoFase4(
      'Cria um evento reunião com João amanhã às 10h',
      agora: agora);
  check(evento?.ferramenta == FerramentaFase4.agendaCriar, 'criar evento');
  check(evento?.parametros['titulo'] == 'Reunião com João',
      'título do evento');
  final inicio = DateTime.fromMillisecondsSinceEpoch(
      (evento?.parametros['inicioMs'] as int?) ?? 0);
  check(inicio.day == 25 && inicio.hour == 10 && inicio.minute == 0,
      'amanhã às 10h');
  check(evento?.exigeConfirmacao == false, 'criar evento não exige confirmação');

  // Não sequestra conversa comum.
  check(interpretarComandoFase4('O céu é azul hoje') == null,
      'conversa comum não vira comando');
  check(interpretarComandoFase4('Que horas são?') == null,
      'pergunta de hora não vira comando');
  check(interpretarComandoFase4('oi') == null, 'texto curto ignorado');

  // Catálogo de ferramentas e risco.
  check(ferramentasFase4.length == 8, '8 ferramentas registradas');
  check(riscoDaFerramenta(FerramentaFase4.emailEnviar) == 2,
      'envio tem risco 2');
  check(riscoDaFerramenta(FerramentaFase4.emailListar) == 0,
      'listar tem risco 0');
  check(FerramentaFase4.emailResponder.exigeConfirmacao,
      'resposta pede confirmação');
  check(FerramentaFase4.emailListar.escopos.contains(EscopoGoogle.gmailLeitura),
      'listar pede leitura do Gmail');
  check(FerramentaFase4.emailEnviar.escopos.contains(EscopoGoogle.gmailEnviar),
      'envio pede escopo de envio');
  check(FerramentaFase4.noticiasManchetes.escopos.isEmpty,
      'notícias não pedem escopo Google');

  // Ação de risco confirmada só se confirmado.
  check(!podeExecutarGmail(AcaoGmail.enviar, confirmado: false),
      'trava de envio no núcleo');

  if (erros == 0) {
    print('OK: ferramentas_fase4 — comandos de voz, risco e confirmação (Fase 4).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
