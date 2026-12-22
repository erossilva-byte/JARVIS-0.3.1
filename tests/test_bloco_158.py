#!/usr/bin/env python3
"""Bloco 158 — pesquisa real na internet com leitura das páginas e fontes.

Confere o contrato do pedido:
1. Existe um núcleo Dart puro que entende o pedido explícito de pesquisa, lê o
   RSS público do Bing e a Wikipédia, extrai o texto legível das páginas e
   monta o prompt e a lista de fontes sem depender de Flutter nem de chave.
2. Existe um serviço que busca, lê as páginas em paralelo, responde com o
   provedor configurado citando [n] e, sem provedor, mostra trechos lidos e as
   fontes, sem inventar resumo.
3. A conversa guarda as fontes web na mensagem, mostra links clicáveis que
   abrem no navegador do aparelho e inclui as fontes ao copiar ou compartilhar.
4. O agente de trabalho e a voz também encaminham pedidos explícitos de
   pesquisa, e o teste Dart cobre intenção, extração, serviço, fallback e a
   conversa com fontes clicáveis.
"""
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def ler(caminho):
    return (RAIZ / caminho).read_text(encoding="utf-8")


def exigir(condicao, mensagem):
    if not condicao:
        raise SystemExit("FALHA bloco 158: " + mensagem)


# 1. Núcleo puro de pesquisa.
core = ler("flutter_app/lib/core/pesquisa_web.dart")
exigir("import 'package:flutter" not in core,
       "o núcleo da pesquisa precisa continuar sem Flutter")
exigir("import 'package:http" not in core,
       "o núcleo da pesquisa não deve fazer rede direto")
for termo in (
    "class PedidoPesquisa",
    "PedidoPesquisa? pedidoDePesquisa(",
    "class ResultadoBuscaWeb",
    "class PaginaLida",
    "class FonteWeb",
    "String urlDeBuscaWebBing(",
    "String urlDeBuscaWikipedia(",
    "List<ResultadoBuscaWeb> lerResultadosBingRss(",
    "List<ResultadoBuscaWeb> lerResultadosWikipedia(",
    "String decodificarEntidadesHtml(",
    "String extrairTextoHtml(",
    "String trechosRelevantes(",
    "List<Map<String, String>> montarMensagensDePesquisa(",
    "String respostaLocalDePesquisa(",
    "String textoComFontes(",
):
    exigir(termo in core, f"pesquisa_web.dart sem {termo!r}")
exigir("bing.com/search?format=rss" in core,
       "a busca principal precisa usar o RSS público do Bing")
exigir("pt.wikipedia.org/w/api.php" in core,
       "a reserva sem chave precisa usar a API pública da Wikipédia")
exigir("pedidoDePesquisa(texto)" in core or "pedidoDePesquisa(" in core,
       "falta o reconhecimento do pedido explícito de pesquisa")

# 2. Serviço: busca, lê páginas, responde com citações e fallback honesto.
servico = ler("flutter_app/lib/services/pesquisa_web_service.dart")
for termo in (
    "class PesquisaWebException",
    "class ResultadoPesquisaWeb",
    "class PesquisaWebService",
    "Future<ResultadoPesquisaWeb> responder(String texto)",
    "urlDeBuscaWebBing(",
    "urlDeBuscaWikipedia(",
    "lerResultadosBingRss(",
    "lerResultadosWikipedia(",
    "extrairTextoHtml(",
    "montarMensagensDePesquisa(",
    "respostaLocalDePesquisa(",
    "textoComFontes(",
    "completeWithFallback(",
    "Future.wait(",
):
    exigir(termo in servico, f"pesquisa_web_service.dart sem {termo!r}")
exigir("não encontrou resultados" in servico,
       "sem resultados, o serviço precisa dizer isso em vez de inventar")
exigir("trechos que li" in servico,
       "sem provedor, o serviço precisa mostrar os trechos lidos com honestidade")

# 3. Conversa: fontes web persistidas, clicáveis e copiadas/compartilhadas.
conversa = ler("flutter_app/lib/core/conversa.dart")
for termo in (
    "import 'pesquisa_web.dart';",
    "this.fontesWeb = const []",
    "final List<FonteWeb> fontesWeb;",
    "'fontesWeb': fontesWeb.map((f) => f.paraJson()).toList()",
    "FonteWeb.deJson",
):
    exigir(termo in conversa, f"conversa.dart sem {termo!r}")
pagina = ler("flutter_app/lib/services/voice_conversation_page.dart")
for termo in (
    "import '../core/pesquisa_web.dart';",
    "import 'pesquisa_web_service.dart';",
    "final PesquisaWebService? pesquisa;",
    "PesquisaWebService _pesquisa",
    "if (pedidoDePesquisa(texto) != null)",
    "Future<void> _responderPesquisa(String texto) async",
    "fontesWeb: resultado.fontes",
    "Future<void> _abrirFonteWeb(FonteWeb fonte) async",
    "SistemaAndroid.abrirUrl(fonte.url)",
    "Fontes usadas:",
    "ValueKey('fonte-web-${mensagem.fontesWeb[i].url}')",
    "String _textoCompletoDaMensagem(MensagemConversa mensagem)",
    "textoComFontes(mensagem.texto, mensagem.fontesWeb)",
    "_copiar(_textoCompletoDaMensagem(mensagem))",
    "_textoCompletoDaMensagem(m)",
):
    exigir(termo in pagina, f"voice_conversation_page.dart sem {termo!r}")
pos_pesquisa = pagina.find("if (pedidoDePesquisa(texto) != null)")
pos_palco = pagina.find("final palco = pedidoPalco(texto);")
exigir(0 <= pos_pesquisa < pos_palco,
       "a pesquisa explícita precisa vir antes do palco na conversa")

# 4. Agente de trabalho e voz encaminham pesquisa explícita.
agente = ler("flutter_app/lib/core/agente_trabalho.dart")
for termo in (
    "import 'pesquisa_web.dart';",
    "pesquisarWeb,",
    "pedidoDePesquisa(original)",
    "TipoPedidoTrabalho.pesquisarWeb",
    "if (pedidoDePesquisa(texto) != null) return true;",
):
    exigir(termo in agente, f"agente_trabalho.dart sem {termo!r}")
agente_servico = ler("flutter_app/lib/services/agente_trabalho_service.dart")
for termo in (
    "import 'pesquisa_web_service.dart';",
    "PesquisaWebService? pesquisa,",
    "final PesquisaWebService _pesquisa;",
    "case TipoPedidoTrabalho.pesquisarWeb:",
    "_pesquisa.responder(texto)",
    "textoComFontes(resultado.texto, resultado.fontes)",
):
    exigir(termo in agente_servico,
           f"agente_trabalho_service.dart sem {termo!r}")
voz = ler("flutter_app/lib/services/tarefas_da_voz.dart")
exigir("ehPedidoDeAgenteDeTrabalho(texto)" in voz and
       "agente.executarPedido(texto)" in voz,
       "TarefasDaVoz precisa continuar encaminhando pedidos explícitos ao agente")

# 5. Teste Dart cobre intenção, leitura, serviço, fallback e widget.
teste = ler("flutter_app/test/pesquisa_web_test.dart")
for termo in (
    "pedido de pesquisa",
    "não sequestra palco, tarefa, e-mail nem conversa comum",
    "extrai só o texto legível da página",
    "trechos relevantes priorizam",
    "busca, lê as páginas e responde citando as fontes",
    "sem provedor, mostra trechos lidos e mantém as fontes",
    "falha ao abrir páginas mostra os resultados da busca",
    "quando o Bing falha, usa a Wikipédia como reserva",
    "sem resultados, explica em vez de inventar",
    "mensagem guarda e devolve as fontes web",
    "pesquisa na conversa mostra resposta e links clicáveis",
):
    exigir(termo in teste, f"pesquisa_web_test.dart sem {termo!r}")
teste_agente = ler("flutter_app/test/agente_trabalho_test.dart")
exigir("pesquisa explícita vira pesquisarWeb" in teste_agente and
       "pesquisa na internet devolve resposta com links das fontes" in teste_agente,
       "teste do agente precisa cobrir a pesquisa web com fontes")

print("OK bloco 158: pesquisa real na internet com leitura de páginas e fontes")
