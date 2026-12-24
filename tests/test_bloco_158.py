#!/usr/bin/env python3
"""Contrato do bloco 158 — Fase 6: seção do ULTRON na tela de ativação.

O que este contrato prende:

1. o estado do conjunto é regra de núcleo — armado agora ou em espera, com
   motivo, sem inventar interruptor (`core/hotword_por_modo.dart`);
2. a seção do ULTRON existe e mostra as três linhas, o estado e a dica
   (`services/hotword_ultron_card.dart`);
3. a tela de voz usa a seção;
4. a seção não tem switch: o conjunto segue o modo, e o texto diz isso;
5. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


def contrato_do_estado() -> None:
    modo = ler(LIB / "core" / "hotword_por_modo.dart")
    if not modo:
        return

    for marca in (
        "static bool armadoAgora(Persona emVigor, Persona conjunto)",
        "emVigor == conjunto;",
        "static String estadoDoConjunto(Persona emVigor, Persona conjunto)",
        "? 'armado agora' : 'em espera'",
        "static String motivoDoEstado(Persona emVigor, Persona conjunto)",
        "está no comando; este conjunto fica dormindo",
        "static String resumoDoConjunto(Persona persona)",
        "linha(s) · ",
        "limiar ${sensibilidadeDe(persona, 75)}%",
    ):
        exigir(marca in modo, f"core/hotword_por_modo.dart sem «{marca}»")

    # O estado do ULTRON só fica armado no modo ULTRON.
    exigir('recusa \\"Jarvis\\"' not in modo or 'recusa "Jarvis"' in modo,
           "o motivo do conjunto armado precisa citar a palavra recusada")


def contrato_da_secao() -> None:
    cartao = ler(LIB / "services" / "hotword_ultron_card.dart")
    if not cartao:
        return

    for marca in (
        "class HotwordUltronCard",
        "ValueKey('hotword-ultron-card')",
        "ValueKey('hotword-ultron-estado')",
        "ValueKey('hotword-ultron-motivo')",
        "ValueKey('hotword-ultron-${variante.id}')",
        "HotwordDoModo.armadoAgora(emVigor, Persona.ultron)",
        "HotwordDoModo.estadoDoConjunto(emVigor, Persona.ultron)",
        "HotwordDoModo.motivoDoEstado(emVigor, Persona.ultron)",
        "HotwordDoModo.resumoDoConjunto(Persona.ultron)",
        "'Palavra de ativação do ULTRON'",
        "Um conjunto por vez",
    ):
        exigir(marca in cartao, f"hotword_ultron_card.dart sem «{marca}»")

    exigir("for (final variante in conjunto.variantes)" in cartao,
           "a seção precisa listar as linhas do conjunto")
    exigir("Switch(" not in cartao,
           "a seção não pode prometer um interruptor que o modo não permite")


def contrato_da_tela() -> None:
    pagina = ler(LIB / "services" / "kws_settings_page.dart")
    if pagina:
        exigir("const HotwordUltronCard()" in pagina,
               "a tela de voz não mostra a seção do ULTRON")
        exigir("import 'hotword_ultron_card.dart';" in pagina,
               "a tela de voz não importa a seção do ULTRON")


def contrato_dos_testes() -> None:
    cartao = APP / "test" / "hotword_ultron_card_test.dart"
    exigir(cartao.is_file(), "test/hotword_ultron_card_test.dart não existe")
    if cartao.is_file():
        texto = cartao.read_text(encoding="utf-8")
        for termo in ("hotword-ultron-card", "em espera", "armado agora",
                      "hotword-ultron-ultron", "find.byType(Switch)",
                      "PersonaAtiva.definir(Persona.ultron)"):
            exigir(termo in texto, f"hotword_ultron_card_test.dart sem «{termo}»")

    puro = APP / "tool" / "hotword_modo_test.dart"
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("armadoAgora", "estadoDoConjunto", "motivoDoEstado",
                      "resumoDoConjunto"):
            exigir(termo in texto, f"hotword_modo_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/hotword_modo_test.dart" in nucleo,
           "o teste da palavra por modo não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_158.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 158", "Seção do ULTRON na ativação",
                      "HotwordUltronCard", "armado agora", "em espera"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-09_158-secao-ultron-na-ativacao.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("ULTRON", "armado", "em espera", "interruptor"):
            exigir(termo in texto, f"relatório 158 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_estado()
    contrato_da_secao()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 158: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 158 — seção do ULTRON na ativação mostra as três linhas, "
          "o estado armado/em espera e o motivo, sem interruptor falso.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
