#!/usr/bin/env python3
"""Contrato do bloco 154 — Fase 5: pílula iniciada e atualizada pelo Flutter.

O que este contrato prende:

1. o retrato vivo nasce da persona em vigor e não inventa bateria, áudio nem
   escuta (`core/pilula_viva.dart`);
2. o serviço sobe a pílula no `main`, atualiza a cada 30 s e só manda o que
   mudou (`services/pilula_service.dart`);
3. a cada atualização a preferência gravada pela pílula manda: se o topo
   escolheu ULTRON, `PersonaAtiva` vira ULTRON e o app inteiro segue;
4. sem ponte ou sem permissão o serviço devolve `false` e não finge pílula;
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


def contrato_do_retrato() -> None:
    viva = ler(LIB / "core" / "pilula_viva.dart")
    if not viva:
        return

    for marca in (
        "class PilulaViva",
        "static EstadoDoJarvis estadoDe(String fase)",
        "'listening' => EstadoDoJarvis.ouvindo",
        "static RetratoDaIlha montar(",
        "Persona? persona,",
        "final atual = persona ?? PersonaAtiva.atual;",
        "modo: TrocaPelaIlha.modoDe(atual)",
        "static bool mudou(RetratoDaIlha? anterior, RetratoDaIlha agora)",
        "static String rotuloDoModo(Persona persona)",
        "'modo',",
        "'corModo',",
        "'hora',",
        "'bateriaTexto',",
    ):
        exigir(marca in viva, f"core/pilula_viva.dart sem «{marca}»")

    exigir("_ => EstadoDoJarvis.pausado," in viva,
           "fase desconhecida não pode fingir escuta armada")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "pilula_service.dart")
    if not servico:
        return

    for marca in (
        "class PilulaService",
        "Future<bool> iniciar()",
        "Future<bool> atualizar()",
        "void parar()",
        "Timer.periodic(_intervalo",
        "Duration intervalo = const Duration(seconds: 30)",
        "final estado = await _ilha.ligar(primeiro);",
        "if (!estado.ativo && !estado.iniciado) {",
        "final ok = await _ilha.atualizar(novo);",
        "if (!PilulaViva.mudou(_ultimo, novo)) return true;",
        "PersonaAtiva.definir(escolhida);",
        "static Future<bool> iniciarPadrao() => atual.iniciar();",
        "static void reiniciarParaTeste()",
    ):
        exigir(marca in servico, f"pilula_service.dart sem «{marca}»")

    # Honestidade: ponte ausente e permissão negada devolvem falso.
    exigir("on IlhaIndisponivel {" in servico,
           "o serviço precisa tratar a ponte ausente")
    exigir("return false;" in servico, "o serviço precisa dizer quando falhou")

    principal = ler(LIB / "main.dart")
    if principal:
        exigir("await PilulaService.iniciarPadrao();" in principal,
               "o main não inicia a pílula")
        # Bloco 193: um ouvinte único liga a troca de modo e as ações da pílula.
        exigir("AcoesDaPilulaService.ligar();" in principal
               or "TrocaPelaIlhaService.ligar();" in principal,
               "o toque de modo continua ligado no main")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "pilula_viva_test.dart"
    exigir(puro.is_file(), "tool/pilula_viva_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("estadoDe", "PilulaViva.montar", "PilulaViva.mudou",
                      "bateria desconhecida", "tela bloqueada", "modo ULTRON"):
            exigir(termo in texto, f"pilula_viva_test.dart sem «{termo}»")

    servico = APP / "test" / "pilula_service_test.dart"
    exigir(servico.is_file(), "test/pilula_service_test.dart não existe")
    if servico.is_file():
        texto = servico.read_text(encoding="utf-8")
        for termo in ("IlhaFalsa", "PersonaFalsa", "iniciarPadrao".replace(
                          "iniciarPadrao", "modo escolhido no topo"),
                      "sem permissão", "não reenvia", "MissingPluginException"):
            exigir(termo in texto, f"pilula_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/pilula_viva_test.dart" in nucleo,
           "o teste do retrato vivo não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_154.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 154", "Pílula iniciada pelo Flutter",
                      "PilulaService", "PilulaViva", "retrato vivo"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-09_154-pilula-no-app.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("pílula", "30 s", "persona", "retrato", "permissão"):
            exigir(termo in texto, f"relatório 154 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_retrato()
    contrato_do_servico()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 154: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 154 — pílula iniciada e atualizada pelo Flutter; o modo do "
          "topo entra em PersonaAtiva; sem ponte nada é prometido.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
