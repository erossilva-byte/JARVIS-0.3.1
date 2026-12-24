#!/usr/bin/env python3
"""Contrato do Bloco 207 — negação e correção na conversa (Fase 2, item 5).

`lerCorrecao` existia e não era chamado por ninguém. O bloco o liga à conversa
por uma porta segura:

1. `core/correcao_na_conversa.dart` só aceita frases curtas de cancelamento,
   pedido puro de repetição e correção que começa pelo marcador; comandos como
   “cancela a música” e “toca de novo” continuam seguindo o caminho normal;
2. `voice_conversation_page.dart` chama `lerCorrecaoDaConversa` antes dos
   comandos e do provedor: com toque pendente cancela pelo `_cancelarToque`;
   sem pendência avisa; “de novo” repete a última resposta; “era pra Ana”
   corrige o destino e pede o pedido de novo.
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
    core = ler(LIB / "core" / "correcao_na_conversa.dart")
    if core:
        for marca in (
            "enum AcaoDaCorrecao {",
            "cancelarPendente,",
            "nadaParaCancelar,",
            "repetirResposta,",
            "corrigirDestino,",
            "class CorrecaoDaConversa {",
            "String frase({String? ultimaResposta})",
            "'Cancelado: não faço nada.'",
            "'Não há nada pendente para cancelar.'",
            "'Ainda não falei nada para repetir.'",
            "CorrecaoDaConversa? lerCorrecaoDaConversa(",
            "required bool temPendente,",
            "final limpo = Lexico.normalizarFala(texto);",
            "final correcao = lerCorrecao(texto);",
            "if (!_cancelarCurto.hasMatch(limpo)) return null;",
            "if (!_repeticaoPura.hasMatch(limpo)) return null;",
            "if (!_correcaoDeDestino.hasMatch(limpo)) return null;",
            "r'^(?:nao[, ]+)?(?:cancela|cancelar|",
            "r'^(?:jarvis[, ]+)?(?:de novo|repete|",
            "r'^(?:errado[, ]+)?(?:era (?:para|pro)|quis dizer|",
        ):
            exigir(marca in core, f"correcao_na_conversa.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http",
                         "shared_preferences", "DateTime.now", "import 'dart:io'"):
            exigir(proibido not in core,
                   f"o núcleo da correção não pode usar «{proibido}»")


def contrato_da_conversa() -> None:
    pagina = ler(LIB / "services" / "voice_conversation_page.dart")
    if pagina:
        for marca in (
            "import '../core/correcao_na_conversa.dart';",
            "if (_tratarCorrecao(texto)) return;",
            "bool _tratarCorrecao(String texto) {",
            "lerCorrecaoDaConversa(texto, temPendente: _confirmacaoTela != null);",
            "if (correcao.acao == AcaoDaCorrecao.cancelarPendente) {\n      _cancelarToque();\n      return true;\n    }",
            "if (correcao.acao == AcaoDaCorrecao.repetirResposta) {",
            "final frase = correcao.frase(ultimaResposta: ultima);",
            "AcaoDaCorrecao.corrigirDestino => 'correção de destino: ${correcao.alvo}',",
            "_ => 'negação sem pendência',",
            "final correcao =\n        lerCorrecaoDaConversa(texto, temPendente: _confirmacaoTela != null);",
        ):
            exigir(marca in pagina, f"voice_conversation_page.dart sem «{marca}»")
        # A correção entra depois da troca de persona e antes de ensinar apelido.
        pos_troca = pagina.find("plano.para.curto.toLowerCase()")
        pos_correcao = pagina.find("if (_tratarCorrecao(texto)) return;")
        pos_apelido = pagina.find("final apelido = await AprenderApelido.executar(texto);")
        exigir(0 <= pos_troca < pos_correcao < pos_apelido,
               "a correção precisa vir depois da troca de persona e antes do apelido")
        for marca in (
            "_confirmacaoTela = null;\n    _pedidoPendente = '';",
            "'repetir a última resposta'",
        ):
            exigir(marca in pagina, f"voice_conversation_page.dart sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "correcao_na_conversa_test.dart")
    if puro:
        for termo in (
            "“não, cancela” com toque pendente cancela",
            "“não, cancela” sem pendência não finge que cancelou",
            "“cancela a música” continua comando",
            "“cancela o alarme” continua comando",
            "“cancela tudo” continua sendo parar tudo",
            "“de novo” pede repetição",
            "“toca de novo” continua comando de música",
            "“errado, era pra Ana” corrige o destino",
            "“era pra mim” sem alvo não é correção",
            "conversa comum fica de fora",
        ):
            exigir(termo in puro, f"correcao_na_conversa_test.dart sem «{termo}»")
        for proibido in ("package:flutter/", "MethodChannel", "http"):
            exigir(proibido not in puro,
                   f"o teste puro da correção não pode usar «{proibido}»")

    widget = ler(APP / "test" / "correcao_na_conversa_test.dart")
    if widget:
        for termo in (
            "“não, cancela” sem nada pendente avisa e não chama a IA",
            "“errado, era pra Ana” corrige o destino e pede o pedido de novo",
            "“de novo” repete a última resposta do JARVIS",
            "expect(find.text('Não há nada pendente para cancelar.'), findsOneWidget);",
            "expect(historico.registros.single['acao'], 'correção de destino: ana');",
            "await tester.enterText(find.byType(TextField), 'de novo');",
        ):
            exigir(termo in widget, f"correcao_na_conversa_test.dart sem «{termo}»")

    registro = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/correcao_na_conversa_test.dart" in registro,
           "test_dart_core.py sem o teste puro da correção na conversa")
    pacote = ler(RAIZ / "package.json")
    exigir("python3 tests/test_bloco_207.py" in pacote,
           "package.json sem o contrato do bloco 207 no test:all")
    changelog = ler(RAIZ / "CHANGELOG.md")
    exigir(changelog.startswith("## 3.13.0"),
           "CHANGELOG.md precisa continuar começando em 2.2.0")


def main() -> int:
    contrato_do_nucleo()
    contrato_da_conversa()
    contrato_dos_testes()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 207: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 207 — “não, cancela”, “de novo” e “errado, era pra Ana” "
          "são lidos pela conversa, e comandos de verdade seguem intactos.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
