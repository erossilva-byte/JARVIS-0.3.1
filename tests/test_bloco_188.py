#!/usr/bin/env python3
"""Contrato do Bloco 188 — a tela inicial e o menu falam a persona em vigor.

Fase 5.3 do roteiro: toda string visível vem de `Persona.textos`. Antes deste
bloco a barra dizia “J.A.R.V.I.S. NOVA”, as faixas de microfone diziam
“JARVIS MUDO/ATIVO” e o menu lateral dizia “COMMAND CENTER / J.A.R.V.I.S. Nova”
mesmo com o ULTRON no comando.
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
    nucleo = ler(LIB / "core" / "textos_da_inicio.dart")
    if nucleo:
        for marca in (
            "class TextosDaInicio",
            "final String tituloBarra;",
            "final String subtituloBarra;",
            "final String tituloMenu;",
            "final String rotuloMenu;",
            "final String avisoMudo;",
            "final String avisoAtivo;",
            "factory TextosDaInicio.de(TextosDaPersona textos)",
            "tituloBarra: textos.nomeApp.toUpperCase(),",
            "subtituloBarra: textos.subtitulo.toUpperCase(),",
            "tituloMenu: textos.nomeApp,",
            "ehUltron ? 'CONTROLE ULTRON' : 'COMMAND CENTER',",
            "'$curto MUDO · microfone desligado e fala interrompida'",
            "'$curto ATIVO · microfone aberto, pode falar'",
            "static TextosDaInicio get atual => TextosDaInicio.de(PersonaAtiva.textos);",
            "Map<String, String> paraMapa()",
        ):
            exigir(marca in nucleo, f"core/textos_da_inicio.dart sem «{marca}»")

        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in nucleo,
                   f"o núcleo dos textos da tela inicial não pode usar «{proibido}»")


def contrato_das_telas() -> None:
    inicio = ler(LIB / "home_screen.dart")
    if inicio:
        for marca in (
            "import 'core/textos_da_inicio.dart';",
            "final textos = TextosDaInicio.atual;",
            "Text(textos.tituloBarra,",
            "Text(textos.subtituloBarra,",
            "textos.avisoMudo,",
            "textos.avisoAtivo,",
        ):
            exigir(marca in inicio, f"home_screen.dart sem «{marca}»")

        for fixo in (
            "'J.A.R.V.I.S. NOVA'",
            "'PERSONAL AI SYSTEM'",
            "'JARVIS MUDO · microfone desligado e fala interrompida'",
            "'JARVIS ATIVO · microfone aberto, pode falar'",
        ):
            exigir(fixo not in inicio,
                   f"home_screen.dart ainda tem o texto fixo «{fixo}»")

    menu = ler(LIB / "drawer.dart")
    if menu:
        for marca in (
            "import 'core/textos_da_inicio.dart';",
            "final textos = TextosDaInicio.atual;",
            "Text(textos.rotuloMenu,",
            "Text(textos.tituloMenu,",
        ):
            exigir(marca in menu, f"drawer.dart sem «{marca}»")

        for fixo in ("'COMMAND CENTER'", "'J.A.R.V.I.S. Nova'"):
            exigir(fixo not in menu,
                   f"drawer.dart ainda tem o texto fixo «{fixo}»")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "textos_da_inicio_test.dart")
    if puro:
        for termo in (
            "barra do JARVIS",
            "barra do ULTRON",
            "subtítulo do ULTRON",
            "menu do ULTRON",
            "faixa de mudo do ULTRON",
            "faixa de ativo do ULTRON",
            "ULTRON não menciona o JARVIS nos textos da tela inicial",
            "JARVIS não menciona o ULTRON nos textos da tela inicial",
            "persona em vigor ULTRON no menu",
        ):
            exigir(termo in puro, f"textos_da_inicio_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/textos_da_inicio_test.dart" in nucleo,
           "o teste dos textos da tela inicial não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_188.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 188", "textos_da_inicio", "tituloBarra",
                      "avisoMudo"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_188-tela-inicial-e-menu-falam-a-persona.md")
    if relatorio:
        for termo in ("Fase 5.3", "barra", "ULTRON", "Limites",
                      "TextosDaInicio"):
            exigir(termo in relatorio, f"relatório 188 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_das_telas()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 188: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 188 — barra, subtítulo, faixas de microfone e menu lateral "
          "seguem a persona em vigor.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
