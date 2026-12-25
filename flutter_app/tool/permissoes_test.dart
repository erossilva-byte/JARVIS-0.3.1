// ignore_for_file: avoid_print

import '../lib/core/permissoes.dart';

void main() {
  assert(permissoesJarvis.isNotEmpty, 'lista vazia');
  assert(permissaoPorChave('microfone') != null, 'microfone ausente');
  assert(permissaoObrigatoria('microfone'), 'microfone não obrigatório');
  assert(!permissaoObrigatoria('camera'), 'camera obrigatória indevida');
  assert(podeContinuarSem('camera'), 'não pode continuar sem camera');

  assert(explicarPermissao('microfone').contains('Microfone'), 'explicação');
  assert(mensagemPermissaoNegada('microfone').contains('negada'), 'negada');

  final estados = <String, EstadoPermissao>{
    'microfone': EstadoPermissao.concedida,
    'camera': EstadoPermissao.negada,
  };
  assert(appPodeOuvir(estados), 'pode ouvir');
  assert(permissoesFaltando(estados).contains('camera'), 'faltando camera');
  assert(!permissoesFaltando(estados).contains('microfone'), 'microfone faltando indevido');
  assert(resumoPermissoes(estados).contains('Faltam'), 'resumo');
  assert(contarConcedidas(estados) >= 1, 'concedidas');
  assert(permissoesObrigatoriasFaltando(estados).isEmpty, 'obrig faltando');

  // Alias.
  assert(porChave('camera') != null, 'alias porChave');
  assert(explicar('camera').contains('Câmera') || explicar('camera').contains('Camera'), 'alias explicar');
  assert(faltando(estados).isNotEmpty, 'alias faltando');
  assert(resumo(estados).contains('Faltam'), 'alias resumo');
  assert(podeOuvir(estados), 'alias podeOuvir');
  assert(concedidas(estados) >= 1, 'alias concedidas');
  assert(estadoPermissaoDe('granted') == EstadoPermissao.concedida, 'estadoPermissaoDe');

  print('ok — permissoes: lista, explicação, negação, faltantes e aliases');
}
