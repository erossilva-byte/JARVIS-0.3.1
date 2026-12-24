#!/usr/bin/env python3
"""Contrato do bloco 155 — Fase 5: atalho do sistema para trocar o modo.

O que este contrato prende:

1. o atalho tem id, ação Android e pedido próprio, para o histórico separar
   atalho de pílula (`core/atalho_modo.dart`);
2. o serviço aceita os dois ids e escolhe a origem certa
   (`troca_ilha_service.dart`);
3. o Android declara o atalho (`shortcuts.xml`), a ação no manifesto gerado e
   traduz a intenção para `trocarModoAtalho` (`MainActivity.kt`);
4. as strings do atalho existem e o preparador confere quatro atalhos;
5. os testes existem, estão registrados, e este contrato roda em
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


def contrato_do_atalho() -> None:
    atalho = ler(LIB / "core" / "atalho_modo.dart")
    if not atalho:
        return

    for marca in (
        "class AtalhoDoModo",
        "static const String id = 'jarvis_modo';",
        "static const String acaoAndroid = 'com.jarvis.nova.ACAO_MODO';",
        "static const String acaoNoApp = 'trocarModoAtalho';",
        "static bool reconhece(String acao)",
        "static String rotuloCurto(Persona atual)",
        "static String rotuloLongo(Persona atual)",
        "static PlanoDeTroca plano(Persona atual)",
        "origem: OrigemDaTroca.atalho",
    ):
        exigir(marca in atalho, f"core/atalho_modo.dart sem «{marca}»")

    exigir("sem apagar a conversa" in atalho,
           "o rótulo longo precisa prometer que nada é apagado")
    exigir("atual.outra" in atalho, "o atalho deveria ir para a outra persona")


def contrato_da_origem() -> None:
    toque = ler(LIB / "core" / "troca_ilha.dart")
    if toque:
        for marca in (
            "static OrigemDaTroca? origemDe(String id)",
            "return OrigemDaTroca.pilula;",
            "return OrigemDaTroca.atalho;",
            "AtalhoDoModo.reconhece(limpo)",
        ):
            exigir(marca in toque, f"core/troca_ilha.dart sem «{marca}»")

    servico = ler(LIB / "services" / "troca_ilha_service.dart")
    if servico:
        for marca in (
            "final origem = TrocaPelaIlha.origemDe(acao);",
            "origem: origem,",
            "SistemaAndroid.intencoes.listen",
            "TrocaPelaIlha.origemDe(intencao.acao)",
            "import 'sistema_android.dart';",
        ):
            exigir(marca in servico, f"troca_ilha_service.dart sem «{marca}»")
        exigir("OrigemDaTroca.pilula,\n    );" not in servico,
               "o serviço não pode fixar a origem da pílula para o atalho")


def contrato_do_android() -> None:
    atividade = ler(APP / "android" / "MainActivity.kt")
    if atividade:
        for marca in (
            'const val ACAO_MODO = "com.jarvis.nova.ACAO_MODO"',
            'ACAO_MODO -> mapOf("acao" to "trocarModoAtalho", "texto" to "")',
        ):
            exigir(marca in atividade, f"MainActivity.kt sem «{marca}»")

    atalhos = ler(APP / "android" / "sistema" / "res" / "xml" / "shortcuts.xml")
    if atalhos:
        for marca in (
            'android:shortcutId="jarvis_modo"',
            'android:action="com.jarvis.nova.ACAO_MODO"',
            '@string/atalho_modo_curto',
            '@string/atalho_modo_longo',
        ):
            exigir(marca in atalhos, f"shortcuts.xml sem «{marca}»")
        exigir(atalhos.count("<shortcut\n") == 4,
               "shortcuts.xml deveria declarar quatro atalhos")

    textos = ler(APP / "android" / "sistema" / "res" / "values" /
                 "jarvis_sistema.xml")
    if textos:
        exigir("atalho_modo_curto" in textos,
               "falta o rótulo curto do atalho de modo")
        exigir("sem apagar a conversa" in textos,
               "o texto do atalho precisa dizer que nada é apagado")

    preparador = ler(APP / "tool" / "prepare_android_sistema.py")
    if preparador:
        exigir('"com.jarvis.nova.ACAO_MODO",' in preparador,
               "o preparador não declara a ação do atalho")
        exigir('android:name="com.jarvis.nova.ACAO_MODO"' in preparador,
               "o manifesto gerado não recebe a ação do atalho")
        exigir("!= 4:" in preparador and "quatro atalhos" in preparador,
               "o preparador deveria conferir quatro atalhos")

    sistema = ler(RAIZ / "tests" / "test_sistema_android.py")
    if sistema:
        exigir("com.jarvis.nova.ACAO_MODO" in sistema,
               "o teste de integração não confere a ação do atalho")
        exigir('"jarvis_modo"' in sistema,
               "o teste de integração não confere o atalho de modo")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "atalho_modo_test.dart"
    exigir(puro.is_file(), "tool/atalho_modo_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("AtalhoDoModo.id", "TrocaPelaIlha.origemDe",
                      "OrigemDaTroca.atalho", "rotuloCurto", "preservaMemoria"):
            exigir(termo in texto, f"atalho_modo_test.dart sem «{termo}»")

    servico = APP / "test" / "atalho_modo_service_test.dart"
    exigir(servico.is_file(), "test/atalho_modo_service_test.dart não existe")
    if servico.is_file():
        texto = servico.read_text(encoding="utf-8")
        for termo in ("trocarModoAtalho", "takeover-pular", "atalho",
                      "chavePersonaAtiva", "origens diferentes"):
            exigir(termo in texto, f"atalho_modo_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/atalho_modo_test.dart" in nucleo,
           "o teste do atalho não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_155.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 155", "Atalho do sistema para o modo",
                      "AtalhoDoModo", "trocarModoAtalho", "jarvis_modo"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-09_155-atalho-do-modo.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("atalho", "takeover", "origem", "atalho do sistema"):
            exigir(termo in texto, f"relatório 155 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_atalho()
    contrato_da_origem()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 155: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 155 — atalho do sistema abre o takeover com origem própria, "
          "grava a persona e não apaga a conversa.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
