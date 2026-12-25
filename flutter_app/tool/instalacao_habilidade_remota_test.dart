// ignore_for_file: avoid_print

import '../lib/core/instalacao_habilidade_remota.dart';

void main() {
  const md = '''---
nome: Revisar texto
descricao: Corrige textos.
gatilhos: revisar texto
---

1. Leia o texto.
2. Corrija.
''';
  assert(verificarConteudoHabilidade(md), 'verificar');
  final h = habilidadeDeConteudoRemoto(md);
  assert(h != null && h.nome == 'Revisar texto', 'converter');
  assert(!verificarConteudoHabilidade(''), 'vazio inválido');
  assert(verificarConteudoHabilidade('sem frontmatter mas com texto'), 'nome reserva');

  final url = extrairUrlHabilidade('instalar de https://exemplo.com/skill.md');
  assert(url == 'https://exemplo.com/skill.md', 'url');

  assert(pedidoDeInstalacaoHabilidade('instalar habilidade de https://x.com/a.md'), 'pedido');
  assert(!pedidoDeInstalacaoHabilidade('oi'), 'nao pedido');

  final id = idDeUrl('https://exemplo.com/skill.md');
  assert(id.startsWith('remoto-'), 'id');

  final r = HabilidadeRemota(id: id, url: url!, nome: 'Revisar texto', verificado: true);
  var lista = registrarHabilidadeRemota([], r);
  assert(lista.length == 1, 'registrar');
  // duplicata
  lista = registrarHabilidadeRemota(lista, r);
  assert(lista.length == 1, 'duplicata');
  assert(buscarHabilidadeRemota(lista, id)?.nome == 'Revisar texto', 'buscar');
  lista = removerHabilidadeRemota(lista, id);
  assert(lista.isEmpty, 'remover');

  assert(resumoHabilidadesRemotas([]).contains('Nenhuma'), 'resumo vazio');

  // roundtrip
  final m = r.paraMapa();
  final rr = HabilidadeRemota.deMapa(m);
  assert(rr != null && rr.id == id, 'roundtrip');

  // alias
  assert(verificar(md), 'alias verificar');
  assert(pedido('instalar skill de https://y.com/b.md'), 'alias pedido');
  assert(resumo([r]).contains('Revisar'), 'alias resumo');
  print('ok — instalacao_habilidade_remota: verificação, registro e aliases');
}
