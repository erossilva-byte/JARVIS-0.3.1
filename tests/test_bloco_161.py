"""Bloco 161 — Fase 2: documentos locais na conversa e preservados no backup.

O que este teste prende:

1. o núcleo de documentos aceita PDF, DOCX, XLSX, CSV e TXT, com limites de
   tamanho e de caracteres, trechos citáveis e planilha sem inventar linhas;
2. o extrator local lê os formatos no aparelho, recusa PDF com senha e avisa
   quando não há texto legível;
3. o cache local tem botão de apagar, limite de documentos e chave própria;
4. a conversa reconhece o pedido, responde com trechos citados e mostra a
   citação clicável que abre o documento;
5. o Android tem seletor de documentos e recebe arquivo por compartilhamento;
6. o backup ganha a seção própria de documentos, com contagem, resumo e
   restauração, sem entrar na lista fechada de preferências;
7. há testes Flutter, teste Dart puro e o contrato roda no `test:all`.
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


# 1. Núcleo de documentos: formatos, limites, trechos, citações e planilha.
nucleo = ler(LIB / "core" / "documentos.dart")
for termo in (
    "formatosDocumento",
    "'pdf': 'PDF'",
    "'docx': 'DOCX'",
    "'xlsx': 'XLSX'",
    "'csv': 'CSV'",
    "'txt': 'TXT'",
    "limiteBytesDocumento = 5 * 1024 * 1024",
    "limiteCaracteresDocumento = 120000",
    "limiteDocumentos = 10",
    "limiteCaracteresCache = 500000",
    "class TrechoDocumento",
    "class DocumentoLocal",
    "class CitacaoDocumento",
    "PedidoDocumento? pedidoDeDocumento",
    "List<DocumentoLocal> selecionarDocumentos",
    "ContextoDocumentos montarContextoDocumentos",
    "List<Map<String, String>> montarMensagensDeDocumentos",
    "String? resumirPlanilha",
    "String? calcularTotalDeColuna",
    "String respostaLocalDeDocumentos",
    "String textoComCitacoes",
    "SOMENTE os trechos",
    "não invente linhas",
    "tipo == TipoPedidoDocumento.comparar",
):
    exigir(termo in nucleo, f"núcleo de documentos sem {termo!r}")
for proibido in ("package:flutter", "package:http", "dart:io"):
    exigir(proibido not in nucleo,
           f"núcleo de documentos deveria ser Dart puro, mas importa {proibido!r}")

# 2. Extrator local: PDF, DOCX, XLSX, CSV, TXT, senha e PDF sem texto.
extrator = ler(LIB / "services" / "documentos_extrator.dart")
for termo in (
    "ZLibDecoder",
    "%PDF-",
    "/Encrypt",
    "protegido por senha",
    "word/document.xml",
    "xl/sharedStrings.xml",
    "xl/worksheets/sheet",
    "Não consegui extrair texto deste PDF",
    "Formato não suportado",
    "ResultadoLeituraDocumento lerDocumento",
    "class DocumentoErro",
    "aba $nomeAba",
    "p. ${trechos.length + 1}",
):
    exigir(termo in extrator, f"extrator local sem {termo!r}")

# 3. Cache local: chave própria, limites e botão de apagar.
store = ler(LIB / "services" / "documentos_store.dart")
for termo in (
    "class DocumentosStore",
    "jarvis.documentos.v1",
    "Future<ResultadoLeituraDocumento> importar",
    "Future<void> apagar(",
    "Future<void> apagarTudo",
    "limiteDocumentos",
    "limiteCaracteresCache",
):
    exigir(termo in store, f"cache de documentos sem {termo!r}")

android_dart = ler(LIB / "services" / "documentos_android.dart")
for termo in (
    "com.jarvis.nova/documentos",
    "escolherDocumento",
    "MissingPluginException",
    "só existe no app Android",
    "class ArquivoEscolhido",
):
    exigir(termo in android_dart, f"canal Android de documentos sem {termo!r}")

# 4. Tela de documentos: importar, ver trechos, resumo de planilha, apagar.
pagina = ler(LIB / "services" / "documentos_page.dart")
for termo in (
    "Documentos locais",
    "Importar documento",
    "Apagar documento?",
    "Apagar todos os documentos?",
    "Nenhum documento ainda",
    "Limite de 5 MB",
    "PDF com senha é recusado",
    "resumirPlanilha",
    "documentos-erro",
    "inicialId",
    "arquivoInicial",
    "documentos-explicacao",
):
    exigir(termo in pagina, f"tela de documentos sem {termo!r}")

# 5. Conversa: citações no modelo, pedido reconhecido e citação clicável.
conversa = ler(LIB / "core" / "conversa.dart")
exigir("citacoesDocumentos" in conversa,
       "MensagemConversa não guarda as citações de documentos")
exigir(conversa.count("'citacoesDocumentos'") >= 2,
       "citações de documentos não vão e voltam pelo JSON da conversa")

voz = ler(LIB / "services" / "voice_conversation_page.dart")
for termo in (
    "pedidoDeDocumento",
    "_tratarPedidoDeDocumento",
    "_responderDocumentos",
    "montarMensagensDeDocumentos",
    "respostaLocalDeDocumentos",
    "citacoesDocumentos: contexto.citacoes",
    "_abrirCitacaoDocumento",
    "DocumentosPage(",
    "Documentos usados:",
    "citacao-documento-",
    "textoComCitacoes",
):
    exigir(termo in voz, f"conversa sem {termo!r}")

# 6. Android nativo: seletor e compartilhamento de arquivo.
nativo = ler(FLUTTER / "android" / "MainActivity.kt")
for termo in (
    'CANAL_DOCUMENTOS = "com.jarvis.nova/documentos"',
    "ACTION_OPEN_DOCUMENT",
    "requestDocumentCode",
    "limiteDocumentoBytes = 5 * 1024 * 1024",
    "escolherDocumento",
    "EXTRA_STREAM",
    '"acao" to "documento"',
    "lerDocumento(",
    "onActivityResult",
):
    exigir(termo in nativo, f"MainActivity.kt sem {termo!r}")

preparo = ler(TOOL / "prepare_android_sistema.py")
for termo in (
    "FILTRO_DOCUMENTOS",
    "application/pdf",
    "wordprocessingml.document",
    "spreadsheetml.sheet",
    "text/csv",
    "com.jarvis.nova/documentos",
):
    exigir(termo in preparo, f"preparo do Android sem {termo!r}")

sistema = ler(LIB / "services" / "sistema_android.dart")
exigir("documentoCompartilhado" in sistema and "final List<int>? bytes" in sistema,
       "IntencaoSistema não carrega documento compartilhado")
casa = ler(LIB / "home_screen.dart")
exigir("documentoCompartilhado" in casa and "DocumentosPage(" in casa,
       "home não abre a tela de documentos ao compartilhar arquivo")

# Acesso à tela sem tirar o módulo Arquivos do lugar.
arquivos = ler(LIB / "services" / "arquivos_page.dart")
exigir("DocumentosPage(" in arquivos and "abrir-documentos-locais" in arquivos,
       "Arquivos não oferece a tela de documentos locais")
for texto in ("Sem acesso a Downloads", "Execução de código não existe",
              "nada é enviado para a rede"):
    exigir(texto in arquivos, f"Arquivos perdeu o aviso {texto!r}")
paginas = ler(LIB / "pages.dart")
exigir("abrir-documentos" in paginas and "DocumentosPage()" in paginas,
       "módulo Arquivos não lista a tela de documentos")

# 7. Backup: seção própria, contagem, resumo, restauração e compatibilidade.
backup = ler(LIB / "core" / "backup.dart")
exigir("const secaoDocumentos = 'documentos'" in backup,
       "seção de documentos ausente no núcleo do backup")
exigir("secaoDocumentos," in backup.split("secoesDoBackup = <String>[")[1]
       .split("];")[0], "documentos fora de secoesDoBackup")
exigir("secaoDocumentos: tamanho(secoes[secaoDocumentos])" in backup,
       "contagem de documentos ausente no backup")
exigir("somar(conferencia.contagens[secaoDocumentos]" in backup,
       "resumo do backup não fala dos documentos")
exigir("'jarvis.documentos" not in backup,
       "documentos entraram na lista de preferências do backup")

servico = ler(LIB / "services" / "backup_service.dart")
for termo in (
    "Object? lerDocumentos()",
    "secaoDocumentos: lerDocumentos()",
    "secaoDocumentos =>",
    "Future<int> _restaurarDocumentos",
    "DocumentosStore.chave",
    "jsonDeDocumentos(documentos)",
    "documento(s) restaurado(s)",
):
    exigir(termo in servico, f"serviço de backup sem {termo!r}")

tela_backup = ler(LIB / "services" / "backup_page.dart")
exigir("documentos locais" in tela_backup.lower(),
       "tela de backup não diz que os documentos entram no arquivo")
exigir("Ficam de fora as conversas" in tela_backup,
       "tela de backup perdeu o aviso do que fica de fora")

# 8. Testes e suíte.
for nome in ("documentos_test.dart", "documentos_page_test.dart",
             "documentos_conversa_test.dart"):
    exigir((TESTES / nome).is_file(), f"falta o teste Flutter {nome}")
exigir((TOOL / "documentos_test.dart").is_file(),
       "falta o teste Dart puro de documentos")

teste_backup = ler(TESTES / "backup_service_test.dart")
exigir("secaoDocumentos" in teste_backup and "DocumentosStore.chave" in teste_backup,
       "teste do serviço de backup não prova ida e volta dos documentos")
teste_nucleo_backup = ler(TESTES / "backup_test.dart")
exigir("secaoDocumentos" in teste_nucleo_backup,
       "teste do núcleo do backup não confere a seção de documentos")
teste_tela_backup = ler(TESTES / "backup_page_test.dart")
exigir("secaoDocumentos: lerDocumentos()" in teste_tela_backup,
       "serviço falso da tela de backup não exporta documentos")

dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/documentos_test.dart" in dart_core,
       "test_dart_core.py não roda o teste puro de documentos")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir("tests/test_bloco_161.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_161.py no test:all")

print("ok — bloco 161: documentos locais na conversa e no backup")
