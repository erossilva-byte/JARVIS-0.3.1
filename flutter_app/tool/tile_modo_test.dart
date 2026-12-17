/// Teste do tile de configurações rápidas — Fase 5.5 do roteiro.
///
/// Roda com `dart run --enable-asserts tool/tile_modo_test.dart`; Dart puro,
/// sem emulador. Prende: ids e ação Android do tile, rótulos que mostram quem
/// está no comando e para onde o toque leva, estado ativo só no ULTRON, origem
/// própria e o mesmo plano de takeover das outras portas.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/atalho_modo.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/tile_modo.dart';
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
  // ------------------------------------------------------------------ ids
  iguais('jarvis_tile_modo', TileDoModo.id, 'id do tile no Android');
  iguais('com.jarvis.nova.ACAO_TILE', TileDoModo.acaoAndroid,
      'ação Android que o tile dispara');
  iguais('trocarModoTile', TileDoModo.acaoNoApp,
      'pedido do tile no app');
  exigir(TileDoModo.reconhece('trocarModoTile'), 'o pedido exato é aceito');
  exigir(TileDoModo.reconhece(' trocarModoTile '),
      'espaço nas pontas não atrapalha');
  exigir(!TileDoModo.reconhece('trocarModo'),
      'o toque da pílula não é o tile');
  exigir(!TileDoModo.reconhece('trocarModoAtalho'),
      'o atalho do ícone não é o tile');
  exigir(!TileDoModo.reconhece('lanterna'), 'outro toque não é o tile');
  exigir(!TileDoModo.reconhece(''), 'id vazio não é o tile');

  // Separado das outras portas de troca, para o histórico distinguir.
  exigir(TileDoModo.acaoNoApp != TrocaPelaIlha.acao,
      'tile e pílula precisam de ids diferentes');
  exigir(TileDoModo.acaoNoApp != AtalhoDoModo.acaoNoApp,
      'tile e atalho precisam de ids diferentes');
  exigir(TileDoModo.acaoAndroid != AtalhoDoModo.acaoAndroid,
      'tile e atalho precisam de ações Android diferentes');

  // A origem é reconhecida pelo mesmo caminho da pílula e do atalho.
  iguais(OrigemDaTroca.tileDeConfiguracoes,
      TrocaPelaIlha.origemDe(TileDoModo.acaoNoApp),
      'o pedido do tile tem origem própria');
  iguais(OrigemDaTroca.pilula, TrocaPelaIlha.origemDe('trocarModo'),
      'a pílula continua com a origem dela');
  iguais(OrigemDaTroca.atalho, TrocaPelaIlha.origemDe('trocarModoAtalho'),
      'o atalho continua com a origem dele');
  iguais('pelo tile de configurações',
      OrigemDaTroca.tileDeConfiguracoes.rotulo, 'rótulo da origem do tile');

  // --------------------------------------------------------------- rótulos
  // Os três rótulos precisam bater com os de `JarvisTileModo.kt`.
  iguais('JARVIS', TileDoModo.rotulo(Persona.jarvis),
      'no JARVIS o tile mostra JARVIS');
  iguais('ULTRON', TileDoModo.rotulo(Persona.ultron),
      'no ULTRON o tile mostra ULTRON');
  iguais('Trocar para ULTRON', TileDoModo.dica(Persona.jarvis),
      'no JARVIS a linha de baixo diz o destino');
  iguais('Trocar para JARVIS', TileDoModo.dica(Persona.ultron),
      'no ULTRON a linha de baixo diz o destino');
  exigir(TileDoModo.ativo(Persona.ultron), 'o tile fica ativo no ULTRON');
  exigir(!TileDoModo.ativo(Persona.jarvis),
      'o tile fica inativo no modo neutro do JARVIS');
  exigir(TileDoModo.descricao(Persona.jarvis).contains('takeover'),
      'a descrição diz que é o mesmo takeover');
  exigir(TileDoModo.descricao(Persona.jarvis).contains('Mesma memória'),
      'a descrição promete que nada é apagado');
  exigir(TileDoModo.descricao(Persona.ultron).contains('ULTRON'),
      'a descrição do ULTRON mostra quem está no comando');

  // ------------------------------------------------------------------ plano
  final ida = TileDoModo.plano(Persona.jarvis);
  iguais(Persona.jarvis, ida.de, 'o plano sai do JARVIS');
  iguais(Persona.ultron, ida.para, 'o plano vai para o ULTRON');
  iguais(OrigemDaTroca.tileDeConfiguracoes, ida.origem,
      'a origem é o tile de configurações');
  iguais(0xFFD92332, ida.cor, 'a cor é a de quem assume');
  iguais('J.A.R.V.I.S. não está mais no comando. Eu assumi.', ida.linha,
      'a linha é a mesma da voz');
  exigir(ida.duracao >= PlanoDeTroca.duracaoMinima &&
          ida.duracao <= PlanoDeTroca.duracaoMaxima,
      'a duração fica entre 2,5 e 4 s');
  exigir(ida.podePular, 'o takeover do tile também pode ser pulado');
  exigir(ida.preservaMemoria, 'a troca pelo tile não apaga a conversa');
  exigir(ida.sonsPendentes.isEmpty, 'os sons do takeover estão disponíveis');

  final volta = TileDoModo.plano(Persona.ultron);
  iguais(Persona.jarvis, volta.para, 'no ULTRON o tile volta ao JARVIS');
  iguais(0xFF3E8FBF, volta.cor, 'a volta usa o azul do JARVIS');
  exigir(volta.linha.contains('Recuperei o controle'),
      'a volta fala a linha do JARVIS');

  // ------------------------------------------------------------------- fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('tile do modo com $falhas falha(s)');
  }
  print('OK: tile do modo — $verificacoes verificações (ids, rótulos, '
      'origem, estado e plano).');
}
