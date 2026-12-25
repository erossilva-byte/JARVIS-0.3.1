#!/usr/bin/env python3
"""Contrato do bloco 178 — encerrar a ligação por voz.

O roteiro (Fase 1, item 4.2) lista “encerrar por voz” como pendência. O léxico
já reconhecia “desliga a ligação” desde o bloco 146, mas nenhum executor
consumia a intenção: a frase caía na conversa.

O contrato prende:

1. o núcleo lê a intenção do léxico único e recusa alvos que não são chamada
   (“ligação do wifi”, “ligação de dados”);
2. existe um plano com conferência de chamada e efeito verificado;
3. a ponte pede `encerrarLigacao` ao Android;
4. a conversa passa pelo portão tático e pela máquina de estados;
5. o Android confere `isInCall`, usa `TelecomManager.endCall()` no Android 9+,
   pede `ANSWER_PHONE_CALLS` e só responde `ok` quando a chamada caiu;
6. o manifesto declara a permissão;
7. testes e registros existem.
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
    nucleo = ler(LIB / "core" / "encerrar_ligacao.dart")
    if not nucleo:
        return
    for marca in (
        "class PedidoDeEncerrarLigacao",
        "PedidoDeEncerrarLigacao? interpretarEncerrarLigacao(String texto)",
        "ReconhecedorDeIntencao.reconhecer(texto)",
        "achado.intencao != Intencao.encerrarLigacao",
        "const _alvosQueNaoSaoChamada",
        "'wifi',",
        "String get resumo => 'encerrar a ligação'",
    ):
        exigir(marca in nucleo,
               f"core/encerrar_ligacao.dart sem «{marca}»")

    for proibido in ("MethodChannel", "package:flutter/", "http"):
        exigir(proibido not in nucleo,
               f"o núcleo do encerramento não pode usar «{proibido}»")

    # O léxico decide primeiro; o alvo só é conferido depois.
    leitura = nucleo.find("ReconhecedorDeIntencao.reconhecer(texto)")
    guarda = nucleo.find("_alvosQueNaoSaoChamada.contains(alvo)")
    exigir(0 <= leitura < guarda,
           "o alvo precisa ser conferido depois do léxico")

    execucao = ler(LIB / "core" / "execucao.dart")
    if execucao:
        for marca in (
            "static PlanoDeExecucao encerrarLigacao()",
            "'conferir se há chamada ativa'",
            "'conferir que a chamada terminou'",
        ):
            exigir(marca in execucao, f"execucao.dart sem «{marca}»")

        efeito = execucao.find("'conferir que a chamada terminou'")
        relato = execucao.find("'dizer o que aconteceu com a chamada'")
        exigir(0 <= efeito < relato,
               "o relato vem depois da conferência do efeito")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "aparelho_service.dart")
    if servico:
        for marca in (
            "Future<ResultadoAparelho> encerrarLigacao()",
            "'encerrarLigacao'",
        ):
            exigir(marca in servico, f"aparelho_service.dart sem «{marca}»")

    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if tarefas:
        for marca in (
            "import '../core/encerrar_ligacao.dart';",
            "final encerrar = interpretarEncerrarLigacao(texto);",
            "PortaoTatico.daLigacao()",
            "PlanoDeExecucao.encerrarLigacao()",
            "_aparelho.encerrarLigacao",
        ):
            exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

        encerrar = tarefas.find("final encerrar = interpretarEncerrarLigacao(texto);")
        midia = tarefas.find("final midia = interpretarMidia(texto);")
        exigir(0 <= encerrar < midia,
               "encerrar a ligação precisa vir antes da música")


def contrato_do_android() -> None:
    aparelho = ler(APP / "android" / "JarvisAparelho.kt")
    if not aparelho:
        return
    for marca in (
        "private const val PEDIDO_ENCERRAR = 48207",
        '"encerrarLigacao" -> encerrarLigacao(result)',
        "private fun encerrarLigacao(result: MethodChannel.Result)",
        "telecom.isInCall",
        "telecom.endCall()",
        "Manifest.permission.ANSWER_PHONE_CALLS",
        "Build.VERSION_CODES.P",
        "private fun verificarChamadaEncerrada(",
        "Não há chamada ativa para encerrar.",
        "ainda há chamada",
        "não deixa o Jarvis encerrar",
    ):
        exigir(marca in aparelho, f"JarvisAparelho.kt sem «{marca}»")

    # A chamada ativa é conferida antes de pedir permissão ou encerrar.
    ativa = aparelho.find("if (!emChamada)", aparelho.find("private fun encerrarLigacao("))
    encerrar = aparelho.find("telecom.endCall()")
    exigir(0 <= ativa < encerrar,
           "sem chamada ativa o endCall não pode ser chamado")

    # A versão do Android é conferida antes do endCall.
    versao = aparelho.find("Build.VERSION.SDK_INT < Build.VERSION_CODES.P")
    exigir(0 <= versao < encerrar,
           "o Android antigo precisa ser recusado antes do endCall")

    manifesto = ler(RAIZ / "patch_manifest.py")
    exigir("android.permission.ANSWER_PHONE_CALLS" in manifesto,
           "patch_manifest.py não declara ANSWER_PHONE_CALLS")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "encerrar_ligacao_test.dart"
    exigir(puro.is_file(), "tool/encerrar_ligacao_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("desliga a ligação", "encerra a chamada",
                      "ligação do wifi", "interpretarEncerrarLigacao",
                      "forma"):
            exigir(termo in texto,
                   f"encerrar_ligacao_test.dart sem «{termo}»")

    tarefas = ler(APP / "test" / "tarefas_execucao_test.dart")
    if tarefas:
        for termo in ("encerrar percorre preparar",
                      "sem chamada ativa nada é dado como encerrado",
                      "desliga a lanterna não encerra ligação",
                      "encerrarLigacao", "encerramentos"):
            exigir(termo in tarefas,
                   f"tarefas_execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/encerrar_ligacao_test.dart" in nucleo,
           "o teste do encerramento não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_178.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 178", "interpretarEncerrarLigacao", "4.2"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-13_178-encerrar-ligacao-por-voz.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("4.2", "encerrar", "chamada", "Limites"):
            exigir(termo in texto, f"relatório 178 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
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
        print(f"\nBloco 178: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 178 — “desliga a ligação” encerra de verdade e só relata "
          "quando o Android confirma que a chamada caiu.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
