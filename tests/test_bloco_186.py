#!/usr/bin/env python3
"""Contrato do Bloco 186 — a notificação do serviço fala a persona em vigor.

Fase 5.3 do roteiro: trocar de modo troca tudo, inclusive a notificação do
serviço em segundo plano. Antes deste bloco o aviso dizia “JARVIS ativo” mesmo
com o ULTRON no comando. As frases moram no núcleo Dart e no objeto Kotlin, e
este contrato confere que os dois lados não divergem.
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
    nucleo = ler(LIB / "core" / "textos_do_servico.dart")
    if nucleo:
        for marca in (
            "class TextosDoServico",
            "final String nomeApp;",
            "final String tituloAtivo;",
            "final String ouvindo;",
            "final String pedido;",
            "final String naoEntendi;",
            "final String confirmarToque;",
            "final String agindoNaTela;",
            "final String abrindoPrefixo;",
            "String abrindo(String alvo)",
            "Map<String, String> paraMapa()",
            "static const jarvis = TextosDoServico(",
            "static const ultron = TextosDoServico(",
            "static TextosDoServico doModo(String modo)",
        ):
            exigir(marca in nucleo, f"core/textos_do_servico.dart sem «{marca}»")

        for frase in (
            "J.A.R.V.I.S. Nova",
            "JARVIS ativo",
            "JARVIS ativo · ouvindo sua pergunta ou comando",
            "Pergunte ou dê um comando…",
            "Não entendi. Fale de novo, por favor…",
            "Confirme o toque: diga confirmar ou cancelar.",
            "Agindo na tela…",
            "ULTRON",
            "ULTRON no comando",
            "ULTRON no comando · ouvindo",
            "Diga o comando.",
            "Não entendi. Repita.",
            "Confirme: confirmar ou cancelar.",
            "Agindo na tela.",
        ):
            exigir(frase in nucleo, f"núcleo sem a frase «{frase}»")

        exigir("por favor" not in nucleo.split("static const ultron")[1],
               "os textos do ULTRON não podem pedir por favor")
        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in nucleo,
                   f"o núcleo dos textos não pode usar «{proibido}»")


def contrato_do_android() -> None:
    textos = ler(ANDROID / "JarvisTextosDoModo.kt")
    if textos:
        for marca in (
            "object JarvisTextosDoModo",
            'CHAVE_PERSONA = "flutter.jarvis.persona.modo"',
            "fun ehUltron(context: Context): Boolean",
            "fun nomeApp(context: Context): String",
            "fun tituloAtivo(context: Context): String",
            "fun ouvindo(context: Context): String",
            "fun pedido(context: Context): String",
            "fun naoEntendi(context: Context): String",
            "fun confirmarToque(context: Context): String",
            "fun agindoNaTela(context: Context): String",
            "fun abrindo(context: Context, alvo: String): String",
        ):
            exigir(marca in textos, f"JarvisTextosDoModo.kt sem «{marca}»")

        # As frases do Android são as mesmas do núcleo Dart.
        nucleo = ler(LIB / "core" / "textos_do_servico.dart")
        for frase in (
            "J.A.R.V.I.S. Nova",
            "JARVIS ativo",
            "JARVIS ativo · ouvindo sua pergunta ou comando",
            "Pergunte ou dê um comando…",
            "Não entendi. Fale de novo, por favor…",
            "Confirme o toque: diga confirmar ou cancelar.",
            "Agindo na tela…",
            "ULTRON no comando",
            "ULTRON no comando · ouvindo",
            "Diga o comando.",
            "Não entendi. Repita.",
            "Confirme: confirmar ou cancelar.",
            "Agindo na tela.",
        ):
            exigir(frase in textos, f"JarvisTextosDoModo.kt sem «{frase}»")
            exigir(frase in nucleo, f"núcleo sem a frase que o Android usa: «{frase}»")

    servico = ler(ANDROID / "KwsForegroundService.kt")
    if servico:
        for marca in (
            "JarvisTextosDoModo.ouvindo(this)",
            "JarvisTextosDoModo.tituloAtivo(this)",
            "JarvisTextosDoModo.pedido(this)",
            "JarvisTextosDoModo.naoEntendi(this",
            "JarvisTextosDoModo.confirmarToque(this)",
            "JarvisTextosDoModo.agindoNaTela(this)",
            "JarvisTextosDoModo.abrindo(this,",
            "JarvisTextosDoModo.nomeApp(this)",
        ):
            exigir(marca in servico, f"KwsForegroundService.kt sem «{marca}»")

        exigir('avisarAtivo("JARVIS ativo"' not in servico,
               "o aviso ainda tem o título JARVIS fixo")
        exigir('"JARVIS ativo · ouvindo' not in servico,
               "a notificação ainda tem o texto JARVIS fixo")
        exigir('.setContentTitle("J.A.R.V.I.S. Nova")' not in servico,
               "a notificação fixa ainda tem o nome JARVIS fixo")

    preparador = ler(APP / "tool" / "prepare_android_sistema.py")
    if preparador:
        faltando = [a.name for a in sorted(ANDROID.glob("*.kt"))
                    if f'ANDROID / "{a.name}"' not in preparador]
        exigir(not faltando,
               "prepare_android_sistema.py não copia: " + ", ".join(faltando))


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "textos_do_servico_test.dart")
    if puro:
        for termo in (
            "título ativo do JARVIS",
            "notificação do ULTRON é curta",
            "ULTRON não pede por favor",
            "ULTRON não menciona o JARVIS nos textos do serviço",
            "JARVIS não menciona o ULTRON nos textos do serviço",
            "modo desconhecido cai no JARVIS",
            "alvo vazio não quebra a frase",
        ):
            exigir(termo in puro, f"textos_do_servico_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/textos_do_servico_test.dart" in nucleo,
           "o teste dos textos não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_186.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 186", "textos_do_servico", "JarvisTextosDoModo",
                      "notificação"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_186-notificacao-do-servico-por-persona.md")
    if relatorio:
        for termo in ("Fase 5.3", "notificação", "ULTRON", "Limites",
                      "JarvisTextosDoModo"):
            exigir(termo in relatorio, f"relatório 186 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 186: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 186 — a notificação e os avisos do serviço falam a persona "
          "em vigor, com as mesmas frases no Dart e no Android.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
