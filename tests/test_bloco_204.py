#!/usr/bin/env python3
"""Contrato do Bloco 204 — responder a última notificação (RemoteInput).

O roteiro (Fase 4, sugestões extras) pede “responder última notificação (abre
RemoteInput)”. O RemoteInput já existia no listener; faltavam o executor da
frase e o botão da pílula:

1. `core/responder_notificacao.dart` interpreta “responde a última dizendo
   que…”, lê o app citado, separa o texto e diz o que falta quando não há
   texto ou notificação respondível;
2. `services/tarefas_da_voz.dart` executa o pedido pela notificação respondível
   mais recente (chave vazia, pacote do app citado), com o portão tático;
3. `core/acoes_da_pilula.dart` e `services/acoes_da_pilula_service.dart`
   tratam o id `responderUltima` com relato honesto e falado;
4. `android/JarvisIlha.kt` ganha o botão “Responder” no painel expandido, que
   abre o aparelho na tela de notificações e envia `responderUltima`.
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
    nucleo = ler(LIB / "core" / "responder_notificacao.dart")
    if nucleo:
        for marca in (
            "const String faltaTextoParaResponder =",
            "const String semNotificacaoParaResponder =",
            "const String falhaAoLerNotificacoes =",
            "class PedidoRespostaNotificacao",
            "String get pacote => app?.pacote ?? '';",
            "bool get pronto => texto.trim().isNotEmpty;",
            "String relatoDaRespostaNaPilula(NotificacaoAparelho? alvo)",
            "PedidoRespostaNotificacao? interpretarRespostaNotificacao(String texto)",
            "final verbo = _verbo.firstMatch(limpo);",
            "if (!_pedeNotificacao.hasMatch(limpo.substring(verbo.end))) return null;",
            "app: appMensagemCitado(original),",
        ):
            exigir(marca in nucleo, f"responder_notificacao.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http", "shared_preferences"):
            exigir(proibido not in nucleo,
                   f"o núcleo da resposta não pode usar «{proibido}»")
        for proibido in ("DateTime.now", "import 'dart:io'"):
            exigir(proibido not in nucleo,
                   f"o núcleo da resposta não pode depender de «{proibido}»")

    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if tarefas:
        for marca in (
            "import '../core/responder_notificacao.dart';",
            "final respostaNotificacao = interpretarRespostaNotificacao(texto);",
            "return _responderNotificacao(respostaNotificacao);",
            "Future<ResultadoTarefa> _responderNotificacao(",
            "final bloqueio = PortaoTatico.daMensagem();",
            "mensagem: faltaTextoParaResponder,",
            "final resposta = await _aparelho.responderNotificacao(",
            "chave: '',",
            "pacote: pedido.pacote.isEmpty ? null : pedido.pacote,",
        ):
            exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")
        if "interpretarRespostaNotificacao(texto);" in tarefas and "final mensagem = interpretarMensagem(texto);" in tarefas:
            exigir(tarefas.index("interpretarRespostaNotificacao(texto);") <
                   tarefas.index("final mensagem = interpretarMensagem(texto);"),
                   "a resposta pela notificação vem antes da mensagem por app")


def contrato_da_pilula() -> None:
    acoes = ler(LIB / "core" / "acoes_da_pilula.dart")
    if acoes:
        for marca in (
            "/// Abre o aparelho para responder a última notificação (bloco 204).",
            "responderUltima,",
            "case 'responderUltima':",
            "tipo: TipoDeAcaoDaPilula.responderUltima);",
        ):
            exigir(marca in acoes, f"acoes_da_pilula.dart sem «{marca}»")

    servico = ler(LIB / "services" / "acoes_da_pilula_service.dart")
    if servico:
        for marca in (
            "import '../core/responder_notificacao.dart';",
            "Future<List<NotificacaoAparelho>> Function()? lerNotificacoes,",
            "_lerNotificacoes = lerNotificacoes ?? AparelhoService().notificacoes,",
            "final Future<List<NotificacaoAparelho>> Function() _lerNotificacoes;",
            "case TipoDeAcaoDaPilula.responderUltima:",
            "return _responderUltima();",
            "Future<ResultadoDaPilula> _responderUltima() async {",
            "final alvo = notificacaoParaResponder(lista);",
            "mensagem = relatoDaRespostaNaPilula(alvo);",
            "mensagem = falhaAoLerNotificacoes;",
            "id: 'responderUltima',",
        ):
            exigir(marca in servico, f"acoes_da_pilula_service.dart sem «{marca}»")

    kotlin = ler(APP / "android" / "JarvisIlha.kt")
    if kotlin:
        for marca in (
            'text = "Responder"',
            'abrirTelaDoJarvis("aparelho")',
            'aoAcao?.invoke("responderUltima")',
            "// Abre o aparelho na resposta da última notificação e",
        ):
            exigir(marca in kotlin, f"JarvisIlha.kt sem «{marca}»")
        for antes, depois, motivo in (
            ("painel?.addView(linhaDeAtalhos(base))",
             'text = "Responder"',
             "o botão Responder fica depois dos atalhos"),
            ('text = "Responder"',
             'text = "Trocar timbre"',
             "o botão Responder fica antes de Trocar timbre"),
        ):
            if antes in kotlin and depois in kotlin:
                exigir(kotlin.index(antes) < kotlin.index(depois), motivo)
            else:
                exigir(False, motivo)


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "responder_notificacao_test.dart")
    if puro:
        for termo in (
            "“responde a última dizendo que…” é pedido",
            "o texto vem depois de “dizendo que”",
            "app citado vira pacote",
            "sem texto não está pronto",
            "sem notificação respondível a frase diz isso",
            "id responderUltima vira responderUltima",
            "Responder não vira frase de comando",
        ):
            exigir(termo in puro,
                   f"responder_notificacao_test.dart sem «{termo}»")
        for proibido in ("package:flutter/", "MethodChannel", "http"):
            exigir(proibido not in puro,
                   f"o teste puro da resposta não pode usar «{proibido}»")

    widget = ler(APP / "test" / "responder_notificacao_test.dart")
    if widget:
        for termo in (
            "“responde a última dizendo que…” envia o texto pela última",
            "app citado vira pacote na resposta",
            "sem texto nada é enviado e a resposta pede o texto",
            "recusa do Android vira a resposta dele, sem inventar sucesso",
            "sem ponte Android a falha diz o motivo",
            "com notificação respondível relata o app e fala a frase",
            "sem notificação respondível diz a verdade e fala",
            "falha ao ler notificações vira frase honesta",
            "expect(falso.respostas.single['chave'], '');",
            "expect(falso.respostas.single['pacote'], 'com.whatsapp');",
        ):
            exigir(termo in widget,
                   f"responder_notificacao_test.dart sem «{termo}»")

    registro = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/responder_notificacao_test.dart" in registro,
           "test_dart_core.py sem o teste puro da resposta")
    pacote = ler(RAIZ / "package.json")
    exigir("python3 tests/test_bloco_204.py" in pacote,
           "package.json sem o contrato do bloco 204 no test:all")
    changelog = ler(RAIZ / "CHANGELOG.md")
    exigir(changelog.startswith("## 3.13.0"),
           "CHANGELOG.md precisa continuar começando em 2.2.0")


def main() -> int:
    contrato_do_nucleo()
    contrato_da_pilula()
    contrato_dos_testes()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 204: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 204 — responder a última notificação pela voz e pela "
          "pílula usa o RemoteInput existente e relata só o que o Android "
          "confirmou.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
