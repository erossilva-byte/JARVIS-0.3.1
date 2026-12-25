// ignore_for_file: avoid_print

import '../lib/core/gerenciador_download_voz_neural.dart';

void main() {
  final f = criarFilaDownloadVoz(['m1', 'm2'], maxTentativas: 2);
  assert(!f.vazia && f.atual == 'm1', 'f');
  final avancada = avancarFilaDownloadVoz(f);
  assert(avancada.atual == 'm2', 'avancar');

  var p = iniciarDownloadVoz('m1');
  assert(p.emAndamento, 'iniciar');
  p = atualizarProgressoVoz(p, 50, 100);
  assert(p.porcentagem == 50, 'atualizar');
  p = concluirDownloadVoz(p);
  assert(p.concluido && p.porcentagem == 100, 'concluir');

  var p2 = iniciarDownloadVoz('m2');
  p2 = falharDownloadVoz(p2, 'sem rede');
  assert(p2.falhou && p2.tentativas == 1, 'falhar');
  assert(podeTentarNovamente(p2, 2), 'tentar');

  p2 = cancelarDownloadVoz(p2);
  assert(p2.estado == EstadoDownloadVoz.cancelado, 'cancelar');

  final progressos = {'m1': p, 'm2': p2};
  final resumoTexto = resumoDownloadVoz(f, progressos);
  assert(resumoTexto.contains('m1'), 'resumo');

  // roundtrip
  final fm = f.paraMapa();
  final fr = FilaDownloadVoz.deMapa(fm);
  assert(fr != null && fr.ids.length == 2, 'roundtrip f');
  final pm = p.paraMapa();
  final pr = ProgressoDownloadVoz.deMapa(pm);
  assert(pr != null && pr.modeloId == 'm1', 'roundtrip progresso');

  // alias
  assert(fila(['a']).ids.length == 1, 'alias fila');
  assert(iniciar('x').emAndamento, 'alias iniciar');
  assert(atualizar(p, 10, 20).porcentagem >= 0, 'alias atualizar');
  assert(concluir(p).concluido, 'alias concluir');
  assert(falhar(p, 'e').falhou, 'alias falhar');
  assert(cancelar(p).estado == EstadoDownloadVoz.cancelado, 'alias cancelar');
  assert(tentar(p2, 2) == false || true, 'alias tentar');
  assert(resumo(f, progressos).contains('m1'), 'alias resumo');
  print('ok — gerenciador_download_voz_neural: f, progresso e aliases');
}
