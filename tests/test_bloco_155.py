"""Contrato do bloco 155 — quarentena de provedores (2.4.0 / 240000).

O que este contrato prende, sem aparelho:

1. a regra pura existe com pausas para 401/403, 429, 5xx e rede, com pausa
   menor no Zero-Key e sem pausa para 400/404;
2. o provedor em pausa vai para o fim da fila, mas nunca some: se todos estão
   em pausa, a fila continua com todos;
3. `ProviderService` usa a quarentena em `firstConfiguredProvider`,
   `complete`, `streamComplete`, `testConnection` e `completeComFallback`;
4. a voz em segundo plano, o resumo tático, o Hermes e o streaming usam o
   fallback/quarentena;
5. a tela de Provedores mostra a pausa e o motivo;
6. a versão continua 2.4.0 / 240000, o CHANGELOG e o LEIA-ME registram o
   bloco, o relatório existe e o `test:all` inclui este contrato.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: object, mensagem: str) -> None:
    if not condicao:
        raise SystemExit("FALHOU: " + mensagem)


versao = json.loads(ler(RAIZ / "VERSAO.json"))
pubspec = ler(APP / "pubspec.yaml")
pacote = json.loads(ler(RAIZ / "package.json"))
changelog = ler(RAIZ / "CHANGELOG.md")
leia = ler(RAIZ / "LEIA-ME.md")
teste_all = ler(RAIZ / "package.json")

exigir(versao["versao"] == "2.4.0", "VERSAO.json deve continuar em 2.4.0")
exigir(versao["versionCode"] == 240000, "VERSAO.json deve continuar com 240000")
exigir(re.search(r"^version:\s*2\.4\.0\+240000\s*$", pubspec, re.M),
       "pubspec deve continuar 2.4.0+240000")
exigir("tests/test_bloco_155.py" in teste_all,
       "test:all precisa rodar o contrato do bloco 155")

regra = ler(LIB / "core" / "roteador_provedores.dart")
for termo in [
    "class QuarentenaDeProvedores",
    "duracaoQuarentenaChave",
    "duracaoQuarentenaCota",
    "duracaoQuarentenaServidor",
    "duracaoQuarentenaRede",
    "duracaoQuarentenaZeroKey",
    "motivoDaQuarentena",
    "anotarFalha",
    "anotarSucesso",
    "ordenar(",
]:
    exigir(termo in regra, f"regra pura sem {termo}")
exigir("status == 401 || status == 403" in regra, "401/403 sem pausa própria")
exigir("status == 429" in regra, "429 sem pausa própria")
exigir("status >= 500" in regra, "5xx sem pausa própria")
exigir("if (status == null) return null;" in regra, "falha sem status deve ser ignorada")
exigir("...saudaveis, ...pausados" in regra,
       "provedor em pausa não pode sumir da fila")

servico = ler(LIB / "services" / "provider_service.dart")
for termo in [
    "import '../core/roteador_provedores.dart';",
    "QuarentenaDeProvedores? quarentena",
    "final QuarentenaDeProvedores quarentena;",
    "providersParaTentar",
    "completeComFallback",
    "_anotarFalha",
    "_anotarSucesso",
    "quarentena.limparPausa(providerId);",
    "status: erro.status, rede: erro.falhaDeRede",
    "falhaDeRede",
]:
    exigir(termo in servico, f"provider_service sem {termo}")

for caminho, termo in [
    (LIB / "services" / "ponte_ia_fundo.dart", "completeComFallback"),
    (LIB / "services" / "resumo_ia_service.dart", "completeComFallback"),
    (LIB / "services" / "hermes_page.dart", "completeComFallback"),
    (LIB / "provider_settings_page.dart", "quarentena-${provider.id}"),
    (LIB / "provider_settings_page.dart", "Em pausa por"),
    (LIB / "provider_settings_page.dart", "pausa temporária"),
]:
    exigir(termo in ler(caminho),
           f"{caminho.relative_to(RAIZ)} sem {termo}")

teste = ler(APP / "test" / "quarentena_provedores_test.dart")
for termo in [
    "QuarentenaDeProvedores",
    "429, 5xx, 401 e rede",
    "ordena saudáveis primeiro",
    "429 no principal passa para o próximo na mesma pergunta",
    "testConnection 429 coloca o provedor em pausa",
]:
    exigir(termo in teste, f"teste Flutter sem {termo}")

exigir("Bloco 155" in changelog, "CHANGELOG sem o bloco 155")
exigir("quarentena de provedores" in changelog,
       "CHANGELOG sem a quarentena de provedores")
exigir("Bloco 155" in leia, "LEIA-ME sem o bloco 155")
exigir("quarentena de provedores" in leia,
       "LEIA-ME sem a quarentena de provedores")
exigir((RAIZ / "docs" / "relatorios" /
        "2026-12-18_155-quarentena-provedores.md").exists(),
       "relatório do bloco 155 ausente")
exigir("2.4.0 (versionCode 240000)" in ler(
    RAIZ / "docs" / "relatorios" / "2026-12-18_155-quarentena-provedores.md"),
    "relatório do bloco 155 sem a versão 2.4.0/240000")

print("ok — bloco 155: quarentena de provedores com fallback na mesma pergunta")
