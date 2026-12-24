#!/usr/bin/env python3
"""Teste do portão de versão (`ci/conferir_versao.py`) — bloco 172.

Hermético: grava arquivos falsos numa pasta temporária e chama o script de
verdade. Não lê o projeto real, para o teste não quebrar quando a versão subir.
"""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SCRIPT = RAIZ / "ci" / "conferir_versao.py"

falhas: list[str] = []
verificacoes = 0


def exigir(condicao: bool, mensagem: str) -> None:
    global verificacoes
    verificacoes += 1
    if condicao:
        return
    falhas.append(mensagem)


def montar(pasta: Path, versao: str = "2.2.0", codigo: int = 20200,
           versao_json: str | None = None, codigo_json: int | None = None,
           pacote: str | None = None, pubspec: str | None = None) -> tuple[Path, Path, Path]:
    pub = pasta / "pubspec.yaml"
    pub.write_text(
        "name: jarvis_nova\n"
        + (pubspec if pubspec is not None else f"version: {versao}+{codigo}\n"),
        encoding="utf-8")
    ver = pasta / "VERSAO.json"
    ver.write_text(json.dumps({
        "version": versao if versao_json is None else versao_json,
        "versionCode": codigo if codigo_json is None else codigo_json,
        "versao": "x",
    }), encoding="utf-8")
    pac = pasta / "package.json"
    pac.write_text(json.dumps({
        "version": versao if pacote is None else pacote,
    }), encoding="utf-8")
    return pub, ver, pac


def rodar(pub: Path, ver: Path, pac: Path, tag: str = "") -> subprocess.CompletedProcess:
    comando = [sys.executable, str(SCRIPT),
               "--pubspec", str(pub), "--versao", str(ver), "--pacote", str(pac)]
    if tag:
        comando += ["--tag", tag]
    return subprocess.run(comando, capture_output=True, text=True, timeout=30)


def caso(nome: str, esperado_ok: bool, tag: str = "", **campos) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        pub, ver, pac = montar(Path(tmp), **campos)
        saida = rodar(pub, ver, pac, tag)
    if esperado_ok:
        exigir(saida.returncode == 0, f"{nome}: recusou versão boa — {saida.stderr.strip()}")
        exigir("Versão conferida" in saida.stdout,
               f"{nome}: não anunciou a versão conferida")
    else:
        exigir(saida.returncode != 0, f"{nome}: aceitou versão divergente")
        exigir("FALHA" in saida.stderr, f"{nome}: não explicou a recusa")


# Casos bons.
caso("versão igual nos três arquivos", True)
caso("tag com v vale", True, tag="v2.2.0")
caso("tag sem v vale", True, tag="2.2.0")
caso("tag android-v vale", True, tag="android-v2.2.0")

# Casos ruins.
caso("VERSAO.json com versão diferente", False, versao_json="2.3.0")
caso("versionCode diferente", False, codigo_json=20201)
caso("package.json com versão diferente", False, pacote="2.1.9")
caso("tag de outra versão", False, tag="v2.2.1")
caso("tag android-v de outra versão", False, tag="android-v2.2.1")
caso("tag com prefixo desconhecido", False, tag="pc-v2.2.0")
caso("pubspec sem versionCode", False, pubspec="version: 2.2.0\n")

# Arquivo ausente precisa falhar, não estourar.
with tempfile.TemporaryDirectory() as tmp:
    pub, ver, pac = montar(Path(tmp))
    ver.unlink()
    saida = rodar(pub, ver, pac)
exigir(saida.returncode != 0, "VERSAO.json ausente passou")
exigir("Traceback" not in saida.stderr, "arquivo ausente estourou em vez de explicar")

# O projeto real também precisa passar (é o que a esteira roda).
real = subprocess.run([sys.executable, str(SCRIPT)], capture_output=True, text=True,
                      timeout=30, cwd=RAIZ)
exigir(real.returncode == 0,
       f"o projeto real não passa no portão de versão: {real.stderr.strip()}")

if falhas:
    for f in falhas:
        print(f"FALHA: {f}")
    print(f"\nPortão de versão: {len(falhas)} problema(s) em {verificacoes} verificações.")
    raise SystemExit(1)
print(f"OK: portão de versão — {verificacoes} verificações.")
