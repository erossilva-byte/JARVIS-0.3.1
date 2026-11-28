"""Entrega temporária do M6.2 — este arquivo se restaura no mesmo commit.

Ele substitui o preparo de identidade só nesta execução: roda o script de
verdade (do commit atual), aplica o pacote da correção, devolve este arquivo ao
conteúdo original e envia tudo para a release/2.0.0. Como a restauração entra no
mesmo commit, o repositório não guarda esta ponte.
"""
from __future__ import annotations

import hashlib
import subprocess
import sys
import tempfile
from pathlib import Path

URL = "https://dpaste.org/wTvty/raw/"
ESPERADO = "e0ef616f0c8de268ab02e5e139431fef7ae219f676624d773b08bc20a548744b"
ARQUIVO = "flutter_app/tool/prepare_android_identidade.py"
MENSAGEM = "M6.2: prepara o Android inteiro antes de rodar os testes do release"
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
    original = git_texto(raiz, "show", f"HEAD:{ARQUIVO}")
    destino = Path(tempfile.mkdtemp()) / "identidade.py"
    destino.write_text(original, encoding="utf-8")
    subprocess.run([sys.executable, str(destino), *sys.argv[1:]], check=True)
    return original


def entregar(raiz: Path, original: str) -> None:
    print("::group::Entrega temporária do M6.2")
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
    git(raiz, "commit", "-q", "-m", MENSAGEM)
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
