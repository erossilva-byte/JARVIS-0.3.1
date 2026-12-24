#!/usr/bin/env python3
"""Contrato do Bloco 191 — fim da Fase 5.3: as telas restantes falam a persona.

O bloco centraliza o texto visível em `comPersona`: o texto nasce com “JARVIS”
e vira “ULTRON” quando a persona em vigor é o ULTRON. Nomes que não são da
persona ficam intactos: “JARVIS Nova”, “J.A.R.V.I.S. Nova”, “JARVIS-Nova”,
“JARVIS no celular” e “JARVIS do PC”.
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

ESCOLHIDOS = """
discreicao fundo gestos inicio_da_rota ligacao_pelo_discador
localizacao mapa_voz modo_visita retentativa_de_envio timbre_voz tocar_faixa tutorial
home_screen nucleo_page abrir_tela acessibilidade_page aparelho_page bloqueio_page
bloqueio_store controle_pc_page controle_pc_service dispositivo_page entrada_audio_card
fala_jarvis gestos_page habilidades_page historico_voz_page hotword_ultron_card
ilha_service kws_settings_page luz_da_casa_card luz_da_casa_service mapa_voz_page
pareamento_page permissao_contatos ponte_remota_card programacao_page projetista_page
segundo_plano_page seguranca_page tutorial_page voz_externa_page
""".split()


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
    nucleo = ler(LIB / "core" / "texto_vivo.dart")
    if nucleo:
        for marca in (
            "String comPersona(String texto)",
            "if (texto.isEmpty) return texto;",
            "final persona = PersonaAtiva.atual;",
            ".replaceAll('J.A.R.V.I.S.', persona.nome)",
            ".replaceAll('JARVIS', persona.curto)",
            ".replaceAll('J.A.R.V.I.S. Nova', '\\u0001NOVA2\\u0001')",
            ".replaceAll('JARVIS Nova', '\\u0001NOVA\\u0001')",
            ".replaceAll('JARVIS-Nova', '\\u0001UA\\u0001')",
            ".replaceAll('JARVIS no celular', '\\u0001CELULAR\\u0001')",
            ".replaceAll('JARVIS do PC', '\\u0001PCD\\u0001')",
            ".replaceAll('\\u0001NOVA2\\u0001', 'J.A.R.V.I.S. Nova')",
            ".replaceAll('\\u0001NOVA\\u0001', 'JARVIS Nova')",
            ".replaceAll('\\u0001UA\\u0001', 'JARVIS-Nova')",
            ".replaceAll('\\u0001CELULAR\\u0001', 'JARVIS no celular')",
            ".replaceAll('\\u0001PCD\\u0001', 'JARVIS do PC')",
        ):
            exigir(marca in nucleo, f"core/texto_vivo.dart sem «{marca}»")

        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in nucleo,
                   f"o texto vivo não pode usar «{proibido}»")


def contrato_das_telas() -> None:
    com_persona = 0
    for p in sorted(LIB.rglob("*.dart")):
        if p.stem not in ESCOLHIDOS:
            continue
        linhas = p.read_text(encoding="utf-8").split("\n")
        texto = "\n".join(linhas)
        if "comPersona(" not in texto:
            exigir(False, f"{p.relative_to(LIB)} não usa comPersona")
            continue
        exigir("import " in texto and "texto_vivo.dart" in texto,
               f"{p.relative_to(LIB)} não importa texto_vivo.dart")
        com_persona += texto.count("comPersona(")
        # Nenhuma linha visível com JARVIS fora de um comPersona (inclusive
        # em chamadas quebradas em várias linhas).
        for i, linha in enumerate(linhas):
            s = linha.lstrip()
            if s.startswith("//") or s.startswith("///"):
                continue
            if "JARVIS" not in linha and "J.A.R.V.I.S." not in linha:
                continue
            if "comPersona(" in linha:
                continue
            if any("comPersona(" in linhas[j] for j in range(max(0, i - 12), i)):
                continue
            if p.name == "modo_visita.dart" and i < 35:
                # O prompt do modo de visita não é texto visível.
                continue
            exigir(False,
                   f"{p.relative_to(LIB)}:{i + 1} ainda tem JARVIS fixo: "
                   f"{linha.strip()[:70]}")

    exigir(com_persona >= 80,
           f"esperava ao menos 80 usos de comPersona, achei {com_persona}")

    # Nomes que não são da persona continuam fixos nos seus lugares.
    palco = ler(LIB / "services" / "palco_service.dart")
    if palco:
        exigir("JARVIS-Nova/" in palco,
               "o User-Agent JARVIS-Nova não pode mudar com a persona")
        exigir("comPersona(" not in palco,
               "o User-Agent não deve passar por comPersona")

    hots = ler(LIB / "core" / "hotword_por_modo.dart")
    if hots:
        exigir("comPersona(" not in hots,
               "os nomes dos conjuntos de ativação não mudam com a persona")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "texto_vivo_test.dart")
    if puro:
        for termo in (
            "JARVIS fica igual no modo JARVIS",
            "JARVIS vira ULTRON no texto",
            "nome comprido vira ULTRON",
            "todas as ocorrências trocam",
            "nome protegido mudou",
            "mistura troca só a persona",
            "voltar ao JARVIS restaura o texto",
        ):
            exigir(termo in puro, f"texto_vivo_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/texto_vivo_test.dart" in nucleo,
           "o teste do texto vivo não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_191.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 191", "texto_vivo", "comPersona", "Fase 5.3"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_191-telas-restantes-falam-a-persona.md")
    if relatorio:
        for termo in ("Fase 5.3", "comPersona", "ULTRON", "Limites",
                      "JARVIS Nova"):
            exigir(termo in relatorio, f"relatório 191 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_das_telas()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 191: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 191 — as telas restantes falam a persona em vigor pelo "
          "comPersona, sem mexer nos nomes próprios.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
