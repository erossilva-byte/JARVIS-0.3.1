#!/usr/bin/env python3
"""Contrato do Bloco 197 — “parar tudo” cancela fala, música e automação.

O roteiro (Fase 4, botão “parar tudo”) e o léxico já tinham a frase “parar
tudo” como intenção `parar`, mas nenhum executor a cumpria. Este bloco liga:

1. `core/parar_tudo.dart` reconhece o pedido global (sem roubar “para a
   automação”, “para a música” ou “não para tudo”), monta o plano pelo estado
   da música e devolve a frase honesta do que parou ou falhou;
2. `TarefasDaVoz` executa: cala a fala, pausa a música só quando a sessão está
   tocando e cancela a automação de tela, com injetores para teste;
3. a tela de conversa passa a calar a própria fala;
4. o painel da pílula ganha o botão “Parar tudo”, que vira a frase “para tudo”.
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
    parar = ler(LIB / "core" / "parar_tudo.dart")
    if parar:
        for marca in (
            "bool pedidoDePararTudo(String texto)",
            "import 'lexico.dart';",
            "Lexico.limpar(texto)",
            r"r'\b(?:para|parar|pare|cancela|cancelar|cancele)\s+tudo\b'",
            "class PlanoDoParar",
            "factory PlanoDoParar.de({required bool musicaTocando})",
            "fala: true,",
            "musica: musicaTocando,",
            "automacao: true,",
            "String relatarPararTudo(",
            "Tudo parado: ${parou.join(', ')}.",
            "Nada estava rodando para parar.",
        ):
            exigir(marca in parar, f"parar_tudo.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in parar,
                   f"o núcleo do parar tudo não pode usar «{proibido}»")


def contrato_do_servico() -> None:
    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if tarefas:
        for marca in (
            "import '../core/acessibilidade.dart';",
            "import '../core/parar_tudo.dart';",
            "import 'acessibilidade_service.dart';",
            "import 'fala_jarvis.dart';",
            "Future<bool> Function()? pararFala,",
            "Future<bool> Function()? pararAutomacao,",
            "_pararFala = pararFala ?? _pararFalaPadrao,",
            "_pararAutomacao = pararAutomacao ?? _pararAutomacaoPadrao,",
            "static Future<bool> _pararFalaPadrao() async",
            "await FalaJarvis().parar();",
            "static Future<bool> _pararAutomacaoPadrao() async",
            "if (!await tela.consentido()) return true;",
            "final resposta = await tela.executar(const PararAutomacao());",
            "if (pedidoDePararTudo(texto)) return _pararTudo();",
            "Future<ResultadoTarefa> _pararTudo() async",
            "final plano = PlanoDoParar.de(musicaTocando: musicaTocando);",
            "await _aparelho.spotify(const PedidoSpotify(AcaoSpotify.pausar));",
            "mensagem: relatarPararTudo(",
        ):
            exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")
        exigir(tarefas.index("pedidoDePararTudo(texto)") <
               tarefas.index("final daMemoria = await _memoria(texto);"),
               "“para tudo” precisa ser reconhecido antes da memória e da rotina")

    tela = ler(LIB / "services" / "voice_conversation_page.dart")
    if tela:
        for marca in (
            "TarefasDaVoz(pararFala: () async {",
            "await _fala.parar();",
            "return true;",
        ):
            exigir(marca in tela,
                   f"voice_conversation_page.dart sem «{marca}»")


def contrato_da_pilula() -> None:
    acoes = ler(LIB / "core" / "acoes_da_pilula.dart")
    if acoes:
        for marca in (
            "case 'pararTudo':",
            "frase: 'para tudo',",
            "Botão “Parar tudo” do painel expandido (bloco 197).",
        ):
            exigir(marca in acoes, f"acoes_da_pilula.dart sem «{marca}»")

    ilha = ler(APP / "android" / "JarvisIlha.kt")
    if ilha:
        for marca in (
            'text = "Parar tudo"',
            'aoAcao?.invoke("pararTudo")',
            'text = "Desligar a pílula"',
        ):
            exigir(marca in ilha, f"JarvisIlha.kt sem «{marca}»")
        exigir(ilha.index('aoAcao?.invoke("pararTudo")') <
               ilha.index('text = "Desligar a pílula"'),
               "o botão Parar tudo fica antes de Desligar a pílula no painel")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "parar_tudo_test.dart")
    if puro:
        for termo in (
            "» é pedido de parar tudo",
            "» não é pedido de parar tudo",
            "'para a automação',",
            "'não para tudo',",
            "alvos do plano sem música",
            "alvos do plano com música",
            "plano sem alvos é vazio",
            "tudo parada cita os três alvos",
            "sem música não cita música",
            "falha da automação aparece nomeada",
            "nada parado não finge sucesso",
            "plano vazio diz que nada estava rodando",
        ):
            exigir(termo in puro, f"parar_tudo_test.dart sem «{termo}»")

    pilula = ler(APP / "tool" / "acoes_da_pilula_test.dart")
    if pilula:
        for termo in (
            "pararTudo vira comando",
            "botão Parar tudo usa a frase que o executor entende",
            "'para tudo'",
        ):
            exigir(termo in pilula,
                   f"acoes_da_pilula_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "tarefas_execucao_test.dart")
    if widget:
        for termo in (
            "para tudo cala a fala, pausa a música e para a automação",
            "para tudo com música parada não manda pausa ao player",
            "falha em um alvo aparece no relato e zera o ok",
            "“para a automação” não é “para tudo”",
            "Tudo parado: fala, música, automação.",
            "AcaoSpotify.pausar",
        ):
            exigir(termo in widget,
                   f"tarefas_execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/parar_tudo_test.dart" in nucleo,
           "o teste do parar tudo não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_197.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 197", "parar_tudo.dart", "pedidoDePararTudo",
                      "relatarPararTudo", "Parar tudo"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_197-parar-tudo.md")
    if relatorio:
        for termo in ("Fase 4", "parar tudo", "fala", "música",
                      "automação", "Limites"):
            exigir(termo in relatorio, f"relatório 197 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_da_pilula()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 197: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 197 — “para tudo” cala a fala, pausa a música só se ela "
          "está tocando e cancela a automação, pela voz e pela pílula.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
