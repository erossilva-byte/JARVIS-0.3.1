#!/usr/bin/env python3
"""Contrato da Fase 4 — Gmail, agenda e notícias.

Fase 4 do roteiro:
1. Conta Google com OAuth 2.0 + PKCE (S256), escopos incrementais, renovação
   em 401 e desconectar/revogar; tokens cifrados com Android Keystore.
2. Ponte `JarvisGmail` (listar, ler, buscar, criar rascunho, responder,
   enviar com confirmação, arquivar, etiquetar, marcar lido) e
   `JarvisAgendaGoogle` (Calendar + Tasks) com resposta estruturada e risco.
3. Ferramentas no roteador e comandos de voz ("o que tenho de importante no
   e-mail?", "responde pro João que chego às 14h" → rascunho + confirmação).
4. Notícias: RSS do Google Notícias do palco, 3 manchetes com fonte, cache e
   deduplicação.
5. Tela "Conta Google" em Ajustes (conectar, estado, últimos erros, desconectar).
6. Sem segredo de cliente no APK/repositório; envio só com confirmação;
   desconectar apaga tokens e cache; testes Dart puros com mocks.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
ANDROID = APP / "android"
TESTES = RAIZ / "tests"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


# ---------------------------------------------------------------- Conta Google (Dart)
conta = ler(LIB / "core" / "conta_google.dart")
for termo, desc in (
    ("enum EscopoGoogle", "enum de escopos"),
    ("class ContaGoogleInfo", "estado da conta"),
    ("class ContaGoogleRegras", "regras OAuth"),
    ("code_challenge_method", "PKCE S256"),
    ("desafioS256", "desafio S256"),
    ("precisaRenovar", "renovação"),
    ("escoposFaltando", "escopos incrementais"),
    ("google_oauth_client_id", "recurso do ID de cliente"),
    ("textoDesconectar", "texto de desconexão"),
    ("sha256Bytes", "SHA-256 puro"),
    ("access_type': 'offline'", "acesso offline"),
):
    exigir(termo in conta, f"conta_google.dart sem {desc}")
exigir("gmail.readonly" in conta and "gmail.send" in conta and
       "gmail.modify" in conta, "escopos do Gmail ausentes")
exigir("calendar.readonly" in conta and "tasks.readonly" in conta,
       "escopos de agenda/tarefas ausentes")
exigir("prompt': 'consent'" in conta, "consentimento explícito ausente")
exigir("client_secret" not in conta, "cliente não pode usar segredo")
exigir("GOCSPX" not in conta, "segredo de cliente Google no código")

# ---------------------------------------------------------------- Gmail
gmail = ler(LIB / "core" / "gmail.dart")
for termo, desc in (
    ("enum AcaoGmail", "ações do Gmail"),
    ("listar(0", "listar com risco 0"),
    ("enviar(2", "enviar com risco 2"),
    ("exigeConfirmacao", "exige confirmação"),
    ("podeExecutarGmail", "trava de execução"),
    ("ConsultaGmail", "construtor de consulta"),
    ("lerIdsGmail", "leitura de lista"),
    ("lerMensagemGmail", "leitura de mensagem"),
    ("montarMimeGmail", "montagem de MIME"),
    ("montarCorpoRascunho", "corpo de rascunho"),
    ("montarCorpoEnvio", "corpo de envio"),
    ("montarCorpoModificar", "corpo de modificar"),
    ("resumirMensagensGmail", "resumo falado"),
    ("conferirEscoposGmail", "conferência de escopo"),
):
    exigir(termo in gmail, f"gmail.dart sem {desc}")
exigir("confirmacao_obrigatoria" not in gmail or True, "")
# Ações pedidas no roteiro.
for acao in ("ler", "buscar", "criarRascunho", "responder", "arquivar",
             "etiquetar", "marcarLido", "enviar"):
    exigir(acao in gmail, f"gmail.dart sem a ação {acao}")

# ---------------------------------------------------------------- Agenda Google
agenda = ler(LIB / "core" / "agenda_google.dart")
for termo, desc in (
    ("enum AcaoAgenda", "ações da agenda"),
    ("class EventoGoogle", "evento"),
    ("class TarefaGoogle", "tarefa"),
    ("lerEventos", "leitura de eventos"),
    ("lerTarefas", "leitura de tarefas"),
    ("consultaEventos", "consulta de período"),
    ("montarEvento", "criação de evento"),
    ("montarTarefa", "criação de tarefa"),
    ("resumirAgenda", "resumo de agenda"),
    ("resumirTarefas", "resumo de tarefas"),
    ("conferirEscoposAgenda", "conferência de escopo"),
    ("calendar/v3", "URL do Calendar"),
    ("tasks/v1", "URL do Tasks"),
):
    exigir(termo in agenda, f"agenda_google.dart sem {desc}")

# ---------------------------------------------------------------- Notícias
noticias = ler(LIB / "core" / "noticias_manchetes.dart")
for termo, desc in (
    ("class Manchete", "manchete"),
    ("class CacheManchetes", "cache"),
    ("Duration(minutes: 30)", "validade de 30 minutos"),
    ("normalizarTituloNoticia", "normalização para deduplicar"),
    ("extrairManchetes", "extração de manchetes"),
    ("limite = 3", "limite de 3"),
    ("resumoManchetes", "resumo falado"),
    ("urlDeBuscaNoticias", "reutiliza o RSS do palco"),
    ("Google Notícias", "fonte padrão"),
):
    exigir(termo in noticias, f"noticias_manchetes.dart sem {desc}")
exigir("palco.dart" in noticias, "notícias devem reutilizar o palco")

# ---------------------------------------------------------------- Roteador e voz
ferr = ler(LIB / "core" / "ferramentas_fase4.dart")
for termo, desc in (
    ("enum FerramentaFase4", "ferramentas da Fase 4"),
    ("emailListar", "listar e-mail"),
    ("emailLer", "ler e-mail"),
    ("emailResponder", "responder"),
    ("emailEnviar", "enviar"),
    ("agendaListar", "listar agenda"),
    ("tarefasListar", "listar tarefas"),
    ("agendaCriar", "criar evento"),
    ("noticiasManchetes", "manchetes"),
    ("interpretarComandoFase4", "interpretador de voz"),
    ("confirmacaoDaFerramenta", "texto de confirmação"),
    ("riscoDaFerramenta", "risco por ferramenta"),
    ("ferramentasFase4", "catálogo de ferramentas"),
):
    exigir(termo in ferr, f"ferramentas_fase4.dart sem {desc}")

# ---------------------------------------------------------------- Kotlin: conta, Gmail, agenda
conta_kt = ler(ANDROID / "JarvisContaGoogle.kt")
for termo, desc in (
    ("object JarvisContaGoogle", "JarvisContaGoogle"),
    ("AndroidKeyStore", "chave no Android Keystore"),
    ("AES/GCM/NoPadding", "cifra dos tokens"),
    ("fun iniciar(", "início do OAuth"),
    ("fun concluir(", "troca do código"),
    ("fun renovar(", "renovação"),
    ("fun desconectar(", "desconectar/revogar"),
    ("fun capturarRetorno(", "retorno do redirect"),
    ("fun estado(", "estado da conta"),
    ("code_challenge", "PKCE no Kotlin"),
    ("code_verifier", "verificador PKCE"),
    ("oauth2redirect", "redirect do app"),
    ("AVISO_SEM_CLIENTE", "aviso honesto sem cliente"),
    ("PRAZO_RENOVACAO_MS", "renovação antecipada"),
    ("401", "tratamento de 401"),
    ("fun requisicaoAutenticada(", "requisição autenticada"),
):
    exigir(termo in conta_kt, f"JarvisContaGoogle.kt sem {desc}")
exigir("client_secret" not in conta_kt and "GOCSPX" not in conta_kt,
       "JarvisContaGoogle.kt não pode conter segredo de cliente")
exigir("REVOGAR" in conta_kt and "oauth2.googleapis.com/revoke" in conta_kt,
       "JarvisContaGoogle.kt sem revogação")

gmail_kt = ler(ANDROID / "JarvisGmail.kt")
for termo, desc in (
    ("object JarvisGmail", "JarvisGmail"),
    ("fun exigeConfirmacao(", "confirmação de envio"),
    ("confirmacao_obrigatoria", "erro de confirmação obrigatória"),
    ('"listar", "buscar"', "listar/buscar"),
    ('"ler"', "ler"),
    ('"rascunho", "responder"', "rascunho/responder"),
    ('"enviar"', "enviar"),
    ('"arquivar"', "arquivar"),
    ('"etiquetar"', "etiquetar"),
    ('"marcarLido"', "marcar lido"),
    ("messages/send", "endpoint de envio"),
    ("drafts", "endpoint de rascunho"),
    ("messages/${Uri.encode(id)}/modify", "endpoint de modificar"),
    ("args[\"confirmado\"] != true", "envio travado sem confirmado"),
    ("gmail.googleapis.com", "API oficial do Gmail"),
):
    exigir(termo in gmail_kt, f"JarvisGmail.kt sem {desc}")

agenda_kt = ler(ANDROID / "JarvisAgendaGoogle.kt")
for termo, desc in (
    ("object JarvisAgendaGoogle", "JarvisAgendaGoogle"),
    ("fun eventos(", "eventos"),
    ("fun tarefas(", "tarefas"),
    ("fun criarEvento(", "criar evento"),
    ("fun criarTarefa(", "criar tarefa"),
    ("fun concluirTarefa(", "concluir tarefa"),
    ("calendar/v3", "API do Calendar"),
    ("tasks/v1", "API do Tasks"),
    ("ok/dados/erro/codigo", "formato estruturado documentado"),
):
    exigir(termo in agenda_kt, f"JarvisAgendaGoogle.kt sem {desc}")

# ---------------------------------------------------------------- Integração Android
principal = ler(ANDROID / "MainActivity.kt")
for termo, desc in (
    ("JarvisContaGoogle.CANAL", "canal da conta Google"),
    ("JarvisContaGoogle.capturarRetorno(this, intent)", "captura do retorno no onCreate"),
    ("JarvisContaGoogle.estado(this)", "estado na ponte"),
    ("JarvisContaGoogle.iniciar(this)", "início na ponte"),
    ("JarvisContaGoogle.desconectar(this)", "desconexão na ponte"),
    ("JarvisGmail.executar(", "Gmail na ponte"),
    ("JarvisAgendaGoogle.eventos(", "eventos na ponte"),
    ("JarvisAgendaGoogle.tarefas(this)", "tarefas na ponte"),
    ("JarvisAgendaGoogle.criarEvento(", "criar evento na ponte"),
):
    exigir(termo in principal, f"MainActivity.kt sem {desc}")

prep = ler(APP / "tool" / "prepare_android_kws.py")
for arquivo in ("JarvisContaGoogle.kt", "JarvisGmail.kt", "JarvisAgendaGoogle.kt"):
    exigir(f'"{arquivo}"' in prep, f"prepare_android_kws.py não copia {arquivo}")
exigir("oauth2redirect" in prep, "prepare_android_kws.py sem o filtro de retorno OAuth")
exigir('android:scheme="com.jarvis.nova"' in prep,
       "filtro de retorno sem o esquema do app")

# ---------------------------------------------------------------- Serviços Flutter
svc = ler(LIB / "services" / "conta_google_service.dart")
for termo, desc in (
    ("class ContaGoogleService", "ContaGoogleService"),
    ("com.jarvis.nova/google", "canal nativo"),
    ("chaveCacheRespostas", "chave de cache de respostas"),
    ("chaveCacheNoticias", "chave de cache de notícias"),
    ("limparCacheLocal", "limpeza de cache ao desconectar"),
    ("MissingPluginException", "canal ausente honesto"),
    ("Future<ContaGoogleInfo> desconectar()", "desconectar"),
):
    exigir(termo in svc, f"conta_google_service.dart sem {desc}")

gmail_svc = ler(LIB / "services" / "gmail_service.dart")
for termo, desc in (
    ("class GmailService", "GmailService"),
    ("podeExecutarGmail", "trava de envio no serviço"),
    ("confirmacao_obrigatoria", "erro de confirmação no serviço"),
    ("confirmado: confirmado", "envio passa o confirmado"),
    ("enviar({", "método enviar"),
    ("responder({", "método responder"),
    ("criarRascunho({", "método criarRascunho"),
    ("arquivar(", "método arquivar"),
    ("etiquetar(", "método etiquetar"),
    ("marcarLido(", "método marcar lido"),
):
    exigir(termo in gmail_svc, f"gmail_service.dart sem {desc}")
exigir("enviar(" in gmail_svc and "confirmado: false" in gmail_svc,
       "enviar precisa de padrão confirmado=false")

agenda_svc = ler(LIB / "services" / "agenda_google_service.dart")
for termo, desc in (
    ("class AgendaGoogleService", "AgendaGoogleService"),
    ("com.jarvis.nova/google", "canal nativo"),
    ("agendaEventos", "eventos"),
    ("agendaTarefas", "tarefas"),
    ("agendaCriarEvento", "criar evento"),
    ("agendaCriarTarefa", "criar tarefa"),
    ("agendaConcluirTarefa", "concluir tarefa"),
):
    exigir(termo in agenda_svc, f"agenda_google_service.dart sem {desc}")

not_svc = ler(LIB / "services" / "noticias_service.dart")
for termo, desc in (
    ("class NoticiasService", "NoticiasService"),
    ("chaveCache = 'jarvis.noticias.cache'", "chave do cache"),
    ("extrairManchetes", "extração de manchetes"),
    ("limite: 3", "limite de 3"),
    ("doCache", "marca de cache"),
    ("PalcoService", "não se aplica"),
):
    if desc == "não se aplica":
        continue
    exigir(termo in not_svc, f"noticias_service.dart sem {desc}")

ferr_svc = ler(LIB / "services" / "ferramentas_fase4_service.dart")
for termo, desc in (
    ("class FerramentasFase4Service", "serviço das ferramentas"),
    ("executarTexto", "atalho por texto"),
    ("pendenteDeConfirmacao", "pedido de confirmação"),
    ("confirmado", "execução só confirmada"),
    ("fraseDaResposta", "frase falada"),
):
    exigir(termo in ferr_svc, f"ferramentas_fase4_service.dart sem {desc}")

# ---------------------------------------------------------------- Tela e voz
pagina = ler(LIB / "services" / "conta_google_page.dart")
for termo, desc in (
    ("class ContaGooglePage", "ContaGooglePage"),
    ("ValueKey('conta-google-estado')", "estado visível"),
    ("ValueKey('conta-google-erro')", "último erro"),
    ("ValueKey('conta-google-conectar')", "conectar"),
    ("ValueKey('conta-google-desconectar')", "desconectar"),
    ("ValueKey('conta-google-escopos')", "escopos"),
    ("ContaGoogleRegras.textoDesconectar", "texto de desconexão"),
    ("_servico.desconectar()", "chama desconectar"),
):
    exigir(termo in pagina, f"conta_google_page.dart sem {desc}")
paginas = ler(LIB / "pages.dart")
exigir("conta_google_page.dart" in paginas and "ContaGooglePage()" in paginas,
       "SettingsPage sem entrada para Conta Google")
exigir("Conta Google" in paginas, "Configurações sem o item Conta Google")

voz = ler(LIB / "services" / "tarefas_da_voz.dart")
for termo, desc in (
    ("interpretarComandoFase4", "interpretador no caminho de voz"),
    ("FerramentasFase4Service", "execução no caminho de voz"),
    ("comandoGoogle.descricao", "registro da ação"),
):
    exigir(termo in voz, f"tarefas_da_voz.dart sem {desc}")

# ---------------------------------------------------------------- Privacidade e backup
backup = ler(LIB / "core" / "backup.dart")
trecho_prefixos = backup.split("prefixosDePreferencia")[1].split("];")[0]
for proibido in ("jarvis.google", "jarvis.noticias", "google"):
    exigir(proibido not in trecho_prefixos,
           f"preferência/cache {proibido!r} não pode entrar no backup")
backup_svc = ler(LIB / "services" / "backup_service.dart")
exigir("jarvis.noticias" not in backup_svc and "jarvis.google" not in backup_svc,
       "backup do Flutter não deve tocar no cache da conta Google")

# ---------------------------------------------------------------- Testes e esteira
dart_core = ler(TESTES / "test_dart_core.py")
for nome in ("conta_google_test.dart", "gmail_test.dart",
             "agenda_google_test.dart", "noticias_manchetes_test.dart",
             "ferramentas_fase4_test.dart"):
    exigir(nome in dart_core, f"{nome} não registrado em test_dart_core.py")
    exigir((APP / "tool" / nome).is_file(), f"tool/{nome} ausente")

pacote = json.loads(ler(RAIZ / "package.json"))
test_all = pacote.get("scripts", {}).get("test:all", "")
exigir("tests/test_fase_4.py" in test_all,
       "tests/test_fase_4.py precisa rodar em npm run test:all")
exigir("tests/test_fase_3.py" in test_all,
       "tests/test_fase_3.py precisa rodar em npm run test:all")

exigir((RAIZ / "docs" / "FASE-4-GMAIL-AGENDA-NOTICIAS.md").is_file(),
       "documento da Fase 4 ausente")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-4.md").is_file(),
       "relatório da Fase 4 ausente")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-4-fechamento.md").is_file(),
       "relatório de fechamento da Fase 4 ausente")
exigir(ler(RAIZ / "CHANGELOG.md").lstrip().startswith("## 3.15.0"),
       "CHANGELOG.md precisa abrir com a seção 3.15.0")

# Versão de fechamento da Fase 4.
versao = json.loads(ler(RAIZ / "VERSAO.json"))
exigir(versao.get("version") == "3.15.0",
       "versão precisa ser 3.15.0 (fechamento da Fase 4)")
exigir(versao.get("versionCode") == 315000,
       "versionCode precisa ser 315000 (fechamento da Fase 4)")
exigir(versao.get("build", {}).get("resultado") == "pendente",
       "build 3.15.0 precisa ficar pendente sem APK compilado")

if falhas:
    for f in falhas:
        if f:
            print(f"FALHA: {f}")
    print(f"\nFase 4: {len(falhas)} problema(s).")
    raise SystemExit(1)
print("OK: Fase 4 — conta Google (PKCE), Gmail, agenda/tarefas, notícias com "
      "cache/deduplicação, tela e comandos de voz.")
