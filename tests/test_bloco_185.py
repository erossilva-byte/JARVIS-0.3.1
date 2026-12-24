#!/usr/bin/env python3
"""Contrato do Bloco 185 — a voz do aparelho só fica iniciada quando precisa.

Fase 3 do roteiro: com a voz externa ligada e funcionando, o `TextToSpeech` do
aparelho é desligado e só volta quando a voz local for realmente usada. A
decisão é do núcleo puro; o Android obedece e o Flutter aplica depois de cada
fala externa.
"""
from __future__ import annotations

import json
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
    nucleo = ler(LIB / "core" / "voz_de_reserva.dart")
    if nucleo:
        for marca in (
            "enum PapelDaVozDoAparelho",
            "principal,",
            "reserva,",
            "class DecisaoDaReserva",
            "final bool liberar;",
            "DecisaoDaReserva decidirReservaDaVoz({",
            "required bool externaPronta,",
            "required bool externaFalou,",
            "required bool externaDesistiu,",
            "required bool microfoneAberto,",
            "if (!externaPronta) {",
            "if (externaDesistiu) {",
            "if (microfoneAberto) {",
            "if (externaFalou) {",
            "String resumoDaReserva(DecisaoDaReserva decisao)",
        ):
            exigir(marca in nucleo, f"core/voz_de_reserva.dart sem «{marca}»")

        # A ordem das regras importa: prazo vencido vence microfone aberto.
        exigir(
            nucleo.find("if (externaDesistiu) {")
            < nucleo.find("if (microfoneAberto) {")
            < nucleo.find("if (externaFalou) {"),
            "as regras da reserva estão fora de ordem",
        )
        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in nucleo,
                   f"o núcleo da reserva não pode usar «{proibido}»")


def contrato_do_android() -> None:
    voz = ler(ANDROID / "JarvisVoz.kt")
    if voz:
        for marca in (
            "private fun garantirMotor(): Boolean",
            "if (tts != null) return true",
            "fun liberarMotor(): Boolean",
            "if (tts == null) return false",
            "motorEmUso = \"\"",
            "temPortugues = false",
            "vozEscolhida = \"\"",
        ):
            exigir(marca in voz, f"JarvisVoz.kt sem «{marca}»")

        # O motor nasce em garantirMotor, não no init.
        criacao = "tts = TextToSpeech(appContext, this, motorEscolhido.ifBlank { null })"
        exigir(voz.count(criacao) == 1,
               "o TextToSpeech deve nascer só em garantirMotor")
        exigir(voz.find("private fun garantirMotor(): Boolean")
               < voz.find(criacao),
               "garantirMotor precisa criar o TextToSpeech")
        for uso in ("fun falarEmFila(", "fun falar(", "fun status()"):
            trecho = voz.find(uso)
            exigir(trecho >= 0, f"JarvisVoz.kt perdeu «{uso}»")
            if trecho >= 0:
                exigir("garantirMotor()" in voz[trecho:trecho + 700],
                       f"«{uso}» não garante o motor antes de usar")

        # O status continua com as chaves antigas.
        for marca in ('"available" to (tts != null),', '"ready" to pronto,',
                      '"engine" to motorEmUso,', '"motorPreferido" to motorPreferido,',
                      '"motorEmUso" to motorEmUso,', '"motores" to JarvisMotorDeVoz.instalados'):
            exigir(marca in voz, f"JarvisVoz.status perdeu «{marca}»")

    atividade = ler(ANDROID / "MainActivity.kt")
    if atividade:
        for marca in (
            '"liberarMotor" -> result.success(voz?.liberarMotor() == true)',
            '"aplicarPersona" -> result.success(voz?.aplicarPersona() == true)',
        ):
            exigir(marca in atividade, f"MainActivity.kt sem «{marca}»")

    preparador = ler(APP / "tool" / "prepare_android_sistema.py")
    if preparador:
        faltando = [a.name for a in sorted(ANDROID.glob("*.kt"))
                    if f'ANDROID / "{a.name}"' not in preparador]
        exigir(not faltando,
               "prepare_android_sistema.py não copia: " + ", ".join(faltando))


def contrato_do_flutter() -> None:
    ponte = ler(LIB / "services" / "voz_jarvis.dart")
    if ponte:
        for marca in (
            "Future<bool> liberarMotor() async {",
            "channel.invokeMethod<bool>('liberarMotor')",
        ):
            exigir(marca in ponte, f"voz_jarvis.dart sem «{marca}»")

    fala = ler(LIB / "services" / "fala_jarvis.dart")
    if fala:
        for marca in (
            "import '../core/voz_de_reserva.dart';",
            "Future<void> _liberarLocalSeReserva() async {",
            "decidirReservaDaVoz(",
            "await _local.liberarMotor();",
        ):
            exigir(marca in fala, f"fala_jarvis.dart sem «{marca}»")
        exigir(fala.count("await _liberarLocalSeReserva();") == 2,
               "a reserva precisa ser aplicada na fala e no fluxo")
        exigir(
            fala.find("await _falarExterna(limpo, fluxo: false)")
            < fala.find("await _liberarLocalSeReserva();"),
            "a reserva é aplicada antes de a voz externa falar",
        )


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "voz_de_reserva_test.dart")
    if puro:
        for termo in (
            "com a voz externa falando o motor é liberado",
            "sem voz externa o motor não é desligado",
            "depois do prazo o motor do aparelho fica",
            "com o microfone aberto o motor não é desligado",
            "prazo vencido nunca desliga o motor do aparelho",
            "sem voz externa o motor nunca é desligado",
        ):
            exigir(termo in puro, f"voz_de_reserva_test.dart sem «{termo}»")

    fala = ler(APP / "test" / "fala_jarvis_test.dart")
    if fala:
        for termo in (
            "int liberacoes = 0;",
            "Future<bool> liberarMotor() async {",
            "com a voz externa falando o motor do aparelho é desligado",
            "sem voz externa o motor do aparelho não é desligado",
            "quando a externa falha o motor do aparelho fica ligado",
            "no fluxo, a externa falando também libera o motor local",
        ):
            exigir(termo in fala, f"fala_jarvis_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/voz_de_reserva_test.dart" in nucleo,
           "o teste da reserva não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_185.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 185", "voz_de_reserva", "liberarMotor", "reserva"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_185-voz-do-aparelho-como-reserva.md")
    if relatorio:
        for termo in ("Fase 3", "TextToSpeech", "reserva", "Limites",
                      "decidirReservaDaVoz"):
            exigir(termo in relatorio, f"relatório 185 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_android()
    contrato_do_flutter()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 185: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 185 — a voz do aparelho só fica iniciada quando precisa e "
          "volta sozinha quando a voz externa falha.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
