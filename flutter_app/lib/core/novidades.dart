/// Novidades ao abrir o JARVIS: e-mails novos desde a última abertura e as
/// notícias recentes do momento. Dart puro, sem rede e sem plugins.
library;

import 'conta_google.dart';
import 'palco.dart';

/// Quantos e-mails novos aparecem pelo nome antes do “e mais”.
const limiteEmailNovosListados = 3;

/// Quantas notícias entram no resumo de abertura.
const limiteNoticiasAbertura = 5;

/// Quantas chaves de e-mail vistas ficam guardadas.
const limiteChavesVistas = 60;

/// RSS público de manchetes do Google Notícias (sem chave e sem conta).
const urlNoticiasRecentes =
    'https://news.google.com/rss?hl=pt-BR&gl=BR&ceid=BR:pt-419';

/// Chave estável do e-mail: o id do Gmail quando existe; senão remetente+assunto.
String chaveEmailVisto(EmailImportante e) {
  final id = e.id.trim();
  return id.isNotEmpty ? 'id:$id' : chaveEmailImportante(e);
}

/// E-mails de hoje que ainda não estavam na lista de vistos.
List<EmailImportante> emailsNovos(
        List<EmailImportante> atuais, Set<String> jaVistos) =>
    atuais
        .where((e) => !jaVistos.contains(chaveEmailVisto(e)))
        .toList(growable: false);

/// Junta as chaves dos e-mails de hoje aos vistos, mantendo só os mais novos.
Set<String> vistosComAtuais(Set<String> vistos, List<EmailImportante> atuais) {
  final todos = <String>{...vistos};
  for (final e in atuais) {
    todos.add(chaveEmailVisto(e));
  }
  if (todos.length <= limiteChavesVistas) return todos;
  return todos.skip(todos.length - limiteChavesVistas).toSet();
}

/// Lista guardada em texto: uma chave por linha. Texto inválido vira vazio.
String vistosParaTexto(Set<String> vistos) => vistos.join('\n');

Set<String> vistosDeTexto(String texto) => texto
    .split(RegExp(r'[\r\n]+'))
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty)
    .toSet();

String _rotulo(EmailImportante e) => e.emailRemetente.trim().isEmpty
    ? e.remetente
    : '${e.remetente} <${e.emailRemetente}>';

/// Texto do alerta de e-mail novo. Vazio quando não há e-mail novo.
String textoAlertaEmailNovo(List<EmailImportante> novos) {
  if (novos.isEmpty) return '';
  final n = novos.length;
  final linhas = <String>[
    n == 1
        ? 'Você tem 1 e-mail novo desde a última vez que abriu o JARVIS:'
        : 'Você tem $n e-mails novos desde a última vez que abriu o JARVIS:',
  ];
  for (final e in novos.take(limiteEmailNovosListados)) {
    linhas.add('• ${_rotulo(e)} — ${e.assunto}');
  }
  if (n > limiteEmailNovosListados) {
    linhas.add('… e mais ${n - limiteEmailNovosListados}.');
  }
  linhas.add('Para o resumo, diga “resuma os e-mails importantes de hoje”.');
  return linhas.join('\n');
}

/// Texto das notícias recentes para a abertura ou para o chat. Vazio quando a
/// lista está vazia: nada de inventar manchete.
String textoNoticiasRecentes(List<ItemPalco> itens,
    {String cabecalho = 'Notícias recentes agora:'}) {
  if (itens.isEmpty) return '';
  final linhas = <String>[cabecalho];
  for (final item in itens.take(limiteNoticiasAbertura)) {
    final fonte = item.fonte.trim();
    final data = item.detalhe.trim();
    final resto = [fonte, data].where((t) => t.isNotEmpty).join(' · ');
    linhas.add('• ${item.titulo}${resto.isEmpty ? '' : ' — $resto'}');
  }
  return linhas.join('\n');
}

String _normalizar(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

const _palavrasPedidoNoticias = <String>{
  'jarvis',
  'quais',
  'qual',
  'que',
  'sao',
  'as',
  'os',
  'a',
  'o',
  'me',
  'mostra',
  'mostre',
  'diga',
  'diz',
  'fala',
  'fale',
  'conte',
  'conta',
  'ver',
  'veja',
  'quero',
  'saber',
  'noticias',
  'noticia',
  'manchetes',
  'manchete',
  'recentes',
  'recente',
  'agora',
  'hoje',
  'ultimas',
  'ultimos',
  'do',
  'da',
  'de',
  'no',
  'na',
  'mundo',
  'aconteceu',
  'acontecendo',
  'esta',
  'estao',
  'principais',
  'novidades',
  'tem',
  'ha',
  'alguma',
  'algumas',
  'mim',
  'por',
  'favor',
  'e',
  'ou',
  'para',
  'pais',
  'brasil',
};

/// “quais as notícias de hoje?”, “notícias recentes”, “o que está acontecendo
/// no mundo?”. Pedido com assunto (“notícias sobre inflação”) não entra: quem
/// cuida disso é a busca com tema.
bool pedidoDeNoticiasRecentes(String texto) {
  final t = _normalizar(texto);
  if (t.isEmpty || t.length > 80) return false;
  final palavras = t.split(' ');
  final falaNoticia = palavras.any((p) =>
      p == 'noticia' || p == 'noticias' || p == 'manchete' || p == 'manchetes');
  final falaMundo = t.contains('esta acontecendo') ||
      t.contains('aconteceu no mundo') ||
      t == 'o que esta acontecendo';
  if (!falaNoticia && !falaMundo) return false;
  return palavras.every(_palavrasPedidoNoticias.contains);
}
