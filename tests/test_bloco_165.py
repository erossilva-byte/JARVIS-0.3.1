"""Bloco 165 — Fase 3: sugestão de respostas para e-mails importantes.

O que este teste prende:

1. o núcleo `sugestao_resposta.dart` é Dart puro, reconhece “responda ao João
   com a sugestão”, acha o e-mail de hoje da pessoa sem chutar, monta uma
   sugestão local simples e honesta (sem inventar datas/valores/promessas) e
   as mensagens para o provedor de IA com a mesma guarda;
2. o resumo de e-mails mostra a sugestão logo abaixo de cada e-mail que pede
   resposta, sem mudar o formato quando não há sugestão;
3. na conversa, o resumo usa o provedor de IA no máximo em 3 e-mails e cai na
   sugestão local sem provedor ou em falha; “responda ao João com a sugestão”
   lê o Gmail, prepara o rascunho (com assunto “Re:”, sugestão e anexo
   opcional) e só cria no “sim” — nunca envia; sem conta, explica a conexão
   opcional e gratuita e mantém o texto ditado;
4. registro de ações marca a leitura antes de preparar, e a pendência segue o
   caminho já aprovado (Gmail com conta; app de e-mail sem conta para o texto
   ditado);
5. há teste Dart puro, testes Flutter e o contrato roda no `test:all`.
"""

from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
TESTES = FLUTTER / "test"
TOOL = FLUTTER / "tool"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Núcleo puro da sugestão de resposta. -------------------------------------
nucleo = ler(LIB / "core" / "sugestao_resposta.dart")
for proibido in ("package:flutter", "dart:io", "package:http", "dart:html"):
    exigir(proibido not in nucleo, f"sugestao_resposta.dart não é puro: {proibido}")
for termo in (
    "const limiteSugestoesIA = 3;",
    "const limiteCaracteresSugestao = 1200;",
    "class PedidoRespostaSugestao",
    "PedidoRespostaSugestao? pedidoDeRespostaComSugestao(String texto)",
    "EmailImportante? emailParaResponder(",
    "String sugestaoRespostaLocal(EmailImportante email)",
    "String assuntoDeResposta(String assunto)",
    "const instrucaoSugestaoResposta",
    "List<Map<String, String>> montarMensagensSugestaoResposta(",
    "String? limparSugestaoResposta(String bruto)",
    "com a sugestao",
    "usando a sugestao",
    "com a resposta sugerida",
    "SOMENTE",
    "Não invente datas, valores, promessas, senhas nem fatos.",
    "vai verificar e responder",
    "vou verificar. Respondo em breve.",
    "Re: sua mensagem",
):
    exigir(termo in nucleo, f"sugestao_resposta.dart sem {termo!r}")
exigir("dizendo que aceito a sugestão" in nucleo or "ditado" in nucleo,
       "núcleo sem a guarda para texto ditado com a palavra sugestão")

agenda = ler(LIB / "core" / "agenda.dart")
exigir("String? extrairEmail(String texto)" in agenda,
       "extrairEmail saiu de agenda.dart")

# 2. Resumo de e-mails: sugestão opcional ligada pela chave do e-mail. --------
google = ler(LIB / "core" / "conta_google.dart")
for termo in (
    "String chaveEmailImportante(EmailImportante e)",
    "Map<String, String> sugestoes = const {}",
    "sugestoes[chaveEmailImportante(e)]",
    "Resposta sugerida: $curta",
):
    exigir(termo in google, f"conta_google.dart sem {termo!r}")
exigir("pedeResposta" in google and "Pedem resposta:" in google,
       "resumo perdeu a marcação de quem pede resposta")
exigir("Resposta sugerida" in google,
       "resumo não mostra a sugestão de resposta")
for proibido in ("messages/send", "drafts/send", "gmail.send"):
    exigir(proibido not in google, f"conta_google.dart tem envio proibido: {proibido}")

servico_google = ler(LIB / "services" / "google_service.dart")
for proibido in ("messages/send", "drafts/send", "gmail.send", "client_secret"):
    exigir(proibido not in servico_google,
           f"google_service.dart tem envio/segredo proibido: {proibido}")

# 3. Conversa: resumo com sugestões e pedido de resposta com sugestão. --------
conversa = ler(LIB / "services" / "voice_conversation_page.dart")
for termo in (
    "import '../core/sugestao_resposta.dart';",
    "Future<Map<String, String>> _sugestoesDeResposta(",
    "Future<({String? texto, bool semProvedor})> _sugestaoComIA(",
    "Future<bool> _tratarSugestaoResposta(String texto)",
    "final pedido = pedidoDeRespostaComSugestao(texto);",
    "final email = emailParaResponder(emails, pedido.destinatario);",
    "final comIA = await _sugestaoComIA(email);",
    "final sugestao = comIA.texto ?? sugestaoRespostaLocal(email);",
    "montarMensagensSugestaoResposta(email)",
    "limparSugestaoResposta(retorno.texto)",
    "assuntoDeResposta(email.assunto)",
    "limiteSugestoesIA",
    "chaveEmailImportante(email)",
    "final sugestoes = await _sugestoesDeResposta(emails);",
    "resumoDeEmails(\n            emails, agora: _agora(), sugestoes: sugestoes);",
    "if (await _tratarSugestaoResposta(texto)) return;",
    "Para sugerir uma resposta, preciso ler o e-mail",
    "A conexão é opcional e gratuita em",
    "você pode ditar o texto: “responda ao João dizendo que…”",
    "Não achei um e-mail de hoje de",
    "entre os importantes.",
    "resuma os e-mails importantes de hoje",
    "E-mail de ${email.remetente} lido para sugerir resposta",
    "situacaoLida",
    "situacaoPreparada",
    "situacaoExecutada",
    "pedidoDeAnexo(texto, listaDocs)",
    "anexo: anexoPronto",
    "Nada foi enviado",
    "Nada foi salvo nem enviado",
):
    exigir(termo in conversa, f"voice_conversation_page.dart sem {termo!r}")

# O pedido de sugestão vem antes do e-mail comum, e o resumo antes dele.
pos_resumo = conversa.index("if (await _tratarGoogle(texto)) return;")
pos_sugestao = conversa.index("if (await _tratarSugestaoResposta(texto)) return;")
pos_email = conversa.index("if (await _tratarPedidoDeEmail(texto)) return;")
exigir(pos_resumo < pos_sugestao < pos_email,
       "ordem dos tratadores mudou: resumo, sugestão e e-mail comum")

inicio = conversa.index("Future<bool> _tratarSugestaoResposta(String texto)")
fim = conversa.index("/// Resumo de e-mails importantes e desconexão do Google", inicio)
corpo_sugestao = conversa[inicio:fim]
for proibido in ("criarRascunho(", "_comporEmail(", "_abrirEmailComAnexo(",
                 "_anexos.preparar(", "messages/send", "drafts/send"):
    exigir(proibido not in corpo_sugestao,
           f"pedido de sugestão não pode executar nem enviar: {proibido}")
exigir("_prepararPendenciaEmail(" in corpo_sugestao,
       "pedido de sugestão precisa só preparar a pendência para o “sim”")
exigir("await google.emailsImportantes(agora: _agora())" in corpo_sugestao,
       "pedido de sugestão precisa ler os e-mails importantes de hoje")

inicio = conversa.index("Future<Map<String, String>> _sugestoesDeResposta(")
fim = conversa.index("Future<bool> _tratarSugestaoResposta(String texto)", inicio)
corpo_resumo = conversa[inicio:fim]
exigir("emails.where((e) => e.pedeResposta)" in corpo_resumo,
       "sugestão só pode aparecer para quem pede resposta")
exigir("usouIA < limiteSugestoesIA" in corpo_resumo,
       "resumo sem limite de chamadas de IA")
exigir("sugestaoRespostaLocal(email)" in corpo_resumo,
       "resumo sem a reserva local")
exigir("iaDisponivel = false" in corpo_resumo,
       "sem provedor precisa parar de tentar IA e usar o local")

# 4. Testes puros, Flutter e esteira. ----------------------------------------
puro = ler(TOOL / "sugestao_resposta_test.dart")
for termo in (
    "limiteSugestoesIA == 3",
    "sugestaoRespostaLocal(maria)",
    "vou verificar",
    "não pode confirmar",
    "pedidoDeRespostaComSugestao(",
    "responda ao João com a sugestão",
    "responda para maria@exemplo.com com a sugestão",
    "usando a sugestão",
    "com a resposta sugerida",
    "texto ditado com a palavra sugestão",
    "emailParaResponder(",
    "pessoa desconhecida não pode ser inventada",
    "quem pede resposta deve vir primeiro",
    "assuntoDeResposta(",
    "não pode duplicar Re:",
    "montarMensagensSugestaoResposta(",
    "SOMENTE",
    "Não invente datas, valores, promessas",
    "limparSugestaoResposta(",
    "cercas de código",
    "Resposta sugerida: Olá, Maria! Vou verificar",
    "e-mail sem pedido de resposta não pode ganhar sugestão",
):
    exigir(termo in puro, f"tool/sugestao_resposta_test.dart sem {termo!r}")

teste_conversa = ler(TESTES / "agenda_conversa_test.dart")
for termo in (
    "resumo mostra sugestão local simples quando não há provedor",
    "resumo usa IA em até três e-mails e completa com sugestão local",
    "“responda ao João com a sugestão” sem conta explica a conexão",
    "com conta, “responda ao João com a sugestão” prepara rascunho só após “sim”",
    "responda com a sugestão usa o provedor de IA e só cria no “sim”",
    "responda com a sugestão aceita anexo e só cria no “sim”",
    "sugestão para remetente desconhecido mostra quem escreveu",
    "int chamadas = 0;",
    "expect(provedor.chamadas, 3,",
    "expect(provedor.chamadas, 1);",
    "expect(google.criados, isEmpty);",
    "expect(chamadas, isEmpty);",
    "expect(google.criados.single.corpo,",
    "expect(google.criados.single.assunto, 'Re: Proposta');",
    "expect(google.criados.single.anexo?.nome, 'proposta.txt');",
    "o rótulo do provedor não entra no corpo do rascunho",
):
    exigir(termo in teste_conversa, f"agenda_conversa_test.dart sem {termo!r}")

dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/sugestao_resposta_test.dart" in dart_core,
       "test_dart_core.py não roda o teste puro da sugestão de resposta")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir("tests/test_bloco_165.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_165.py no test:all")

print("ok — bloco 165: sugestão de respostas para e-mails importantes "
      "(IA opcional, reserva local, aprovação mantida e nunca envia)")
