// Teste puro dos comandos de voz da Fase 5: resumo do dia, desligar aviso de
// e-mail e silenciar hoje.
// Rodar: dart --enable-asserts tool/ferramentas_fase5_test.dart
import '../lib/core/briefing.dart';
import '../lib/core/ferramentas_fase5.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // “resumo do dia”
  for (final frase in [
    'Resumo do dia',
    'Me dê o resumo do dia',
    'Qual o resumo de hoje?',
    'Briefing',
    'Quais as novidades?',
  ]) {
    final c = interpretarComandoFase5(frase);
    check(c?.ferramenta == FerramentaFase5.resumoDoDia, 'resumo: "$frase"');
    check(c?.exigeConfirmacao == false, 'resumo não pede confirmação');
  }

  // “desligar aviso de e-mail”
  final email = interpretarComandoFase5('Desliga o aviso de e-mail');
  check(email?.ferramenta == FerramentaFase5.desligarAvisoEmail,
      'desligar aviso de e-mail reconhecido');
  check(email?.secao == SecaoBriefing.emails, 'seção de e-mail');
  check(email?.descricao == 'Desligar aviso de e-mails', 'descrição da ação');
  final email2 = interpretarComandoFase5('desligar aviso de email');
  check(email2?.secao == SecaoBriefing.emails, 'sem hífen também funciona');

  final agenda = interpretarComandoFase5('Desliga o aviso de agenda');
  check(agenda?.ferramenta == FerramentaFase5.desligarAvisoEmail,
      'desligar aviso de agenda');
  check(agenda?.secao == SecaoBriefing.agenda, 'seção agenda');
  final noticias = interpretarComandoFase5('Desative o aviso de notícias');
  check(noticias?.secao == SecaoBriefing.noticias, 'seção notícias');
  final clima = interpretarComandoFase5('Tira o aviso de clima');
  check(clima?.secao == SecaoBriefing.clima, 'seção clima');
  final semSecao = interpretarComandoFase5('Desliga o aviso');
  check(semSecao?.secao == SecaoBriefing.emails,
      'sem seção explícita assume e-mail');
  check(confirmacaoDaFerramenta5(email!).toLowerCase().contains('e-mails'),
      'confirmação cita a seção');

  // “silenciar os avisos hoje”
  final silencio = interpretarComandoFase5('Silencia os avisos hoje');
  check(silencio?.ferramenta == FerramentaFase5.silenciarHoje,
      'silenciar hoje reconhecido');
  final silencio2 = interpretarComandoFase5('Silenciar o briefing');
  check(silencio2?.ferramenta == FerramentaFase5.silenciarHoje,
      'silenciar briefing reconhecido');

  // Conversa comum não vira comando.
  check(interpretarComandoFase5('Bom dia') == null, 'bom dia ignorado');
  check(interpretarComandoFase5('O que tenho de importante no e-mail?') == null,
      'pergunta da Fase 4 não é sequestrada');
  check(interpretarComandoFase5('Que horas são?') == null, 'hora ignorada');
  check(interpretarComandoFase5('oi') == null, 'texto curto ignorado');
  check(interpretarComandoFase5('Não desliga o aviso de e-mail') == null,
      'negação não vira comando');

  // Catálogo e risco.
  check(ferramentasFase5.length == 3, 'três ferramentas');
  check(riscoDaFerramenta5(FerramentaFase5.resumoDoDia) == 0,
      'resumo tem risco 0');
  check(riscoDaFerramenta5(FerramentaFase5.desligarAvisoEmail) == 1,
      'desligar tem risco 1');
  check(riscoDaFerramenta5(FerramentaFase5.silenciarHoje) == 1,
      'silenciar tem risco 1');
  check(!FerramentaFase5.desligarAvisoEmail.exigeConfirmacao,
      'ajuste local reversível não pede confirmação');

  if (erros == 0) {
    print('OK: ferramentas_fase5 — resumo do dia, desligar aviso e silenciar '
        'hoje (Fase 5).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
