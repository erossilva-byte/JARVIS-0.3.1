// ignore_for_file: avoid_print

import '../lib/core/seguranca_aparelho.dart';

void main() {
  final seguro = verificarSegurancaAparelho({
    'pinAtivo': true,
    'biometriaDisponivel': true,
    'telaBloqueio': true,
    'criptografia': true,
    'depuracaoUsb': false,
    'root': false,
    'appsDesconhecidos': false,
    'atualizacaoPendente': false,
  });
  assert(seguro.nivel == NivelSegurancaAparelho.seguro, 'seguro: ${seguro.nivel}');
  assert(seguro.falhas == 0, 'falhas indevidas');

  final risco = verificarSegurancaAparelho({
    'pinAtivo': false,
    'root': true,
  });
  assert(risco.nivel == NivelSegurancaAparelho.risco, 'risco: ${risco.nivel}');
  assert(risco.falhas > 0, 'sem falhas');

  final atencao = verificarSegurancaAparelho({
    'pinAtivo': true,
    'atualizacaoPendente': true,
  });
  assert(atencao.nivel == NivelSegurancaAparelho.atencao, 'atencao: ${atencao.nivel}');

  assert(rotuloNivelSeguranca(NivelSegurancaAparelho.seguro) == 'Seguro', 'rotulo');
  assert(recomendacoesSeguranca(risco).isNotEmpty, 'recomendacoes');
  assert(seguro.mensagem.contains('segurança') || seguro.mensagem.contains('seguranca'),
      'mensagem');

  // Roundtrip mapa.
  final m = seguro.paraMapa();
  final r = RelatorioSegurancaAparelho.deMapa(m);
  assert(r != null && r.nivel == NivelSegurancaAparelho.seguro, 'roundtrip');
  assert(ItemSegurancaAparelho.deMapa(seguro.itens.first.paraMapa()) != null, 'item roundtrip');

  // Alias.
  assert(checarSeguranca({'pinAtivo': true}).nivel == NivelSegurancaAparelho.seguro ||
      checarSeguranca({'pinAtivo': true}).nivel == NivelSegurancaAparelho.atencao,
      'alias checar');
  assert(verificar({'pinAtivo': true}).nivel == NivelSegurancaAparelho.seguro ||
      verificar({'pinAtivo': true}).nivel == NivelSegurancaAparelho.atencao,
      'alias verificar');
  assert(avaliarSeguranca({'pinAtivo': true}).nivel == NivelSegurancaAparelho.seguro ||
      avaliarSeguranca({'pinAtivo': true}).nivel == NivelSegurancaAparelho.atencao,
      'alias avaliar');
  assert(rotulo(NivelSegurancaAparelho.seguro) == 'Seguro', 'alias rotulo');
  assert(recomendacoes(risco).isNotEmpty, 'alias recomendacoes');

  print('ok — seguranca_aparelho: níveis, itens, recomendações e aliases');
}
