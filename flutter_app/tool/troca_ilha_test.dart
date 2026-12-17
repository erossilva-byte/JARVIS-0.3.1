/// Teste da troca de persona pelo toque da pílula — Fase 5.
///
/// Roda com `dart run tool/troca_ilha_test.dart`; Dart puro, sem emulador.
/// Prende: o id do toque, o destino, o rótulo do botão, o plano com origem
/// "pílula" e a chave de preferência que o app lê ao abrir.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/troca_ilha.dart';
import 'package:jarvis_nova/core/troca_persona.dart';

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

void main() {
  // ------------------------------------------------------------- toque
  iguais('trocarModo', TrocaPelaIlha.acao, 'id do toque na pílula');
  exigir(TrocaPelaIlha.reconhece('trocarModo'), 'o id exato é reconhecido');
  exigir(TrocaPelaIlha.reconhece('  trocarModo  '), 'espaço em volta não estraga');
  exigir(!TrocaPelaIlha.reconhece('lanterna'), 'lanterna não troca a persona');
  exigir(!TrocaPelaIlha.reconhece('falarAgora'), 'falar agora não troca');
  exigir(!TrocaPelaIlha.reconhece(''), 'toque vazio não troca');

  // ----------------------------------------------------------- destino
  iguais(Persona.ultron, TrocaPelaIlha.destino(Persona.jarvis),
      'no JARVIS o toque vai para o ULTRON');
  iguais(Persona.jarvis, TrocaPelaIlha.destino(Persona.ultron),
      'no ULTRON o toque volta para o JARVIS');
  iguais('ULTRON', TrocaPelaIlha.rotuloDoBotao(Persona.jarvis),
      'o botão diz o destino, não o modo atual');
  iguais('JARVIS', TrocaPelaIlha.rotuloDoBotao(Persona.ultron),
      'no ULTRON o botão mostra JARVIS');
  exigir(TrocaPelaIlha.dica(Persona.jarvis).contains('ULTRON'),
      'a dica diz para onde o toque leva');

  // -------------------------------------------------------------- plano
  final plano = TrocaPelaIlha.plano(Persona.jarvis);
  iguais(Persona.jarvis, plano.de, 'o plano sai do JARVIS');
  iguais(Persona.ultron, plano.para, 'o plano vai para o ULTRON');
  iguais(OrigemDaTroca.pilula, plano.origem, 'a origem é a pílula');
  iguais('pela pílula', plano.origem.rotulo, 'rótulo da origem');
  iguais(0xFFD92332, plano.cor, 'a cor do takeover é a de quem assume');
  iguais('J.A.R.V.I.S. não está mais no comando. Eu assumi.', plano.linha,
      'a linha é a mesma da voz');
  exigir(plano.duracao >= PlanoDeTroca.duracaoMinima &&
          plano.duracao <= PlanoDeTroca.duracaoMaxima,
      'a duração do takeover fica entre 2,5 e 4 s');
  exigir(plano.podePular, 'o takeover da pílula também pode ser pulado');

  final volta = TrocaPelaIlha.plano(Persona.ultron);
  iguais(Persona.jarvis, volta.para, 'no ULTRON o plano volta ao JARVIS');
  iguais(OrigemDaTroca.pilula, volta.origem, 'a volta também vem da pílula');
  exigir(volta.linha.contains('Recuperei o controle'),
      'a volta fala a linha do JARVIS');

  // -------------------------------------------------- modo e preferência
  iguais(ModoDaIlha.jarvis, TrocaPelaIlha.modoDe(Persona.jarvis),
      'JARVIS usa o modo azul da pílula');
  iguais(ModoDaIlha.ultron, TrocaPelaIlha.modoDe(Persona.ultron),
      'ULTRON usa o modo vermelho da pílula');
  iguais(0xFF3E8FBF, TrocaPelaIlha.modoDe(Persona.jarvis).cor,
      'a cor do modo JARVIS vem da pílula');
  iguais(0xFFD92332, TrocaPelaIlha.modoDe(Persona.ultron).cor,
      'a cor do modo ULTRON vem da pílula');

  // A pílula grava a mesma chave que o app lê: sem isso a escolha se perderia.
  iguais('jarvis.persona.modo', TrocaPelaIlha.chaveDaPersona,
      'a chave é a mesma que o app lê ao abrir (contrato confere o serviço)');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('troca pela pílula com $falhas falha(s)');
  }
  print('OK: troca pela pílula — $verificacoes verificações (toque, destino, '
      'plano, modo e preferência).');
}
