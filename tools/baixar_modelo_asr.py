#!/usr/bin/env python3
"""Baixa e confere o modelo local de reconhecimento de fala (Fase 2, bloco 2E).

Uso (da pasta flutter_app, como os outros scripts de preparo):

    python3 ../tools/baixar_modelo_asr.py android/app

Destino: <app>/src/main/assets/asr/
  - whisper-encoder.onnx  (tiny-encoder.int8.onnx do pacote)
  - whisper-decoder.onnx  (tiny-decoder.int8.onnx do pacote)
  - tokens.txt            (tiny-tokens.txt do pacote)

O modelo não entra no repositório: o CI baixa antes do Gradle e confere o
SHA-256 e o tamanho dos três arquivos. `JarvisAsrLocal.kt` repete os mesmos
hashes e confere de novo na cópia dos assets para o aparelho.

Modelo: sherpa-onnx-whisper-tiny (Whisper tiny multilíngue quantizado em int8)
Fonte: k2-fsa/sherpa-onnx, release `asr-models`, arquivo
`sherpa-onnx-whisper-tiny.tar.bz2`.
Licença: MIT (Whisper, OpenAI; conversão sherpa-onnx).
O reconhecimento roda no aparelho, via OfflineRecognizer do AAR sherpa-onnx
1.13.8; nada sai do aparelho.

Uso offline (CI sem rede, modelo já baixado):

    python3 ../tools/baixar_modelo_asr.py android/app --conferir

O código de saída é 1 quando o tamanho ou o SHA-256 não batem.
"""
from __future__ import annotations

import hashlib
import shutil
import sys
import tarfile
import tempfile
import urllib.request
from pathlib import Path

MODELO = "sherpa-onnx-whisper-tiny"
TARBALL = f"{MODELO}.tar.bz2"
URL = (
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/"
    f"asr-models/{TARBALL}"
)
SHA_TARBALL = "c46116994e539aa165266d96b325252728429c12535eb9d8b6a2b10f129e66b1"
TAMANHO_TARBALL = 116_204_861
LICENCA = "MIT"

# (arquivo dentro do pacote, nome no APK, SHA-256, tamanho em bytes)
ARQUIVOS = (
    (
        "tiny-encoder.int8.onnx",
        "whisper-encoder.onnx",
        "d24fb083ae3b1041fc24e97971d60e280c9342201fbb67b0ab428a8b4a51a434",
        12_937_772,
    ),
    (
        "tiny-decoder.int8.onnx",
        "whisper-decoder.onnx",
        "d2fece8dd42771f1df975c6c0445770d0c292bf7547c2cae04a6c0cc57540925",
        89_855_401,
    ),
    (
        "tiny-tokens.txt",
        "tokens.txt",
        "b34b360dbb493e781e479794586d661700670d65564001f23024971d1f2fa126",
        816_730,
    ),
)


def sha256_de(arquivo: Path) -> str:
    resumo = hashlib.sha256()
    with arquivo.open("rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""):
            resumo.update(bloco)
    return resumo.hexdigest()


def conferir_arquivo(arquivo: Path, esperado: str, tamanho: int) -> None:
    if not arquivo.is_file():
        raise SystemExit(f"Arquivo de ASR ausente: {arquivo}")
    lido = arquivo.stat().st_size
    if lido != tamanho:
        raise SystemExit(
            f"Tamanho inesperado para {arquivo.name}: {lido} bytes "
            f"(esperado {tamanho})"
        )
    hash_lido = sha256_de(arquivo)
    if hash_lido != esperado:
        raise SystemExit(
            f"SHA-256 inesperado para {arquivo.name}: {hash_lido} "
            f"(esperado {esperado})"
        )


def baixar(destino: Path) -> None:
    print(f"Baixando {URL}")
    pedido = urllib.request.Request(URL, headers={"User-Agent": "JARVIS-Nova-build"})
    temporario = destino.with_suffix(destino.suffix + ".part")
    with urllib.request.urlopen(pedido, timeout=300) as resposta, temporario.open(
        "wb"
    ) as saida:
        shutil.copyfileobj(resposta, saida, length=1 << 20)
    temporario.replace(destino)


def extrair(tarball: Path, destino_dir: Path) -> None:
    for interno, nome, esperado, tamanho in ARQUIVOS:
        destino = destino_dir / nome
        with tarfile.open(tarball, "r:bz2") as pacote:
            membro = None
            for candidato in pacote.getmembers():
                if candidato.isfile() and Path(candidato.name).name == interno:
                    membro = candidato
                    break
            if membro is None:
                raise SystemExit(f"{interno} não está em {tarball}")
            temporario = destino.with_suffix(destino.suffix + ".part")
            with pacote.extractfile(membro) as entrada, temporario.open("wb") as saida:
                if entrada is None:
                    raise SystemExit(f"Não foi possível ler {interno}")
                shutil.copyfileobj(entrada, saida, length=1 << 20)
        try:
            conferir_arquivo(temporario, esperado, tamanho)
            temporario.replace(destino)
        finally:
            if temporario.exists():
                temporario.unlink()


def principal() -> None:
    argumentos = [a for a in sys.argv[1:] if not a.startswith("--")]
    somente_conferir = "--conferir" in sys.argv[1:]
    app = Path(argumentos[0] if argumentos else "android/app")
    if not app.is_dir():
        raise SystemExit(f"Pasta do app Android não encontrada: {app}")
    destino_dir = app / "src" / "main" / "assets" / "asr"
    destino_dir.mkdir(parents=True, exist_ok=True)

    if somente_conferir:
        for _, nome, esperado, tamanho in ARQUIVOS:
            conferir_arquivo(destino_dir / nome, esperado, tamanho)
        print(f"Modelo de ASR conferido: {destino_dir} ({len(ARQUIVOS)} arquivos)")
        return

    if all((destino_dir / nome).is_file() for _, nome, _, _ in ARQUIVOS):
        for _, nome, esperado, tamanho in ARQUIVOS:
            conferir_arquivo(destino_dir / nome, esperado, tamanho)
        print(
            f"Modelo de ASR já presente e conferido: {destino_dir} "
            f"({sum(t for *_, t in ARQUIVOS)} bytes)"
        )
        return

    with tempfile.TemporaryDirectory(prefix="jarvis-asr-") as temp:
        pasta = Path(temp)
        tarball = pasta / TARBALL
        if tarball.is_file():
            conferir_arquivo(tarball, SHA_TARBALL, TAMANHO_TARBALL)
        else:
            baixar(tarball)
            conferir_arquivo(tarball, SHA_TARBALL, TAMANHO_TARBALL)
        extrair(tarball, destino_dir)

    for _, nome, esperado, tamanho in ARQUIVOS:
        conferir_arquivo(destino_dir / nome, esperado, tamanho)
    print(f"Modelo de ASR pronto: {destino_dir} ({sum(t for *_, t in ARQUIVOS)} bytes)")
    for interno, nome, esperado, _ in ARQUIVOS:
        print(f"  {nome} <- {interno}  SHA-256 {esperado}")
    print(f"Licença: {LICENCA} · modelo: {MODELO} · pacote SHA-256 {SHA_TARBALL}")


if __name__ == "__main__":
    principal()
