#!/usr/bin/env python3
"""Contrato do Bloco 199 — próximo alarme no painel da pílula.

O roteiro (Fase 4, sugestões extras) pede “próximo alarme” na pílula. Este
bloco liga:

1. `JarvisAmbiente.lerProximoAlarme` lê `AlarmManager.nextAlarmClock` e
   `Settings.System.NEXT_ALARM_FORMATTED` e devolve o alarme no mapa do método
   `ambiente`;
2. `core/proximo_alarme.dart` formata o texto (`alarme 07:30 (em 2 h 10 min)`,
   `nenhum alarme ligado`, vazio quando o Android não informou), com distância
   e dia (“amanhã”, `dd/mm`);
3. `AmbienteDaPilula`, `LeituraDaPilula`, `PilulaViva` e `RetratoDaIlha` levam o
   alarme até o painel e reenviam o retrato quando ele muda;
4. `JarvisIlha.kt` ganha a linha `textoAlarme` no painel expandido.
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
    alarme = ler(LIB / "core" / "proximo_alarme.dart")
    if alarme:
        for marca in (
            "class ProximoAlarme",
            "this.disponivel = false,",
            "final bool disponivel;",
            "final DateTime? quando;",
            "final String rotulo;",
            "bool get existe => quando != null || rotulo.trim().isNotEmpty;",
            "static ProximoAlarme deMapa(Object? dados)",
            "if (dados['disponivel'] != true) return const ProximoAlarme();",
            "DateTime.fromMillisecondsSinceEpoch(quandoMs)",
            "Map<String, Object?> paraMapa()",
            "String distancia(DateTime agora)",
            "'em menos de 1 min'",
            "String _quandoDoAlarme(DateTime agora)",
            "return 'amanhã $hora';",
            "String texto(DateTime agora)",
            "if (!disponivel) return '';",
            "if (!existe) return 'nenhum alarme ligado';",
            "return 'alarme ${rotulo.trim()}';",
            "'alarme $quandoTexto ($falta)'",
        ):
            exigir(marca in alarme, f"proximo_alarme.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in alarme,
                   f"o núcleo do próximo alarme não pode usar «{proibido}»")

    ambiente = ler(LIB / "core" / "ambiente_da_pilula.dart")
    if ambiente:
        for marca in (
            "import 'proximo_alarme.dart';",
            "this.proximoAlarme = const ProximoAlarme(),",
            "final ProximoAlarme proximoAlarme;",
            "proximoAlarme: ProximoAlarme.deMapa(dados['proximoAlarme']),",
            "'proximoAlarme': proximoAlarme.paraMapa(),",
        ):
            exigir(marca in ambiente,
                   f"ambiente_da_pilula.dart sem «{marca}»")

    leitura = ler(LIB / "core" / "leitura_da_pilula.dart")
    if leitura:
        for marca in (
            "import 'proximo_alarme.dart';",
            "this.proximoAlarme = const ProximoAlarme(),",
            "final ProximoAlarme proximoAlarme;",
            "proximoAlarme: ambiente?.proximoAlarme ?? const ProximoAlarme(),",
        ):
            exigir(marca in leitura, f"leitura_da_pilula.dart sem «{marca}»")

    viva = ler(LIB / "core" / "pilula_viva.dart")
    if viva:
        for marca in (
            "import 'proximo_alarme.dart';",
            "ProximoAlarme? proximoAlarme,",
            "final alarme = proximoAlarme ?? const ProximoAlarme();",
            "proximoAlarme: alarme.texto(agora),",
            "'proximoAlarme',",
        ):
            exigir(marca in viva, f"pilula_viva.dart sem «{marca}»")

    ilha = ler(LIB / "core" / "ilha.dart")
    if ilha:
        for marca in (
            "this.proximoAlarme = '',",
            "final String proximoAlarme;",
            "final alarme = proximoAlarme.trim();",
            "if (alarme.isNotEmpty) linhas.add(alarme);",
            "'proximoAlarme': proximoAlarme,",
            "proximoAlarme: '${mapa['proximoAlarme'] ?? ''}',",
        ):
            exigir(marca in ilha, f"ilha.dart sem «{marca}»")

    servico = ler(LIB / "services" / "pilula_service.dart")
    if servico:
        exigir("proximoAlarme: _leitura.proximoAlarme," in servico,
               "pilula_service.dart não passa o alarme ao retrato")


def contrato_do_android() -> None:
    ambiente = ler(APP / "android" / "JarvisAmbiente.kt")
    if ambiente:
        for marca in (
            "import android.app.AlarmManager",
            "import android.provider.Settings",
            "val alarme = lerProximoAlarme(base)",
            '"proximoAlarme" to mapOf(',
            '"disponivel" to true,',
            '"quandoMs" to alarme.first,',
            '"rotulo" to alarme.second,',
            "private fun lerProximoAlarme(base: Context): Pair<Long, String>",
            "gerenciador.nextAlarmClock?.triggerTime ?: 0L",
            "Settings.System.NEXT_ALARM_FORMATTED",
        ):
            exigir(marca in ambiente, f"JarvisAmbiente.kt sem «{marca}»")

    ilha = ler(APP / "android" / "JarvisIlha.kt")
    if ilha:
        for marca in (
            "private var textoAlarme: TextView? = null",
            "val proximoAlarme: String = \"\",",
            'proximoAlarme = "${dados["proximoAlarme"] ?: ""}".trim(),',
            "textoAlarme?.apply {",
            "text = retrato.proximoAlarme",
            "visibility = if (retrato.proximoAlarme.isEmpty()) View.GONE else View.VISIBLE",
            "painel?.addView(textoAlarme)",
        ):
            exigir(marca in ilha, f"JarvisIlha.kt sem «{marca}»")
        if "painel?.addView(textoPrivacidade)" in ilha:
            exigir(ilha.index("painel?.addView(textoPrivacidade)") <
                   ilha.index("painel?.addView(textoAlarme)"),
                   "a linha do alarme fica depois da privacidade no painel")
        else:
            exigir(False, "JarvisIlha.kt sem a linha de privacidade")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "proximo_alarme_test.dart")
    if puro:
        for termo in (
            "ausente tem texto vazio",
            "resposta vazia vira “nenhum alarme ligado”",
            "alarme só com rótulo usa o texto do sistema",
            "roundtrip preserva o horário",
            "alarme uma hora à frente",
            "alarme com horas e minutos",
            "alarme em menos de um minuto",
            "alarme passado não ganha contagem",
            "alarme no dia seguinte diz amanhã",
            "alarme em outro dia mostra data",
            "sem disponível nada é afirmado",
            "distância de uma hora",
            "a linha do alarme entra no painel",
            "mudança no próximo alarme reenvia o retrato",
        ):
            exigir(termo in puro, f"proximo_alarme_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "pilula_service_test.dart")
    if widget:
        for termo in (
            "próximo alarme do ambiente entra no painel e reenvia quando muda",
            "'alarme 16:00 (em 1 h 28 min)'",
            "'nenhum alarme ligado'",
            "expect(retrato.proximoAlarme, '');",
        ):
            exigir(termo in widget,
                   f"pilula_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/proximo_alarme_test.dart" in nucleo,
           "o teste do próximo alarme não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_199.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 199", "proximo_alarme.dart", "ProximoAlarme",
                      "próximo alarme", "NEXT_ALARM_FORMATTED"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-16_199-proximo-alarme-na-pilula.md")
    if relatorio:
        for termo in ("Fase 4", "próximo alarme", "Limites",
                      "nextAlarmClock", "NEXT_ALARM_FORMATTED"):
            exigir(termo in relatorio, f"relatório 199 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 199: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 199 — o próximo alarme do aparelho aparece no painel da "
          "pílula com horário, distância e honestidade quando não há leitura.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
