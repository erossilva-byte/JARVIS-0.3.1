#!/usr/bin/env python3
"""Contrato do Bloco 208 — perda de foco de áudio pausa a fala (Fase 3).

O roteiro (Fase 3) pede: “AUDIOFOCUS_LOSS para pausar a própria fala quando
outra coisa assume”. O listener de foco só contava a perda e a fala continuava
por cima:

1. `core/perda_de_foco.dart` guarda a regra: perda definitiva ou temporária
   pausa; abaixar, ganho ou mudança desconhecida não pausa;
2. `JarvisFocoAudio.kt` zera `comFoco`/`pedido` na perda e chama o aviso;
3. `JarvisVoz.kt` registra o aviso e para TTS e MP3 na perda, avisando quem
   esperava o fim e soltando o foco.
"""
from __future__ import annotations

import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
ANDROID = APP / "android"

falhas: list[str] = []
verificacoes = 0


def exigir(condicao: bool, motivo: str) -> None:
    global verificacoes
    verificacoes += 1
    if not condicao:
        falhas.append(motivo)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"arquivo ausente: {caminho.relative_to(RAIZ)}")
        return ""
    return caminho.read_text(encoding="utf-8")


def contrato_do_nucleo() -> None:
    core = ler(LIB / "core" / "perda_de_foco.dart")
    if core:
        for marca in (
            "enum MudancaDeFoco {",
            "ganho,",
            "perda,",
            "perdaTemporaria,",
            "perdaParaAbaixar,",
            "outra,",
            "enum AcaoNaMudancaDeFoco {",
            "nada,",
            "pausar,",
            "AcaoNaMudancaDeFoco acaoNaMudancaDeFoco(MudancaDeFoco mudanca)",
            "case MudancaDeFoco.perda:",
            "case MudancaDeFoco.perdaTemporaria:",
            "return AcaoNaMudancaDeFoco.pausar;",
            "case MudancaDeFoco.perdaParaAbaixar:",
            "return AcaoNaMudancaDeFoco.nada;",
            "bool pausaAFalaNaMudancaDeFoco(MudancaDeFoco mudanca)",
        ):
            exigir(marca in core, f"perda_de_foco.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http",
                         "shared_preferences", "DateTime.now", "import 'dart:io'"):
            exigir(proibido not in core,
                   f"o núcleo da perda de foco não pode usar «{proibido}»")


def contrato_do_android() -> None:
    foco = ler(ANDROID / "JarvisFocoAudio.kt")
    if foco:
        for marca in (
            "private var aoPerderFoco: (() -> Unit)? = null",
            "fun definirAvisoDePerda(aviso: (() -> Unit)?)",
            "if (mudanca == AudioManager.AUDIOFOCUS_LOSS ||",
            "mudanca == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT",
            "perdas++",
            "comFoco = false",
            "pedido = null",
            "aoPerderFoco?.invoke()",
        ):
            exigir(marca in foco, f"JarvisFocoAudio.kt sem «{marca}»")
        # Abaixar não pode entrar no mesmo ramo de pausa.
        exigir("AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK" not in foco,
               "JarvisFocoAudio.kt não deve pausar em CAN_DUCK")

    voz = ler(ANDROID / "JarvisVoz.kt")
    if voz:
        for marca in (
            "JarvisFocoAudio.definirAvisoDePerda { pausarPorPerdaDeFoco() }",
            "fun pausarPorPerdaDeFoco() {",
            "val retornos = aoTerminar.values.toList()",
            "aoTerminar.clear()",
            "falasAtivas.clear()",
            "pararAudio()",
            "tts?.stop()",
            "JarvisFocoAudio.soltarTudo(appContext)",
            "retornos.forEach { principal.post { it() } }",
            "JarvisFocoAudio.definirAvisoDePerda(null)",
        ):
            exigir(marca in voz, f"JarvisVoz.kt sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "perda_de_foco_test.dart")
    if puro:
        for termo in (
            "perda definitiva pausa a fala",
            "perda temporária pausa a fala",
            "ganho de foco não pausa",
            "abaixar não pausa: o outro app aceita o JARVIS baixo",
            "mudança desconhecida não pausa",
            "atalho e ação batem",
        ):
            exigir(termo in puro, f"perda_de_foco_test.dart sem «{termo}»")
        for proibido in ("package:flutter/", "MethodChannel", "http"):
            exigir(proibido not in puro,
                   f"o teste puro da perda de foco não pode usar «{proibido}»")

    widget = ler(APP / "test" / "perda_de_foco_test.dart")
    if widget:
        for termo in (
            "perda definitiva e temporária pausam a fala",
            "abaixar e ganho não pausam a fala",
            "mudança desconhecida não pausa a fala",
            "expect(pausaAFalaNaMudancaDeFoco(MudancaDeFoco.perda), isTrue);",
            "expect(pausaAFalaNaMudancaDeFoco(MudancaDeFoco.perdaParaAbaixar), isFalse);",
        ):
            exigir(termo in widget, f"perda_de_foco_test.dart sem «{termo}»")

    registro = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/perda_de_foco_test.dart" in registro,
           "test_dart_core.py sem o teste puro da perda de foco")
    pacote = ler(RAIZ / "package.json")
    exigir("python3 tests/test_bloco_208.py" in pacote,
           "package.json sem o contrato do bloco 208 no test:all")
    changelog = ler(RAIZ / "CHANGELOG.md")
    exigir(changelog.startswith("## 3.15.0"),
           "CHANGELOG.md precisa continuar começando em 2.2.0")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_android()
    contrato_dos_testes()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 208: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 208 — a perda de foco de áudio pausa a fala do JARVIS na "
          "hora e solta o foco.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
