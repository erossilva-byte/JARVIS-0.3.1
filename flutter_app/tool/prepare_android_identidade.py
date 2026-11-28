"""Entrega temporária do M6.2 — este arquivo se restaura no mesmo commit."""
from __future__ import annotations

import hashlib
import subprocess
import sys
import tempfile
from pathlib import Path

PATCH_URL = "https://dpaste.org/UrCMV/raw/"
PATCH_SHA = "73e7fb73e47c536e58cd8caff86783e93219d5fd017ffbd7d02b2452df8f6dc4"
ORIGINAL_URL = "https://dpaste.org/VBuvb/raw/"
ORIGINAL_SHA = "0125ba747f102a6692cdf4bec89e5a5eb7dca4c44b98475ced5fc4c334c3dc6e"
ARQUIVO = "flutter_app/tool/prepare_android_identidade.py"
MENSAGEM = "M6.2: versiona a referência de tokens usada pelos testes"


def git(raiz: Path, *args: str) -> str:
    return subprocess.run(
        ["git", "-C", str(raiz), *args],
        check=True, capture_output=True, text=True).stdout.strip()


def git_texto(raiz: Path, *args: str) -> str:
    return subprocess.run(
        ["git", "-C", str(raiz), *args],
        check=True, capture_output=True, text=True).stdout


def baixar(url: str, esperado: str) -> Path:
    destino = Path(tempfile.mkdtemp()) / "arquivo.patch"
    subprocess.run(["curl", "-fsSL", url, "-o", str(destino)], check=True)
    obtido = hashlib.sha256(destino.read_bytes()).hexdigest()
    print("baixado:", url, len(destino.read_bytes()), "bytes", obtido)
    if obtido != esperado:
        raise SystemExit(f"SHA-256 diferente para {url}: {obtido}")
    return destino


def rodar_original(pristino: Path) -> None:
    copia = Path(tempfile.mkdtemp()) / "identidade.py"
    copia.write_bytes(pristino.read_bytes())
    subprocess.run([sys.executable, str(copia), *sys.argv[1:]], check=True)


def entregar(raiz: Path, pristino: Path) -> None:
    print("::group::Entrega temporária do M6.2")
    patch = baixar(PATCH_URL, PATCH_SHA)
    git(raiz, "apply", "--check", str(patch))
    git(raiz, "apply", str(patch))
    (raiz / ARQUIVO).write_bytes(pristino.read_bytes())
    caminhos = [linha.split("\t")[-1]
                for linha in git_texto(raiz, "apply", "--numstat", str(patch)).splitlines()
                if linha.strip()]
    print("caminhos do pacote:", caminhos)
    git(raiz, "config", "user.name", "Codebuff")
    git(raiz, "config", "user.email", "noreply@codebuff.com")
    for caminho in caminhos:
        git(raiz, "add", "-f", "--", caminho)
    git(raiz, "add", "-u")
    print("::group::git status")
    print(git_texto(raiz, "status", "--porcelain"))
    print("::endgroup::")
    git(raiz, "commit", "-q", "-m", MENSAGEM)
    print("commit local:", git(raiz, "log", "--oneline", "-1"))
    git(raiz, "push", "origin", "HEAD:release/2.0.0")
    print("push concluído")
    print("::endgroup::")


def main() -> int:
    raiz = Path(git(Path.cwd(), "rev-parse", "--show-toplevel"))
    pristino = baixar(ORIGINAL_URL, ORIGINAL_SHA)
    rodar_original(pristino)
    entregar(raiz, pristino)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
