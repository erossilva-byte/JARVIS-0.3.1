/// Teste do atalho do sistema para trocar o modo — Fase 5.
///
/// Roda com `dart run tool/atalho_modo_test.dart`; Dart puro, sem emulador.
/// Prende: os ids do atalho, os rótulos que dizem o destino, o plano com origem
/// "atalho" e a separação entre o atalho e o toque da pílula.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/atalho_modo.dart';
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
  // --------------------------------------------------------------- ids
  iguais('jarvis_modo', AtalhoDoModo.id, 'id do atalho no Android');
  iguais('com.jarvis.nova.ACAO_MODO', AtalhoDoModo.acaoAndroid,
      'ação Android do atalho');
  iguais('trocarModoAtalho', AtalhoDoModo.acaoNoApp,
      'pedido do atalho no app');
  exigir(AtalhoDoModo.reconhece('trocarModoAtalho'), 'o pedido exato é aceito');
  exigir(!AtalhoDoModo.reconhece('trocarModo'),
      'o toque da pílula não é o atalho');
  exigir(!AtalhoDoModo.reconhece('lanterna'), 'outro toque não é o atalho');

  // O atalho e a pílula chegam por ids diferentes, para o histórico distinguir.
  exigir(AtalhoDoModo.acaoNoApp != TrocaPelaIlha.acao,
      'atalho e pílula precisam de ids diferentes');
  iguais(OrigemDaTroca.pilula, TrocaPelaIlha.origemDe('trocarModo'),
      'a pílula continua com a origem dela');
  iguais(OrigemDaTroca.atalho, TrocaPelaIlha.origemDe('trocarModoAtalho'),
      'o atalho tem origem própria');
  exigir(TrocaPelaIlha.origemDe('trocarModo') !=
          TrocaPelaIlha.origemDe('trocarModoAtalho'),
      'as duas origens não podem se confundir');
  exigir(TrocaPelaIlha.origemDe('lanterna') == null,
      'toque sem troca não tem origem');
  exigir(TrocaPelaIlha.origemDe('') == null, 'id vazio não tem origem');

  // ----------------------------------------------------------- rótulos
  iguais('Trocar para ULTRON', AtalhoDoModo.rotuloCurto(Persona.jarvis),
      'no JARVIS o atalho leva ao ULTRON');
  iguais('Trocar para JARVIS', AtalhoDoModo.rotuloCurto(Persona.ultron),
      'no ULTRON o atalho volta ao JARVIS');
  exigir(AtalhoDoModo.rotuloLongo(Persona.jarvis).contains('sem apagar'),
      'o rótulo longo promete o que importa: nada é apagado');
  exigir(AtalhoDoModo.rotuloLongo(Persona.ultron).contains('ULTRON'),
      'o rótulo longo diz de onde sai');
  exigir(AtalhoDoModo.descricao(Persona.jarvis).contains('takeover'),
      'a descrição diz que é o mesmo takeover');

  // ------------------------------------------------------------- plano
  final plano = AtalhoDoModo.plano(Persona.jarvis);
  iguais(Persona.jarvis, plano.de, 'o plano sai do JARVIS');
  iguais(Persona.ultron, plano.para, 'o plano vai para o ULTRON');
  iguais(OrigemDaTroca.atalho, plano.origem, 'a origem é o atalho');
  iguais('pelo atalho do sistema', plano.origem.rotulo, 'rótulo da origem');
  iguais(0xFFD92332, plano.cor, 'a cor é a de quem assume');
  iguais('J.A.R.V.I.S. não está mais no comando. Eu assumi.', plano.linha,
      'a linha é a mesma da voz');
  exigir(plano.duracao >= PlanoDeTroca.duracaoMinima &&
          plano.duracao <= PlanoDeTroca.duracaoMaxima,
      'a duração fica entre 2,5 e 4 s');
  exigir(plano.podePular, 'o takeover do atalho também pode ser pulado');
  exigir(plano.preservaMemoria, 'a troca nunca apaga a conversa');

  final volta = AtalhoDoModo.plano(Persona.ultron);
  iguais(Persona.jarvis, volta.para, 'no ULTRON o atalho volta ao JARVIS');
  iguais(0xFF3E8FBF, volta.cor, 'a volta usa o azul do JARVIS');
  exigir(volta.linha.contains('Recuperei o controle'),
      'a volta fala a linha do JARVIS');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('atalho do modo com $falhas falha(s)');
  }
  print('OK: atalho do modo — $verificacoes verificações (ids, rótulos, '
      'origem e plano).');
}
