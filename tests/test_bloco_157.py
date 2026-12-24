#!/usr/bin/env python3
"""Contrato do bloco 157 — Fase 6: registro dos últimos 20 disparos.

O que este contrato prende:

1. o disparo guarda hora, palavra legível, conjunto armado e confiança
   (`core/registro_ativacao.dart`);
2. o registro para em 20, com o mais novo na frente, e saneia o que lê;
3. a confiança sem nota do motor é dita "não informada", nunca inventada;
4. o controlador de voz registra cada ativação com o conjunto em vigor
   (`kws_controller.dart`);
5. o registro é gravado nas preferências e a tela mostra os últimos disparos
   com botão de limpar (`registro_ativacao_store.dart`, cartão na tela de voz);
6. os testes existem, estão registrados, e este contrato roda em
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


def contrato_do_registro() -> None:
    registro = ler(LIB / "core" / "registro_ativacao.dart")
    if not registro:
        return

    for marca in (
        "class DisparoDaAtivacao",
        "final DateTime momento;",
        "final String palavra;",
        "final Persona conjunto;",
        "final double? confianca;",
        "String get confiancaTexto",
        "if (valor == null) return 'não informada';",
        "String get horaTexto",
        "String get conjuntoTexto",
        "abstract interface class RegistroDaAtivacao",
        "class RegistroDeDisparos",
        "static const int limite = 20;",
        "static List<DisparoDaAtivacao> comNovo(",
        "static List<DisparoDaAtivacao> sanear(",
        "static String resumo(",
    ):
        exigir(marca in registro, f"core/registro_ativacao.dart sem «{marca}»")

    exigir("[novo, ...atuais].take(limite)" in registro,
           "o disparo novo precisa entrar na frente e respeitar o limite")
    exigir("DateTime.tryParse" in registro,
           "a leitura do mapa precisa recusar data inválida")
    exigir("Persona.porNome(" in registro,
           "conjunto desconhecido não pode derrubar a leitura")


def contrato_da_gravacao() -> None:
    store = ler(LIB / "services" / "registro_ativacao_store.dart")
    if not store:
        return

    for marca in (
        "const chaveRegistroAtivacao = 'jarvis.hotword.disparos';",
        "class RegistroDeAtivacaoStore implements RegistroDaAtivacao",
        "jsonDecode(bruto)",
        "RegistroDeDisparos.sanear(decodificado)",
        "RegistroDeDisparos.comNovo(atuais, disparo)",
        "jsonEncode(",
        "return false;",
    ):
        exigir(marca in store, f"registro_ativacao_store.dart sem «{marca}»")

    controlador = ler(LIB / "services" / "kws_controller.dart")
    if controlador:
        for marca in (
            "RegistroDaAtivacao? registro",
            "_registro.registrar(DisparoDaAtivacao(",
            "palavra: HotwordDoModo.nomeAmigavel(keyword),",
            "conjunto: PersonaAtiva.atual,",
            "_lastWake = keyword;",
        ):
            exigir(marca in controlador,
                   f"kws_controller.dart sem «{marca}»")
        # A confiança vem do motor; sem nota, o campo fica nulo.
        exigir("confianca: null" not in controlador,
               "o controlador não deve fixar confiança zero")

    modo = ler(LIB / "core" / "hotword_por_modo.dart")
    if modo:
        exigir("static String nomeAmigavel(String ouvido)" in modo,
               "o registro precisa do nome legível dos dois conjuntos")
        exigir("variantesUltron" in modo.split("nomeAmigavel")[1][:400],
               "o nome legível do ULTRON precisa sair das variantes dele")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "disparos_ativacao_card.dart")
    if cartao:
        for marca in (
            "class DisparosDaAtivacaoCard",
            "ValueKey('disparos-card')",
            "ValueKey('disparos-limpar')",
            "ValueKey('disparo-",
            "RegistroDeDisparos.resumo(_disparos)",
            "confiança ${_disparos[i].confiancaTexto}",
        ):
            exigir(marca in cartao, f"disparos_ativacao_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "kws_settings_page.dart")
    if pagina:
        exigir("const DisparosDaAtivacaoCard()" in pagina,
               "a tela de voz não mostra o registro dos disparos")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "registro_ativacao_test.dart"
    exigir(puro.is_file(), "tool/registro_ativacao_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("RegistroDeDisparos.limite", "comNovo", "sanear",
                      "não informada", "conjunto do ULTRON", "resumo"):
            exigir(termo in texto, f"registro_ativacao_test.dart sem «{termo}»")

    for nome, termos in {
        "registro_ativacao_store_test.dart": (
            "RegistroDeAtivacaoStore", "chaveRegistroAtivacao",
            "json corrompido", "limpar apaga"),
        "disparos_ativacao_card_test.dart": (
            "disparos-card", "disparos-limpar", "confiança não informada"),
        "registro_ativacao_wiring_test.dart": (
            "RegistroFalso", "palavra legível", "conjunto do ULTRON"),
    }.items():
        caminho = APP / "test" / nome
        exigir(caminho.is_file(), f"test/{nome} não existe")
        if caminho.is_file():
            texto = caminho.read_text(encoding="utf-8")
            for termo in termos:
                exigir(termo in texto, f"{nome} sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/registro_ativacao_test.dart" in nucleo,
           "o teste do registro não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_157.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 157", "registro dos últimos disparos",
                      "DisparoDaAtivacao", "RegistroDeDisparos",
                      "disparos-limpar"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-09_157-registro-de-disparos.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("20 disparos", "confiança", "conjunto armado",
                      "registro"):
            exigir(termo in texto, f"relatório 157 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_registro()
    contrato_da_gravacao()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 157: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 157 — últimos 20 disparos com hora, palavra, conjunto "
          "armado e confiança honesta, gravados e visíveis na tela.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
