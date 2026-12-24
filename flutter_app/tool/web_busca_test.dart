// Teste puro do bloco 7D: extração de texto, citação, consulta e resumo com
// fontes (sem rede).
// Rodar: dart --enable-asserts tool/web_busca_test.dart
import '../lib/core/web_busca.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Extração de HTML: tira script/style/head/comentário e tags, decodifica
  // entidades e junta espaços.
  const html = '''
  <html><head><title>Energia Solar — Wikipédia</title>
  <style>body{color:red}</style></head>
  <body><!-- anúncio --><script>alert("x")</script>
  <h1>Energia&nbsp;solar</h1>
  <p>A energia solar é a <b>conversão</b> de luz &amp; calor.<br>
  Fonte: &ldquo;Sol&rdquo; &#233; a estrela central &#x2605;.</p>
  <noscript>ative o JS</noscript></body></html>
  ''';
  final texto = extrairTextoDaPagina(html);
  check(texto.contains('Energia solar'), 'texto extraído tem título');
  check(texto.contains('conversão'), 'tags internas removidas');
  check(!texto.contains('alert'), 'script removido');
  check(!texto.contains('color:red'), 'style removido');
  check(!texto.contains('anúncio'), 'comentário removido');
  check(!texto.contains('ative o JS'), 'noscript removido');
  check(texto.contains('luz & calor'), 'entidade &amp; decodificada');
  check(texto.contains('é a estrela central'), 'entidade numérica decodificada');
  check(!texto.contains('\n'), 'texto em linha única');
  check(!texto.contains('  '), 'espaços colapsados');
  check(tituloDaPagina(html) == 'Energia Solar — Wikipédia', 'título da página');

  // HTML quebrado e vazio não lançam.
  check(extrairTextoDaPagina('') == '', 'HTML vazio vira vazio');
  check(extrairTextoDaPagina('   ') == '', 'HTML só com espaços vira vazio');
  final quebrado = extrairTextoDaPagina(
      '<div><p>Texto sem fechar <script>alert(1)<p>fim');
  check(quebrado.contains('Texto sem fechar'), 'HTML quebrado mantém texto');
  check(!quebrado.contains('alert'), 'HTML quebrado corta script sem fim');
  check(tituloDaPagina('<p>sem título</p>') == '', 'sem título vira vazio');

  // Limite de texto corta em palavra inteira.
  final longo = List.filled(2000, 'palavra').join(' ');
  final cortado = extrairTextoDaPagina('<p>$longo</p>', limite: 50);
  check(cortado.length <= 50, 'extração respeita o limite');
  check(cortado.isNotEmpty && !cortado.endsWith('palavr'),
      'corte não parte a palavra');
  check(extrairTextoDaPagina('<p>oi</p>', limite: 0) == '',
      'limite zero devolve vazio');

  // Trecho para citação.
  check(trechoParaCitacao('  oi \n  mundo  ') == 'oi mundo',
      'trecho junta espaços');
  check(trechoParaCitacao('') == '', 'trecho vazio continua vazio');
  final grande = 'A energia solar cresce rápido no Brasil inteiro todos os anos';
  final trecho = trechoParaCitacao(grande, maxCaracteres: 25);
  check(trecho.length <= 25, 'trecho respeita o máximo');
  check(trecho.endsWith('…'), 'trecho cortado termina em reticências');
  check(grande.length <= limiteCaracteresCitacao,
      'frase curta passa inteira (sem corte)');
  check(trechoParaCitacao('curta') == 'curta', 'frase curta fica igual');

  // Consulta de busca: reconhece “pesquisa X” e corta o pedido de resumo.
  check(consultaDeBuscaWeb('pesquisa energia solar') == 'energia solar',
      'pesquisa simples');
  check(consultaDeBuscaWeb('Pesquisa sobre energia solar') == 'energia solar',
      'pesquisa sobre');
  check(consultaDeBuscaWeb('pesquisar por motor trifásico') ==
          'motor trifásico',
      'pesquisar por');
  check(consultaDeBuscaWeb('busca na internet a história do rádio') ==
          'a história do rádio',
      'busca na internet');
  check(consultaDeBuscaWeb('procura sobre corrente elétrica') ==
          'corrente elétrica',
      'procura sobre');
  check(consultaDeBuscaWeb('pesquisa energia solar e me resume') ==
          'energia solar',
      'pesquisa com pedido de resumo corta no “e me resume”');
  check(consultaDeBuscaWeb('JARVIS, pesquisa sobre o Sol?') == 'o Sol' ||
          consultaDeBuscaWeb('JARVIS, pesquisa sobre o Sol?') == 'Sol',
      'pedido com apelido e interrogação');
  check(consultaDeBuscaWeb('pesquisa') == null, 'sem tema não é busca');
  check(consultaDeBuscaWeb('o que é impedância?') == null,
      'pergunta não é busca');
  check(consultaDeBuscaWeb('como está o tempo?') == null,
      'conversa não é busca');
  check(consultaDeBuscaWeb('toca uma música') == null, 'outro comando não é busca');
  check(consultaDeBuscaWeb('planeja isso passo a passo') == null,
      'planejar não é busca');

  // Resumo com fontes: só usa os trechos recebidos.
  final fontes = [
    const FonteCitada(
      titulo: 'Energia solar',
      url: 'https://pt.wikipedia.org/wiki/Energia_solar',
      trecho: 'A energia solar é a conversão de luz em eletricidade.',
      fonte: 'Wikipédia',
    ),
    const FonteCitada(
      titulo: 'Painel solar',
      url: 'https://pt.wikipedia.org/wiki/Painel_solar',
      trecho: 'Painel solar é um conjunto de células fotovoltaicas.',
      fonte: 'Wikipédia',
    ),
    const FonteCitada(
      titulo: 'Energia solar',
      url: 'https://pt.wikipedia.org/wiki/Energia_solar',
      trecho: 'Repetida, não entra de novo.',
    ),
    const FonteCitada(
      titulo: 'Interna',
      url: 'http://192.168.0.1/admin',
      trecho: 'Fonte interna não pode ser citada.',
    ),
    const FonteCitada(
      titulo: 'Sem trecho',
      url: 'https://exemplo.org/vazia',
      trecho: '   ',
    ),
  ];
  final resumo = montarResumoComFontes('energia solar', fontes);
  check(resumo.contains('2 fontes citadas'), 'conta as fontes válidas');
  check(resumo.contains('Energia solar'), 'resumo cita o título');
  check(resumo.contains('https://pt.wikipedia.org/wiki/Energia_solar'),
      'resumo cita o link');
  check(resumo.contains('conversão de luz em eletricidade'),
      'resumo usa o trecho da fonte');
  check(resumo.contains('Painel solar'), 'segunda fonte citada');
  check(!resumo.contains('192.168.0.1'), 'fonte interna descartada');
  check(!resumo.contains('Repetida'), 'URL repetida descartada');
  check(!resumo.contains('Sem trecho'), 'fonte sem trecho descartada');

  // Sem fonte válida: não inventa resumo.
  final vazio = montarResumoComFontes('energia solar', const []);
  check(vazio.toLowerCase().contains('não encontrei'),
      'sem fonte diz que não encontrou');
  check(!vazio.contains('conversão'), 'sem fonte não inventa trecho');
  final vazio2 = montarResumoComFontes('energia solar', const [
    FonteCitada(titulo: 'X', url: 'http://192.168.0.1/', trecho: 'oi'),
  ]);
  check(vazio2.toLowerCase().contains('não encontrei'),
      'só fonte interna conta como sem fonte');

  // Muitas fontes: no máximo 3 no resumo.
  final muitas = [
    for (var i = 0; i < 7; i++)
      FonteCitada(
        titulo: 'Fonte $i',
        url: 'https://exemplo.org/f$i',
        trecho: 'Trecho número $i da fonte.',
      ),
  ];
  final resumoMuitas = montarResumoComFontes('teste', muitas);
  check(resumoMuitas.contains('3 fontes citadas'), 'limita a 3 fontes');

  // JSON ida e volta.
  final f = FonteCitada.deJson(fontes.first.paraJson());
  check(f != null && f.url == fontes.first.url && f.trecho == fontes.first.trecho,
      'FonteCitada ida e volta');
  check(
      FonteCitada.deJson(const {
        'titulo': 'X',
        'url': 'http://127.0.0.1/',
        'trecho': 'oi'
      }) ==
          null,
      'FonteCitada recusa URL interna');
  final r = ResultadoBuscaWeb.deJson(const {
    'titulo': 'T',
    'url': 'https://exemplo.org/',
    'trecho': 'oi',
    'fonte': 'web'
  });
  check(r != null && r.titulo == 'T', 'ResultadoBuscaWeb ida e volta');

  if (erros == 0) {
    print('OK: busca web — extração, citação, consulta e resumo só com '
        'trecho de fonte pública (7D).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
