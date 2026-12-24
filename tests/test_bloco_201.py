#!/usr/bin/env python3
"""Contrato do Bloco 201 — “trocar timbre” pela pílula.

O roteiro (Fase 4, sugestões extras) pede “trocar timbre” na pílula. Os perfis
de timbre já existem (`core/timbre_voz.dart`, `VozJarvis`); este bloco liga:

1. `core/proximo_timbre.dart` decide o próximo perfil em ciclo e escreve o
   relato honesto (só “Aplicado agora” com confirmação da síntese);
2. `AcaoDaPilula` reconhece o id `trocarTimbre` como ação própria;
3. `AcoesDaPilulaService` lê o perfil atual, grava o próximo com
   `VozJarvis.definirTimbre` (injetores para teste) e fala o relato;
4. o painel da pílula ganha o botão “Trocar timbre”.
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
    timbre = ler(LIB / "core" / "proximo_timbre.dart")
    if timbre:
        for marca in (
            "import 'timbre_voz.dart';",
            "String proximoTimbre(String? atualId)",
            "final atual = timbreDe(atualId).id;",
            "final perfis = perfisTimbre;",
            "return perfis[(indice + 1) % perfis.length].id;",
            "String relatoDoTimbre(PerfilTimbre perfil, {required bool aplicado})",
            "if (aplicado) return '$base Aplicado agora.';",
            "Gravado, mas a síntese ainda não aplicou agora;",
            "String falhaAoTrocarTimbre(String motivo)",
            "'Não consegui trocar o timbre agora.'",
        ):
            exigir(marca in timbre, f"proximo_timbre.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in timbre,
                   f"o núcleo do trocar timbre não pode usar «{proibido}»")

    acoes = ler(LIB / "core" / "acoes_da_pilula.dart")
    if acoes:
        for marca in (
            "/// Avança para o próximo perfil de timbre da voz (bloco 201).",
            "trocarTimbre,",
            "case 'trocarTimbre':",
            "tipo: TipoDeAcaoDaPilula.trocarTimbre",
        ):
            exigir(marca in acoes, f"acoes_da_pilula.dart sem «{marca}»")

    servico = ler(LIB / "services" / "acoes_da_pilula_service.dart")
    if servico:
        for marca in (
            "import '../core/proximo_timbre.dart';",
            "import '../core/timbre_voz.dart';",
            "import 'voz_jarvis.dart';",
            "Future<String> Function()? lerTimbre,",
            "Future<({String timbre, bool aplicado})> Function(String id)? definirTimbre,",
            "_lerTimbre = lerTimbre ?? const VozJarvis().timbreAtual,",
            "_definirTimbre = definirTimbre ?? const VozJarvis().definirTimbre,",
            "case TipoDeAcaoDaPilula.trocarTimbre:",
            "return _trocarTimbre();",
            "Future<ResultadoDaPilula> _trocarTimbre() async {",
            "final proximo = proximoTimbre(atual);",
            "final resposta = await _definirTimbre(proximo);",
            "mensagem = relatoDoTimbre(perfil, aplicado: resposta.aplicado);",
            "final motivo = erro is TimbreIndisponivel ? erro.mensagem : '';",
            "mensagem = falhaAoTrocarTimbre(motivo);",
            "tipo: TipoDeAcaoDaPilula.trocarTimbre,",
        ):
            exigir(marca in servico,
                   f"acoes_da_pilula_service.dart sem «{marca}»")


def contrato_do_android() -> None:
    ilha = ler(APP / "android" / "JarvisIlha.kt")
    if ilha:
        for marca in (
            'text = "Trocar timbre"',
            'aoAcao?.invoke("trocarTimbre")',
            "// Avança o perfil de timbre e relata (bloco 201).",
            'text = "Parar tudo"',
        ):
            exigir(marca in ilha, f"JarvisIlha.kt sem «{marca}»")
        if 'text = "Parar tudo"' in ilha:
            exigir(ilha.index('aoAcao?.invoke("trocarTimbre")') <
                   ilha.index('text = "Parar tudo"'),
                   "o botão Trocar timbre fica antes de Parar tudo no painel")
        else:
            exigir(False, "JarvisIlha.kt sem o botão Parar tudo")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "proximo_timbre_test.dart")
    if puro:
        for termo in (
            "Grave avança para Natural",
            "Natural avança para Ágil",
            "Ágil avança para Rápida",
            "Rápida volta para Grave",
            "sem perfil gravado começa no Grave e vai para Natural",
            "o ciclo dá uma volta completa",
            "relato de timbre aplicado",
            "não aplicado não diz aplicado agora",
            "falha sem motivo usa frase curta",
            "id trocarTimbre vira ação de trocar timbre",
            "trocar timbre não vira frase de voz",
        ):
            exigir(termo in puro, f"proximo_timbre_test.dart sem «{termo}»")

    pilula = ler(APP / "tool" / "acoes_da_pilula_test.dart")
    if pilula:
        for termo in (
            "trocarTimbre avança o perfil de timbre",
            "trocarTimbre não vira frase de comando",
        ):
            exigir(termo in pilula,
                   f"acoes_da_pilula_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "acoes_da_pilula_service_test.dart")
    if widget:
        for termo in (
            "botão de trocar timbre avança o perfil e relata o aplicado",
            "timbre gravado sem aplicação agora não diz aplicado",
            "falha ao trocar timbre vira relato honesto e falado",
            "expect(definidos, ['natural', 'agil']);",
            "expect(resultado.mensagem, isNot(contains('Aplicado')));",
        ):
            exigir(termo in widget,
                   f"acoes_da_pilula_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/proximo_timbre_test.dart" in nucleo,
           "o teste do próximo timbre não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_201.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 201", "proximo_timbre.dart", "proximoTimbre",
                      "relatoDoTimbre", "Trocar timbre"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-16_201-trocar-timbre-na-pilula.md")
    if relatorio:
        for termo in ("Fase 4", "trocar timbre", "Limites",
                      "definirTimbre", "relatoDoTimbre"):
            exigir(termo in relatorio, f"relatório 201 sem «{termo}»")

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
        print(f"\nBloco 201: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 201 — o botão Trocar timbre da pílula avança o perfil de "
          "voz e relata só o que a síntese confirmou.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
