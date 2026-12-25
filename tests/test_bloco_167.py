#!/usr/bin/env python3
"""Contrato do bloco 167 — Fase 7: diário por aparelho e teste em dois.

O que este contrato prende:

1. a medição da palavra de ativação passa a levar o aparelho, sem perder o
   registro antigo (`core/medicao_ativacao.dart`,
   `services/medicao_ativacao_store.dart`);
2. a comparação é regra de núcleo: agrupa por aparelho, calcula a taxa, exige
   amostra mínima e não elege vencedor no escuro (`core/wakelog_aparelhos.dart`);
3. o nome deste aparelho fica gravado em `jarvis.hotword.aparelho`
   (`services/aparelho_do_teste_store.dart`);
4. a tela de ativação mostra o teste em dois aparelhos e o cartão de medição
   marca as tentativas com o nome (`services/wakelog_aparelhos_card.dart`,
   `kws_settings_page.dart`);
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


def contrato_da_medicao() -> None:
    nucleo = ler(LIB / "core" / "medicao_ativacao.dart")
    if nucleo:
        for marca in (
            "this.aparelho = '',",
            "final String aparelho;",
            "'aparelho': aparelho,",
            "aparelho is String ? aparelho.trim() : '',",
        ):
            exigir(marca in nucleo,
                   f"core/medicao_ativacao.dart sem «{marca}»")

    store = ler(LIB / "services" / "medicao_ativacao_store.dart")
    if store:
        for marca in (
            "String aparelho = ''",
            "aparelho: aparelho,",
        ):
            exigir(marca in store,
                   f"medicao_ativacao_store.dart sem «{marca}»")

    cartao = ler(LIB / "services" / "medicao_ativacao_card.dart")
    if cartao:
        for marca in (
            "import 'aparelho_do_teste_store.dart';",
            "String _aparelho = '';",
            "aparelho: _aparelho)",
            "ValueKey('medicao-aparelho')",
        ):
            exigir(marca in cartao,
                   f"medicao_ativacao_card.dart sem «{marca}»")


def contrato_do_nucleo() -> None:
    nucleo = ler(LIB / "core" / "wakelog_aparelhos.dart")
    if not nucleo:
        return

    for marca in (
        "class AparelhoMedido",
        "final String aparelho;",
        "bool get temAmostra",
        "double? get taxa",
        "String get porcentagem",
        "String get resumo",
        "class WakelogDeAparelhos",
        "static const int minimoPorAparelho = 20",
        "static const String semNome",
        "static String normalizar(String bruto)",
        "static List<AparelhoMedido> medir(",
        "static AparelhoMedido? vencedor(",
        "static String comparacao(",
        "if (fala.persona != persona) continue;",
        "amostra curta:",
    ):
        exigir(marca in nucleo, f"core/wakelog_aparelhos.dart sem «{marca}»")

    exigir("if (a.taxa == b.taxa) return null;" in nucleo,
           "empate precisa devolver nulo, não sorteio")
    exigir("if (dois.length < 2) return null;" in nucleo,
           "um aparelho só não pode ter vencedor")


def contrato_do_armazenamento() -> None:
    store = ler(LIB / "services" / "aparelho_do_teste_store.dart")
    if not store:
        return

    for marca in (
        "class AparelhoDoTesteStore",
        "static const String chave = 'jarvis.hotword.aparelho'",
        "Future<String> carregar()",
        "Future<String> salvar(String nome)",
        "await prefs.setString(chave, valor);",
        "await prefs.remove(chave);",
    ):
        exigir(marca in store,
               f"aparelho_do_teste_store.dart sem «{marca}»")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "wakelog_aparelhos_card.dart")
    if cartao:
        for marca in (
            "class WakelogAparelhosCard",
            "ValueKey('wakelog-aparelhos-card')",
            "ValueKey('wakelog-aparelho-nome')",
            "ValueKey('wakelog-aparelho-salvar')",
            "ValueKey('wakelog-linha-$i')",
            "ValueKey('wakelog-resumo')",
            "ValueKey('wakelog-aviso')",
            "WakelogDeAparelhos.medir(",
            "WakelogDeAparelhos.comparacao(",
            "widget.persona ?? PersonaAtiva.atual",
            "A comparação usa os dois primeiros aparelhos medidos",
            "Falso positivo continua fora desta conta",
        ):
            exigir(marca in cartao,
                   f"wakelog_aparelhos_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "kws_settings_page.dart")
    if pagina:
        for marca in (
            "import 'wakelog_aparelhos_card.dart';",
            "const WakelogAparelhosCard(),",
        ):
            exigir(marca in pagina, f"kws_settings_page.dart sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "wakelog_aparelhos_test.dart"
    exigir(puro.is_file(), "tool/wakelog_aparelhos_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("normalizar", "medir", "vencedor", "comparacao",
                      "minimoPorAparelho", "temAmostra", "semNome"):
            exigir(termo in texto,
                   f"wakelog_aparelhos_test.dart sem «{termo}»")

    widget = APP / "test" / "wakelog_aparelhos_card_test.dart"
    exigir(widget.is_file(), "test/wakelog_aparelhos_card_test.dart não existe")
    if widget.is_file():
        texto = widget.read_text(encoding="utf-8")
        for termo in ("wakelog-aparelho-nome", "wakelog-aparelho-salvar",
                      "wakelog-resumo", "acordou mais", "amostra curta"):
            exigir(termo in texto,
                   f"wakelog_aparelhos_card_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/wakelog_aparelhos_test.dart" in nucleo,
           "o teste do diário por aparelho não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_167.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 167", "Teste em dois aparelhos",
                      "WakelogDeAparelhos", "AparelhoMedido",
                      "jarvis.hotword.aparelho"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-11_167-wakelog-dois-aparelhos.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("dois aparelhos", "amostra", "manual", "Limites"):
            exigir(termo in texto, f"relatório 167 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_da_medicao()
    contrato_do_nucleo()
    contrato_do_armazenamento()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 167: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 167 — a tentativa leva o nome do aparelho, e a comparação "
          "dos dois só acontece com amostra suficiente.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
