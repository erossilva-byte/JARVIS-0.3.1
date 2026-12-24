// Teste puro das manchetes (Fase 4): 3 com fonte, cache e deduplicação.
// Rodar: dart --enable-asserts tool/noticias_manchetes_test.dart
import '../lib/core/noticias_manchetes.dart';

String _item(String titulo, String fonte, String link, {String data = ''}) =>
    '<item><title>$titulo</title><link>$link</link>'
    '<source>$fonte</source><pubDate>$data</pubDate></item>';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  final xml = '<rss><channel>'
      '${_item('Chuva forte no litoral - G1', 'G1', 'https://g1.globo.com/a', data: 'Wed, 24 Dec 2026 10:00:00 GMT')}'
      '${_item('Chuva forte no litoral! - G1', 'G1', 'https://g1.globo.com/b')}'
      '${_item('Nova usina entra em operação - Folha', 'Folha', 'https://folha.com/c')}'
      '${_item('Time vence o campeonato - UOL', 'UOL', 'https://uol.com/d')}'
      '${_item('Quarta manchete não deve aparecer - BBC', 'BBC', 'https://bbc.com/e')}'
      '</channel></rss>';

  final manchetes = extrairManchetes(xml);
  check(manchetes.length == 3, 'extrai exatamente 3');
  check(manchetes[0].titulo == 'Chuva forte no litoral', 'tira sufixo da fonte');
  check(manchetes[0].fonte == 'G1', 'fonte da primeira');
  check(manchetes[0].data == '24 dez 2026', 'data curta');
  check(manchetes[1].fonte == 'Folha', 'fonte da segunda');
  check(manchetes[2].fonte == 'UOL', 'fonte da terceira');
  check(!manchetes.any((m) => m.titulo.contains('Quarta')),
      'quarta fica de fora');
  check(manchetes.where((m) => m.titulo.contains('Chuva')).length == 1,
      'título repetido com pontuação diferente é deduplicado');

  // Limite e XML sem itens.
  check(extrairManchetes(xml, limite: 1).length == 1, 'limite 1');
  check(extrairManchetes(xml, limite: 0).isEmpty, 'limite 0');
  check(extrairManchetes('<rss></rss>').isEmpty, 'sem itens devolve vazio');

  // Normalização.
  check(normalizarTituloNoticia('Ação, Ação!') == 'acao acao',
      'minúscula, sem acento e sem pontuação');
  check(normalizarTituloNoticia('  Título   Grande ') == 'titulo grande',
      'espaços normalizados');

  // Cache.
  const cache = CacheManchetes(
    consulta: '',
    quandoMs: 1000000,
    manchetes: [
      Manchete(titulo: 'T1', fonte: 'F1', url: 'https://x/1'),
    ],
  );
  check(cache.valido(agoraMs: 1000000 + 10 * 60 * 1000), 'cache de 10 min vale');
  check(!cache.valido(agoraMs: 1000000 + 31 * 60 * 1000), 'cache de 31 min venceu');
  check(!cache.valido(agoraMs: 999000), 'cache do futuro não vale');
  final relido = CacheManchetes.deJson(cache.paraJson());
  check(relido.manchetes.length == 1 && relido.manchetes[0].fonte == 'F1',
      'JSON do cache ida e volta');
  check(!const CacheManchetes().valido(agoraMs: 100), 'cache vazio não vale');

  // Resumo.
  final resumo = resumoManchetes(manchetes);
  check(resumo.contains('1. Chuva forte no litoral (G1)'), 'resumo com fonte');
  check(resumo.contains('3. Time vence'), 'terceira no resumo');
  check(resumoManchetes(const []).contains('Não encontrei'),
      'sem manchetes honesto');

  // URL reutiliza o RSS do Google Notícias do palco.
  check(urlManchetes().contains('news.google.com/rss/search'), 'URL do RSS');
  check(urlManchetes('economia').contains('economia'), 'termo na URL');

  if (erros == 0) {
    print('OK: noticias_manchetes — 3 manchetes, fonte, cache e deduplicação (Fase 4).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
