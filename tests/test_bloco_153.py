#!/usr/bin/env python3
"""Contrato do bloco 153 — Fase 5: o botão de modo da pílula do topo.

O que este contrato prende:

1. o toque `trocarModo` existe em Dart puro, com destino, rótulo do botão e o
   plano do takeover com origem "pílula" (`core/troca_ilha.dart`);
2. o serviço abre a mesma `TakeoverPage` da voz, aplica a persona no fim e grava
   a escolha; sem navegador pronto nada muda;
3. o app liga o serviço no `main` e o `PersonaService` usa a mesma chave de
   preferência que a pílula grava;
4. o Android desenha o botão no cabeçalho (`botaoModo`), troca a cor da pílula,
   grava `flutter.jarvis.persona.modo` e avisa o Flutter;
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


def contrato_do_toque() -> None:
    toque = ler(LIB / "core" / "troca_ilha.dart")
    if not toque:
        return

    for marca in (
        "class TrocaPelaIlha",
        "static const String acao = 'trocarModo';",
        "static const String chaveDaPersona = 'jarvis.persona.modo';",
        "static bool reconhece(String id)",
        "static Persona destino(Persona atual)",
        "static String rotuloDoBotao(Persona atual)",
        "static String dica(Persona atual)",
        "static PlanoDeTroca plano(Persona atual)",
        "origem: OrigemDaTroca.pilula",
        "static ModoDaIlha modoDe(Persona persona)",
    ):
        exigir(marca in toque, f"core/troca_ilha.dart sem «{marca}»")

    exigir("atual.outra" in toque, "o destino deveria ser sempre a outra persona")
    exigir("destino(atual).curto" in toque,
           "o rótulo do botão é o destino, não o modo atual")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "troca_ilha_service.dart")
    if not servico:
        return

    for marca in (
        "class TrocaPelaIlhaService",
        "TrocaPelaIlha.origemDe(acao)",
        "origem: origem,",
        "TakeoverPage(plano: plano)",
        "fullscreenDialog: true",
        "final concluido = _troca.concluir();",
        "PersonaService().gravar(concluido.para)",
        "_troca.cancelar();",
        "static IlhaService ligar(",
        "servico.aoAcao = (acao)",
    ):
        exigir(marca in servico, f"troca_ilha_service.dart sem «{marca}»")

    # Sem tela o toque não pode aplicar a persona pela metade.
    pos_navegador = servico.find("currentState")
    pos_cancelar = servico.find("_troca.cancelar();")
    exigir(pos_navegador != -1 and pos_cancelar > pos_navegador,
           "sem navegador o serviço precisa cancelar a troca")

    persona = ler(LIB / "services" / "persona_service.dart")
    if persona:
        exigir("const chavePersonaAtiva = TrocaPelaIlha.chaveDaPersona;" in persona,
               "o PersonaService não usa a chave da pílula")

    principal = ler(LIB / "main.dart")
    if principal:
        # O bloco 202 juntou os botões e o toque de modo num ouvinte só.
        exigir("TrocaPelaIlhaService.ligar();" in principal or
               "AcoesDaPilulaService.ligar();" in principal,
               "o app não liga o toque de modo da pílula")


def contrato_do_android() -> None:
    ilha = ler(APP / "android" / "JarvisIlha.kt")
    if not ilha:
        return

    for marca in (
        "private var botaoModo: TextView? = null",
        "botaoModo = TextView(base)",
        "setOnClickListener { pedirTrocaDeModo(base) }",
        "private fun pedirTrocaDeModo(base: Context)",
        'aoAcao?.invoke("trocarModo")',
        '"FlutterSharedPreferences"',
        '"flutter.jarvis.persona.modo"',
        'if (retrato.modo == "ultron") "JARVIS" else "ULTRON"',
        "val modo: String = \"jarvis\"",
        "modo = \"${dados[\"modo\"] ?: \"jarvis\"}\"",
    ):
        exigir(marca in ilha, f"JarvisIlha.kt sem «{marca}»")

    # A pílula muda a cor e o rótulo ao trocar, sem esperar o Flutter.
    exigir("retrato = retrato.copy(" in ilha,
           "a pílula não assume o novo modo na hora")
    exigir("0xFFD92332.toInt()" in ilha and "0xFF3E8FBF.toInt()" in ilha,
           "as duas cores do modo precisam estar na pílula")
    exigir("cabecalho.addView(botaoModo)" in ilha,
           "o botão de modo precisa entrar no cabeçalho da pílula")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "troca_ilha_test.dart"
    exigir(puro.is_file(), "tool/troca_ilha_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("trocarModo", "OrigemDaTroca.pilula",
                      "javis.persona.modo".replace("javis", "jarvis"),
                      "rotuloDoBotao", "modoDe"):
            exigir(termo in texto, f"troca_ilha_test.dart sem «{termo}»")

    tela = APP / "test" / "troca_ilha_service_test.dart"
    exigir(tela.is_file(), "test/troca_ilha_service_test.dart não existe")
    if tela.is_file():
        texto = tela.read_text(encoding="utf-8")
        for termo in ("trocarModo", "takeover-tela", "takeover-pular",
                      "chavePersonaAtiva", "sem navegador pronto nada muda"):
            exigir(termo in texto,
                   f"troca_ilha_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/troca_ilha_test.dart" in nucleo,
           "o teste do toque não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_153.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 153", "Botão de modo da pílula", "trocarModo",
                      "TrocaPelaIlha", "botaoModo"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-09_153-pilula-troca-de-modo.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("pílula", "takeover", "trocarModo", "preferência"):
            exigir(termo in texto, f"relatório 153 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_toque()
    contrato_do_servico()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 153: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 153 — botão de modo da pílula abre o takeover, aplica e "
          "grava a persona; o Android troca a cor e avisa o app.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
