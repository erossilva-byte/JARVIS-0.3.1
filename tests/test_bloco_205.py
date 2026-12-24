#!/usr/bin/env python3
"""Contrato do Bloco 205 — estado de áudio falando/ouvindo na pílula.

O roteiro (Fase 4, conteúdo da pílula) pede “estado de áudio: mudo / falando /
ouvindo / tocando música”. Até o bloco 194 a leitura só produzia “tocando” ou
“quieto”; `falando` e `ouvindo` existiam no enum e nunca eram ligados:

1. `core/audio_da_pilula.dart` decide a prioridade falando > ouvindo > tocando
   > silêncio;
2. `core/leitura_da_pilula.dart` usa a regra com as fontes de fala e captura;
3. `services/fala_jarvis.dart` mantém o estado `falando` real durante a fala e
   avisa quando começa e termina (inclusive em `parar`);
4. `services/kws_controller.dart` mantém `capturando` do acordar até o
   resultado/erro do comando e espelha no `EstadoVoz.microfoneAberto`;
5. `services/pilula_service.dart` lê os dois estados, passa à leitura e pede
   atualização imediata quando a fala ou a captura mudam.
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
    audio = ler(LIB / "core" / "audio_da_pilula.dart")
    if audio:
        for marca in (
            "EstadoDeAudio audioDaPilula({",
            "required bool falando,",
            "required bool ouvindo,",
            "required bool tocando,",
            "if (falando) return EstadoDeAudio.falando;",
            "if (ouvindo) return EstadoDeAudio.ouvindo;",
            "if (tocando) return EstadoDeAudio.tocando;",
            "return EstadoDeAudio.silencio;",
        ):
            exigir(marca in audio, f"audio_da_pilula.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http", "shared_preferences"):
            exigir(proibido not in audio,
                   f"o núcleo do áudio não pode usar «{proibido}»")
        for proibido in ("DateTime.now", "import 'dart:io'"):
            exigir(proibido not in audio,
                   f"o núcleo do áudio não pode depender de «{proibido}»")

    leitura = ler(LIB / "core" / "leitura_da_pilula.dart")
    if leitura:
        for marca in (
            "import 'audio_da_pilula.dart';",
            "bool falando = false,",
            "bool ouvindo = false,",
            "final audio = audioDaPilula(",
            "return audio == leitura.audio ? leitura : leitura.trocarAudio(audio);",
            "LeituraDaPilula trocarAudio(EstadoDeAudio novo) => LeituraDaPilula(",
        ):
            exigir(marca in leitura, f"leitura_da_pilula.dart sem «{marca}»")


def contrato_dos_servicos() -> None:
    fala = ler(LIB / "services" / "fala_jarvis.dart")
    if fala:
        for marca in (
            "static int _falasAtivas = 0;",
            "static bool get falando => _falasAtivas > 0;",
            "static void Function()? aoMudarFala;",
            "static void _entrarNaFala() {",
            "static void _sairDaFala() {",
            "static void reiniciarFalaParaTeste() {",
            "_entrarNaFala();",
            "_sairDaFala();",
            "// A fala interrompida deixa de estar “falando” na pílula agora.",
        ):
            exigir(marca in fala, f"fala_jarvis.dart sem «{marca}»")
        exigir(fala.count("_entrarNaFala();") >= 2,
               "as duas falas (falar e falarEmFluxo) marcam o estado falando")
        exigir(fala.count("_sairDaFala();") >= 2,
               "as duas falas limpam o estado falando no finally")

    kws = ler(LIB / "services" / "kws_controller.dart")
    if kws:
        for marca in (
            "import '../core/estado_voz.dart';",
            "bool _capturando = false;",
            "bool get capturando => _capturando;",
            "void _definirCaptura(bool valor) {",
            "EstadoVoz.microfoneAberto = valor;",
            "_definirCaptura(true);",
            "_definirCaptura(false);",
            "_definirCaptura(event.message.toLowerCase().contains('ouvindo'));",
        ):
            exigir(marca in kws, f"kws_controller.dart sem «{marca}»")

    pilula = ler(LIB / "services" / "pilula_service.dart")
    if pilula:
        for marca in (
            "import '../core/estado_voz.dart';",
            "import 'fala_jarvis.dart';",
            "bool Function()? falando,",
            "bool Function()? ouvindo,",
            "_falando = falando ?? (() => FalaJarvis.falando),",
            "_ouvindo = ouvindo ?? (() => EstadoVoz.microfoneAberto),",
            "final bool Function() _falando;",
            "final bool Function() _ouvindo;",
            "falando: _falando(),",
            "ouvindo: _ouvindo(),",
            "FalaJarvis.aoMudarFala = _aoMudarFala;",
            "jarvisKwsController.addListener(_aoMudarEscuta);",
            "void _aoMudarFala() {",
            "void _aoMudarEscuta() {",
            "if (FalaJarvis.aoMudarFala == _aoMudarFala) FalaJarvis.aoMudarFala = null;",
            "jarvisKwsController.removeListener(_aoMudarEscuta);",
        ):
            exigir(marca in pilula, f"pilula_service.dart sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "audio_da_pilula_test.dart")
    if puro:
        for termo in (
            "falando vence ouvindo e música",
            "ouvindo vence a música tocando",
            "tocando quando só há música",
            "silêncio quando nada acontece",
            "a leitura passa falando mesmo com música",
            "retrato escreve falando",
            "retrato escreve ouvindo",
            "mudar o áudio de silêncio para falando reenvia o retrato",
        ):
            exigir(termo in puro, f"audio_da_pilula_test.dart sem «{termo}»")
        for proibido in ("package:flutter/", "MethodChannel", "http"):
            exigir(proibido not in puro,
                   f"o teste puro do áudio não pode usar «{proibido}»")

    widget = ler(APP / "test" / "audio_da_pilula_test.dart")
    if widget:
        for termo in (
            "FalaJarvis marca falando durante a fala e avisa ao começar e acabar",
            "parar a fala zera o estado falando na hora",
            "KwsController marca capturando do acordar até o resultado do comando",
            "pílula mostra falando e ouvindo por cima da música",
            "expect(FalaJarvis.falando, isTrue,",
            "expect(EstadoVoz.microfoneAberto, isTrue);",
            "expect(soMusica.audio, EstadoDeAudio.tocando);",
        ):
            exigir(termo in widget,
                   f"audio_da_pilula_test.dart sem «{termo}»")

    registro = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/audio_da_pilula_test.dart" in registro,
           "test_dart_core.py sem o teste puro do áudio da pílula")
    pacote = ler(RAIZ / "package.json")
    exigir("python3 tests/test_bloco_205.py" in pacote,
           "package.json sem o contrato do bloco 205 no test:all")
    changelog = ler(RAIZ / "CHANGELOG.md")
    exigir(changelog.startswith("## 3.15.0"),
           "CHANGELOG.md precisa continuar começando em 2.2.0")


def main() -> int:
    contrato_do_nucleo()
    contrato_dos_servicos()
    contrato_dos_testes()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 205: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 205 — a pílula mostra falando, ouvindo, tocando ou quieto "
          "a partir da fala real, da captura do comando e da sessão de mídia.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
