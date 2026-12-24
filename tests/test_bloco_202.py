#!/usr/bin/env python3
"""Contrato do Bloco 202 — atalho do palco/visão na pílula.

O roteiro (Fase 4, sugestões extras) pede “atalho do palco/visão” na pílula.
As telas existem e já abrem por voz (`AbrirTela.abrir`, chaves `palco` e
`visao` em `core/pedido_abrir.dart`). Este bloco liga:

1. `core/atalho_da_pilula.dart` guarda ids, rótulos e chaves dos dois atalhos;
2. `AcaoDaPilula` reconhece `abrirPalco` e `abrirVisao` como `abrirTela`;
3. `AcoesDaPilulaService.receber` confirma o toque sem virar comando nem fala;
4. o painel da pílula ganha a linha “Palco” e “Visão”; o toque abre o app com
   `JarvisAbrirTela.EXTRA_TELA`, que o `MainActivity` já traduz em intenção
   `tela` aberta pelo `AbrirTela`.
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
    atalho = ler(LIB / "core" / "atalho_da_pilula.dart")
    if atalho:
        for marca in (
            "import 'pedido_abrir.dart' show TelaJarvis;",
            "class AtalhoDaPilula",
            "final String id;",
            "final String rotulo;",
            "final String tela;",
            "TelaJarvis? get telaDoJarvis => TelaJarvis.porChave(tela);",
            "AtalhoDaPilula(id: 'abrirPalco', rotulo: 'Palco', tela: 'palco'),",
            "AtalhoDaPilula(id: 'abrirVisao', rotulo: 'Visão', tela: 'visao'),",
            "static List<String> get ids =>",
            "static AtalhoDaPilula? porId(String? id)",
        ):
            exigir(marca in atalho, f"atalho_da_pilula.dart sem «{marca}»")
        for proibido in ("MethodChannel", "package:flutter/", "http"):
            exigir(proibido not in atalho,
                   f"o núcleo do atalho não pode usar «{proibido}»")

    acoes = ler(LIB / "core" / "acoes_da_pilula.dart")
    if acoes:
        for marca in (
            "import 'atalho_da_pilula.dart';",
            "/// Abre uma tela do JARVIS (palco ou visão) a partir da pílula (bloco 202).",
            "abrirTela,",
            "static List<String> get idsDosAtalhos => AtalhoDaPilula.ids;",
            "if (AtalhoDaPilula.porId(limpo) != null) {",
            "return AcaoDaPilula(id: limpo, tipo: TipoDeAcaoDaPilula.abrirTela);",
        ):
            exigir(marca in acoes, f"acoes_da_pilula.dart sem «{marca}»")

    servico = ler(LIB / "services" / "acoes_da_pilula_service.dart")
    if servico:
        for marca in (
            "case TipoDeAcaoDaPilula.abrirTela:",
            "// “Palco” e “Visão” (bloco 202): o Android já abriu o app com a chave",
            "tipo: acao.tipo,\n          ok: true,\n          mensagem: '',",
        ):
            exigir(marca in servico,
                   f"acoes_da_pilula_service.dart sem «{marca}»")


def contrato_do_android() -> None:
    ilha = ler(APP / "android" / "JarvisIlha.kt")
    if ilha:
        for marca in (
            "painel?.addView(linhaDeAtalhos(base))",
            "private fun linhaDeAtalhos(base: Context): LinearLayout {",
            'for (atalho in listOf("Palco" to "palco", "Visão" to "visao"))',
            "abrirTelaDoJarvis(atalho.second)",
            'val id = if (atalho.second == "palco") "abrirPalco" else "abrirVisao"',
            "aoAcao?.invoke(id)",
            "private fun abrirTelaDoJarvis(chave: String) {",
            "putExtra(JarvisAbrirTela.EXTRA_TELA, chave)",
            "Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP",
        ):
            exigir(marca in ilha, f"JarvisIlha.kt sem «{marca}»")
        for antes, depois, motivo in (
            ("painel?.addView(linhaDeSilencioTemporizado(base))",
             "painel?.addView(linhaDeAtalhos(base))",
             "a linha de atalhos fica depois do silêncio temporizado"),
            ("painel?.addView(linhaDeAtalhos(base))",
             'text = "Trocar timbre"',
             "a linha de atalhos fica antes de Trocar timbre"),
        ):
            if antes in ilha and depois in ilha:
                exigir(ilha.index(antes) < ilha.index(depois), motivo)
            else:
                exigir(False, motivo)


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "atalho_da_pilula_test.dart")
    if puro:
        for termo in (
            "dois atalhos no painel",
            "ids dos atalhos na ordem do painel",
            "rótulos dos atalhos",
            "chaves das telas",
            "abrirPalco aponta para a chave palco",
            "abrirVisao aponta para a chave visao",
            "a chave palco existe em TelaJarvis",
            "a chave visao existe em TelaJarvis",
            "AcaoDaPilula expõe os ids dos atalhos",
            "não vira frase de comando",
            "a chave ${atalho.tela} vem do catálogo de telas",
        ):
            exigir(termo in puro, f"atalho_da_pilula_test.dart sem «{termo}»")

    pilula = ler(APP / "tool" / "acoes_da_pilula_test.dart")
    if pilula:
        for termo in (
            "os dois atalhos de tela do painel",
            "abrirPalco abre uma tela",
            "abrirVisao abre uma tela",
            "atalho de tela não vira frase de comando",
        ):
            exigir(termo in pilula,
                   f"acoes_da_pilula_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "acoes_da_pilula_service_test.dart")
    if widget:
        for termo in (
            "atalhos Palco e Visão são reconhecidos sem virar comando nem fala",
            "for (final id in ['abrirPalco', 'abrirVisao'])",
            "expect(resultado!.tipo, TipoDeAcaoDaPilula.abrirTela);",
            "o atalho não pode virar comando de voz",
        ):
            exigir(termo in widget,
                   f"acoes_da_pilula_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/atalho_da_pilula_test.dart" in nucleo,
           "o teste do atalho não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_202.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 202", "atalho_da_pilula.dart", "AtalhoDaPilula",
                      "Palco", "Visão", "JarvisAbrirTela.EXTRA_TELA"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-16_202-atalho-palco-visao-na-pilula.md")
    if relatorio:
        for termo in ("Fase 4", "atalho do palco/visão", "Limites",
                      "EXTRA_TELA", "atalho_da_pilula"):
            exigir(termo in relatorio, f"relatório 202 sem «{termo}»")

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
        print(f"\nBloco 202: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 202 — o painel da pílula ganha os botões Palco e Visão, "
          "que abrem as telas existentes pela mesma intenção da voz.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
