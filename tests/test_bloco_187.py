#!/usr/bin/env python3
"""Contrato do Bloco 187 — a conversa e o título do app falam a persona.

Fase 5.3 do roteiro: toda string visível vem de `Persona.textos`. Antes deste
bloco o título do app, o autor da resposta compartilhada, o aviso de
“processando” e a dica do campo diziam JARVIS mesmo com o ULTRON no comando.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
APP = RAIZ / "flutter_app"
LIB = APP / "lib"

falhas: list[str] = []
verificacoes = 0


def exigir(condicao: bool, motivo: str) -> None:
    global verificacoes
    verificacoes += 1
    if not condicao:
        falhas.append(motivo)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"arquivo ausente: {caminho.relative_to(RAIZ)}")
        return ""
    return caminho.read_text(encoding="utf-8")


def contrato_do_nucleo() -> None:
    nucleo = ler(LIB / "core" / "textos_da_conversa.dart")
    if nucleo:
        for marca in (
            "class TextosDaConversa",
            "final String tituloApp;",
            "final String autorAssistente;",
            "final String processando;",
            "final String placeholder;",
            "factory TextosDaConversa.de(TextosDaPersona textos)",
            "tituloApp: textos.nomeApp,",
            "autorAssistente: textos.rotuloModo,",
            "'${textos.rotuloModo} está processando…'",
            "placeholder: textos.placeholderConversa,",
            "static TextosDaConversa get atual => TextosDaConversa.de(PersonaAtiva.textos);",
            "Map<String, String> paraMapa()",
        ):
            exigir(marca in nucleo, f"core/textos_da_conversa.dart sem «{marca}»")

        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in nucleo,
                   f"o núcleo dos textos da conversa não pode usar «{proibido}»")


def contrato_da_tela() -> None:
    principal = ler(LIB / "main.dart")
    if principal:
        for marca in (
            "import 'core/persona.dart';",
            "title: PersonaAtiva.textos.nomeApp,",
        ):
            exigir(marca in principal, f"main.dart sem «{marca}»")
        exigir("title: 'J.A.R.V.I.S. Nova'," not in principal,
               "o título do app ainda está fixo no JARVIS")

    conversa = ler(LIB / "services" / "voice_conversation_page.dart")
    if conversa:
        for marca in (
            "import '../core/textos_da_conversa.dart';",
            "TextosDaConversa.atual.autorAssistente",
            "TextosDaConversa.atual.processando",
            "TextosDaConversa.atual.placeholder",
        ):
            exigir(marca in conversa, f"voice_conversation_page.dart sem «{marca}»")

        for fixo in (
            "'J.A.R.V.I.S. está processando…'",
            "'Digite uma mensagem…'",
            "m.doUsuario ? 'Você' : 'J.A.R.V.I.S.'",
        ):
            exigir(fixo not in conversa,
                   f"a conversa ainda tem o texto fixo «{fixo}»")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "textos_da_conversa_test.dart")
    if puro:
        for termo in (
            "título do app no JARVIS",
            "título do app no ULTRON",
            "autor da resposta no ULTRON",
            "aviso de processamento do ULTRON",
            "dica do campo no ULTRON",
            "ULTRON não menciona o JARVIS nos textos da conversa",
            "JARVIS não menciona o ULTRON nos textos da conversa",
            "persona em vigor ULTRON no título",
        ):
            exigir(termo in puro, f"textos_da_conversa_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/textos_da_conversa_test.dart" in nucleo,
           "o teste dos textos da conversa não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_187.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 187", "textos_da_conversa", "autor da resposta",
                      "dica do campo"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_187-conversa-fala-a-persona.md")
    if relatorio:
        for termo in ("Fase 5.3", "título", "ULTRON", "Limites",
                      "TextosDaConversa"):
            exigir(termo in relatorio, f"relatório 187 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 187: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 187 — título do app, autor da resposta, aviso de "
          "processamento e dica do campo seguem a persona em vigor.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
