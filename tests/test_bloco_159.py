#!/usr/bin/env python3
"""Contrato do bloco 159 — Fase 6: aviso da queda para o conjunto do JARVIS.

O que este contrato prende:

1. a queda é regra de núcleo: modo ULTRON sem conjunto gravado = detector
   ouvindo o JARVIS (`core/hotword_por_modo.dart`);
2. o aviso diz que "Jarvis" ainda acorda, em vez de só trocar o rótulo;
3. o serviço confere se as linhas do ULTRON foram gravadas
   (`hotword_modo_service.dart`);
4. a seção lê as preferências, mostra "caiu para o JARVIS" e o bloco de aviso —
   e não avisa no modo JARVIS nem com o conjunto gravado;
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


def contrato_do_nucleo() -> None:
    modo = ler(LIB / "core" / "hotword_por_modo.dart")
    if not modo:
        return

    for marca in (
        "static bool quedaParaJarvis(",
        "required bool conjuntoUltronGravado,",
        "emVigor == Persona.ultron && !conjuntoUltronGravado;",
        "static String avisoDeQueda(",
        "O conjunto do ULTRON não está gravado neste aparelho.",
        "ainda acorda até a próxima",
        "static String conjuntoArmado(",
        "'conjunto do JARVIS'",
        "static String estadoComQueda(",
        "'caiu para o JARVIS'",
    ):
        exigir(marca in modo, f"core/hotword_por_modo.dart sem «{marca}»")

    # Sem queda, nada de aviso; a função devolve texto vazio.
    exigir("if (!quedaParaJarvis(emVigor," in modo,
           "o aviso precisa se calar quando não há queda")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "hotword_modo_service.dart")
    if not servico:
        return

    for marca in (
        "Future<bool> conjuntoUltronGravado()",
        "prefs.getString(HotwordDoModo.chaveLinhasUltron)",
        "linhas != null && linhas.trim().isNotEmpty",
        "return false;",
    ):
        exigir(marca in servico,
               f"hotword_modo_service.dart sem «{marca}»")


def contrato_da_secao() -> None:
    cartao = ler(LIB / "services" / "hotword_ultron_card.dart")
    if not cartao:
        return

    for marca in (
        "this.conjuntoUltronGravado,",
        "final bool? conjuntoUltronGravado;",
        "HotwordModoService().conjuntoUltronGravado()",
        "HotwordDoModo.quedaParaJarvis(emVigor, conjuntoUltronGravado: _gravado)",
        "HotwordDoModo.estadoComQueda(emVigor,",
        "ValueKey('hotword-ultron-queda')",
        "HotwordDoModo.avisoDeQueda(emVigor,",
        "HotwordDoModo.conjuntoArmado(emVigor,",
    ):
        exigir(marca in cartao, f"hotword_ultron_card.dart sem «{marca}»")

    # A leitura das preferências não pode travar a tela: o cartão é stateful.
    exigir("class HotwordUltronCard extends StatefulWidget" in cartao,
           "a seção precisa ler as preferências com estado próprio")
    exigir("if (widget.conjuntoUltronGravado != null) {" in cartao,
           "o cartão precisa aceitar o valor injetado pelo teste")


def contrato_dos_testes() -> None:
    cartao = APP / "test" / "hotword_ultron_card_test.dart"
    if cartao.is_file():
        texto = cartao.read_text(encoding="utf-8")
        for termo in ("hotword-ultron-queda", "caiu para o JARVIS",
                      "não está gravado neste aparelho", "gravado: false",
                      "SharedPreferences.setMockInitialValues"):
            exigir(termo in texto, f"hotword_ultron_card_test.dart sem «{termo}»")

    puro = APP / "tool" / "hotword_modo_test.dart"
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("quedaParaJarvis", "avisoDeQueda", "estadoComQueda",
                      "conjuntoArmado"):
            exigir(termo in texto, f"hotword_modo_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/hotword_modo_test.dart" in nucleo,
           "o teste da palavra por modo não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_159.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 159", "Aviso da queda na ativação",
                      "quedaParaJarvis", "hotword-ultron-queda",
                      "conjuntoUltronGravado"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-09_159-aviso-de-queda-na-ativacao.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("queda", "JARVIS", "gravado", "aviso"):
            exigir(termo in texto, f"relatório 159 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_da_secao()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 159: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 159 — a seção avisa quando o detector caiu para o conjunto "
          "do JARVIS e diz que \"Jarvis\" ainda acorda.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
