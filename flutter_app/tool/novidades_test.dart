import 'dart:io';

import 'package:jarvis_nova/core/conta_google.dart';
import 'package:jarvis_nova/core/novidades.dart';
import 'package:jarvis_nova/core/palco.dart';

void main() {
  // 1. Chave estável: id do Gmail vale mais que remetente+assunto.
  const a = EmailImportante(
      id: 'm1',
      remetente: 'Maria',
      emailRemetente: 'maria@exemplo.com',
      assunto: 'Proposta');
  const b = EmailImportante(
      id: 'm2',
      remetente: 'Maria',
      emailRemetente: 'maria@exemplo.com',
      assunto: 'Proposta');
  const semId = EmailImportante(
      remetente: 'João', emailRemetente: 'joao@exemplo.com', assunto: 'Oi');
  assert(chaveEmailVisto(a) == 'id:m1', 'chave pelo id errada');
  assert(
      chaveEmailVisto(a) != chaveEmailVisto(b), 'ids diferentes não colidem');
  assert(chaveEmailVisto(semId) == chaveEmailImportante(semId),
      'sem id usa remetente+assunto');

  // 2. E-mails novos: só o que não está nos vistos.
  final vistos = <String>{chaveEmailVisto(a)};
  final novos = emailsNovos([a, b, semId], vistos);
  assert(novos.length == 2, 'esperava 2 novos, achei ${novos.length}');
  assert(novos.any((e) => e.id == 'm2'), 'faltou o m2');
  assert(emailsNovos([a], vistos).isEmpty, 'visto não é novo');
  assert(emailsNovos(const [], vistos).isEmpty, 'lista vazia não gera novos');

  // 3. Vistos crescem e ficam limitados; texto ida e volta.
  var conjunto = <String>{};
  for (var i = 0; i < limiteChavesVistas + 10; i++) {
    conjunto = vistosComAtuais(conjunto, [
      EmailImportante(
          id: 'id$i',
          remetente: 'R$i',
          emailRemetente: 'r$i@x.com',
          assunto: 'A$i')
    ]);
  }
  assert(conjunto.length == limiteChavesVistas,
      'vistos deveriam ficar em $limiteChavesVistas');
  assert(
      conjunto.contains('id:id${limiteChavesVistas + 9}'), 'último deveria ficar');
  assert(!conjunto.contains('id:id0'), 'mais antigo deveria sair');
  final texto = vistosParaTexto(conjunto);
  assert(vistosDeTexto(texto).length == conjunto.length, 'texto perdeu chaves');
  assert(vistosDeTexto('').isEmpty, 'texto vazio dá conjunto vazio');
  assert(vistosDeTexto('\n  \n').isEmpty, 'linhas em branco são ignoradas');

  // 4. Alerta de e-mail novo: singular, plural, corte e vazio.
  assert(textoAlertaEmailNovo(const []).isEmpty, 'sem novo não há alerta');
  final um = textoAlertaEmailNovo([semId]);
  assert(um.contains('1 e-mail novo') && um.contains('João'),
      'alerta singular errado: $um');
  final varios = textoAlertaEmailNovo([a, b, semId, a]);
  assert(varios.contains('4 e-mails novos'), 'plural errado');
  assert(varios.contains('… e mais 1.'), 'corte dos listados errado');
  assert(!varios.contains('m1 <'), 'alerta não deve mostrar id');

  // 5. Notícias: vazio não inventa; lista formata fonte e detalhe.
  assert(
      textoNoticiasRecentes(const []).isEmpty, 'lista vazia deveria ser vazia');
  const itens = [
    ItemPalco(
        tipo: TipoPalco.noticia,
        titulo: 'Chuva forte no Sul',
        url: 'https://exemplo.com/1',
        fonte: 'Portal A',
        detalhe: 'há 2 horas'),
    ItemPalco(
        tipo: TipoPalco.noticia,
        titulo: 'Nova linha de metrô',
        url: 'https://exemplo.com/2'),
  ];
  final noticias = textoNoticiasRecentes(itens);
  assert(noticias.startsWith('Notícias recentes agora:'), 'cabeçalho errado');
  assert(noticias.contains('• Chuva forte no Sul — Portal A · há 2 horas'),
      'formatação com fonte e data errada');
  assert(
      noticias.contains('• Nova linha de metrô'), 'sem fonte/detalhe errado');
  final muitas = List.generate(
      limiteNoticiasAbertura + 4,
      (i) => ItemPalco(
          tipo: TipoPalco.noticia, titulo: 'Manchete $i', url: 'https://x/$i'));
  final limitado = textoNoticiasRecentes(muitas);
  assert(limitado.contains('Manchete ${limiteNoticiasAbertura - 1}'),
      'última dentro do limite sumiu');
  assert(!limitado.contains('Manchete $limiteNoticiasAbertura'),
      'passou do limite de notícias');

  // 6. Pedido de notícias recentes sem tema.
  for (final frase in [
    'quais as notícias de hoje?',
    'Notícias recentes',
    'me mostra as últimas notícias',
    'quais as manchetes de agora?',
    'o que está acontecendo no mundo?',
    'JARVIS, me diga as notícias',
  ]) {
    assert(pedidoDeNoticiasRecentes(frase), 'deveria casar: $frase');
  }
  for (final frase in [
    'notícias sobre a inflação',
    'mostra fotos de Pontes',
    'qual a previsão do tempo hoje',
    '',
    'resuma os e-mails importantes de hoje',
  ]) {
    assert(!pedidoDeNoticiasRecentes(frase), 'não deveria casar: $frase');
  }

  // 7. O RSS de manchetes é https público do Google Notícias e o leitor existente
  // entende o formato.
  assert(urlNoticiasRecentes.startsWith('https://news.google.com/rss'),
      'URL de notícias errada');
  final rss = '<rss><channel><item><title>Teste de manchete - Portal</title>'
      '<link>https://exemplo.com/n1</link><source>Portal</source>'
      '<pubDate>Thu, 25 Dec 2026 10:00:00 GMT</pubDate>'
      '<description>Teste de manchete</description></item></channel></rss>';
  final lidos = lerNoticiasDoRss(rss);
  assert(lidos.length == 1 && lidos.first.titulo == 'Teste de manchete',
      'leitura do RSS de notícias falhou');
  assert(textoNoticiasRecentes(lidos).contains('Teste de manchete'),
      'texto não usou o item lido');

  stdout.writeln(
      'OK: novidades — e-mails novos, vistos, alerta, notícias e pedido de manchetes');
}
