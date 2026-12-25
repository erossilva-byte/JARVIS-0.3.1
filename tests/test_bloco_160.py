#!/usr/bin/env python3
"""Contrato do bloco 160 — Fase 6: confirmação sonora distinta por conjunto.

O que este contrato prende:

1. o desenho da confirmação é regra de núcleo, com JARVIS e ULTRON diferentes
   (`core/confirmacao_ativacao.dart`);
2. o desenho cabe no tempo e não atrasa a escuta;
3. o Android toca a confirmação depois do disparo aceito, antes de abrir o
   microfone, com tom diferente por modo (`KwsForegroundService.kt`);
4. falha de som não impede a escuta;
5. a tela de ativação mostra a confirmação do ULTRON;
6. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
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
    nucleo = ler(LIB / "core" / "confirmacao_ativacao.dart")
    if not nucleo:
        return

    for marca in (
        "class TomDaConfirmacao",
        "class ConfirmacaoDaAtivacao",
        "static const List<TomDaConfirmacao> jarvis",
        "static const List<TomDaConfirmacao> ultron",
        "perfil: 'beep'",
        "perfil: 'alerta'",
        "static List<TomDaConfirmacao> de(Persona persona)",
        "static int duracaoTotal(Persona persona)",
        "static bool distintas()",
        "static bool cabeNoTempo(Persona persona)",
        "static String descricao(Persona persona)",
    ):
        exigir(marca in nucleo,
               f"core/confirmacao_ativacao.dart sem «{marca}»")

    exigir("<= 400" in nucleo,
           "a confirmação precisa de um teto de tempo para não atrasar a escuta")
    exigir("persona == Persona.ultron ? ultron : jarvis" in nucleo,
           "o desenho precisa seguir a persona, sem sorteio")


def contrato_do_android() -> None:
    servico = ler(APP / "android" / "KwsForegroundService.kt")
    if not servico:
        return

    for marca in (
        "import android.media.ToneGenerator",
        "private var tomDeConfirmacao: ToneGenerator?",
        "private fun tocarConfirmacao()",
        "ToneGenerator.TONE_PROP_BEEP",
        "ToneGenerator.TONE_CDMA_ABBR_ALERT",
        'modoAtual(applicationContext) == "ultron"',
        "tomDeConfirmacao?.release()",
    ):
        exigir(marca in servico, f"KwsForegroundService.kt sem «{marca}»")

    # O som vem depois do filtro cruzado (e do locutor, quando ligado) e antes
    # de o microfone ser aberto pelo postDelayed do aceite.
    disparo = servico.find("override fun onDetected(keyword: String) {")
    if disparo >= 0:
        trecho = servico[disparo:]
        pos_filtro = trecho.find("aceitaNoModo(applicationContext, keyword)")
        pos_post = trecho.find("handler.postDelayed(")
        if pos_post > 0:
            trecho = trecho[:pos_post]
        pos_som = trecho.find("tocarConfirmacao()")
        exigir(0 <= pos_filtro < pos_som and pos_post > pos_som,
               "a confirmação precisa vir depois do filtro e antes da escuta")
    else:
        falhas.append("KwsForegroundService.kt sem onDetected")

    # O som nunca pode derrubar a escuta.
    corpo = servico.find("private fun tocarConfirmacao()")
    if corpo >= 0:
        trecho = servico[corpo:corpo + 1200]
        exigir("catch (_: Exception)" in trecho,
               "falha de som precisa ser engolida, não propagada")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "hotword_ultron_card.dart")
    if cartao:
        exigir("ConfirmacaoDaAtivacao.descricao(Persona.ultron)" in cartao,
               "a seção do ULTRON não mostra a confirmação sonora")
        exigir("ValueKey('hotword-ultron-confirmacao')" in cartao,
               "a confirmação do ULTRON não tem chave de teste")
        exigir("import '../core/confirmacao_ativacao.dart';" in cartao,
               "a seção do ULTRON não importa a confirmação")

    cartao_teste = APP / "test" / "hotword_ultron_card_test.dart"
    if cartao_teste.is_file():
        texto = cartao_teste.read_text(encoding="utf-8")
        exigir("hotword-ultron-confirmacao" in texto,
               "o teste da seção não confere a confirmação")
        exigir("um toque curto e grave" in texto,
               "o teste da seção não confere o texto da confirmação")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "confirmacao_ativacao_test.dart"
    exigir(puro.is_file(),
           "tool/confirmacao_ativacao_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("distintas()", "duracaoTotal", "cabeNoTempo",
                      "beep", "alerta", "descricao"):
            exigir(termo in texto,
                   f"confirmacao_ativacao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/confirmacao_ativacao_test.dart" in nucleo,
           "o teste da confirmação não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_160.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 160", "Confirmação sonora por conjunto",
                      "ConfirmacaoDaAtivacao", "tocarConfirmacao",
                      "TONE_CDMA_ABBR_ALERT"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-10_160-confirmacao-sonora-por-conjunto.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("confirmação", "distinta", "ToneGenerator", "limite"):
            exigir(termo in texto, f"relatório 160 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_android()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 160: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 160 — JARVIS faz dois bipes, ULTRON faz um toque curto, "
          "e a falha de som nunca cala a escuta.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
