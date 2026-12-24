#!/usr/bin/env python3
"""Contrato do bloco 175 — modo confiante do toque na tela.

O roteiro (Fase 1, item 4.7) pede “modo confiante”: para risco baixo dentro de
apps conhecidos, executar e relatar, em vez de perguntar sempre. Até o bloco
174 todo toque pedia o “sim”, inclusive “tocar em Abrir”.

O contrato prende:

1. o núcleo decide sozinho se pode executar e diz por que pergunta;
2. a lista de apps conhecidos é curta e nomeada, e app fora dela pergunta;
3. o alvo escolhido precisa estar na tela lida e sem aviso de risco;
4. a conversa executa sem perguntar, relê a tela e só afirma sucesso com
   mudança visível;
5. o interruptor fica na tela de acessibilidade e fala dos limites;
6. testes e registros existem.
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
    nucleo = ler(LIB / "core" / "modo_confiante.dart")
    if not nucleo:
        return
    for marca in (
        "class ModoConfiante",
        "enum DecisaoDoToque",
        "DecisaoDoToque.executar",
        "DecisaoDoToque.perguntar",
        "const appsConhecidos = <String>{",
        "String nomeDoApp(String pacote)",
        "const ModoConfiante({required this.ligado})",
        "DecisaoDoToque decidir({",
        "String relato({",
        "String motivoDaPergunta({",
        "riscoDaAcao(alvo).isNotEmpty",
        "vista.protegida",
        "nomeDoApp(vista.pacote).isEmpty",
        "final naTela =",
        "então o toque valeu",
        "não posso dizer que deu certo",
    ):
        exigir(marca in nucleo, f"core/modo_confiante.dart sem «{marca}»")

    # O núcleo decide; não lê, não toca e não depende de Flutter.
    for proibido in ("MethodChannel", "package:flutter/", "http"):
        exigir(proibido not in nucleo,
               f"o núcleo do modo confiante não pode usar «{proibido}»")

    # Um app de banco não pode ganhar o atalho: lista curta e explícita.
    for app in ("com.whatsapp", "com.google.android.apps.maps", "com.waze",
                "com.spotify.music"):
        exigir(f"'{app}'" in nucleo, f"a lista não tem «{app}»")
    for proibido_app in ("com.br.com", "banco", "nubank", "picpay"):
        exigir(proibido_app not in nucleo.lower(),
               f"a lista não pode incluir «{proibido_app}»")


def contrato_do_armazenamento() -> None:
    armazenamento = ler(LIB / "services" / "modo_confiante_store.dart")
    if not armazenamento:
        return
    for marca in (
        "abstract interface class PreferenciaModoConfiante",
        "class ModoConfianteStore implements PreferenciaModoConfiante",
        "const chaveModoConfiante = 'jarvis.toque.confiante'",
        "Future<bool> carregar()",
        "Future<void> definir(bool ligado)",
        "?? false",
    ):
        exigir(marca in armazenamento,
               f"modo_confiante_store.dart sem «{marca}»")


def contrato_da_conversa() -> None:
    pagina = ler(LIB / "services" / "voice_conversation_page.dart")
    if not pagina:
        return
    for marca in (
        "import '../core/modo_confiante.dart';",
        "import 'modo_confiante_store.dart';",
        "final PreferenciaModoConfiante? modoConfiante;",
        "ModoConfianteStore()",
        "final modo = ModoConfiante(ligado: _confianteLigado);",
        "DecisaoDoToque.executar",
        "Future<void> _executarConfiavel(",
        "acao: '${comando.resumo} (modo confiante)'",
        "modo.relato(",
    ):
        exigir(marca in pagina, f"voice_conversation_page.dart sem «{marca}»")

    # A ordem importa: a decisão do modo confiante vem antes da pergunta.
    decisao = pagina.find("final modo = ModoConfiante(ligado: _confianteLigado);")
    pergunta = pagina.find("final confirmacao = ConfirmacaoDeToque(")
    exigir(0 <= decisao < pergunta,
           "o modo confiante precisa ser decidido antes de pedir o “sim”")

    # A conferência não pode sumir: o relato depende da releitura.
    confiavel = pagina.find("Future<void> _executarConfiavel(")
    releitura = pagina.find("await _tela.lerVista();", confiavel)
    relato = pagina.find("modo.relato(", confiavel)
    exigir(0 <= confiavel < releitura < relato,
           "o toque confiante precisa relê a tela antes de relatar")
    exigir("ok: resultado.ok && mudou" in pagina,
           "o toque confiante não pode declarar sucesso sem mudança na tela")


def contrato_do_cartao() -> None:
    cartao = ler(LIB / "services" / "modo_confiante_card.dart")
    if cartao:
        for marca in (
            "class ModoConfianteCard",
            "ValueKey('modo-confiante-card')",
            "ValueKey('modo-confiante-interruptor')",
            "ValueKey('modo-confiante-resumo')",
            "ValueKey('modo-confiante-limite')",
            "ValueKey('modo-confiante-aviso')",
            "não dispensa a pergunta em enviar",
            "não promete sucesso",
        ):
            exigir(marca in cartao, f"modo_confiante_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "acessibilidade_page.dart")
    if pagina:
        for marca in ("import 'modo_confiante_card.dart';",
                      "const ModoConfianteCard(),"):
            exigir(marca in pagina, f"acessibilidade_page.dart sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "modo_confiante_test.dart"
    exigir(puro.is_file(), "tool/modo_confiante_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("DecisaoDoToque.executar", "DecisaoDoToque.perguntar",
                      "com.whatsapp", "Enviar", "Pagar", "consentido: false",
                      "não posso dizer", "motivoDaPergunta"):
            exigir(termo in texto, f"modo_confiante_test.dart sem «{termo}»")

    cartao = APP / "test" / "modo_confiante_card_test.dart"
    exigir(cartao.is_file(), "test/modo_confiante_card_test.dart não existe")
    if cartao.is_file():
        texto = cartao.read_text(encoding="utf-8")
        for termo in ("modo-confiante-interruptor", "chaveModoConfiante",
                      "Todo toque volta a perguntar"):
            exigir(termo in texto, f"modo_confiante_card_test.dart sem «{termo}»")

    conversa = ler(APP / "test" / "conversa_tela_test.dart")
    if conversa:
        for termo in ("modo confiante toca sem perguntar e confere a tela",
                      "modo confiante ainda pergunta antes de enviar",
                      "confiante: true"):
            exigir(termo in conversa, f"conversa_tela_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/modo_confiante_test.dart" in nucleo,
           "o teste do modo confiante não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_175.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 175", "ModoConfiante", "4.7"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-12_175-modo-confiante.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("modo confiante", "4.7", "Limites"):
            exigir(termo in texto, f"relatório 175 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_armazenamento()
    contrato_da_conversa()
    contrato_do_cartao()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 175: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 175 — o toque de navegação em app conhecido sai sem "
          "pergunta, confere a tela e relata só o que viu.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
