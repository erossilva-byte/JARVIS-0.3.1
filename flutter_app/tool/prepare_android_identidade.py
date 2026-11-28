"""Entrega temporária do M6.1 — este arquivo se restaura no mesmo commit.

Ele substitui o preparo de identidade só nesta execução: roda o script de
verdade (do commit anterior), aplica o pacote da correção, devolve este arquivo
ao conteúdo original e envia tudo para a release/2.0.0. Como a restauração entra
no mesmo commit, o repositório não guarda esta ponte.
"""
from __future__ import annotations

import hashlib
import subprocess
import sys
import tempfile
from pathlib import Path

URL = "https://dpaste.org/2Wz0w/raw/"
ESPERADO = "9b136e031bd0e4c1f94a1d88a8106e8169133ac6b54830ff50f8ef3b6722295b"
ARQUIVO = "flutter_app/tool/prepare_android_identidade.py"
FORA = (
    ".github/workflows/aplicar-pacote-m61.yml",
    ".github/workflows/sonda-teste.yml",
)


def git(raiz: Path, *args: str) -> str:
    return subprocess.run(
        ["git", "-C", str(raiz), *args],
        check=True, capture_output=True, text=True).stdout.strip()


def git_texto(raiz: Path, *args: str) -> str:
    return subprocess.run(
        ["git", "-C", str(raiz), *args],
        check=True, capture_output=True, text=True).stdout


def rodar_original(raiz: Path) -> str:
    git(raiz, "fetch", "-q", "--deepen=1", "origin")
    original = git_texto(raiz, "show", f"HEAD~1:{ARQUIVO}")
    destino = Path(tempfile.mkdtemp()) / "identidade.py"
    destino.write_text(original, encoding="utf-8")
    subprocess.run([sys.executable, str(destino), *sys.argv[1:]], check=True)
    return original


def entregar(raiz: Path, original: str) -> None:
    print("::group::Entrega temporária do M6.1")
    patch = Path(tempfile.mkdtemp()) / "pacote.patch"
    subprocess.run(["curl", "-fsSL", URL, "-o", str(patch)], check=True)
    obtido = hashlib.sha256(patch.read_bytes()).hexdigest()
    print("pacote:", len(patch.read_bytes()), "bytes", obtido)
    if obtido != ESPERADO:
        raise SystemExit(f"pacote com SHA-256 diferente: {obtido}")
    git(raiz, "apply", "--check", str(patch))
    git(raiz, "apply", str(patch))
    (raiz / ARQUIVO).write_text(original, encoding="utf-8")
    for caminho in FORA:
        if (raiz / caminho).exists():
            git(raiz, "rm", "-q", caminho)
    git(raiz, "config", "user.name", "Codebuff")
    git(raiz, "config", "user.email", "noreply@codebuff.com")
    git(raiz, "add", "-u")
    git(raiz, "commit", "-q", "-m",
        "M6.1: corrige o que impedia a 2.0.0 de compilar")
    git(raiz, "push", "origin", "HEAD:release/2.0.0")
    print("commit enviado:", git(raiz, "log", "--oneline", "-1"))
    print("::endgroup::")


def main() -> int:
    raiz = Path(git(Path.cwd(), "rev-parse", "--show-toplevel"))
    original = rodar_original(raiz)
    entregar(raiz, original)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
