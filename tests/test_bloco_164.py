#!/usr/bin/env python3
"""Contrato do bloco 164 — Fase 7: histórico de notificações em disco.

O que este contrato prende:

1. o histórico é regra de núcleo: item, entrada, banco fora, reciclagem em
   7/14/30 dias, teto de 500, consulta do dia e JSON
   (`core/historico_notificacoes.dart`);
2. o arquivo fica na pasta privada do app, com gravação atômica e leitura que
   devolve vazio quando o JSON está corrompido
   (`services/historico_notificacoes_store.dart`);
3. a tela do aparelho tem o cartão com 7/14/30 dias, o interruptor de banco,
   o resumo, a lista curta e o botão de limpar
   (`services/historico_notificacoes_card.dart`, `aparelho_page.dart`);
4. ler as notificações grava no histórico, sem quebrar a tela se o arquivo
   falhar;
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
    nucleo = ler(LIB / "core" / "historico_notificacoes.dart")
    if not nucleo:
        return

    for marca in (
        "class ItemHistorico",
        "String get id =>",
        "String get fraseLeitura",
        "class RegrasDoHistorico",
        "static const Set<int> diasValidos = {7, 14, 30}",
        "static const Set<String> padraoDeBancos",
        "'nubank',",
        "final bool guardarBancos;",
        "class HistoricoNotificacoes",
        "static const int maximoItens = 500",
        "static bool ehBanco(",
        "static ItemHistorico? itemDe(",
        "static List<ItemHistorico> registrar(",
        "static List<ItemHistorico> reciclar(",
        "static List<ItemHistorico> doDia(",
        "static List<ItemHistorico> doPeriodo(",
        "static List<String> frasesDoDia(",
        "static String resumo(",
        "static RegrasDoHistorico deJson(",
    ):
        exigir(marca in nucleo,
               f"core/historico_notificacoes.dart sem «{marca}»")

    # Banco é decidido antes de qualquer gravação.
    pos_banco = nucleo.find("if (!regras.guardarBancos && ehBanco(item, regras))")
    pos_retorno = nucleo.find("return item;", pos_banco)
    exigir(0 <= pos_banco < pos_retorno,
           "o banco precisa ser barrado antes de o item ser devolvido")

    # Reciclar corta pela idade e pelo banco, não só pela idade.
    exigir("item.hora.isBefore(corte)" in nucleo,
           "a reciclagem precisa cortar pela idade")
    exigir("regras.guardarBancos || !ehBanco(item, regras)" in nucleo,
           "a reciclagem precisa tirar o banco quando a regra está desligada")


def contrato_do_armazenamento() -> None:
    store = ler(LIB / "services" / "historico_notificacoes_store.dart")
    if not store:
        return
    for marca in (
        "class HistoricoNotificacoesStore",
        "static const String nomeArquivo = 'historico-notificacoes.json'",
        "getApplicationSupportDirectory()",
        "Future<RegrasDoHistorico> carregarRegras()",
        "Future<List<ItemHistorico>> carregar()",
        "Future<bool> salvarRegras(RegrasDoHistorico regras)",
        "Future<List<ItemHistorico>> registrar(",
        "Future<bool> limpar()",
        "temporario.renameSync(arquivo.path)",
        "temporario.writeAsStringSync(",
        "return const {};",
    ):
        exigir(marca in store,
               f"historico_notificacoes_store.dart sem «{marca}»")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "historico_notificacoes_card.dart")
    if cartao:
        for marca in (
            "class HistoricoNotificacoesCard",
            "ValueKey('historico-notificacoes-card')",
            "ValueKey('historico-dias-$dias')",
            "ValueKey('historico-bancos')",
            "ValueKey('historico-resumo')",
            "ValueKey('historico-item-$i')",
            "ValueKey('historico-limpar')",
            "HistoricoNotificacoes.resumo(",
            "HistoricoNotificacoes.reciclar(",
        ):
            exigir(marca in cartao,
                   f"historico_notificacoes_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "aparelho_page.dart")
    if pagina:
        for marca in (
            "import 'historico_notificacoes_card.dart';",
            "import 'historico_notificacoes_store.dart';",
            "const HistoricoNotificacoesCard(),",
            "await HistoricoNotificacoesStore.abrir();",
            "await store.registrar(lista);",
            "unawaited(_guardarHistorico(lista));",
        ):
            exigir(marca in pagina, f"aparelho_page.dart sem «{marca}»")

    testes = APP / "test" / "historico_notificacoes_card_test.dart"
    if testes.is_file():
        texto = testes.read_text(encoding="utf-8")
        for termo in ("historico-dias-7", "historico-dias-14",
                      "historico-bancos", "historico-resumo", "historico-limpar"):
            exigir(termo in texto,
                   f"historico_notificacoes_card_test.dart sem «{termo}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "historico_notificacoes_test.dart"
    exigir(puro.is_file(), "tool/historico_notificacoes_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("registrar", "reciclar", "doDia", "doPeriodo",
                      "frasesDoDia", "ehBanco", "maximoItens", "deJson",
                      "guardarBancos"):
            exigir(termo in texto,
                   f"historico_notificacoes_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/historico_notificacoes_test.dart" in nucleo,
           "o teste do histórico não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_164.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 164", "Histórico de notificações",
                      "ItemHistorico", "HistoricoNotificacoesCard",
                      "historico-notificacoes.json"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-10_164-historico-de-notificacoes.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("7", "14", "30", "banco", "Limites"):
            exigir(termo in texto, f"relatório 164 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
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
        print(f"\nBloco 164: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 164 — o histórico guarda o que chegou em disco, recicla em "
          "7/14/30 dias e deixa banco fora.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
