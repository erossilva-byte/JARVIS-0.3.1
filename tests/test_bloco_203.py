#!/usr/bin/env python3
"""Contrato do Bloco 203 — uso de tokens de IA do dia na pílula.

O roteiro (Fase 4, sugestões extras) pede “uso de dados/tokens do dia”. Este
bloco conta as respostas de IA e os tokens informados pelos provedores:

1. `core/uso_do_dia.dart` guarda a contagem do dia local, soma e formata a linha;
2. `core/sse.dart` repassa o bloco `usage` do fluxo sem transformar em texto;
3. `services/provider_service.dart` anota cada resposta (`usage` de `complete`
   e do fluxo; pede `stream_options.include_usage` e repete sem ele se o
   provedor recusar com 400; sem `usage`, conta a chamada sem inventar tokens);
4. `services/uso_do_dia_store.dart` grava o JSON no `SharedPreferences`;
5. o painel da pílula ganha a linha do uso, no Flutter, no retrato e no Kotlin.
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
    uso = ler(LIB / "core" / "uso_do_dia.dart")
    if uso:
        for marca in (
            "String chaveDoDia(DateTime quando)",
            "String formatarInteiro(int valor)",
            "class UsoDoDia",
            "int get tokensTotal => tokensEntrada + tokensSaida;",
            "bool get vazio => chamadas == 0 && tokensTotal == 0;",
            "static UsoDoDia deHoje(DateTime agora)",
            "UsoDoDia registrar({",
            "final base = dia == hoje ? this : UsoDoDia.deHoje(agora);",
            "Map<String, Object?> paraMapa()",
            "static UsoDoDia deMapa(Object? dados, {required DateTime agora})",
            "if (lido != hoje) return UsoDoDia.deHoje(agora);",
            "String texto()",
            "'hoje: $respostas de IA · tokens não informados'",
            "'hoje: $respostas de IA · ${formatarInteiro(tokensTotal)} tokens'",
        ):
            exigir(marca in uso, f"uso_do_dia.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http", "shared_preferences"):
            exigir(proibido not in uso,
                   f"o núcleo do uso não pode usar «{proibido}»")
        for proibido in ("DateTime.now", "import 'dart:io'"):
            exigir(proibido not in uso,
                   f"o núcleo do uso não pode depender de «{proibido}»")

    sse = ler(LIB / "core" / "sse.dart")
    if sse:
        for marca in (
            "SseParser({this.aoErro, this.aoUso});",
            "final void Function(int entrada, int saida)? aoUso;",
            "final uso = json['usage'];",
            "final entrada = uso['prompt_tokens'];",
            "final saida = uso['completion_tokens'];",
            "aoUso?.call(",
        ):
            exigir(marca in sse, f"sse.dart sem «{marca}»")

    store = ler(LIB / "services" / "uso_do_dia_store.dart")
    if store:
        for marca in (
            "class UsoDoDiaStore",
            "static const chave = 'jarvis.uso.ia.dia';",
            "Future<UsoDoDia> ler() async",
            "Future<void> registrar({int entrada = 0, int saida = 0}) async",
            "final novo = atual.registrar(",
            "await p.setString(chave, jsonEncode(novo.paraMapa()));",
            "// Sem armazenamento: o uso de hoje não é contado.",
        ):
            exigir(marca in store, f"uso_do_dia_store.dart sem «{marca}»")

    servico = ler(LIB / "services" / "provider_service.dart")
    if servico:
        for marca in (
            "import 'uso_do_dia_store.dart';",
            "UsoDoDiaStore? uso})",
            "_uso = uso ?? UsoDoDiaStore();",
            "Future<void> _anotarUso(Object? dados, {int entrada = 0, int saida = 0}) async {",
            "await _uso.registrar(entrada: e, saida: s);",
            "await _anotarUso(data);",
            "'stream_options': {'include_usage': true},",
            "if (resposta.statusCode == 400) {",
            ".send(pedido(comUso: false))",
            "final parser = SseParser(aoUso: (entrada, saida) {",
            "await _anotarUso(null, entrada: tokensEntrada, saida: tokensSaida);",
        ):
            exigir(marca in servico, f"provider_service.dart sem «{marca}»")


def contrato_da_pilula() -> None:
    ilha = ler(LIB / "core" / "ilha.dart")
    if ilha:
        for marca in (
            "this.usoDoDia = '',",
            "final String usoDoDia;",
            "final uso = usoDoDia.trim();\n    if (uso.isNotEmpty) linhas.add(uso);",
            "'usoDoDia': usoDoDia,",
            "usoDoDia: '${mapa['usoDoDia'] ?? ''}',",
        ):
            exigir(marca in ilha, f"ilha.dart sem «{marca}»")

    leitura = ler(LIB / "core" / "leitura_da_pilula.dart")
    if leitura:
        for marca in (
            "import 'uso_do_dia.dart';",
            "this.usoDoDia,",
            "final UsoDoDia? usoDoDia;",
            "UsoDoDia? usoDoDia,",
            "usoDoDia: usoDoDia,",
        ):
            exigir(marca in leitura, f"leitura_da_pilula.dart sem «{marca}»")

    viva = ler(LIB / "core" / "pilula_viva.dart")
    if viva:
        for marca in (
            "import 'uso_do_dia.dart';",
            "UsoDoDia? usoDoDia,",
            "usoDoDia: usoDoDia?.texto() ?? '',",
            "'usoDoDia',",
        ):
            exigir(marca in viva, f"pilula_viva.dart sem «{marca}»")

    pilula = ler(LIB / "services" / "pilula_service.dart")
    if pilula:
        for marca in (
            "Future<UsoDoDia?> Function()? lerUsoDoDia,",
            "_lerUsoDoDia = lerUsoDoDia ?? UsoDoDiaStore().ler,",
            "usoDoDia: _leitura.usoDoDia,",
            "uso = await _lerUsoDoDia();",
            "usoDoDia: uso,",
        ):
            exigir(marca in pilula, f"pilula_service.dart sem «{marca}»")

    kotlin = ler(APP / "android" / "JarvisIlha.kt")
    if kotlin:
        for marca in (
            "private var textoUsoDoDia: TextView? = null",
            "val usoDoDia: String = \"\",",
            "usoDoDia = \"${dados[\"usoDoDia\"] ?: \"\"}\".trim(),",
            "textoUsoDoDia = null",
            "textoUsoDoDia?.apply {",
            "text = retrato.usoDoDia",
            "visibility = if (retrato.usoDoDia.isEmpty()) View.GONE else View.VISIBLE",
            "painel?.addView(textoUsoDoDia)",
        ):
            exigir(marca in kotlin, f"JarvisIlha.kt sem «{marca}»")
        for antes, depois, motivo in (
            ("painel?.addView(textoUltimosComandos)",
             "painel?.addView(textoUsoDoDia)",
             "a linha do uso fica depois dos últimos comandos"),
            ("painel?.addView(textoUsoDoDia)",
             "painel?.addView(linhaDeBotoes(base))",
             "a linha do uso fica antes dos botões"),
        ):
            if antes in kotlin and depois in kotlin:
                exigir(kotlin.index(antes) < kotlin.index(depois), motivo)
            else:
                exigir(False, motivo)


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "uso_do_dia_test.dart")
    if puro:
        for termo in (
            "chave do dia local",
            "menos de mil fica igual",
            "milhar com ponto",
            "negativo mantém o sinal",
            "vazio sem chamadas",
            "sem uso não aparece linha no painel",
            "texto de duas respostas com milhar",
            "texto honesto sem tokens",
            "contagem recomeça no dia novo",
            "mapa de outro dia vira vazio",
            "parser repassa tokens do bloco usage",
            "usage não vira texto",
            "retrato monta a linha do uso",
            "mudar o uso reenvia o retrato",
        ):
            exigir(termo in puro, f"uso_do_dia_test.dart sem «{termo}»")
        for proibido in ("package:flutter/", "MethodChannel", "http"):
            exigir(proibido not in puro,
                   f"o teste puro do uso não pode usar «{proibido}»")

    widget = ler(APP / "test" / "provider_service_test.dart")
    if widget:
        for termo in (
            "resposta completa com usage soma tokens no uso do dia",
            "resposta completa sem usage conta chamada sem inventar tokens",
            "fluxo com usage no fim soma tokens e pede include_usage",
            "provedor que recusa stream_options ainda entrega o texto",
            "expect(client.lastRequest!.body, contains('\"include_usage\":true'));",
            "expect(client.corpos.last, isNot(contains('stream_options')));",
        ):
            exigir(termo in widget,
                   f"provider_service_test.dart sem «{termo}»")

    pilula = ler(APP / "test" / "pilula_service_test.dart")
    if pilula:
        for termo in (
            "uso de tokens do dia entra no painel e reenvia quando muda",
            "hoje: 2 respostas de IA · 1.500 tokens",
            "hoje: 1 resposta de IA · tokens não informados",
            "o uso do dia mudou, o retrato precisa ir de novo",
        ):
            exigir(termo in pilula,
                   f"pilula_service_test.dart sem «{termo}»")

    loja = ler(APP / "test" / "uso_do_dia_store_test.dart")
    if loja:
        for termo in (
            "registrar grava e ler devolve o uso do dia",
            "virou o dia, ler zera a contagem sem apagar às cegas",
            "valor corrompido no armazenamento não lança e vira vazio",
            "expect(depois.tokensTotal, 10);",
        ):
            exigir(termo in loja,
                   f"uso_do_dia_store_test.dart sem «{termo}»")

    registro = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/uso_do_dia_test.dart" in registro,
           "test_dart_core.py sem o teste puro do uso do dia")
    pacote = ler(RAIZ / "package.json")
    exigir("python3 tests/test_bloco_203.py" in pacote,
           "package.json sem o contrato do bloco 203 no test:all")
    changelog = ler(RAIZ / "CHANGELOG.md")
    exigir(changelog.startswith("## 3.16.0"),
           "CHANGELOG.md precisa continuar começando em 2.2.0")


def main() -> int:
    contrato_do_nucleo()
    contrato_da_pilula()
    contrato_dos_testes()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 203: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 203 — o painel da pílula mostra respostas e tokens de IA "
          "do dia, contados só quando o provedor informa.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
