#!/usr/bin/env python3
"""Contrato do Bloco 190 — sons do takeover por persona.

Fase 5.4 do roteiro: “JARVIS → ULTRON: som sfx_mode_switch + takeover … ULTRON →
JARVIS: mesma estrutura … o JARVIS precisa de dois sons próprios”. Antes deste
bloco os sons do JARVIS não existiam, os do ULTRON também não estavam no APK e
nenhuma tela tocava som na troca.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
ANDROID = APP / "android"
SONS = APP / "assets" / "sons"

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
    nucleo = ler(LIB / "core" / "sons_da_troca.dart")
    if nucleo:
        for marca in (
            "class SonsDaTroca",
            "static const String trocaDeModo = 'sfx_mode_switch.wav';",
            "static const String tomaDeControle = 'sfx_jarvis_takeover.wav';",
            "static const String retomada = 'sfx_jarvis_retake.wav';",
            "static const List<String> disponiveis = [",
            "static bool arquivoDisponivel(String arquivo)",
            "static List<String> emOrdem(PlanoDeTroca plano)",
            "final troca = prontos.where((a) => a == trocaDeModo).toList();",
            "return [...troca, ...proprio];",
        ):
            exigir(marca in nucleo, f"core/sons_da_troca.dart sem «{marca}»")

        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in nucleo,
                   f"o núcleo dos sons não pode usar «{proibido}»")

    plano = ler(LIB / "core" / "troca_persona.dart")
    if plano:
        for marca in (
            "'sfx_mode_switch.wav',",
            "'sfx_jarvis_takeover.wav',",
            "'sfx_jarvis_retake.wav',",
        ):
            exigir(marca in plano, f"troca_persona.dart sem «{marca}»")
        exigir(": const <String>{}" not in plano,
               "os sons do JARVIS ainda entram como indisponíveis")


def contrato_dos_arquivos_e_do_flutter() -> None:
    for nome in (
        "sfx_mode_switch.wav",
        "sfx_jarvis_takeover.wav",
        "sfx_jarvis_retake.wav",
    ):
        arquivo = SONS / nome
        if not arquivo.is_file():
            exigir(False, f"assets/sons/{nome} não existe")
            continue
        dados = arquivo.read_bytes()
        exigir(dados[:4] == b"RIFF" and dados[8:12] == b"WAVE",
               f"assets/sons/{nome} não é WAV")
        exigir(len(dados) > 4000, f"assets/sons/{nome} está vazio demais")
        exigir(len(dados) < 1_000_000,
               f"assets/sons/{nome} é grande demais para o APK")

    pubspec = ler(APP / "pubspec.yaml")
    if pubspec:
        exigir("- assets/sons/" in pubspec,
               "pubspec.yaml não empacota assets/sons/")

    servico = ler(LIB / "services" / "som_da_troca_service.dart")
    if servico:
        for marca in (
            "class SomDaTrocaService",
            "const MethodChannel('com.jarvis.nova/som')",
            "Future<int> tocar(PlanoDeTroca plano) async {",
            "final arquivos = SonsDaTroca.emOrdem(plano);",
            "'tocarTroca', {'arquivos': arquivos}",
            "Future<void> parar() async {",
            "await _canal.invokeMethod<void>('pararTroca');",
            "on MissingPluginException {",
        ):
            exigir(marca in servico, f"som_da_troca_service.dart sem «{marca}»")

    tela = ler(LIB / "services" / "takeover_page.dart")
    if tela:
        for marca in (
            "import 'som_da_troca_service.dart';",
            "unawaited(const SomDaTrocaService().tocar(widget.plano));",
            "unawaited(const SomDaTrocaService().parar());",
        ):
            exigir(marca in tela, f"takeover_page.dart sem «{marca}»")
        exigir(tela.count("unawaited(const SomDaTrocaService().parar());") == 2,
               "a tela precisa parar o som ao pular e ao fechar")


def contrato_do_android() -> None:
    som = ler(ANDROID / "JarvisSonsDaTroca.kt")
    if som:
        for marca in (
            "object JarvisSonsDaTroca",
            'private val PERMITIDOS = setOf(',
            '"sfx_mode_switch.wav",',
            '"sfx_jarvis_takeover.wav",',
            '"sfx_jarvis_retake.wav",',
            "fun seguro(arquivo: String): Boolean",
            "fun tocar(context: Context, arquivos: List<String>): Int",
            '"flutter_assets/assets/sons/$arquivo"',
            "fun parar()",
            "player.setOnCompletionListener {",
        ):
            exigir(marca in som, f"JarvisSonsDaTroca.kt sem «{marca}»")

    atividade = ler(ANDROID / "MainActivity.kt")
    if atividade:
        for marca in (
            'const val CANAL_SOM = "com.jarvis.nova/som"',
            'MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_SOM)',
            '"tocarTroca" -> {',
            'call.argument<List<String>>("arquivos")',
            "JarvisSonsDaTroca.tocar(this, arquivos)",
            '"pararTroca" -> {',
            "JarvisSonsDaTroca.parar()",
        ):
            exigir(marca in atividade, f"MainActivity.kt sem «{marca}»")

    preparador = ler(APP / "tool" / "prepare_android_sistema.py")
    if preparador:
        faltando = [a.name for a in sorted(ANDROID.glob("*.kt"))
                    if f'ANDROID / "{a.name}"' not in preparador]
        exigir(not faltando,
               "prepare_android_sistema.py não copia: " + ", ".join(faltando))


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "sons_da_troca_test.dart")
    if puro:
        for termo in (
            "três sons empacotados",
            "arquivo fora da lista não é aceito",
            "caminho com .. não é aceito",
            "os sons do ULTRON estão disponíveis",
            "os sons do JARVIS estão disponíveis",
            "ULTRON: a troca de modo toca primeiro",
            "JARVIS: o som de retomada toca depois",
            "plano sem sons não toca nada",
            "som marcado indisponível ou fora da lista não toca",
            "um só som disponível sai só ele",
        ):
            exigir(termo in puro, f"sons_da_troca_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/sons_da_troca_test.dart" in nucleo,
           "o teste dos sons não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_190.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 190", "sons_da_troca", "SomDaTrocaService",
                      "JarvisSonsDaTroca"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_190-sons-do-takeover.md")
    if relatorio:
        for termo in ("Fase 5.4", "sfx_jarvis_retake", "ULTRON", "Limites",
                      "MediaPlayer"):
            exigir(termo in relatorio, f"relatório 190 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_dos_arquivos_e_do_flutter()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 190: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 190 — os três sons do takeover estão no APK, o JARVIS tem "
          "os seus dois e a tela toca a troca de modo antes do som da persona.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
