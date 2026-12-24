#!/usr/bin/env python3
"""Contrato do bloco 174 — “liga a luz” pergunta uma vez e memoriza.

O roteiro (Fase 1, item 4.6) diz que “ligar a luz” nunca pode virar lanterna
silenciosamente: é preciso decidir entre lanterna e lâmpada e memorizar. Antes
deste bloco, “liga a luz” não era entendido por ninguém.

O contrato prende:

1. o núcleo entende o pedido, separa lanterna explícita de luz genérica,
   decide pela escolha gravada e monta o endereço da Shelly;
2. a primeira vez pergunta e **não acende nada**; a resposta grava a escolha e
   executa o pedido pendente;
3. a lâmpada sem endereço, sem resposta ou com estado diferente não vira
   sucesso;
4. a conversa passa pela luz antes da música;
5. há cartão para escolher e configurar o endereço;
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
    nucleo = ler(LIB / "core" / "luz_da_casa.dart")
    if not nucleo:
        return
    for marca in (
        "enum EscolhaDeLuz",
        "enum DestinoDaLuz",
        "class PedidoDeLuz",
        "class DecisaoDeLuz",
        "PedidoDeLuz? interpretarLuz(String texto)",
        "DecisaoDeLuz decidirLuz(PedidoDeLuz pedido, EscolhaDeLuz escolha)",
        "const perguntaDeLuz =",
        "Uri? enderecoDaShelly(",
        "/relay/$indice?turn=",
        "bool? estadoDaShelly(int status, String corpo)",
        '"ison"\\s*:\\s*(true|false)',
        "nunca em lanterna",
        "EscolhaDeLuz? daResposta(String texto)",
    ):
        exigir(marca in nucleo, f"core/luz_da_casa.dart sem «{marca}»")

    for proibido in ("MethodChannel", "package:flutter/", "package:http"):
        exigir(proibido not in nucleo, f"o núcleo da luz não pode usar «{proibido}»")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "luz_da_casa_service.dart")
    if not servico:
        return
    for marca in (
        "class LuzDaCasaService",
        "class ResultadoLuz",
        "bool get aguardandoResposta",
        "Future<ResultadoLuz?> executarTexto(String texto)",
        "Future<EscolhaDeLuz?> responder(String texto)",
        "Memorizei:",
        "não está configurada",
        "Nada foi confirmado",
        "Duration(seconds: 4)",
        "Nada foi aceso",
    ):
        exigir(marca in servico, f"luz_da_casa_service.dart sem «{marca}»")

    armazenamento = ler(LIB / "services" / "luz_da_casa_store.dart")
    if armazenamento:
        for marca in (
            "class LuzDaCasaStore",
            "static const String chaveEscolha = 'jarvis.luz.escolha'",
            "static const String chaveHost = 'jarvis.luz.host'",
            "Future<EscolhaDeLuz> carregarEscolha()",
            "Future<String> salvarHost(String host)",
        ):
            exigir(marca in armazenamento,
                   f"luz_da_casa_store.dart sem «{marca}»")


def contrato_da_conversa() -> None:
    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if not tarefas:
        return
    for marca in (
        "import 'luz_da_casa_service.dart';",
        "LuzDaCasaService? luz",
        "_luz.executarTexto(texto)",
    ):
        exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

    luz = tarefas.find("_luz.executarTexto(texto)")
    midia = tarefas.find("final midia = interpretarMidia(texto);")
    exigir(0 <= luz < midia,
           "a luz precisa ser decidida antes da música")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "luz_da_casa_card.dart")
    if cartao:
        for marca in (
            "class LuzDaCasaCard",
            "ValueKey('luz-da-casa-card')",
            "ValueKey('luz-escolha-${escolha.chave}')",
            "ValueKey('luz-host')",
            "ValueKey('luz-salvar-host')",
            "ValueKey('luz-aviso')",
            "Hue e Tuya não são",
            "nada acende sozinho",
        ):
            exigir(marca in cartao, f"luz_da_casa_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "aparelho_page.dart")
    if pagina:
        for marca in ("import 'luz_da_casa_card.dart';", "const LuzDaCasaCard(),"):
            exigir(marca in pagina, f"aparelho_page.dart sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "luz_da_casa_test.dart"
    exigir(puro.is_file(), "tool/luz_da_casa_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("interpretarLuz", "decidirLuz", "enderecoDaShelly",
                      "estadoDaShelly", "perguntaDeLuz",
                      "pedido explícito do celular vence"):
            exigir(termo in texto, f"luz_da_casa_test.dart sem «{termo}»")

    servico = APP / "test" / "luz_da_casa_service_test.dart"
    exigir(servico.is_file(), "test/luz_da_casa_service_test.dart não existe")
    if servico.is_file():
        texto = servico.read_text(encoding="utf-8")
        for termo in ("primeira vez pergunta", "nada pode acender sem escolha",
                      "não é dada como acesa", "Memorizei"):
            exigir(termo in texto,
                   f"luz_da_casa_service_test.dart sem «{termo}»")

    cartao = APP / "test" / "luz_da_casa_card_test.dart"
    exigir(cartao.is_file(), "test/luz_da_casa_card_test.dart não existe")
    if cartao.is_file():
        texto = cartao.read_text(encoding="utf-8")
        for termo in ("luz-escolha-lampada", "Endereço inválido",
                      "jarvis.luz.host"):
            exigir(termo in texto, f"luz_da_casa_card_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/luz_da_casa_test.dart" in nucleo,
           "o teste da luz não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_174.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 174", "LuzDaCasa", "Shelly"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-11_174-luz-da-casa.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("Shelly", "4.6", "Limites"):
            exigir(termo in texto, f"relatório 174 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_da_conversa()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 174: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 174 — “liga a luz” pergunta uma vez, memoriza e só diz "
          "aceso com a Shelly confirmando.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
