#!/usr/bin/env python3
"""Contrato do Bloco 198 — silenciar por 15/30/60 min pela pílula.

O roteiro (Fase 4, sugestões extras) pede “silenciar por 15/30/60 min”. O botão
de silêncio comum só zera o volume até alguém desmutar. Este bloco liga:

1. `core/silencio_temporizado.dart` com as três opções, a frase de cada botão
   (“silencia por N minutos”) e a leitura do pedido falado (minutos ou horas,
   com negação e “silencia a música” de fora);
2. `InterpretadorComandos` reconhece o silêncio simples (“silencia”) e o
   temporizado, mandando `duracaoMinutos` ao Android;
3. `JarvisComandos.volume` zera o volume, guarda o volume anterior e agenda a
   volta;
4. o painel da pílula ganha a linha “Silenciar por 15 min · 30 min · 1 h” e
   `AcaoDaPilula` traduz os ids para a frase que o executor entende.
"""
from __future__ import annotations

import json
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
    silencio = ler(LIB / "core" / "silencio_temporizado.dart")
    if silencio:
        for marca in (
            "const List<int> opcoesDeSilencioMin = [15, 30, 60];",
            "String rotuloDoSilencio(int minutos)",
            "String pedidoDeSilencioTemporizado(int minutos)",
            "'silencia por $minutos minutos';",
            "int? minutosDeSilencioDoPedido(String texto)",
            "Lexico.limpar(texto)",
            "class SilencioTemporizado",
            "DateTime get fim => inicio.add(Duration(minutes: minutos));",
            "bool estaAtivo(DateTime agora) => agora.isBefore(fim);",
            "Duration restante(DateTime agora)",
            "static SilencioTemporizado? dePedido(",
            "Map<String, Object?> paraMapa()",
            "static SilencioTemporizado? deMapa(Object? dados)",
        ):
            exigir(marca in silencio, f"silencio_temporizado.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in silencio,
                   f"o núcleo do silêncio temporizado não pode usar «{proibido}»")

    comandos = ler(LIB / "core" / "comandos_android.dart")
    if comandos:
        for marca in (
            "import 'silencio_temporizado.dart';",
            "const ComandoVolume({this.percentual, this.delta, this.duracaoMinutos});",
            "final int? duracaoMinutos;",
            "bool get temporizado =>",
            "'silenciar por $duracaoMinutos minutos'",
            "final minutosDeSilencio = minutosDeSilencioDoPedido(original);",
            "return ComandoVolume(percentual: 0, duracaoMinutos: minutosDeSilencio);",
            "(?:silencia|silencie)",
            "return const ComandoVolume(percentual: 0);",
        ):
            exigir(marca in comandos, f"comandos_android.dart sem «{marca}»")
        exigir(comandos.index("minutosDeSilencioDoPedido(original)") <
               comandos.index("final numero ="),
               "o silêncio temporizado precisa ser lido antes do número de volume")

    servico = ler(LIB / "services" / "comandos_android_service.dart")
    if servico:
        for marca in (
            "ComandoVolume(:final percentual, :final delta, :final duracaoMinutos)",
            "if (duracaoMinutos != null) 'duracaoMinutos': duracaoMinutos,",
        ):
            exigir(marca in servico,
                   f"comandos_android_service.dart sem «{marca}»")


def contrato_da_pilula() -> None:
    acoes = ler(LIB / "core" / "acoes_da_pilula.dart")
    if acoes:
        for marca in (
            "import 'silencio_temporizado.dart';",
            "static const List<String> idsDoSilencioTemporizado = [",
            "'silenciar15',",
            "'silenciar30',",
            "'silenciar60',",
            "case 'silenciar15':",
            "case 'silenciar30':",
            "case 'silenciar60':",
            "frase: pedidoDeSilencioTemporizado(minutos),",
            "Botões “15/30/60 min” do painel expandido (bloco 198)",
        ):
            exigir(marca in acoes, f"acoes_da_pilula.dart sem «{marca}»")

    ilha = ler(APP / "android" / "JarvisIlha.kt")
    if ilha:
        for marca in (
            "painel?.addView(linhaDeSilencioTemporizado(base))",
            "private fun linhaDeSilencioTemporizado(base: Context): LinearLayout",
            'text = "Silenciar por"',
            "for (minutos in listOf(15, 30, 60))",
            'aoAcao?.invoke("silenciar$minutos")',
        ):
            exigir(marca in ilha, f"JarvisIlha.kt sem «{marca}»")
        if 'painel?.addView(linhaDeBotoes(base))' in ilha:
            exigir(ilha.index("painel?.addView(linhaDeBotoes(base))") <
                   ilha.index("painel?.addView(linhaDeSilencioTemporizado(base))"),
                   "a linha de silêncio temporizado fica depois dos quatro botões")
        else:
            exigir(False, "JarvisIlha.kt sem a linha dos quatro botões")

    comandos = ler(APP / "android" / "JarvisComandos.kt")
    if comandos:
        for marca in (
            'private var silencioAnterior: Pair<Int, Int>? = null',
            "private val fimDoSilencio = Runnable {",
            "audio.setStreamVolume(pendente.first, pendente.second, 0)",
            'call.argument<Int>("duracaoMinutos")',
            "duracaoMinutos: Int?,",
            "handler.removeCallbacks(fimDoSilencio)",
            "if (prazo > 0 && lido == 0) {",
            "silencioAnterior = canal to atual",
            "handler.postDelayed(fimDoSilencio, prazo * 60_000L)",
            '"Volume silenciado por $prazo minutos. $voltaTexto"',
        ):
            exigir(marca in comandos, f"JarvisComandos.kt sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "silencio_temporizado_test.dart")
    if puro:
        for termo in (
            "a pílula oferece 15, 30 e 60 minutos",
            "rótulo de 60 minutos vira 1 h",
            "frase de 15 minutos",
            "abreviação min é aceita",
            "sem unidade não é temporizado",
            "silenciar por 30 minutos",
            "não silencia por 15 minutos",
            "o silêncio zera o volume",
            "o prazo é 15 minutos",
            "resumo do silêncio temporizado",
            "silencia a música continua indo para a pausa da música",
            "fim do silêncio",
            "quanto falta no meio do prazo",
            "paraMapa/deMapa preservam minutos e início",
        ):
            exigir(termo in puro, f"silencio_temporizado_test.dart sem «{termo}»")

    comandos = ler(APP / "tool" / "comandos_android_test.dart")
    if comandos:
        for termo in (
            "silencia vira volume zero",
            "silêncio temporizado de 15 minutos",
            "volume absoluto, relativo, mudo e silêncio temporizado",
            "'silencia a música',",
            "'não silencia por 15 minutos',",
        ):
            exigir(termo in comandos,
                   f"comandos_android_test.dart sem «{termo}»")

    pilula = ler(APP / "tool" / "acoes_da_pilula_test.dart")
    if pilula:
        for termo in (
            "os três botões de silêncio temporizado",
            "botão 15 min vira a frase de 15 minutos",
            "botão 30 min vira a frase de 30 minutos",
            "botão 60 min vira a frase de 60 minutos",
        ):
            exigir(termo in pilula,
                   f"acoes_da_pilula_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "acoes_da_pilula_service_test.dart")
    if widget:
        for termo in (
            "botão de silêncio temporizado manda o prazo ao Android e fala o relato",
            "silenciar15",
            "silencia por 15 minutos",
            "arguments['duracaoMinutos'], 15",
            "Volume silenciado por 15 minutos.",
        ):
            exigir(termo in widget,
                   f"acoes_da_pilula_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/silencio_temporizado_test.dart" in nucleo,
           "o teste do silêncio temporizado não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_198.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 198", "silencio_temporizado.dart",
                      "minutosDeSilencioDoPedido", "Silenciar por",
                      "duracaoMinutos"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-16_198-silenciar-por-15-30-60-min.md")
    if relatorio:
        for termo in ("Fase 4", "silenciar por 15/30/60", "limites",
                      "Limites", "duracaoMinutos"):
            exigir(termo in relatorio, f"relatório 198 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_da_pilula()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 198: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 198 — silenciar por 15/30/60 min pela pílula zera o "
          "volume, guarda o anterior e agenda a volta no Android.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
