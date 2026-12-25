// ignore_for_file: avoid_print

import '../lib/core/contas.dart';

void main() {
  final c1 = ContaUsuario(id: '1', nome: 'Ana', email: 'ana@x.com', ativa: true);
  final c2 = ContaUsuario(id: '2', nome: 'Bia', email: 'bia@x.com');
  var lista = <ContaUsuario>[c1, c2];

  assert(contaAtiva(lista)?.id == '1', 'ativa');
  assert(contaPorId(lista, '2')?.nome == 'Bia', 'porId');
  assert(contaPorEmail(lista, 'ana@x.com')?.id == '1', 'porEmail');
  assert(temVariasContas(lista), 'varias');
  assert(!temVariasContas([c1]), 'varias indevido');

  // Adicionar evita duplicata.
  final c3 = ContaUsuario(id: '3', nome: 'Ana2', email: 'ana@x.com');
  final lista2 = adicionarConta(lista, c3);
  assert(lista2.length == lista.length, 'duplicata por email não evitada');

  final c4 = ContaUsuario(id: '4', nome: 'Caio', email: 'caio@x.com');
  final lista3 = adicionarConta(lista, c4);
  assert(lista3.length == lista.length + 1, 'adicionar falhou');

  // Trocar ativa.
  final trocada = trocarContaAtiva(lista, '2');
  assert(contaAtiva(trocada)?.id == '2', 'trocar falhou');

  // Remover seguro: ativa com outras -> recusa.
  final removida = removerContaSeguro(lista, '1');
  assert(removida == null, 'remover ativa não recusou');

  final removida2 = removerContaSeguro(lista, '2');
  assert(removida2 != null && removida2.length == 1, 'remover não ativa falhou');

  // Duplicadas.
  final dup = ContaUsuario(id: '5', nome: 'AnaDup', email: 'ana@x.com');
  final comDup = [...lista, dup];
  assert(contasDuplicadas(comDup).isNotEmpty, 'duplicadas');

  // Roundtrip mapa.
  final m = c1.paraMapa();
  final r = ContaUsuario.deMapa(m);
  assert(r != null && r.id == '1', 'roundtrip');

  // Resumo.
  assert(resumoContas(lista).contains('Contas'), 'resumo');
  assert(mensagemSemContaAtiva().isNotEmpty, 'msg sem conta');

  // Alias.
  assert(ativa(lista)?.id == '1', 'alias ativa');
  assert(porId(lista, '1') != null, 'alias porId');
  assert(varias(lista), 'alias varias');
  assert(resumo(lista).contains('Contas'), 'alias resumo');

  print('ok — contas: ativa, troca, adicionar, remover seguro, duplicadas');
}
