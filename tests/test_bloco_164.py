"""Bloco 164 — Fase 3: anexar documento da Fase 2 a um rascunho de e-mail.

O que este teste prende:

1. o núcleo `anexo_email.dart` é Dart puro, entende “anexe o contrato.pdf”
   (inclusive depois do rascunho pronto), separa a cláusula de anexo do corpo
   do e-mail, escolhe o documento pelo nome e nunca chuta entre parecidos;
2. o modelo de rascunho aceita um anexo opcional e o descreve antes do “sim”,
   mantendo o rascunho sem anexo igual ao de antes;
3. o MIME do rascunho do Gmail vira `multipart/mixed` com o arquivo em base64
   e nome seguro; o serviço continua sem nenhum caminho de envio;
4. o documento importado na Fase 2 guarda uma cópia local do arquivo original
   (até 3 MB para anexo); documento antigo sem cópia continua legível, avisa e
   não vira anexo;
5. sem conta, o “sim” grava o anexo temporário e abre o app de e-mail pelo
   Android com `ACTION_SEND` + `EXTRA_STREAM` + FileProvider (só a pasta
   `cache/anexos` do app); com conta, o “sim” cria o rascunho no Gmail com o
   anexo — e nunca envia;
6. anexar depois do rascunho pronto só atualiza a pendência e mantém a
   aprovação: nada sai sem “sim”; há teste Dart puro, testes Flutter e o
   contrato roda no `test:all`.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
TESTES = FLUTTER / "test"
TOOL = FLUTTER / "tool"
ANDROID = FLUTTER / "android"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Núcleo puro: Dart puro, parser de anexo e escolha sem chute. -------------
nucleo = ler(LIB / "core" / "anexo_email.dart")
for proibido in ("package:flutter", "dart:io", "package:http", "dart:html"):
    exigir(proibido not in nucleo, f"anexo_email.dart não é puro: {proibido}")
for termo in (
    "class AnexoPedido",
    "class PedidoEmailComAnexo",
    "AnexoPedido? pedidoDeAnexo(",
    "PedidoEmailComAnexo interpretarPedidoEmailComAnexo(",
    "String mimeDoDocumento(",
    "String nomeSeguroDeArquivo(",
    "ambiguo",
    "faltouDocumento",
    "textoParaEmail",
):
    exigir(termo in nucleo, f"anexo_email.dart sem {termo!r}")
exigir("dizendo que" in nucleo or "Depois de “dizendo que…”" in nucleo,
       "anexo_email.dart sem a guarda para texto do e-mail")
exigir("ambiguo" in nucleo and "candidatos" in nucleo,
       "núcleo de anexo não lista candidatos em ambiguidade")

agenda = ler(LIB / "core" / "agenda.dart")
for termo in (
    "const limiteAnexoEmailBytes = 3 * 1024 * 1024;",
    "class AnexoRascunho",
    "final AnexoRascunho? anexo;",
    "bool get temAnexo",
    "RascunhoEmail copiarCom(",
    "RascunhoEmail semAnexo()",
    "Anexo: ${anexo.nome}",
):
    exigir(termo in agenda, f"agenda.dart sem {termo!r}")

# 2. MIME do Gmail: multipart/mixed com base64 e nome seguro, sem envio. ------
google = ler(LIB / "core" / "conta_google.dart")
for termo in (
    "String mimeDeRascunho(RascunhoEmail rascunho, {List<int>? anexoBytes})",
    "Content-Type: multipart/mixed; boundary=",
    "Content-Transfer-Encoding: base64",
    "Content-Disposition: attachment; filename=",
    "filename*=UTF-8''",
    "_base64EmLinhas(bytes)",
    "Map<String, Object?> corpoDeRascunhoGmail(",
    "anexoBytes: anexoBytes",
):
    exigir(termo in google, f"conta_google.dart sem {termo!r}")
for proibido in ("messages/send", "drafts/send", "gmail.send"):
    exigir(proibido not in google, f"conta_google.dart tem envio proibido: {proibido}")

servico_google = ler(LIB / "services" / "google_service.dart")
exigir("Future<String> criarRascunho(RascunhoEmail rascunho," in servico_google
       and "{List<int>? anexoBytes})" in servico_google,
       "google_service.dart sem criarRascunho com anexoBytes")
exigir("corpoDeRascunhoGmail(rascunho, anexoBytes: anexoBytes)" in servico_google,
       "serviço não passa os bytes do anexo ao MIME")
for proibido in ("messages/send", "drafts/send", "gmail.send", "client_secret"):
    exigir(proibido not in servico_google,
           f"google_service.dart tem envio/segredo proibido: {proibido}")
exigir("'$urlApiGmail/users/me/drafts'" in servico_google,
       "rascunho do Gmail mudou de endereço")

# 3. Cache local: cópia do arquivo original, fora do backup. -----------------
store = ler(LIB / "services" / "documentos_store.dart")
for termo in (
    "abstract interface class ArquivoDocumentoStore",
    "class ArquivoDocumentoDispositivo implements ArquivoDocumentoStore",
    "documentos_originais",
    "Future<List<int>?> lerBytesAnexo(String id)",
    "_arquivos.guardar(resultado.documento!.id, bytes)",
    "_arquivos.apagar(id)",
    "_arquivos.apagarTudo()",
    "getApplicationSupportDirectory()",
):
    exigir(termo in store, f"documentos_store.dart sem {termo!r}")
exigir("catch (_)" in store, "falha do arquivo original precisa ser tolerada")
exigir("ArquivoDocumentoStore? arquivos" in store,
       "DocumentosStore precisa aceitar arquivos injetados para teste")

anexo_arquivo = ler(LIB / "services" / "anexo_arquivo.dart")
for termo in (
    "abstract interface class AnexoArquivo",
    "class AnexoArquivoDispositivo implements AnexoArquivo",
    "getTemporaryDirectory()",
    "anexos",
    "nomeSeguroDeArquivo(nome)",
    "limiteAnexoEmailBytes",
    "writeAsBytes(bytes, flush: true)",
):
    exigir(termo in anexo_arquivo, f"anexo_arquivo.dart sem {termo!r}")
for proibido in ("loadUrl(", "WebView", "dart:html"):
    exigir(proibido not in anexo_arquivo, f"anexo_arquivo.dart proibido: {proibido}")

for caminho_backup in (LIB / "core" / "backup.dart",
                       LIB / "services" / "backup_service.dart"):
    texto_backup = ler(caminho_backup)
    for proibido in ("documentos_originais", "lerBytesAnexo", "AnexoRascunho",
                     "jarvis.google"):
        exigir(proibido not in texto_backup,
               f"{caminho_backup.name} não pode levar anexo nem token: {proibido}")

# 4. Ponte Dart → Android para o app de e-mail com anexo. ---------------------
aparelho = ler(LIB / "services" / "aparelho_service.dart")
exigir("Future<ResultadoAparelho> comporEmail(" in aparelho,
       "AparelhoService sem comporEmail")
for termo in (
    "String? anexoCaminho",
    "String? anexoMime",
    "'anexoCaminho': caminho",
    "'anexoMime': (anexoMime ?? '').trim()",
    "if (caminho.isNotEmpty)",
):
    exigir(termo in aparelho, f"aparelho_service.dart sem {termo!r}")

kotlin = ler(ANDROID / "JarvisAparelho.kt")
for termo in (
    'call.argument<String>("anexoCaminho").orEmpty()',
    'call.argument<String>("anexoMime").orEmpty()',
    "anexoCaminho: String",
    "anexoMime: String",
    "Intent.ACTION_SENDTO",
    'Uri.parse("mailto:")',
    "Intent.ACTION_SEND).apply",
    "Intent.EXTRA_STREAM",
    "Intent.FLAG_GRANT_READ_URI_PERMISSION",
    "Intent.createChooser",
    "ClipData.newUri",
    "getUriForFile",
    'java.io.File(activity.cacheDir, "anexos")',
    "parentFile?.canonicalPath != pasta.path",
    "5L * 1024 * 1024",
    "E-mail com anexo preparado no app de e-mail",
    "Confira e toque em Enviar",
    "O JARVIS não envia sozinho",
):
    exigir(termo in kotlin, f"JarvisAparelho.kt sem {termo!r}")
bloco = kotlin[kotlin.index("private fun comporEmail("):]
exigir("ACTION_SENDTO" in bloco and "ACTION_SEND" in bloco,
       "comporEmail precisa manter o caminho sem anexo e o caminho com anexo")
exigir("sendBroadcast" not in bloco and ".send(" not in bloco.lower(),
       "comporEmail não pode enviar nada sozinho")

arquivos_xml = ler(ANDROID / "sistema" / "res" / "xml" / "jarvis_arquivos.xml")
exigir('<cache-path name="anexos" path="anexos/"' in arquivos_xml,
       "FileProvider sem a pasta cache/anexos do anexo de e-mail")
exigir("<files-path" in arquivos_xml and "external-files-path" in arquivos_xml,
       "FileProvider perdeu os caminhos do atualizador/contatos")

# 5. Conversa: aprovação mantida, caminho com e sem conta. -------------------
conversa = ler(LIB / "services" / "voice_conversation_page.dart")
for termo in (
    "import '../core/anexo_email.dart';",
    "import 'anexo_arquivo.dart';",
    "this.comporEmailComAnexo",
    "this.anexos",
    "final AnexoArquivo? anexos;",
    "RascunhoEmail? _rascunhoPendente;",
    "AnexoRascunho? _emailPendenteAnexo;",
    "interpretarPedidoEmailComAnexo(texto, listaDocs)",
    "pedidoDeAnexo(texto, lista)",
    "_anexarAoRascunhoPendente",
    "Future<ResultadoAparelho> _abrirEmailComAnexo(",
    "await google.criarRascunho(pronto, anexoBytes: bytesAnexo)",
    "await _anexos.preparar(nome: anexo.nome, bytes: bytes)",
    "anexoCaminho: caminho",
    "anexoNome: anexo.nome",
    "anexoMime: anexo.mime",
    "pronto.semAnexo()",
    "Anexo adicionado",
    "Anexo trocado",
    "guardado neste aparelho",
    "Para anexar um documento, primeiro prepare o e-mail",
    "O e-mail continua preparado, sem anexo.",
    "Confirma? Responda sim ou não.",
    "O JARVIS não envia sozinho",
    "app de e-mail abre com o",
    "não enviou nada",
    "situacaoExecutada",
    "situacaoPreparada",
    "situacaoCancelada",
):
    exigir(termo in conversa, f"voice_conversation_page.dart sem {termo!r}")

inicio = conversa.index("Future<void> _anexarAoRascunhoPendente(")
fim = conversa.index("  void _definirPendenciaEmail(", inicio)
corpo_anexar = conversa[inicio:fim]
for proibido in ("_comporEmail(", "_abrirEmailComAnexo(", "criarRascunho(",
                 "_anexos.preparar("):
    exigir(proibido not in corpo_anexar,
           f"anexar depois do rascunho não pode executar nada: {proibido}")
exigir("_prepararPendenciaEmail(" in corpo_anexar,
       "anexar depois do rascunho precisa só preparar de novo a pendência")

inicio = conversa.index("Future<void> _prepararPendenciaEmail(")
fim = conversa.index("Future<bool> _tratarPedidoDeEmail(", inicio)
corpo_preparar = conversa[inicio:fim]
exigir("executar: () async" in corpo_preparar,
       "e-mail precisa de pendência que só executa depois do “sim”")
exigir("Confirma? " in corpo_preparar and "Responda sim ou não." in corpo_preparar,
       "preparação do e-mail sem pergunta de confirmação")

# 6. Testes: puro, Flutter e esteira. ----------------------------------------
puro = ler(TOOL / "anexo_email_test.dart")
for termo in (
    "pedidoDeAnexo(",
    "interpretarPedidoEmailComAnexo(",
    "mimeDeRascunho(comAnexo, anexoBytes: bytes)",
    "multipart/mixed",
    "Anexo: proposta.pdf (2,0 kB)",
    "ambiguo",
    "anexo sem bytes devia recusar",
    "anexo acima do limite devia recusar",
    "Content-Disposition: attachment",
):
    exigir(termo in puro, f"tool/anexo_email_test.dart sem {termo!r}")

teste_conversa = ler(TESTES / "agenda_conversa_test.dart")
for termo in (
    "sem conta: anexo só abre o app de e-mail com o arquivo depois do “sim”",
    "anexo depois do rascunho pronto mantém a aprovação e só sai no “sim”",
    "com conta conectada, anexo vai no rascunho do Gmail só depois do “sim”",
    "documento sem arquivo original prepara o e-mail sem anexo e avisa",
    "anexo sem e-mail preparado explica o passo e não abre nada",
    "anexo com nome errado ou ambíguo não escolhe no chute",
    "Future<String> criarRascunho(RascunhoEmail rascunho,",
    "final anexosCriados = <List<int>?>[];",
    "comporEmailComAnexo:",
    "chamadasAnexo, isEmpty",
    "expect(chamadas, isEmpty);",
    "expect(google.criados, isEmpty);",
):
    exigir(termo in teste_conversa, f"agenda_conversa_test.dart sem {termo!r}")

teste_google = ler(TESTES / "google_service_test.dart")
for termo in (
    "cria rascunho no Gmail com documento anexado, sem chamar o envio",
    "google.criarRascunho(rascunho, anexoBytes: bytes)",
    "criarRascunho(rascunho),",
    "o JARVIS nunca pode chamar o envio do Gmail",
):
    exigir(termo in teste_google, f"google_service_test.dart sem {termo!r}")

teste_docs = ler(TESTES / "documentos_test.dart")
for termo in (
    "guarda o arquivo original para anexar e apaga junto com o texto",
    "documento sem arquivo original continua legível e não tem anexo",
    "falha ao guardar o original não impede ler o documento",
    "lerBytesAnexo(",
):
    exigir(termo in teste_docs, f"documentos_test.dart sem {termo!r}")

dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/anexo_email_test.dart" in dart_core,
       "test_dart_core.py não roda o teste puro do anexo de e-mail")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir("tests/test_bloco_164.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_164.py no test:all")

print("ok — bloco 164: documento da Fase 2 anexado ao rascunho de e-mail "
      "(aprovação mantida e alternativa sem conta)")
