#!/usr/bin/env python3
"""Contrato do bloco 162 — Fase 6: medição de 50 falas por modo.

O que este contrato prende:

1. o alvo de 50 falas e a taxa por persona são regra de núcleo, com `null`
   quando não há tentativa (`core/medicao_ativacao.dart`);
2. o armazenamento é JSON, descarta registro corrompido e tem teto;
3. a tela de ativação mostra a medição e registra a tentativa no modo em vigor;
4. o cartão não promete medir falso positivo;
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
    nucleo = ler(LIB / "core" / "medicao_ativacao.dart")
    if not nucleo:
        return

    for marca in (
        "class FalaMedida",
        "class MedicaoDaAtivacao",
        "static const int alvo = 50",
        "static const int limite = 200",
        "int totalDe(Persona persona)",
        "int acertosDe(Persona persona)",
        "double? taxaDe(Persona persona)",
        "bool completaDe(Persona persona)",
        "int faltamDe(Persona persona)",
        "MedicaoDaAtivacao comFala(FalaMedida fala)",
        "String porcentagemDe(Persona persona)",
        "String resumoDe(Persona persona)",
        "if (tentativas == 0) return null;",
        "O que ele **não** mede: falso positivo",
    ):
        exigir(marca in nucleo, f"core/medicao_ativacao.dart sem «{marca}»")


def contrato_do_armazenamento() -> None:
    store = ler(LIB / "services" / "medicao_ativacao_store.dart")
    if not store:
        return

    for marca in (
        "static const String chave = 'jarvis.hotword.medicao'",
        "Future<MedicaoDaAtivacao> carregar()",
        "Future<MedicaoDaAtivacao> salvar(MedicaoDaAtivacao medicao)",
        "Future<MedicaoDaAtivacao> registrar(Persona persona, bool acordou,",
        "if (fala != null) falas.add(fala);",
        "await prefs.remove(chave);",
    ):
        exigir(marca in store, f"medicao_ativacao_store.dart sem «{marca}»")

    exigir("catch (_) {\n      return MedicaoDaAtivacao.vazia;" in store,
           "leitura corrompida precisa voltar vazia, não lançar")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "medicao_ativacao_card.dart")
    if not cartao:
        return

    for marca in (
        "class MedicaoAtivacaoCard",
        "ValueKey('medicao-ativacao-card')",
        "ValueKey('medicao-acertou')",
        "ValueKey('medicao-falhou')",
        "ValueKey('medicao-limpar')",
        "ValueKey('medicao-resumo')",
        "_medicao.resumoDe(persona)",
        "Falso positivo não entra nesta conta",
        "widget.persona ?? PersonaAtiva.atual",
    ):
        exigir(marca in cartao, f"medicao_ativacao_card.dart sem «{marca}»")

    exigir("LinearProgressIndicator(" in cartao,
           "a medição precisa mostrar o progresso até 50")

    pagina = ler(LIB / "services" / "kws_settings_page.dart")
    if pagina:
        exigir("const MedicaoAtivacaoCard()" in pagina,
               "a tela de ativação não mostra a medição")
        exigir("import 'medicao_ativacao_card.dart';" in pagina,
               "a tela de ativação não importa a medição")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "medicao_ativacao_test.dart"
    exigir(puro.is_file(), "tool/medicao_ativacao_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("taxaDe", "completaDe", "faltamDe", "deJson",
                      "porcentagemDe", "limite"):
            exigir(termo in texto,
                   f"medicao_ativacao_test.dart sem «{termo}»")

    widget = APP / "test" / "medicao_ativacao_card_test.dart"
    exigir(widget.is_file(), "test/medicao_ativacao_card_test.dart não existe")
    if widget.is_file():
        texto = widget.read_text(encoding="utf-8")
        for termo in ("medicao-acertou", "medicao-falhou", "medicao-limpar",
                      "3 de 50", "medição completa"):
            exigir(termo in texto,
                   f"medicao_ativacao_card_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/medicao_ativacao_test.dart" in nucleo,
           "o teste da medição não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_162.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 162", "Medição de 50 falas",
                      "MedicaoDaAtivacao", "MedicaoAtivacaoCard",
                      "jarvis.hotword.medicao"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-10_162-medicao-de-50-falas.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("50 falas", "manual", "falso positivo", "limite"):
            exigir(termo in texto, f"relatório 162 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_armazenamento()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 162: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 162 — a tela mede 50 falas por modo, com taxa honesta e "
          "sem fingir que mede falso positivo.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
