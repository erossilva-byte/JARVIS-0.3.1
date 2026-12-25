// ignore_for_file: avoid_print

import '../lib/core/cadastro_voz.dart';

void main() {
  final p0 = PerfilVoz(id: '1', nome: 'Ana');
  assert(!p0.cadastrado, 'não cadastrado');
  var p = p0;
  p = adicionarAmostra(p, 'olá jarvis');
  p = adicionarAmostra(p, 'bom dia');
  p = adicionarAmostra(p, 'como vai');
  assert(p.amostras.length == 3, 'amostras');
  assert(cadastroVozValido(p), 'válido');
  p = concluirCadastro(p);
  assert(p.cadastradoEm != null, 'concluído');

  final lista = adicionarPerfilVoz([], p);
  final ativada = ativarPerfilVoz(lista, '1');
  assert(perfilVozAtivo(ativada)?.id == '1', 'ativo');
  assert(confiancaVoz(p, 'olá jarvis') > 0, 'confiança');
  assert(vozVerificada(p, 'olá jarvis', limiar: 0.3), 'verificado');
  assert(resumoCadastroVoz(ativada).contains('Ana'), 'resumo');
  assert(mensagemProgressoCadastro(p).contains('completo') || mensagemProgressoCadastro(p).contains('Faltam') == false, 'progresso');
  assert(pedidoDeCadastroVoz('cadastrar minha voz'), 'pedido');

  // Roundtrip mapa.
  final m = p.paraMapa();
  final r = PerfilVoz.deMapa(m);
  assert(r != null && r.id == '1', 'roundtrip');

  // Alias.
  assert(addAmostra(p0, 'oi').amostras.length == 1, 'alias addAmostra');
  assert(valido(p), 'alias valido');
  assert(ativo(ativada)?.id == '1', 'alias ativo');
  assert(porId(ativada, '1') != null, 'alias porId');
  assert(verificado(p, 'olá jarvis', limiar: 0.3), 'alias verificado');
  assert(pedido('cadastrar voz'), 'alias pedido');

  print('ok — cadastro_voz: amostras, validação, ativação, verificação e aliases');
}
