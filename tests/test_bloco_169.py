#!/usr/bin/env python3
"""Contrato do bloco 169 — Fase 7: modos táticos com telas filtradas.

O que este contrato prende:

1. cada modo diz o que libera e o que bloqueia, com o grupo Sistema sempre
   aberto (`core/modo_tatico.dart`);
2. o mapa da voz mostra só o que o modo libera, e a resposta falada diz o modo
   (`core/mapa_voz.dart`);
3. abrir uma tela bloqueada é recusado na porta única, com o motivo
   (`services/abrir_tela.dart`);
4. a escolha fica gravada em `jarvis.modo.tatico`, e o app a lê ao abrir
   (`services/modo_tatico_store.dart`, `main.dart`);
5. o mapa da voz tem o cartão de escolha (`services/modo_tatico_card.dart`,
   `services/mapa_voz_page.dart`);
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
    nucleo = ler(LIB / "core" / "modo_tatico.dart")
    if not nucleo:
        return

    for marca in (
        "enum GrupoDeFerramentas",
        "enum ModoTatico",
        "livre(",
        "engenharia(",
        "estudos(",
        "casa(",
        "bool permite(GrupoDeFerramentas grupo)",
        "List<GrupoDeFerramentas> get bloqueados",
        "static ModoTatico porNome(String? valor)",
        "GrupoDeFerramentas grupoDaTela(TelaJarvis tela)",
        "GrupoDeFerramentas grupoDaIntencao(Intencao intencao)",
        "class ModoTaticoAtivo",
        "static bool permiteTela(TelaJarvis tela)",
        "static bool permiteIntencao(Intencao intencao)",
        "static String? bloqueioDaTela(TelaJarvis tela)",
        "static String? bloqueioDaIntencao(Intencao intencao)",
        "troque para o modo Livre no mapa da voz.",
        "sem isso a pessoa não conseguiria trocar de modo de novo",
    ):
        exigir(marca in nucleo, f"core/modo_tatico.dart sem «{marca}»")

    exigir("TelaJarvis.cadesimu ||" in nucleo,
           "CADeSIMU precisa cair no grupo de engenharia")
    exigir("Intencao.parar => GrupoDeFerramentas.sistema" in nucleo,
           "parar tudo precisa ficar no grupo do sistema")


def contrato_do_mapa() -> None:
    mapa = ler(LIB / "core" / "mapa_voz.dart")
    if mapa:
        for marca in (
            "import 'modo_tatico.dart';",
            "List<String> caminhosDaVoz({ModoTatico? modo})",
            "List<CategoriaDaVoz> mapaDaVoz({ModoTatico? modo})",
            "if (ativo.permite(grupoDaTela(tela)))",
            "if (ativo.permite(grupoDaIntencao(intencao))",
            "No modo ${modo.nome}, abro $visiveis de $totalDeTelasPorVoz telas",
            "Modo ${ativo.nome}: $ocultas tela(s) fora",
        ):
            exigir(marca in mapa, f"core/mapa_voz.dart sem «{marca}»")


def contrato_da_porta() -> None:
    porta = ler(LIB / "services" / "abrir_tela.dart")
    if porta:
        for marca in (
            "import '../core/modo_tatico.dart';",
            "final bloqueio = ModoTaticoAtivo.bloqueioDaTela(tela);",
            "return ResultadoAbrir(ok: false, acao: acao, mensagem: bloqueio);",
        ):
            exigir(marca in porta, f"abrir_tela.dart sem «{marca}»")


def contrato_do_armazenamento() -> None:
    store = ler(LIB / "services" / "modo_tatico_store.dart")
    if store:
        for marca in (
            "class ModoTaticoStore",
            "static const String chave = 'jarvis.modo.tatico'",
            "Future<ModoTatico> carregar()",
            "Future<ModoTatico> salvar(ModoTatico modo)",
            "ModoTatico.porNome(prefs.getString(chave))",
            "await prefs.setString(chave, modo.name);",
            "ModoTaticoAtivo.definir(modo);",
        ):
            exigir(marca in store, f"modo_tatico_store.dart sem «{marca}»")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "modo_tatico_card.dart")
    if cartao:
        for marca in (
            "class ModoTaticoCard",
            "ValueKey('modo-tatico-card')",
            "ValueKey('modo-tatico-${modo.name}')",
            "ValueKey('modo-tatico-resumo')",
            "ValueKey('modo-tatico-liberado')",
            "ValueKey('modo-tatico-bloqueado')",
            "ValueKey('modo-tatico-aviso')",
            "ModoTatico.values",
            "o grupo Sistema fica sempre liberado",
            # Bloco 173: o limite antigo saiu; as ações do aparelho entram no
            # filtro, e o cartão diz o que ainda fica fora.
            "ações do aparelho pedidas por voz",
            "ValueKey('modo-tatico-limite-acoes')",
        ):
            exigir(marca in cartao, f"modo_tatico_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "mapa_voz_page.dart")
    if pagina:
        for marca in (
            "import 'modo_tatico_card.dart';",
            "ModoTaticoCard(",
            "mapaDaVoz(modo: _lido ? _modo : null)",
            "Nenhum item liberado neste modo.",
        ):
            exigir(marca in pagina, f"mapa_voz_page.dart sem «{marca}»")

    principal = ler(LIB / "main.dart")
    if principal:
        exigir("import 'services/modo_tatico_store.dart';" in principal,
               "main.dart não importa o armazenamento do modo")
        exigir("await ModoTaticoStore().carregar();" in principal,
               "o app não lê o modo ao abrir")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "modo_tatico_test.dart"
    exigir(puro.is_file(), "tool/modo_tatico_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("permiteTela", "bloqueioDaTela", "bloqueioDaIntencao",
                      "grupoDaTela", "grupoDaIntencao", "mapaDaVoz",
                      "caminhosDaVoz", "porNome"):
            exigir(termo in texto, f"modo_tatico_test.dart sem «{termo}»")

    widget = APP / "test" / "modo_tatico_card_test.dart"
    exigir(widget.is_file(), "test/modo_tatico_card_test.dart não existe")
    if widget.is_file():
        texto = widget.read_text(encoding="utf-8")
        for termo in ("modo-tatico-engenharia", "modo-tatico-bloqueado",
                      "jarvis.modo.tatico", "sistema e ajustes"):
            exigir(termo in texto, f"modo_tatico_card_test.dart sem «{termo}»")

    porta = APP / "test" / "abrir_tela_test.dart"
    if porta.is_file():
        texto = porta.read_text(encoding="utf-8")
        exigir("modo tático recusa a tela" in texto,
               "a porta de abrir tela não tem teste do modo")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/modo_tatico_test.dart" in nucleo,
           "o teste dos modos táticos não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_169.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 169", "Modos táticos", "ModoTatico",
                      "ModoTaticoCard", "jarvis.modo.tatico"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-11_169-modos-taticos.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("modo engenharia", "estudos", "Limites",
                      "ainda não são bloqueadas"):
            exigir(termo in texto, f"relatório 169 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_mapa()
    contrato_da_porta()
    contrato_do_armazenamento()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 169: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 169 — cada modo filtra telas e caminhos, e a tela "
          "bloqueada é recusada com o motivo.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
