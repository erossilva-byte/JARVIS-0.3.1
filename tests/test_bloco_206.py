#!/usr/bin/env python3
"""Contrato do Bloco 206 — eco: calar a fala quando o microfone reabre.

O roteiro (Fase 3) pede: “Eco: cancelar o TTS quando o microfone reabre
(barge-in já existe; amarrar ao foco)”. O anti-eco existente só olhava o
microfone antes de falar; se a palavra de ativação acorda no meio de uma
resposta, o TTS continuava:

1. `core/eco_da_fala.dart` decide: a captura abriu (fechada → aberta) com o
   JARVIS falando → cala a fala;
2. `services/kws_controller.dart` chama `pararFala` nessa transição, uma vez
   por abertura (o status “Ouvindo…” repetido não cala de novo) e zera a
   captura no `dispose`.
"""
from __future__ import annotations

import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
APP = RAIZ / "flutter_app"
LIB = APP / "lib"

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
    eco = ler(LIB / "core" / "eco_da_fala.dart")
    if eco:
        for marca in (
            "bool capturaAbriu({",
            "required bool antesCapturando,",
            "required bool capturando,",
            "!antesCapturando && capturando;",
            "bool deveCalarFalaNaCaptura({",
            "required bool falando,",
            "required bool jaEstavaCapturando,",
            "falando && capturaAbriu(antesCapturando: jaEstavaCapturando, capturando: capturando);",
        ):
            exigir(marca in eco, f"eco_da_fala.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http", "shared_preferences"):
            exigir(proibido not in eco,
                   f"o núcleo do eco não pode usar «{proibido}»")
        for proibido in ("DateTime.now", "import 'dart:io'"):
            exigir(proibido not in eco,
                   f"o núcleo do eco não pode depender de «{proibido}»")


def contrato_do_servico() -> None:
    kws = ler(LIB / "services" / "kws_controller.dart")
    if kws:
        for marca in (
            "import '../core/eco_da_fala.dart';",
            "import 'fala_jarvis.dart';",
            "Future<void> Function()? pararFala,",
            "_pararFala = pararFala ?? _pararFalaPadrao;",
            "final Future<void> Function() _pararFala;",
            "static Future<void> _pararFalaPadrao() async {",
            "await FalaJarvis().parar();",
            "final antes = _capturando;",
            "if (deveCalarFalaNaCaptura(",
            "falando: FalaJarvis.falando,",
            "capturando: valor,",
            "jaEstavaCapturando: antes,",
            "unawaited(_pararFala());",
            "_disposed = true;\n    _definirCaptura(false);",
        ):
            exigir(marca in kws, f"kws_controller.dart sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "eco_da_fala_test.dart")
    if puro:
        for termo in (
            "fechada para aberta é abertura",
            "já aberta não abre de novo",
            "microfone reabre com o JARVIS falando: cala",
            "sem fala não há o que calar",
            "captura já aberta não cala outra vez",
        ):
            exigir(termo in puro, f"eco_da_fala_test.dart sem «{termo}»")
        for proibido in ("package:flutter/", "MethodChannel", "http"):
            exigir(proibido not in puro,
                   f"o teste puro do eco não pode usar «{proibido}»")

    widget = ler(APP / "test" / "eco_da_fala_test.dart")
    if widget:
        for termo in (
            "palavra de ativação no meio da fala cala o TTS e zera falando",
            "status “Ouvindo…” com a captura já aberta não cala a fala de novo",
            "sem fala em andamento o acordar não chama parar",
            "expect(paradas, 1, reason: 'o microfone abriu com o JARVIS falando');",
            "expect(FalaJarvis.falando, isFalse);",
            "expect(paradas, 1, reason: 'a captura já estava aberta');",
        ):
            exigir(termo in widget, f"eco_da_fala_test.dart sem «{termo}»")

    registro = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/eco_da_fala_test.dart" in registro,
           "test_dart_core.py sem o teste puro do eco da fala")
    pacote = ler(RAIZ / "package.json")
    exigir("python3 tests/test_bloco_206.py" in pacote,
           "package.json sem o contrato do bloco 206 no test:all")
    changelog = ler(RAIZ / "CHANGELOG.md")
    exigir(changelog.startswith("## 3.13.0"),
           "CHANGELOG.md precisa continuar começando em 2.2.0")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_dos_testes()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 206: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 206 — a palavra de ativação que reabre o microfone cala a "
          "fala em andamento uma vez por abertura, e o JARVIS não se ouve.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
