import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvis_nova/core/conversa.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/pesquisa_web.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/pesquisa_web_service.dart';
import 'package:jarvis_nova/services/voice_conversation_page.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _bing = '''<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0"><channel><title>Bing: energia solar</title>
<item>
  <title>Energia solar no Brasil &amp; crescimento</title>
  <link>https://exemplo.com/solar</link>
  <description>Resumo da energia solar no Brasil.</description>
</item>
<item>
  <title>Energia solar fotovoltaica</title>
  <link>https://exemplo.org/fotovoltaica</link>
  <description>Como funciona a geração fotovoltaica.</description>
</item>
<item>
  <title>Relatório em PDF</title>
  <link>https://exemplo.org/relatorio.pdf</link>
  <description>Arquivo que não deve ser aberto como página.</description>
</item>
</channel></rss>''';

const _paginaSolar = '''<!DOCTYPE html>
<html lang="pt-BR"><head><title>Energia solar</title>
<style>.menu { color: red; }</style></head>
<body>
<nav>Menu inicial | Contato | Entrar no portal</nav>
<article>
<h1>Energia solar no Brasil</h1>
<p>Esta página fala de assuntos gerais e não responde à pergunta.</p>
<p>A energia solar no Brasil cresceu com a geração fotovoltaica e novos projetos em vários estados.</p>
<p>Segundo o levantamento, a capacidade instalada aumentou e reduziu o custo da eletricidade.</p>
</article>
<script>alert("codigo que nao deve aparecer");</script>
<footer>Todos os direitos reservados.</footer>
</body></html>''';

const _paginaFotovoltaica = '''<html><body><main>
<h1>Energia solar fotovoltaica</h1>
<p>A energia solar fotovoltaica converte a luz do Sol diretamente em eletricidade por meio de painéis.</p>
<p>Os painéis fotovoltaicos são usados em telhados, usinas e sistemas isolados no Brasil inteiro.</p>
</main></body></html>''';

MockClient _clienteFalso({
  int statusBing = 200,
  String corpoBing = _bing,
  bool paginasOk = true,
  int statusWiki = 200,
  String corpoWiki = '{"query":{"pages":[]}}',
}) {
  return MockClient((request) async {
    final url = request.url.toString();
    if (request.url.host.contains('bing.com')) {
      return http.Response(corpoBing, statusBing,
          headers: {'content-type': 'application/rss+xml; charset=utf-8'});
    }
    if (request.url.host.contains('wikipedia.org') &&
        request.url.path.contains('api.php')) {
      return http.Response(corpoWiki, statusWiki,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    if (url == 'https://exemplo.com/solar') {
      return http.Response(paginasOk ? _paginaSolar : 'erro', paginasOk ? 200 : 404,
          headers: {'content-type': 'text/html; charset=utf-8'});
    }
    if (url == 'https://exemplo.org/fotovoltaica') {
      return http.Response(
          paginasOk ? _paginaFotovoltaica : 'erro', paginasOk ? 200 : 404,
          headers: {'content-type': 'text/html; charset=utf-8'});
    }
    if (request.url.host == 'pt.wikipedia.org' &&
        request.url.path.startsWith('/wiki/')) {
      return http.Response(
          '<html><body><main><p>Artigo da Wikipédia sobre energia solar com '
          'conteúdo suficiente para ser lido e citado como fonte na resposta. '
          'A energia solar vem da luz do Sol e é usada para gerar eletricidade '
          'em residências, empresas e usinas.'
          '</p></main></body></html>',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'});
    }
    return http.Response('não encontrado', 404);
  });
}

class _VozFalsa extends VozJarvis {
  final falas = <String>[];
  @override
  Future<bool> falar(String texto, {Persona persona = personaPadrao}) async {
    falas.add(texto);
    return true;
  }

  @override
  Future<void> parar() async {}
}

class _HistoricoFalso implements HistoricoVozGateway {
  final registros = <Map<String, Object?>>[];
  @override
  Future<List<RegistroExecucao>> carregar() async => const [];
  @override
  Future<bool> limpar() async => true;
  @override
  Future<bool> registrar({
    required String pedido,
    required String acao,
    required bool ok,
    required String mensagem,
    required OrigemExecucao origem,
  }) async {
    registros.add({'pedido': pedido, 'acao': acao, 'ok': ok});
    return true;
  }
}

Future<void> _abrirConversa(WidgetTester tester, String comando) async {
  tester.view.physicalSize = const Size(600, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final servico = PesquisaWebService(
    client: _clienteFalso(),
    responder: (_) async =>
        'A energia solar no Brasil cresceu com a geração fotovoltaica [1]. '
        'Os painéis convertem luz em eletricidade [2].',
  );
  await tester.pumpWidget(MaterialApp(
    home: VoiceConversationPage(
      initialCommand: comando,
      fromVoice: true,
      voz: _VozFalsa(),
      historico: _HistoricoFalso(),
      pesquisa: servico,
    ),
  ));
  await tester.pump();
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ConversaStore.reiniciarSessaoParaTeste();
  });

  group('pedido de pesquisa', () {
    test('reconhece pesquisa explícita e limpa a consulta', () {
      var p = pedidoDePesquisa('JARVIS, pesquise sobre energia solar no Brasil');
      expect(p?.consulta, 'energia solar no Brasil');
      expect(p?.noticias, isFalse);

      p = pedidoDePesquisa('procure na internet a taxa Selic hoje');
      expect(p?.consulta, 'a taxa Selic hoje');

      p = pedidoDePesquisa(
          'pesquise as últimas notícias sobre inteligência artificial na internet');
      expect(p?.consulta, 'as últimas notícias sobre inteligência artificial');
      expect(p?.noticias, isTrue);

      p = pedidoDePesquisa(
          'pesquise sobre inteligência artificial e mostre as fontes');
      expect(p?.consulta, 'inteligência artificial');
    });

    test('não sequestra palco, tarefa, e-mail nem conversa comum', () {
      expect(pedidoDePesquisa('mostra fotos de motor trifásico'), isNull);
      expect(pedidoDePesquisa('traz as últimas notícias de tecnologia'), isNull);
      expect(pedidoDePesquisa('marcar tarefa: pesquisar fornecedores'), isNull);
      expect(
          pedidoDePesquisa(
              'enviar e-mail para ana@empresa.com assunto: Oi texto: Bom dia'),
          isNull);
      expect(pedidoDePesquisa('qual é a capital da França?'), isNull);
    });
  });

  group('leitura de resultados e páginas', () {
    test('lê o RSS do Bing, decodifica entidades e ignora PDF', () {
      final itens = lerResultadosBingRss(_bing);
      expect(itens, hasLength(2));
      expect(itens.first.titulo, 'Energia solar no Brasil & crescimento');
      expect(itens.first.url, 'https://exemplo.com/solar');
      expect(itens.last.url, 'https://exemplo.org/fotovoltaica');
    });

    test('extrai só o texto legível da página', () {
      final texto = extrairTextoHtml(_paginaSolar);
      expect(texto, contains('A energia solar no Brasil cresceu'));
      expect(texto, contains('capacidade instalada aumentou'));
      expect(texto, isNot(contains('alert')));
      expect(texto, isNot(contains('Menu inicial')));
      expect(texto, isNot(contains('direitos reservados')));
      expect(texto, isNot(contains('<p>')));
    });

    test('trechos relevantes priorizam o parágrafo ligado à consulta', () {
      final texto = extrairTextoHtml(_paginaSolar);
      final trecho =
          trechosRelevantes(texto, 'capacidade instalada energia solar', limite: 500);
      expect(trecho, contains('capacidade instalada aumentou'));
      expect(trecho, contains('geração fotovoltaica'));
      expect(trecho.length, lessThanOrEqualTo(500));
    });

    test('decodifica acentos e símbolos HTML', () {
      expect(decodificarEntidadesHtml('a&ccedil;&atilde;o &amp; &#231;'),
          'ação & ç');
    });
  });

  group('serviço de pesquisa', () {
    test('busca, lê as páginas e responde citando as fontes', () async {
      final capturadas = <List<Map<String, String>>>[];
      final servico = PesquisaWebService(
        client: _clienteFalso(),
        responder: (mensagens) async {
          capturadas.add(mensagens);
          return 'A energia solar cresceu no Brasil [1]. '
              'Painéis convertem luz em eletricidade [2].';
        },
      );
      final resultado = await servico.responder(
          'pesquise sobre energia solar no Brasil e mostre as fontes');

      expect(resultado.usouIa, isTrue);
      expect(resultado.consulta, 'energia solar no Brasil');
      expect(resultado.fontes, hasLength(2));
      expect(resultado.fontes.first.url, 'https://exemplo.com/solar');
      expect(resultado.texto, contains('[1]'));
      expect(resultado.textoComFontes, contains('Fontes:'));
      expect(resultado.textoComFontes, contains('https://exemplo.com/solar'));
      expect(capturadas, hasLength(1));
      final prompt = capturadas.single.last['content']!;
      expect(prompt, contains('geração fotovoltaica'));
      expect(prompt, contains('https://exemplo.com/solar'));
      expect(prompt, contains('[1]'));
      expect(prompt, contains('[2]'));
    });

    test('sem provedor, mostra trechos lidos e mantém as fontes', () async {
      final servico = PesquisaWebService(
        client: _clienteFalso(),
        responder: (_) async => throw Exception('sem provedor'),
      );
      final resultado =
          await servico.responder('pesquise sobre energia solar no Brasil');
      expect(resultado.usouIa, isFalse);
      expect(resultado.fontes, hasLength(2));
      expect(resultado.aviso, contains('trechos que li'));
      expect(resultado.texto, contains('trechos que li'));
      expect(resultado.texto, contains('[1]'));
      expect(resultado.texto, contains('geração fotovoltaica'));
    });

    test('falha ao abrir páginas mostra os resultados da busca', () async {
      final servico = PesquisaWebService(
        client: _clienteFalso(paginasOk: false),
        responder: (_) async => 'não deveria ser chamado',
      );
      final resultado =
          await servico.responder('pesquise sobre energia solar no Brasil');
      expect(resultado.usouIa, isFalse);
      expect(resultado.texto, contains('Não consegui abrir o conteúdo'));
      expect(resultado.fontes, hasLength(2));
      expect(resultado.fontes.first.url, 'https://exemplo.com/solar');
    });

    test('quando o Bing falha, usa a Wikipédia como reserva', () async {
      const wiki = '{"query":{"pages":[{"title":"Energia solar",'
          '"extract":"A energia solar vem da luz do Sol e é usada para gerar eletricidade."}]}}';
      final servico = PesquisaWebService(
        client: _clienteFalso(statusBing: 503, corpoWiki: wiki),
        responder: (_) async => 'Resposta baseada na Wikipédia [1].',
      );
      final resultado =
          await servico.responder('pesquise sobre energia solar');
      expect(resultado.usouIa, isTrue);
      expect(resultado.fontes.single.url,
          'https://pt.wikipedia.org/wiki/Energia_solar');
      expect(resultado.texto, contains('Wikipédia'));
    });

    test('sem resultados, explica em vez de inventar', () async {
      final servico = PesquisaWebService(
        client: _clienteFalso(corpoBing: '<rss><channel></channel></rss>'),
        responder: (_) async => 'não deveria ser chamado',
      );
      await expectLater(
        servico.responder('pesquise sobre termo que não existe xyz'),
        throwsA(isA<PesquisaWebException>().having(
            (e) => e.message, 'mensagem', contains('não encontrou resultados'))),
      );
    });
  });

  group('conversa com fontes', () {
    test('mensagem guarda e devolve as fontes web', () {
      const original = MensagemConversa(
        autor: 'assistant',
        texto: 'Resposta [1].',
        fontesWeb: [
          FonteWeb(titulo: 'Exemplo', url: 'https://exemplo.com/solar')
        ],
      );
      final voltou = MensagemConversa.deJson(original.paraJson());
      expect(voltou?.texto, 'Resposta [1].');
      expect(voltou?.fontesWeb.single.url, 'https://exemplo.com/solar');
      expect(voltou?.fontesWeb.single.titulo, 'Exemplo');
      // Fonte com esquema perigoso é descartada ao ler o histórico.
      final ruim = MensagemConversa.deJson({
        'autor': 'assistant',
        'texto': 'Oi',
        'fontesWeb': [
          {'titulo': 'Ruim', 'url': 'javascript:alert(1)'}
        ],
      });
      expect(ruim?.fontesWeb, isEmpty);
    });

    testWidgets('pesquisa na conversa mostra resposta e links clicáveis',
        (tester) async {
      await _abrirConversa(
          tester, 'pesquise sobre energia solar no Brasil e mostre as fontes');

      expect(find.text('Fontes usadas:'), findsOneWidget);
      expect(
          find.byKey(const ValueKey(
              'fonte-web-https://exemplo.com/solar')),
          findsOneWidget);
      expect(
          find.byKey(const ValueKey(
              'fonte-web-https://exemplo.org/fotovoltaica')),
          findsOneWidget);
      expect(find.textContaining('Fontes:' ), findsNothing);
      expect(find.textContaining('A energia solar no Brasil cresceu'),
          findsOneWidget);
      expect(find.textContaining('[1]'), findsWidgets);
    });
  });
}
