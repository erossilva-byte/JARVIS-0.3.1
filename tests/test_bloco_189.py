#!/usr/bin/env python3
"""Contrato do Bloco 189 — ajustes, módulos, bloqueio e tarefas falam a persona.

Fase 5.3 do roteiro: toda string visível vem de `Persona.textos`. Antes deste
bloco a lista de módulos, a personalidade, a tela de bloqueio, o app de visita,
o envio sem toque da acessibilidade e os títulos de tarefa diziam “J.A.R.V.I.S.”
ou “JARVIS” fixo, mesmo com o ULTRON no comando.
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
    nucleo = ler(LIB / "core" / "textos_das_telas.dart")
    if nucleo:
        for marca in (
            "class TextosDasTelas",
            "final String capacidadesTitulo;",
            "final String personalidadeTitulo;",
            "final String bloqueioTitulo;",
            "final String visitaTitulo;",
            "final String tarefaPrefixo;",
            "final String envioSemToqueLigado;",
            "final String envioSemToqueDesligado;",
            "final String limiteAcessibilidade;",
            "factory TextosDasTelas.daPersona(Persona persona)",
            "'Capacidades do $nome'",
            "'COMO O $nome FALA'",
            "'$nome BLOQUEADO'",
            "visitaTitulo: nome,",
            "tarefaPrefixo: '$curto · ',",
            "'Ligado. Depois de abrir a conversa com o texto pronto, o $curto toca '",
            "'Desligado. O $curto abre a conversa com o texto e você toca em enviar.'",
            "'$curto diz que não encontrou — em vez de fingir que agiu.'",
            "static TextosDasTelas get atual => TextosDasTelas.daPersona(PersonaAtiva.atual);",
            "Map<String, String> paraMapa()",
        ):
            exigir(marca in nucleo, f"core/textos_das_telas.dart sem «{marca}»")

        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in nucleo,
                   f"o núcleo dos textos das telas não pode usar «{proibido}»")


def contrato_das_telas() -> None:
    telas = {
        "systems_view.dart": (
            "import 'core/textos_das_telas.dart';",
            "TextosDasTelas.atual.capacidadesTitulo",
        ),
        "services/personalidade_page.dart": (
            "import '../core/textos_das_telas.dart';",
            "TextosDasTelas.atual.personalidadeTitulo",
        ),
        "services/bloqueio_page.dart": (
            "import '../core/textos_das_telas.dart';",
            "TextosDasTelas.atual.bloqueioTitulo",
        ),
        "services/modo_visita_page.dart": (
            "import '../core/textos_das_telas.dart';",
            "TextosDasTelas.atual.visitaTitulo",
        ),
        "services/acessibilidade_page.dart": (
            "import '../core/textos_das_telas.dart';",
            "TextosDasTelas.atual.envioSemToqueLigado",
            "TextosDasTelas.atual.envioSemToqueDesligado",
            "TextosDasTelas.atual.limiteAcessibilidade",
        ),
        "services/tarefas_page.dart": (
            "import '../core/textos_das_telas.dart';",
            "TextosDasTelas.atual.tarefaPrefixo",
        ),
    }
    for rel, marcas in telas.items():
        texto = ler(LIB / rel)
        if not texto:
            continue
        for marca in marcas:
            exigir(marca in texto, f"{rel} sem «{marca}»")

    fixos = {
        "systems_view.dart": ("'Capacidades do J.A.R.V.I.S.'",),
        "services/personalidade_page.dart": ("'COMO O J.A.R.V.I.S. FALA'",),
        "services/bloqueio_page.dart": ("'J.A.R.V.I.S. BLOQUEADO'",),
        "services/modo_visita_page.dart": ("Text('J.A.R.V.I.S.',",),
    }
    for rel, frases in fixos.items():
        texto = ler(LIB / rel)
        if not texto:
            continue
        for fixo in frases:
            exigir(fixo not in texto,
                   f"{rel} ainda tem o texto fixo «{fixo}»")

    acessibilidade = ler(LIB / "services" / "acessibilidade_page.dart")
    if acessibilidade:
        for fixo in (
            "'JARVIS toca no botão Enviar",
            "'O JARVIS abre a conversa",
            "'JARVIS diz que não encontrou",
        ):
            exigir(fixo not in acessibilidade,
                   f"acessibilidade_page.dart ainda tem o texto fixo «{fixo}»")

    tarefas = ler(LIB / "services" / "tarefas_page.dart")
    if tarefas:
        exigir("'JARVIS · " not in tarefas,
               "tarefas_page.dart ainda tem título fixo do JARVIS")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "textos_das_telas_test.dart")
    if puro:
        for termo in (
            "módulos do JARVIS",
            "módulos do ULTRON",
            "personalidade do ULTRON",
            "bloqueio do ULTRON",
            "visita do ULTRON",
            "tarefa do ULTRON",
            "envio sem toque diz quem toca no ULTRON",
            "limite de acessibilidade do ULTRON",
            "ULTRON não menciona o JARVIS nas telas",
            "JARVIS não menciona o ULTRON nas telas",
            "persona em vigor ULTRON no bloqueio",
            "persona em vigor ULTRON na tarefa",
        ):
            exigir(termo in puro, f"textos_das_telas_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/textos_das_telas_test.dart" in nucleo,
           "o teste dos textos das telas não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_189.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 189", "textos_das_telas", "bloqueioTitulo",
                      "prefixo de tarefa"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_189-telas-de-ajustes-falam-a-persona.md")
    if relatorio:
        for termo in ("Fase 5.3", "bloqueio", "ULTRON", "Limites",
                      "TextosDasTelas"):
            exigir(termo in relatorio, f"relatório 189 sem «{termo}»")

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
        print(f"\nBloco 189: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 189 — módulos, personalidade, bloqueio, visita, "
          "acessibilidade e tarefas falam a persona em vigor.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
