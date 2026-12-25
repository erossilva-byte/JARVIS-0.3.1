#!/usr/bin/env python3
"""Contrato do Bloco 200 — lista dos 3 últimos comandos no painel da pílula.

O roteiro (Fase 4, sugestões extras) pede a lista dos 3 últimos comandos na
pílula. O histórico de execuções já existe no Android (`JarvisFundo.historico`,
canal com.jarvis.nova/fundo). Este bloco liga:

1. `core/ultimos_comandos.dart` pega os 3 registros mais recentes, marca cada
   um com ✓/✗ e corta linha comprida; sem leitura a lista fica vazia e o painel
   não afirma nada;
2. `HistoricoVozService.recentes` devolve `null` quando o canal não existe ou
   recusa, para separar “não deu para ler” de “não há comandos”;
3. `LeituraDaPilula`, `PilulaViva`, `RetratoDaIlha` e `PilulaService` levam a
   lista até o painel e reenviam o retrato quando os comandos mudam;
4. `JarvisIlha.kt` mostra as linhas em `textoUltimosComandos`.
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
    comandos = ler(LIB / "core" / "ultimos_comandos.dart")
    if comandos:
        for marca in (
            "import 'historico_voz.dart';",
            "const int ultimosComandosNaPilula = 3;",
            "const String semComandosRecentes = 'sem comandos recentes';",
            "const int limiteDaLinhaDoComando = 40;",
            "String linhaDoUltimoComando(RegistroExecucao registro)",
            "final marca = registro.ok ? '✓' : '✗';",
            "registro.titulo.trim()",
            "List<String> linhasDosUltimosComandos(",
            "if (registros == null || quantos <= 0) return const [];",
            "if (registros.isEmpty) return const [semComandosRecentes];",
            "sort((a, b) => b.em.compareTo(a.em))",
        ):
            exigir(marca in comandos, f"ultimos_comandos.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in comandos,
                   f"o núcleo dos últimos comandos não pode usar «{proibido}»")

    historico = ler(LIB / "services" / "historico_voz_service.dart")
    if historico:
        for marca in (
            "Future<List<RegistroExecucao>?> recentes() async {",
            "return null;",
            "invokeListMethod<Object?>('historicoExecucoes');",
            "return registrosDeMapa(bruto);",
        ):
            exigir(marca in historico,
                   f"historico_voz_service.dart sem «{marca}»")

    leitura = ler(LIB / "core" / "leitura_da_pilula.dart")
    if leitura:
        for marca in (
            "import 'historico_voz.dart';",
            "import 'ultimos_comandos.dart';",
            "this.ultimosComandos = const [],",
            "final List<String> ultimosComandos;",
            "List<RegistroExecucao>? registros,",
            "ultimosComandos: linhasDosUltimosComandos(registros),",
        ):
            exigir(marca in leitura, f"leitura_da_pilula.dart sem «{marca}»")

    viva = ler(LIB / "core" / "pilula_viva.dart")
    if viva:
        for marca in (
            "List<String> ultimosComandos = const [],",
            "ultimosComandos: ultimosComandos,",
            "anterior.ultimosComandos.join('\\n') !=",
        ):
            exigir(marca in viva, f"pilula_viva.dart sem «{marca}»")

    ilha = ler(LIB / "core" / "ilha.dart")
    if ilha:
        for marca in (
            "this.ultimosComandos = const [],",
            "final List<String> ultimosComandos;",
            "for (final comando in ultimosComandos) {",
            "'ultimosComandos': ultimosComandos,",
            "_listaDeComandos(mapa['ultimosComandos'])",
            "List<String> _listaDeComandos(Object? bruto)",
            "if (item == null) continue;",
        ):
            exigir(marca in ilha, f"ilha.dart sem «{marca}»")

    servico = ler(LIB / "services" / "pilula_service.dart")
    if servico:
        for marca in (
            "import '../core/historico_voz.dart';",
            "import 'historico_voz_service.dart';",
            "Future<List<RegistroExecucao>?> Function()? lerUltimosComandos,",
            "_lerUltimosComandos = lerUltimosComandos ??\n            HistoricoVozService().recentes;",
            "ultimosComandos: _leitura.ultimosComandos,",
            "registros = await _lerUltimosComandos();",
            "registros: registros,",
        ):
            exigir(marca in servico, f"pilula_service.dart sem «{marca}»")


def contrato_do_android() -> None:
    ilha = ler(APP / "android" / "JarvisIlha.kt")
    if ilha:
        for marca in (
            "private var textoUltimosComandos: TextView? = null",
            "val ultimosComandos: List<String> = emptyList(),",
            "ultimosComandos = comandosDeMapa(dados[\"ultimosComandos\"]),",
            "fun comandosDeMapa(valor: Any?): List<String> {",
            "textoUltimosComandos?.apply {",
            "text = retrato.ultimosComandos.joinToString(\"\\n\")",
            "visibility = if (retrato.ultimosComandos.isEmpty()) View.GONE else View.VISIBLE",
            "textoUltimosComandos = TextView(base).apply {",
            "painel?.addView(textoUltimosComandos)",
        ):
            exigir(marca in ilha, f"JarvisIlha.kt sem «{marca}»")
        if "painel?.addView(textoAlarme)" in ilha:
            exigir(ilha.index("painel?.addView(textoAlarme)") <
                   ilha.index("painel?.addView(textoUltimosComandos)"),
                   "a lista de comandos fica depois da linha do alarme")
        else:
            exigir(False, "JarvisIlha.kt sem a linha do alarme")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "ultimos_comandos_test.dart")
    if puro:
        for termo in (
            "a pílula lista três comandos",
            "sem leitura a lista fica vazia",
            "histórico lido e vazio diz sem comandos recentes",
            "comando executado usa a ação decidida com ✓",
            "comando não executado usa ✗",
            "sem ação decidida usa o pedido",
            "só os três últimos entram no painel",
            "o mais recente vem primeiro",
            "a função ordena pelo horário",
            "a linha do comando entra no painel",
            "RetratoDaIlha lê os comandos de volta",
            "lista nova de comandos reenvia o retrato",
            "mesma lista (outra instância) não reenvia o retrato",
        ):
            exigir(termo in puro, f"ultimos_comandos_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "pilula_service_test.dart")
    if widget:
        for termo in (
            "3 últimos comandos do histórico entram no painel e reenviam quando mudam",
            "'✓ ligar a lanterna'",
            "'✓ volume em 50%'",
            "'✓ abrir o app WhatsApp'",
            "expect(retrato.ultimosComandos, isEmpty);",
        ):
            exigir(termo in widget,
                   f"pilula_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/ultimos_comandos_test.dart" in nucleo,
           "o teste dos últimos comandos não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_200.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 200", "ultimos_comandos.dart",
                      "linhasDosUltimosComandos", "ultimosComandos",
                      "textoUltimosComandos"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-16_200-ultimos-comandos-na-pilula.md")
    if relatorio:
        for termo in ("Fase 4", "3 últimos comandos", "Limites",
                      "historicoExecucoes", "ultimosComandos"):
            exigir(termo in relatorio, f"relatório 200 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 200: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 200 — o painel da pílula mostra os 3 últimos comandos do "
          "histórico, com ✓/✗ e honestidade sem leitura.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
