#!/usr/bin/env python3
"""Contrato do bloco 172 — esteiras honestas antes da próxima função.

O roteiro lista três defeitos para corrigir antes de qualquer função nova.
Dois não dependem de aparelho e este bloco fecha:

1. `ci.yml` era a esteira morta do Capacitor: copiava arquivos para `www/`,
   rodava `npx cap add android` e publicava um artefato `1.110.0`. Agora valida
   a árvore Flutter nas branches e compila um APK de debug;
2. `flutter-apk-teste.yml` não conferia a versão: agora usa
   `ci/conferir_versao.py`, a mesma regra da esteira oficial.

O terceiro (evidência de APK instalado em aparelho) continua aberto e está
dito no relatório.
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
WORKFLOWS = RAIZ / ".github" / "workflows"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


def contrato_do_portao() -> None:
    script = ler(RAIZ / "ci" / "conferir_versao.py")
    if not script:
        return
    for marca in (
        "def ler_versao_do_pubspec",
        "def conferir(",
        "versionCode divergente",
        "não bate com a versão",
        "Saída: uma linha",
    ):
        exigir(marca in script, f"ci/conferir_versao.py sem «{marca}»")

    teste = RAIZ / "tests" / "test_conferir_versao.py"
    exigir(teste.is_file(), "tests/test_conferir_versao.py não existe")
    if teste.is_file():
        saida = subprocess.run([sys.executable, str(teste)], cwd=RAIZ,
                               capture_output=True, text=True, timeout=120)
        exigir(saida.returncode == 0,
               "o teste do portão de versão falhou: "
               + (saida.stderr.strip().splitlines()[-1] if saida.stderr.strip() else "sem saída"))
        exigir("OK: portão de versão" in saida.stdout,
               "o teste do portão não terminou com OK")


def contrato_da_esteira_de_branches() -> None:
    ci = ler(WORKFLOWS / "ci.yml")
    if not ci:
        return
    for marca in (
        "feat/**",
        "fix/**",
        "integration/**",
        "work/**",
        "flutter analyze",
        "flutter test",
        "ci/contratos_python.py",
        "flutter build apk --debug",
        "ci/conferir_versao.py",
        "jarvis-flutter-apk-branch",
    ):
        exigir(marca in ci, f"ci.yml sem «{marca}»")
    for proibido, motivo in (
        ("npx cap add android", "o build Capacitor saiu desta árvore"),
        ("cap sync", "o build Capacitor saiu desta árvore"),
        ("1.110.0", "o artefato com versão de meses atrás não pode voltar"),
        ("cp index.html", "copiar o app JS para www/ não é o app Flutter"),
    ):
        exigir(proibido not in ci, f"ci.yml ainda tem «{proibido}»: {motivo}")


def contrato_da_esteira_de_teste() -> None:
    teste = ler(WORKFLOWS / "flutter-apk-teste.yml")
    if not teste:
        return
    posicao = teste.find("ci/conferir_versao.py")
    build = teste.find("flutter build apk --release")
    exigir(posicao >= 0, "a esteira de teste não confere a versão")
    exigir(build >= 0, "a esteira de teste não compila o APK")
    exigir(0 <= posicao < build, "a versão precisa ser conferida antes de compilar")
    exigir("versionCode" not in teste or "conferir_versao" in teste,
           "a esteira de teste inventou uma regra de versão própria")

    # A esteira oficial continua exigindo a chave de release e a tag.
    oficial = ler(WORKFLOWS / "flutter-release-apk.yml")
    for marca in ("--exigir-release", "GITHUB_REF_TYPE", "VERSAO.json"):
        exigir(marca in oficial, f"flutter-release-apk.yml perdeu «{marca}»")


def contrato_dos_registros() -> None:
    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    for esperado in ("tests/test_bloco_172.py", "tests/test_conferir_versao.py"):
        exigir(esperado in suite, f"{esperado} não está no test:all")

    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 172", "conferir_versao", "Capacitor"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-11_172-esteiras-versionadas.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("Capacitor", "versionCode", "Limites"):
            exigir(termo in texto, f"relatório 172 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_portao()
    contrato_da_esteira_de_branches()
    contrato_da_esteira_de_teste()
    contrato_dos_registros()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 172: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 172 — a esteira de branches valida o Flutter, e as duas "
          "esteiras de APK conferem a versão antes de compilar.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
