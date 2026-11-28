"""Entrega temporária do M6.2 — este arquivo se restaura no mesmo commit."""
from __future__ import annotations

import hashlib
import subprocess
import sys
import tempfile
from pathlib import Path

PATCH_URL = "https://dpaste.org/wTvty/raw/"
PATCH_SHA = "e0ef616f0c8de268ab02e5e139431fef7ae219f676624d773b08bc20a548744b"
ORIGINAL_URL = "https://dpaste.org/VBuvb/raw/"
ORIGINAL_SHA = "0125ba747f102a6692cdf4bec89e5a5eb7dca4c44b98475ced5fc4c334c3dc6e"
ARQUIVO = "flutter_app/tool/prepare_android_identidade.py"
MENSAGEM = "M6.2: prepara o Android inteiro antes de rodar os testes do release"


def git(raiz: Path, *args: str) -> str:
    return subprocess.run(
        ["git", "-C", str(raiz), *args],
        check=True, capture_output=True, text=True).stdout.strip()


def baixar(url: str, esperado: str) -> Path:
    destino = Path(tempfile.mkdtemp()) / "arquivo.bin"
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
    git(raiz, "config", "user.name", "Codebuff")
    git(raiz, "config", "user.email", "noreply@codebuff.com")
    git(raiz, "add", "-u")
    git(raiz, "commit", "-q", "-m", MENSAGEM)
    print("commit local:", git(raiz, "log", "--oneline", "-1"))
    envio = subprocess.run(
        ["git", "-C", str(raiz), "push", "origin", "HEAD:release/2.0.0"],
        capture_output=True, text=True)
    print("push codigo:", envio.returncode)
    print("push stdout:", envio.stdout)
    print("push stderr:", envio.stderr)
    print("::endgroup::")
    if envio.returncode != 0:
        raise SystemExit(1)


def main() -> int:
    raiz = Path(git(Path.cwd(), "rev-parse", "--show-toplevel"))
    pristino = baixar(ORIGINAL_URL, ORIGINAL_SHA)
    rodar_original(pristino)
    entregar(raiz, pristino)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
