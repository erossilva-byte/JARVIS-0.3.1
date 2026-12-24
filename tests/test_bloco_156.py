#!/usr/bin/env python3
"""Contrato do bloco 156 — Fase 6: palavra de ativação por modo.

O que este contrato prende:

1. o conjunto do ULTRON existe com tokens do modelo e fecha a palavra letra a
   letra (`core/hotword_por_modo.dart`);
2. um conjunto é armado por vez e o disparo cruzado é recusado ("Jarvis" no
   ULTRON, "Ultron" no JARVIS);
3. o ULTRON exige limiar maior e tem chave de preferência própria;
4. a troca de persona grava o conjunto e pede rearme
   (`services/hotword_modo_service.dart`);
5. o Android escolhe o conjunto pela persona, filtra o disparo cruzado e usa o
   limiar do modo (`KwsForegroundService.kt`);
6. os testes existem, estão registrados, e este contrato roda em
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


def contrato_do_conjunto() -> None:
    modo = ler(LIB / "core" / "hotword_por_modo.dart")
    if not modo:
        return

    for marca in (
        "class ConjuntoDeAtivacao",
        "const List<VarianteHotword> variantesUltron",
        "id: 'ultron',",
        "id: 'utron',",
        "id: 'altron',",
        "class HotwordDoModo",
        "static const String chaveLinhasJarvis = 'jarvis.hotword.linhas';",
        "static const String chaveLinhasUltron = 'jarvis.hotword.linhas.ultron';",
        "static const String chaveDaPersona = 'jarvis.persona.modo';",
        "static const int ajusteDeSensibilidadeUltron = -10;",
        "static bool aceita(",
        "static List<String> linhasArmadas(",
        "static String avisoDeRearme(Persona persona)",
        "static bool completo(Persona persona",
    ):
        exigir(marca in modo, f"core/hotword_por_modo.dart sem «{marca}»")

    # Tokens que existem no vocabulário do modelo.
    for linha in ("▁ UL T RO N", "▁ U T RO N", "▁A L T RO N"):
        exigir(linha in modo, f"falta a linha do ULTRON «{linha}»")

    # Um conjunto por vez e a queda honesta.
    exigir("temConjuntoUltron = true" in modo,
           "a regra precisa prever o conjunto do ULTRON ausente")
    exigir("return HotwordPortugues.linhas(HotwordPortugues.seguras(ids));" in modo,
           "sem conjunto próprio o ULTRON deve armar o do JARVIS")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "hotword_modo_service.dart")
    if not servico:
        return

    for marca in (
        "class HotwordModoService",
        "Future<bool> gravar(Persona persona)",
        "Future<bool> rearmar()",
        "Future<({bool gravou, bool rearmou})> aplicar({Persona? persona})",
        "HotwordDoModo.chaveLinhasDe(persona)",
        "HotwordDoModo.chaveDaPersona",
        "_gateway.aplicarHotword()",
        "ConjuntoDeAtivacao conjuntoAtual(",
    ):
        exigir(marca in servico, f"hotword_modo_service.dart sem «{marca}»")

    for arquivo in ("voice_conversation_page.dart", "troca_ilha_service.dart"):
        texto = ler(LIB / "services" / arquivo)
        if texto:
            exigir("HotwordModoService().aplicar(" in texto,
                   f"{arquivo} não regrava o conjunto na troca de persona")

    android = ler(APP / "android" / "KwsForegroundService.kt")
    if android:
        for marca in (
            '"flutter.jarvis.hotword.linhas.ultron"',
            '"flutter.jarvis.persona.modo"',
            "LIMIAR_EXTRA_ULTRON = -10",
            "fun modoAtual(context: Context): String",
            "fun linhasDoModo(context: Context): String",
            "fun aceitaNoModo(context: Context, keyword: String): Boolean",
            "fun sensibilidadeDoModo(context: Context): Int",
            "if (!aceitaNoModo(applicationContext, keyword)) return",
            "sensibilidadeDoModo(applicationContext)",
            "linhasDoModo(applicationContext)",
        ):
            exigir(marca in android, f"KwsForegroundService.kt sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "hotword_modo_test.dart"
    exigir(puro.is_file(), "tool/hotword_modo_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("variantesUltron", "vocabulario", "aceita(Persona.ultron",
                      "temConjuntoUltron", "sensibilidadeDe", "avisoDeRearme"):
            exigir(termo in texto, f"hotword_modo_test.dart sem «{termo}»")

    servico = APP / "test" / "hotword_modo_service_test.dart"
    exigir(servico.is_file(), "test/hotword_modo_service_test.dart não existe")
    if servico.is_file():
        texto = servico.read_text(encoding="utf-8")
        for termo in ("KwsFalso", "aplicarHotword", "rearmes", "gravou",
                      "rearmou", "sem prefs"):
            exigir(termo in texto, f"hotword_modo_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/hotword_modo_test.dart" in nucleo,
           "o teste da palavra por modo não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_156.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 156", "palavra de ativação por modo",
                      "HotwordDoModo", "conjunto do ULTRON", "rearme"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-09_156-hotword-por-modo.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("ULTRON", "conjunto", "rearme", "limiar", "tokens"):
            exigir(termo in texto, f"relatório 156 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_conjunto()
    contrato_do_servico()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 156: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 156 — conjunto do ULTRON com tokens válidos, um conjunto "
          "armado por vez, disparo cruzado recusado e rearme na troca.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
