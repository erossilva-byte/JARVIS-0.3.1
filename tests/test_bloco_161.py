#!/usr/bin/env python3
"""Contrato do bloco 161 — Fase 6: arquivos empacotados da ativação.

O que este contrato prende:

1. `assets/hotwords/keywords_jarvis.txt` e `keywords_ultron.txt` existem, estão
   no pubspec e cada linha usa tokens que o `tokens.txt` do modelo conhece;
2. o formato é o mesmo do núcleo declarado: comentários com `#`, sem vazio,
   limite de 16 linhas;
3. o Dart lê os arquivos (`conjunto_empacotado.dart`,
   `conjuntos_empacotados.dart`) e o serviço grava o que veio do APK, com
   queda para o conjunto fixo quando o asset falta;
4. o conjunto do ULTRON conta como presente quando o asset está no APK;
5. o Android lê os mesmos arquivos em `flutter_assets`;
6. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
ASSETS = APP / "assets" / "hotwords"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


def linhas_validas(texto: str) -> list[str]:
    vistas: set[str] = set()
    saida: list[str] = []
    for crua in texto.splitlines():
        linha = " ".join(crua.split())
        if not linha or linha.startswith("#") or linha in vistas:
            continue
        vistas.add(linha)
        saida.append(linha)
    return saida


def tokens_do_modelo() -> set[str]:
    texto = ler(APP / "test" / "fixtures" / "kws" / "tokens.txt")
    return {linha.split()[0] for linha in texto.splitlines() if linha.split()}


def contrato_dos_arquivos() -> None:
    jarvis = ler(ASSETS / "keywords_jarvis.txt")
    ultron = ler(ASSETS / "keywords_ultron.txt")
    if not jarvis or not ultron:
        return

    pubspec = ler(APP / "pubspec.yaml")
    exigir("- assets/hotwords/" in pubspec,
           "o pubspec não empacota assets/hotwords/")

    linhas_jarvis = linhas_validas(jarvis)
    linhas_ultron = linhas_validas(ultron)
    exigir(len(linhas_jarvis) >= 8,
           f"o arquivo do JARVIS precisa do conjunto de fábrica (tem "
           f"{len(linhas_jarvis)})")
    exigir(len(linhas_ultron) == 3,
           f"o arquivo do ULTRON precisa de três linhas (tem "
           f"{len(linhas_ultron)})")
    exigir(linhas_ultron == ['▁ UL T RO N', '▁ U T RO N', '▁A L T RO N'],
           "as três linhas do ULTRON precisam ser as do tokenizador oficial")
    exigir('▁JA R VI S' in linhas_jarvis,
           "o arquivo do JARVIS precisa conter “▁JA R VI S”")
    exigir(len(linhas_jarvis) <= 16 and len(linhas_ultron) <= 16,
           "nenhum arquivo pode passar do limite de 16 linhas")
    exigir("Jarvis" not in " ".join(linhas_ultron),
           "o arquivo do ULTRON não pode conter a linha do JARVIS")

    # Cada token tem de existir no vocabulário do modelo.
    modelo = tokens_do_modelo()
    if modelo:
        for nome, linhas in (("JARVIS", linhas_jarvis), ("ULTRON", linhas_ultron)):
            for linha in linhas:
                for token in linha.split():
                    exigir(token in modelo,
                           f"token «{token}» do arquivo do {nome} não existe no "
                           f"tokens.txt do modelo")

    # Fixture gerada pelo tokenizador oficial (Fase 1): o asset, o núcleo Dart
    # e o fixture precisam dizer a mesma tokenização.
    fixture = APP / "test" / "fixtures" / "kws" / "hotwords_esperadas.json"
    if not fixture.is_file():
        falhas.append("falta a fixture hotwords_esperadas.json")
        return
    esperadas = json.loads(ler(fixture))
    palavras = esperadas.get("palavras", {})
    exigir(linhas_ultron == esperadas.get("ultron_linhas"),
           "keywords_ultron.txt diverge da fixture do tokenizador oficial")
    for palavra in ("ULTRON", "UTRON", "ALTRON"):
        exigir(f"tokens: '{palavras.get(palavra, '')}'" in ler(LIB / "core" / "hotword_por_modo.dart"),
               f"variantesUltron.{palavra} não usa a linha da fixture")
        for token in str(palavras.get(palavra, "")).split():
            exigir(token in modelo, f"token «{token}» da fixture de {palavra} não existe no modelo")
    exigir(esperadas.get("versao_sherpa_onnx") == "1.13.8",
           "a fixture precisa registrar a versão 1.13.8 do tokenizador")
    exigir("text2token" in str(esperadas.get("comando", "")),
           "a fixture precisa registrar o comando oficial do tokenizador")
    gerador = RAIZ / "tools" / "gerar_fixture_hotwords.py"
    exigir(gerador.is_file() and "text2token" in ler(gerador),
           "falta o gerador/validador da fixture (tools/gerar_fixture_hotwords.py)")


def contrato_do_core() -> None:
    nucleo = ler(LIB / "core" / "conjunto_empacotado.dart")
    if not nucleo:
        return
    for marca in (
        "static const String caminhoJarvis",
        "'assets/hotwords/keywords_jarvis.txt'",
        "static const String caminhoUltron",
        "'assets/hotwords/keywords_ultron.txt'",
        "static const int limite = 16",
        "static List<String> linhasDoTexto(String texto)",
        "linha.startsWith('#')",
        "static bool excedeLimite(String texto)",
    ):
        exigir(marca in nucleo, f"core/conjunto_empacotado.dart sem «{marca}»")


def contrato_do_servico() -> None:
    leitor = ler(LIB / "services" / "conjuntos_empacotados.dart")
    if leitor:
        for marca in (
            "class ConjuntosEmpacotados",
            "Future<String> Function(String caminho)? ler",
            "rootBundle.loadString",
            "Future<List<String>> linhasDe(Persona persona)",
            "catch (_) {\n      linhas = const [];",
        ):
            exigir(marca in leitor,
                   f"services/conjuntos_empacotados.dart sem «{marca}»")

    servico = ler(LIB / "services" / "hotword_modo_service.dart")
    if servico:
        for marca in (
            "ConjuntosEmpacotados? conjuntos,",
            "final empacotadas = await _conjuntos.linhasDe(persona);",
            "final linhas = empacotadas.isNotEmpty",
            "await _conjuntos.existe(Persona.ultron)",
        ):
            exigir(marca in servico,
                   f"hotword_modo_service.dart sem «{marca}»")

    android = ler(APP / "android" / "KwsForegroundService.kt")
    if android:
        for marca in (
            'linhasEmpacotadas(context, "keywords_ultron.txt")',
            'linhasEmpacotadas(context, "keywords_jarvis.txt")',
            'context.assets.open("flutter_assets/assets/hotwords/$nome")',
            "fun linhasJarvisArmadas(context: Context): String",
            '.filter { it.isNotEmpty() && !it.startsWith("#") }',
            ".take(16)",
        ):
            exigir(marca in android, f"KwsForegroundService.kt sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "conjunto_empacotado_test.dart"
    exigir(puro.is_file(), "tool/conjunto_empacotado_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("caminhoDe", "linhasDoTexto", "excedeLimite",
                      "normalizar", "limite"):
            exigir(termo in texto,
                   f"conjunto_empacotado_test.dart sem «{termo}»")

    carregador = APP / "test" / "conjuntos_empacotados_test.dart"
    exigir(carregador.is_file(),
           "test/conjuntos_empacotados_test.dart não existe")
    if carregador.is_file():
        texto = carregador.read_text(encoding="utf-8")
        for termo in ("caminhoJarvis", "caminhoUltron", "limparCache",
                      "asset faltando"):
            exigir(termo in texto,
                   f"conjuntos_empacotados_test.dart sem «{termo}»")

    servico = APP / "test" / "hotword_modo_service_test.dart"
    if servico.is_file():
        texto = servico.read_text(encoding="utf-8")
        for termo in ("arquivo empacotado", "cai para o conjunto do núcleo",
                      "quando vem do APK"):
            exigir(termo in texto,
                   f"hotword_modo_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/conjunto_empacotado_test.dart" in nucleo,
           "o teste do conjunto empacotado não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_161.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 161", "Arquivos empacotados da ativação",
                      "ConjuntoEmpacotado", "ConjuntosEmpacotados",
                      "keywords_ultron.txt"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-10_161-arquivos-empacotados-da-ativacao.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("keywords_jarvis.txt", "keywords_ultron.txt",
                      "rootBundle", "flutter_assets", "limite"):
            exigir(termo in texto, f"relatório 161 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_dos_arquivos()
    contrato_do_core()
    contrato_do_servico()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 161: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 161 — os conjuntos saem de keywords_jarvis.txt e "
          "keywords_ultron.txt, com tokens do modelo e queda segura.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
