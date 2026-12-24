#!/usr/bin/env python3
"""Contrato do bloco 173 — o modo tático chega às ações do aparelho.

O bloco 169 filtrou telas e catálogo, mas o relatório dele disse que ligar,
mandar mensagem e tocar música continuavam valendo em qualquer modo. Este
contrato prende a porta que faltava:

1. `core/portao_tatico.dart` decide cada caminho pelo grupo do modo;
2. `TarefasDaVoz` consulta o portão antes de pedir qualquer coisa ao Android
   (ligação, mensagem, música, rota, núcleo);
3. `ExecutorComandosAndroid` consulta o portão antes da ponte (lanterna,
   volume, app, alarme, localização);
4. a recusa diz o modo, o grupo e como liberar, e não toca no canal;
5. o cartão do modo não repete o limite antigo;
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
    nucleo = ler(LIB / "core" / "portao_tatico.dart")
    if not nucleo:
        return
    for marca in (
        "class PortaoTatico",
        "static String? daLigacao()",
        "static String? daMensagem()",
        "static String? daRota()",
        "static String? daMusica()",
        "static String? daMidia(TipoDeMidia tipo)",
        "static String? doNucleo()",
        "static String? doComando(ComandoAndroid comando)",
        "GrupoDeFerramentas.comunicacao",
        "GrupoDeFerramentas.midia",
        "GrupoDeFerramentas.aparelho",
        "Troque para o modo Livre no mapa",
        "TipoDeMidia.estado => 'ver o que está tocando'",
        "ComandoLocalizacao() => 'ver a localização'",
    ):
        exigir(marca in nucleo, f"core/portao_tatico.dart sem «{marca}»")

    # O portão decide, não executa: nada de canal, rede ou Flutter aqui.
    for proibido in ("MethodChannel", "package:flutter/", "http"):
        exigir(proibido not in nucleo,
               f"o portão não pode depender de «{proibido}»")


def contrato_das_tarefas() -> None:
    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if not tarefas:
        return
    for marca in (
        "import '../core/portao_tatico.dart';",
        "PortaoTatico.daMidia(midia.tipo)",
        "PortaoTatico.daMusica()",
        "PortaoTatico.daRota()",
        "PortaoTatico.daLigacao()",
        "PortaoTatico.daMensagem()",
        "PortaoTatico.doNucleo()",
        "ResultadoTarefa _recusado(",
    ):
        exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

    # Nenhum caminho pode chamar o aparelho antes do portão.
    for rota, pedido in (
        ("PortaoTatico.daLigacao()", "_aparelho.ligar("),
        ("PortaoTatico.daMensagem()", "_aparelho.enviarMensagem("),
        ("PortaoTatico.daMusica()", "_aparelho.spotify("),
    ):
        portao = tarefas.find(rota)
        chamada = tarefas.find(pedido)
        exigir(0 <= portao < chamada,
               f"«{pedido}» aparece antes do portão «{rota}»")


def contrato_dos_comandos() -> None:
    comandos = ler(LIB / "services" / "comandos_android_service.dart")
    if not comandos:
        return
    for marca in (
        "import '../core/portao_tatico.dart';",
        "final bloqueio = PortaoTatico.doComando(comando);",
        "ResultadoComando(\n          ok: false, mensagem: bloqueio, acao: comando.resumo);",
    ):
        exigir(marca in comandos, f"comandos_android_service.dart sem «{marca}»")

    portao = comandos.find("PortaoTatico.doComando(comando)")
    ponte = comandos.find("_chamada('lanterna'")
    exigir(0 <= portao < ponte,
           "a lanterna é pedida ao Android antes do portão do modo")


def contrato_do_cartao() -> None:
    cartao = ler(LIB / "services" / "modo_tatico_card.dart")
    if not cartao:
        return
    for marca in (
        "ações do aparelho pedidas por voz",
        "ValueKey('modo-tatico-limite-acoes')",
        "toque direto nas telas",
    ):
        exigir(marca in cartao, f"modo_tatico_card.dart sem «{marca}»")

    # O limite antigo não pode continuar escrito.
    exigir("ainda não são bloqueadas" not in cartao,
           "o cartão ainda diz que as ações não são bloqueadas")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "portao_tatico_test.dart"
    exigir(puro.is_file(), "tool/portao_tatico_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("ModoTatico.engenharia", "ModoTatico.estudos",
                      "ModoTatico.casa", "daLigacao", "daMensagem", "daMusica",
                      "doComando", "Troque para o modo Livre"):
            exigir(termo in texto, f"portao_tatico_test.dart sem «{termo}»")

    tarefas = ler(APP / "test" / "tarefas_execucao_test.dart")
    if tarefas:
        for termo in ("ModoTaticoAtivo.definir", "aparelho.ligacoes, isEmpty",
                      "aparelho.mensagens, isEmpty", "aparelho.faixas, isEmpty"):
            exigir(termo in tarefas, f"tarefas_execucao_test.dart sem «{termo}»")

    comandos = ler(APP / "test" / "comandos_execucao_test.dart")
    if comandos:
        for termo in ("modo Estudos recusa a lanterna antes da ponte Android",
                      "expect(chamou, isFalse"):
            exigir(termo in comandos,
                   f"comandos_execucao_test.dart sem «{termo}»")

    cartao = ler(APP / "test" / "modo_tatico_card_test.dart")
    if cartao:
        exigir("ações do aparelho entram no filtro" in cartao,
               "o teste do cartão não cobre o texto novo")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/portao_tatico_test.dart" in nucleo,
           "o teste do portão não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_173.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 173", "PortaoTatico", "ações do aparelho"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-11_173-portao-tatico-acoes.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("modo tático", "Limites", "toque direto"):
            exigir(termo in texto, f"relatório 173 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_das_tarefas()
    contrato_dos_comandos()
    contrato_do_cartao()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 173: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 173 — o modo tático fecha as ações do aparelho antes da "
          "ponte Android, e a recusa diz o modo, o grupo e como liberar.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
