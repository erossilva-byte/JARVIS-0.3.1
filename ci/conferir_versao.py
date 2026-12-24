#!/usr/bin/env python3
"""Confere a versão antes de compilar um APK — bloco 172.

A esteira de release já comparava tag, `pubspec.yaml` e `VERSAO.json`; a de
teste não, então um APK de teste podia sair com número diferente do publicado.
Este script é a regra única:

- `pubspec.yaml` e `VERSAO.json` precisam ter a mesma versão e o mesmo
  versionCode;
- `package.json` precisa ter a mesma versão;
- quando há tag (`--tag v2.2.0`, `--tag android-v2.2.0`), ela precisa ser a
  mesma versão;
- a tag de release do APK Android usa o prefixo `android-v`; `v` e `android-v`
  são aceitos, o resto é recusado.

Uso:
    python3 ci/conferir_versao.py
    python3 ci/conferir_versao.py --pubspec flutter_app/pubspec.yaml \
        --versao VERSAO.json --pacote package.json --tag android-v3.14.0

Saída: uma linha "Versão conferida: X (versionCode N)." e código 0. Em
divergência, imprime o motivo e sai com 1.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


class ErroDeVersao(Exception):
    """Versão ausente, torta ou divergente."""


def ler_versao_do_pubspec(caminho: Path) -> tuple[str, int]:
    try:
        texto = caminho.read_text(encoding="utf-8")
    except OSError as e:
        raise ErroDeVersao(f"não consegui ler {caminho}: {e}") from e
    achado = re.search(r"^version:\s*([0-9]+(?:\.[0-9]+)*)\+([0-9]+)\s*$",
                       texto, re.MULTILINE)
    if not achado:
        raise ErroDeVersao(
            f"{caminho.name} sem «version: X.Y.Z+versionCode»")
    return achado.group(1), int(achado.group(2))


def ler_json(caminho: Path, campo: str) -> object:
    try:
        dados = json.loads(caminho.read_text(encoding="utf-8"))
    except OSError as e:
        raise ErroDeVersao(f"não consegui ler {caminho}: {e}") from e
    except json.JSONDecodeError as e:
        raise ErroDeVersao(f"{caminho.name} não é JSON válido: {e}") from e
    if campo not in dados:
        raise ErroDeVersao(f"{caminho.name} sem o campo «{campo}»")
    return dados[campo]


def conferir(
    pubspec: Path,
    versao_json: Path,
    pacote: Path | None = None,
    tag: str = "",
) -> tuple[str, int]:
    """Devolve (versão, versionCode) ou levanta `ErroDeVersao`."""
    versao, codigo = ler_versao_do_pubspec(pubspec)

    versao_declarada = str(ler_json(versao_json, "version")).strip()
    codigo_declarado = ler_json(versao_json, "versionCode")
    if versao_declarada != versao:
        raise ErroDeVersao(
            f"{pubspec.name} ({versao}) e {versao_json.name} "
            f"({versao_declarada}) divergem.")
    if not isinstance(codigo_declarado, int) or codigo_declarado != codigo:
        raise ErroDeVersao(
            f"versionCode divergente: {pubspec.name} ({codigo}) e "
            f"{versao_json.name} ({codigo_declarado}).")

    if pacote is not None:
        versao_do_pacote = str(ler_json(pacote, "version")).strip()
        if versao_do_pacote != versao:
            raise ErroDeVersao(
                f"{pacote.name} ({versao_do_pacote}) e {pubspec.name} "
                f"({versao}) divergem.")

    if tag:
        limpa = tag.strip()
        if limpa.startswith("android-v"):
            limpa = limpa[len("android-v"):]
        elif limpa.startswith("v"):
            limpa = limpa[1:]
        if limpa != versao:
            raise ErroDeVersao(
                f"tag {tag} não bate com a versão {versao} do {pubspec.name}.")
    return versao, codigo


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Confere a versão antes de compilar.")
    parser.add_argument("--pubspec", default=str(RAIZ / "flutter_app" / "pubspec.yaml"))
    parser.add_argument("--versao", default=str(RAIZ / "VERSAO.json"))
    parser.add_argument("--pacote", default=str(RAIZ / "package.json"))
    parser.add_argument("--tag", default="", help="tag do Release (vX.Y.Z ou android-vX.Y.Z)")
    args = parser.parse_args(argv)

    try:
        versao, codigo = conferir(
            Path(args.pubspec),
            Path(args.versao),
            Path(args.pacote) if args.pacote else None,
            args.tag,
        )
    except ErroDeVersao as e:
        print(f"FALHA: {e}", file=sys.stderr)
        return 1
    print(f"Versão conferida: {versao} (versionCode {codigo}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
