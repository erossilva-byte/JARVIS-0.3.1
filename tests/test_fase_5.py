#!/usr/bin/env python3
"""Contrato da Fase 5 — proatividade e aviso ao abrir.

Fase 5 do roteiro:
1. `BriefingService` no Flutter: executar ao abrir/desbloquear; coletar
   e-mails importantes + agenda + tarefas + notícias + clima em paralelo com
   timeout (6 s por fonte, 12 s total); cache com timestamp; respeitar modo
   offline e discrição (ligação/mídia).
2. Ajustes: chaves "Avisar ao abrir", seções individuais, horário e
   "silenciar hoje", guardados em store.
3. Classificação de importante: IMPORTANT/estrela/VIP/palavras-chave; resumo
   extrativo local (sem IA e sem provedor).
4. Cartão na home com "ler o primeiro", "responder" e "abrir no app", fala
   curta, botão silenciar e sem repetir o mesmo item no mesmo dia.
5. Comando de voz "resumo do dia" e "desligar aviso de e-mail".
6. Aceite: ligado/desligado, online/offline, sem conta conectada (avisa que
   falta conectar), sem repetição; envio de e-mail nunca é automático.
"""
from __future__ import annotations

import json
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


# ---------------------------------------------------------------- Núcleo puro
briefing = ler(LIB / "core" / "briefing.dart")
for termo, desc in (
    ("enum SecaoBriefing", "seções do briefing"),
    ("class BriefingConfig", "configuração"),
    ("class BriefingEstado", "estado do dia"),
    ("class BriefingItem", "item"),
    ("class Briefing", "briefing"),
    ("avisarAoAbrir = true", "aviso ao abrir ligado por padrão"),
    ("hora = 7", "horário padrão 07:00"),
    ("silenciarHoje", "silenciar hoje"),
    ("exibivelEm", "regra de exibição"),
    ("jaVisto", "deduplicação do dia"),
    ("marcarVistos", "marca itens vistos"),
    ("emailImportante", "classificação de importante"),
    ("resumoExtrativo", "resumo extrativo local"),
    ("itensDeEmails", "itens de e-mail"),
    ("itensDeAgenda", "itens de agenda"),
    ("itensDeTarefas", "itens de tarefas"),
    ("itensDeNoticias", "itens de notícias"),
    ("itemDeClima", "item de clima"),
    ("montarBriefing", "montagem do briefing"),
    ("itensNovosHoje", "itens novos do dia"),
    ("falaCurta", "fala curta"),
    ("falaDoPrimeiro", "ler o primeiro"),
    ("textoDaNotificacao", "texto da notificação"),
    ("jarvis.briefing.config.v1", "chave da configuração"),
    ("jarvis.briefing.estado.v1", "chave do estado"),
    ("jarvis.briefing.cache.v1", "chave do cache"),
    ("Duration(seconds: 6)", "timeout de 6 s por fonte"),
    ("Duration(seconds: 12)", "timeout total de 12 s"),
    ("Duration(minutes: 30)", "validade de 30 minutos do cache"),
    ("Conta Google não conectada", "aviso de conta não conectada"),
):
    exigir(termo in briefing, f"briefing.dart sem {desc}")
for flag in ("importante", "estrela", "vips", "palavrasChave"):
    exigir(flag in briefing, f"classificação sem {flag}")

coletor = ler(LIB / "core" / "briefing_coletor.dart")
for termo, desc in (
    ("class ColetaSecao", "estado por seção"),
    ("class BriefingDados", "dados coletados"),
    ("class BriefingFontes", "funções das fontes"),
    ("coletarBriefing", "coleta paralela"),
    ("timeout", "marca de timeout"),
    ("offline", "modo offline"),
    ("tentou", "marcação de tentativa"),
    ("tudoFalhou", "tudo falhou"),
    ("Modo offline", "aviso de offline"),
):
    exigir(termo in coletor, f"briefing_coletor.dart sem {desc}")

ferramentas = ler(LIB / "core" / "ferramentas_fase5.dart")
for termo, desc in (
    ("enum FerramentaFase5", "ferramentas da Fase 5"),
    ("resumoDoDia", "resumo do dia"),
    ("desligarAvisoEmail", "desligar aviso de e-mail"),
    ("silenciarHoje", "silenciar hoje"),
    ("interpretarComandoFase5", "interpretador de voz"),
    ("ferramentasFase5", "catálogo"),
    ("riscoDaFerramenta5", "risco"),
    ("confirmacaoDaFerramenta5", "confirmação"),
):
    exigir(termo in ferramentas, f"ferramentas_fase5.dart sem {desc}")

# ---------------------------------------------------------------- Serviços
store = ler(LIB / "services" / "briefing_store.dart")
for termo, desc in (
    ("class BriefingStore", "BriefingStore"),
    ("lerConfig", "ler configuração"),
    ("salvarConfig", "gravar configuração"),
    ("lerEstado", "ler estado do dia"),
    ("salvarEstado", "gravar estado do dia"),
    ("lerCache", "ler cache"),
    ("salvarCache", "gravar cache"),
    ("chaveBriefingConfig", "usa a chave da configuração"),
):
    exigir(termo in store, f"briefing_store.dart sem {desc}")

servico = ler(LIB / "services" / "briefing_service.dart")
for termo, desc in (
    ("class BriefingService", "BriefingService"),
    ("GmailService", "reutiliza GmailService"),
    ("AgendaGoogleService", "reutiliza AgendaGoogleService"),
    ("NoticiasService", "reutiliza NoticiasService"),
    ("ClimaService", "reutiliza ClimaService"),
    ("ContaGoogleService", "reutiliza ContaGoogleService"),
    ("coletarBriefing", "usa o coletor em paralelo"),
    ("Discreicao.falaPermitida", "respeita o modo discrição"),
    ("EstadoDaMusica", "respeita mídia tocando"),
    ("offlineAgora", "detecta offline"),
    ("com.jarvis.nova/briefing", "canal da notificação nativa"),
    ("textoDaNotificacao", "notificação com resumo"),
    ("falaCurta", "fala curta"),
    ("sem_novidades", "motivo sem novidades"),
    ("silenciarHoje", "silenciar hoje"),
    ("desligarSecao", "desligar seção"),
):
    exigir(termo in servico, f"briefing_service.dart sem {desc}")
exigir(".enviar(" not in servico and "criarRascunho" not in servico,
       "briefing não pode enviar e-mail nem criar rascunho sozinho")

abertura = ler(LIB / "services" / "briefing_ao_abrir.dart")
for termo, desc in (
    ("class BriefingAoAbrir", "BriefingAoAbrir"),
    ("gerar(aoAbrir: true", "roda como abertura"),
    ("static void iniciar()", "iniciar sem segurar a abertura"),
    ("unawaited", "não bloqueia a abertura"),
):
    exigir(termo in abertura, f"briefing_ao_abrir.dart sem {desc}")

servico_voz = ler(LIB / "services" / "ferramentas_fase5_service.dart")
for termo, desc in (
    ("class FerramentasFase5Service", "serviço das ferramentas"),
    ("executarTexto", "atalho por texto"),
    ("resumoDoDia", "resumo do dia"),
    ("desligarAvisoEmail", "desligar aviso"),
    ("silenciarHoje", "silenciar hoje"),
):
    exigir(termo in servico_voz, f"ferramentas_fase5_service.dart sem {desc}")

# ---------------------------------------------------------------- Cartão e ajustes
cartao = ler(LIB / "services" / "briefing_card.dart")
for termo, desc in (
    ("class BriefingCartao", "BriefingCartao"),
    ("ValueKey('briefing-cartao')", "cartão na home"),
    ("ValueKey('briefing-falar')", "ler o primeiro"),
    ("ValueKey('briefing-responder')", "responder"),
    ("ValueKey('briefing-abrir')", "abrir no app"),
    ("ValueKey('briefing-silenciar')", "silenciar hoje"),
    ("Ler o primeiro", "texto ler o primeiro"),
    ("Silenciar hoje", "texto silenciar hoje"),
    ("falaCurta", "fala curta no cartão"),
):
    exigir(termo in cartao, f"briefing_card.dart sem {desc}")

pagina = ler(LIB / "services" / "briefing_page.dart")
for termo, desc in (
    ("class BriefingPage", "BriefingPage"),
    ("ValueKey('briefing-ligar')", "interruptor avisar ao abrir"),
    ("briefing-secao-", "seções individuais"),
    ("ValueKey('briefing-horario')", "horário"),
    ("ValueKey('briefing-silenciar-hoje')", "silenciar hoje"),
    ("ValueKey('briefing-vips')", "VIPs"),
    ("ValueKey('briefing-palavras')", "palavras-chave"),
    ("ValueKey('briefing-gerar-agora')", "gerar resumo agora"),
    ("_servico.salvarConfig", "grava a configuração no store"),
):
    exigir(termo in pagina, f"briefing_page.dart sem {desc}")

# ---------------------------------------------------------------- Kotlin e integração
briefing_kt = ler(ANDROID / "JarvisBriefing.kt")
for termo, desc in (
    ("object JarvisBriefing", "JarvisBriefing"),
    ("fun notificar(", "notificar"),
    ("fun cancelar(", "cancelar"),
    ('CANAL = "com.jarvis.nova/briefing"', "canal do briefing"),
    ("NotificationChannel", "canal de notificação"),
    ("PendingIntent.getActivity", "toque abre o app"),
    ('"ok" to true', "resposta estruturada"),
):
    exigir(termo in briefing_kt, f"JarvisBriefing.kt sem {desc}")

principal = ler(ANDROID / "MainActivity.kt")
for termo, desc in (
    ("JarvisBriefing.CANAL", "canal do briefing na ponte"),
    ("JarvisBriefing.notificar(", "notificar na ponte"),
    ("JarvisBriefing.cancelar(this)", "cancelar na ponte"),
):
    exigir(termo in principal, f"MainActivity.kt sem {desc}")

prep = ler(APP / "tool" / "prepare_android_sistema.py")
exigir('shutil.copy2(ANDROID / "JarvisBriefing.kt"' in prep,
       "prepare_android_sistema.py não copia JarvisBriefing.kt")

principal_dart = ler(LIB / "main.dart")
exigir("BriefingAoAbrir.iniciar()" in principal_dart,
       "main.dart não inicia o briefing ao abrir")
exigir(principal_dart.index("BriefingAoAbrir.iniciar()") <
       principal_dart.index("runApp("),
       "briefing deve iniciar antes do runApp, sem bloquear")

centro = ler(LIB / "command_center.dart")
exigir("BriefingCartao()" in centro, "home sem o cartão do briefing")

paginas = ler(LIB / "pages.dart")
exigir("briefing_page.dart" in paginas and "BriefingPage()" in paginas,
       "Ajustes sem entrada para Avisar ao abrir")
exigir("Avisar ao abrir" in paginas, "Configurações sem o item Avisar ao abrir")

voz = ler(LIB / "services" / "tarefas_da_voz.dart")
for termo, desc in (
    ("interpretarComandoFase5", "interpretador da Fase 5 no caminho de voz"),
    ("FerramentasFase5Service", "execução no caminho de voz"),
):
    exigir(termo in voz, f"tarefas_da_voz.dart sem {desc}")

# O briefing guarda conteúdo de e-mail no cache: fica fora do backup.
backup = ler(LIB / "core" / "backup.dart")
trecho_prefixos = backup.split("prefixosDePreferencia")[1].split("];")[0]
exigir("jarvis.briefing" not in trecho_prefixos,
       "preferência do briefing não pode entrar no backup")

# ---------------------------------------------------------------- Testes e esteira
dart_core = ler(TESTES / "test_dart_core.py")
for nome in ("briefing_test.dart", "briefing_coletor_test.dart",
             "ferramentas_fase5_test.dart"):
    exigir(nome in dart_core, f"{nome} não registrado em test_dart_core.py")
    exigir((APP / "tool" / nome).is_file(), f"tool/{nome} ausente")

bloco117 = ler(TESTES / "test_bloco_117.py")
exigir('"briefing"' in bloco117,
       "briefing_page.dart precisa entrar em EXCLUIDOS do test_bloco_117.py")

pacote = json.loads(ler(RAIZ / "package.json"))
test_all = pacote.get("scripts", {}).get("test:all", "")
exigir("tests/test_fase_5.py" in test_all,
       "tests/test_fase_5.py precisa rodar em npm run test:all")
exigir("tests/test_fase_4.py" in test_all,
       "tests/test_fase_4.py precisa continuar em npm run test:all")

exigir((RAIZ / "docs" / "FASE-5-PROATIVIDADE-AVISO-AO-ABRIR.md").is_file(),
       "documento da Fase 5 ausente")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-5.md").is_file(),
       "relatório da Fase 5 ausente")

exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-5-fechamento.md").is_file(),
       "relatório de fechamento da Fase 5 ausente")

# Versão de fechamento da Fase 5.
versao = json.loads(ler(RAIZ / "VERSAO.json"))
exigir(versao.get("version") == "3.16.0",
       "versão precisa ser 3.16.0 (fechamento da Fase 5)")
exigir(versao.get("versionCode") == 316000,
       "versionCode precisa ser 316000 (fechamento da Fase 5)")
exigir(versao.get("build", {}).get("resultado") == "pendente",
       "build 3.16.0 precisa ficar pendente sem APK compilado")
exigir(ler(RAIZ / "CHANGELOG.md").lstrip().startswith("## 3.16.0"),
       "CHANGELOG.md precisa abrir com a seção 3.16.0")

if falhas:
    for f in falhas:
        if f:
            print(f"FALHA: {f}")
    print(f"\nFase 5: {len(falhas)} problema(s).")
    raise SystemExit(1)
print("OK: Fase 5 — briefing ao abrir (configuração, estado do dia, coleta "
      "paralela com timeout, offline/cache, cartão, ajustes, notificação e voz).")
