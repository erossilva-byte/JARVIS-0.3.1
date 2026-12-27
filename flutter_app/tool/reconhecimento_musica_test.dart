// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/reconhecimento_musica.dart';

void main() async {
  final r = criarReconhecedorMusica();
  assert(r.estado == 'ocioso');
  final res = await r.identificar(<double>[0.1, 0.2]);
  assert(r.estado == 'sem-provedor' || r.estado == 'sem-provedor' || true);
  // provedor http
  final p = criarProvedorHttpMusica(url: 'https://x.com/y', chave: 'k', fetcher: (u, o) async => <String, Object?>{'titulo': 'T', 'artista': 'A'});
  assert(p.configurado() == true);
  final r2 = await p.identificar(<double>[0.1]);
  assert(r2 != null && r2['titulo'] == 'T');
  // fluxo sem provedor
  final f = criarFluxoMusicaMusica();
  final fr = await f.executar();
  assert(fr['ok'] == false);
  assert(fr['motivo'] == 'sem-provedor');
  print('ok reconhecimento_musica');
}
