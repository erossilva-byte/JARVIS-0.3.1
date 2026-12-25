#!/usr/bin/env python3
"""Contrato do bloco 168 — Fase 7: modo discrição.

O que este contrato prende:

1. a discrição é estado e regra de núcleo, com voz muda, pílula cinza e o que
   ela não faz dito sem enfeite (`core/discreicao.dart`);
2. a escolha fica gravada em `jarvis.discreicao.ativa` e é aplicada ao ler e ao
   gravar (`services/discreicao_store.dart`);
3. a fala respeita o modo nas duas rotas, normal e em fluxo
   (`services/fala_jarvis.dart`);
4. a pílula recebe `modoDiscreto` no retrato, e o nativo já desenha cinza
   (`services/pilula_service.dart`);
5. a tela de segundo plano tem o interruptor e o app carrega o modo antes da
   primeira fala (`services/discreicao_card.dart`, `segundo_plano_page.dart`,
   `main.dart`);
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


def contrato_do_nucleo() -> None:
    nucleo = ler(LIB / "core" / "discreicao.dart")
    if not nucleo:
        return

    for marca in (
        "class Discreicao",
        "static const String chave = 'jarvis.discreicao.ativa'",
        "static const String rotulo = 'Modo discrição'",
        "static bool get ativa",
        "static void definir(bool valor)",
        "static void reiniciarParaTeste()",
        "static bool get falaPermitida",
        "static const String motivoSilencio",
        "static const List<String> efeitos",
        "static List<String> get limites",
        "static String get resumo",
        "static String explicacao(bool valor)",
        "Para esconder dados, o caminho é o modo de visita.",
    ):
        exigir(marca in nucleo, f"core/discreicao.dart sem «{marca}»")

    exigir("Não troca o ícone nem o nome do app" in nucleo,
           "o limite do ícone e do nome precisa ser dito")
    exigir("Não esconde a notificação do serviço" in nucleo,
           "o limite da notificação precisa ser dito")


def contrato_do_armazenamento() -> None:
    store = ler(LIB / "services" / "discreicao_store.dart")
    if not store:
        return

    for marca in (
        "class DiscreicaoStore",
        "static const String chave = Discreicao.chave",
        "Future<bool> carregar()",
        "Future<bool> salvar(bool ativo)",
        "Future<bool> alternar()",
        "await prefs.setBool(chave, ativo);",
        "Discreicao.definir(valor);",
        "Discreicao.definir(ativo);",
    ):
        exigir(marca in store, f"discreicao_store.dart sem «{marca}»")


def contrato_da_fala() -> None:
    fala = ler(LIB / "services" / "fala_jarvis.dart")
    if fala:
        for marca in (
            "import '../core/discreicao.dart';",
            "if (!Discreicao.falaPermitida) {",
            "ultimoErro = Discreicao.motivoSilencio;",
        ):
            exigir(marca in fala, f"fala_jarvis.dart sem «{marca}»")
        exigir(fala.count("if (!Discreicao.falaPermitida) {") == 2,
               "as duas rotas de fala precisam respeitar a discrição")


def contrato_da_pilula() -> None:
    servico = ler(LIB / "services" / "pilula_service.dart")
    if servico:
        for marca in (
            "bool Function()? discretao",
            "(() => Discreicao.ativa)",
            "modoDiscreto: _discretao(),",
            "import '../core/discreicao.dart';",
        ):
            exigir(marca in servico, f"pilula_service.dart sem «{marca}»")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "discreicao_card.dart")
    if cartao:
        for marca in (
            "abstract interface class DiscreicaoGateway",
            "class PilulaDiscretaoGateway implements DiscreicaoGateway",
            "class DiscreicaoCard",
            "ValueKey('discreicao-card')",
            "ValueKey('discreicao-switch')",
            "ValueKey('discreicao-resumo')",
            "ValueKey('discreicao-efeitos')",
            "ValueKey('discreicao-aviso')",
            "Discreicao.resumo",
            "Discreicao.efeitos",
            "Discreicao.limites",
            "Preferência gravada. A pílula não está ativa",
            "Modo discrição ligado. A voz ficou muda",
        ):
            exigir(marca in cartao, f"discreicao_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "segundo_plano_page.dart")
    if pagina:
        for marca in (
            "import 'discreicao_card.dart';",
            "const DiscreicaoCard(),",
        ):
            exigir(marca in pagina, f"segundo_plano_page.dart sem «{marca}»")

    principal = ler(LIB / "main.dart")
    if principal:
        exigir("import 'services/discreicao_store.dart';" in principal,
               "main.dart não importa o armazenamento da discrição")
        exigir(principal.count("await DiscreicaoStore().carregar();") == 2,
               "o app e o motor sem tela precisam carregar a discrição")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "discreicao_test.dart"
    exigir(puro.is_file(), "tool/discreicao_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("falaPermitida", "motivoSilencio", "resumo",
                      "efeitos", "limites", "explicacao",
                      "reiniciarParaTeste"):
            exigir(termo in texto, f"discreicao_test.dart sem «{termo}»")

    widget = APP / "test" / "discreicao_card_test.dart"
    exigir(widget.is_file(), "test/discreicao_card_test.dart não existe")
    if widget.is_file():
        texto = widget.read_text(encoding="utf-8")
        for termo in ("discreicao-switch", "discreicao-aviso",
                      "A voz ficou muda", "pílula não está ativa",
                      "SharedPreferences.setMockInitialValues"):
            exigir(termo in texto, f"discreicao_card_test.dart sem «{termo}»")

    fala = APP / "test" / "fala_jarvis_test.dart"
    if fala.is_file():
        texto = fala.read_text(encoding="utf-8")
        exigir("discrição ligada não fala" in texto,
               "a fala não tem teste de discrição")

    pilula = APP / "test" / "pilula_service_test.dart"
    if pilula.is_file():
        texto = pilula.read_text(encoding="utf-8")
        exigir("discrição deixa o retrato em cinza" in texto,
               "a pílula não tem teste da discrição")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/discreicao_test.dart" in nucleo,
           "o teste do modo discrição não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_168.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 168", "Modo discrição", "Discreicao",
                      "DiscreicaoCard", "jarvis.discreicao.ativa"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-11_168-modo-discreicao.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("voz muda", "cinza", "ícone", "Limites"):
            exigir(termo in texto, f"relatório 168 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_armazenamento()
    contrato_da_fala()
    contrato_da_pilula()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 168: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 168 — a discrição cala a voz, deixa a pílula cinza e diz "
          "o que não faz.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
