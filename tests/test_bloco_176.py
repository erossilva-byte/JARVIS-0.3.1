#!/usr/bin/env python3
"""Contrato do bloco 176 — ligar pelo chip certo.

O roteiro (Fase 1, item 4.2) diz que falta “escolher chip quando há dois
SIMs”. Antes deste bloco, “liga para a Ana no chip 2” procurava o contato
“Ana no chip 2” e a ligação saía sempre no chip padrão.

O contrato prende:

1. o núcleo lê o chip da frase, tira a marca do nome do contato e recusa chip
   fora da faixa;
2. o pedido de ligação carrega o chip e a recusa;
3. a conversa recusa o chip inválido antes de qualquer chamada ao Android;
4. o Android usa o `PhoneAccountHandle` do chip pedido e, sem a lista de chips,
   recusa em vez de discar no chip errado;
5. o manifesto declara a permissão usada para listar os chips;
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
    nucleo = ler(LIB / "core" / "chip_da_ligacao.dart")
    if not nucleo:
        return
    for marca in (
        "class PedidoDeChip",
        "PedidoDeChip lerChip(String texto)",
        "const chipsAceitos = 2",
        "String nomeDoChip(int sim)",
        "String erroDeChip(String dito)",
        "const _numerosForaDaFaixa",
        "_numerosForaDaFaixa.contains(palavra)",
        "static const nenhum",
        "cart[aã]o",
        "conector faz parte da marca",
        "Nada foi discado",
    ):
        exigir(marca in nucleo, f"core/chip_da_ligacao.dart sem «{marca}»")

    for proibido in ("MethodChannel", "package:flutter/", "http"):
        exigir(proibido not in nucleo,
               f"o núcleo do chip não pode usar «{proibido}»")

    aparelho = ler(LIB / "core" / "aparelho.dart")
    if aparelho:
        for marca in (
            "import 'chip_da_ligacao.dart';",
            "final int? chip;",
            "final String erro;",
            "bool get invalido => erro.isNotEmpty;",
            "final pedidoChip = lerChip(texto);",
            "if (pedidoChip.invalido)",
            "return PedidoLigacao(alvo, chip: pedidoChip.sim);",
        ):
            exigir(marca in aparelho, f"core/aparelho.dart sem «{marca}»")

        leitura = aparelho.find("final pedidoChip = lerChip(texto);")
        verbo = aparelho.find(
            "if (!RegExp(r'\\b(liga|ligar|ligue|disca|discar|chama|chamar)\\b')")
        exigir(0 <= leitura < verbo,
               "o chip precisa ser lido antes da procura do contato")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "aparelho_service.dart")
    if servico:
        for marca in (
            "Future<ResultadoAparelho> ligar(String destino, {int? chip})",
            "if (chip != null) 'chip': chip,",
        ):
            exigir(marca in servico,
                   f"aparelho_service.dart sem «{marca}»")

    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if tarefas:
        for marca in (
            "if (ligacao.invalido)",
            "'ligação recusada (chip)'",
            "_aparelho.ligar(destino, chip: ligacao.chip)",
            "'ligar para $destino pelo chip ${ligacao.chip}'",
        ):
            exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

        recusa = tarefas.find("if (ligacao.invalido)")
        chamada = tarefas.find("_aparelho.ligar(destino, chip: ligacao.chip)")
        exigir(0 <= recusa < chamada,
               "o chip inválido precisa ser recusado antes da chamada")


def contrato_do_android() -> None:
    aparelho = ler(APP / "android" / "JarvisAparelho.kt")
    if not aparelho:
        return
    for marca in (
        "import android.telecom.PhoneAccountHandle",
        "import android.telecom.TelecomManager",
        "private const val PEDIDO_CHIP = 48206",
        'call.argument<Number>("chip")?.toInt()',
        "if (chip != null && (chip < 1 || chip > 2))",
        "Manifest.permission.READ_PHONE_STATE",
        "TelecomManager.EXTRA_PHONE_ACCOUNT_HANDLE",
        "telecom.callCapablePhoneAccounts",
        "conta = contas[chip - 1]",
        "Não liguei.",
        "O Android não confirma qual chip completou a chamada.",
    ):
        exigir(marca in aparelho, f"JarvisAparelho.kt sem «{marca}»")

    # A recusa do chip não pode discar por engano em outro chip.
    faixa = aparelho.find("if (chip != null && (chip < 1 || chip > 2))")
    intent = aparelho.find("Intent(Intent.ACTION_CALL", faixa)
    exigir(0 <= faixa < intent,
           "a faixa do chip precisa ser conferida antes do Intent de ligação")

    manifesto = ler(RAIZ / "patch_manifest.py")
    exigir("android.permission.READ_PHONE_STATE" in manifesto,
           "patch_manifest.py não declara READ_PHONE_STATE")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "chip_da_ligacao_test.dart"
    exigir(puro.is_file(), "tool/chip_da_ligacao_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("no chip 2", "pelo segundo chip", "no chip 3",
                      "lerChip", "invalido", "semChip"):
            exigir(termo in texto, f"chip_da_ligacao_test.dart sem «{termo}»")

    tarefas = ler(APP / "test" / "tarefas_execucao_test.dart")
    if tarefas:
        for termo in ("liga pelo chip 2 e passa o chip ao Android",
                      "chip 3 recusa sem discar em nenhum chip",
                      "chipsUsados", "int? chip",
                      "não pode entrar no nome do contato"):
            exigir(termo in tarefas,
                   f"tarefas_execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/chip_da_ligacao_test.dart" in nucleo,
           "o teste do chip não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_176.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 176", "PedidoDeChip", "4.2"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-12_176-chip-da-ligacao.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("chip", "SIM", "4.2", "Limites"):
            exigir(termo in texto, f"relatório 176 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 176: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 176 — “no chip 2” escolhe o chip, sai do nome do contato "
          "e chip fora da faixa não disca em nenhum.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
