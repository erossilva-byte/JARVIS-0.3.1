#!/usr/bin/env python3
"""Baixa e confere o modelo de locutor (Fase 2, bloco 2B).

Uso (da pasta flutter_app, como os outros scripts de preparo):

    python3 ../tools/baixar_modelo_locutor.py android/app

O destino é <app>/src/main/assets/locutor/locutor.onnx. O modelo não entra no
repositório (28 MB); o CI baixa antes do Gradle e confere o SHA-256.

Modelo: 3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx
Fonte: k2-fsa/sherpa-onnx, release `speaker-recongition-models` (nome original
com o erro de digitação do upstream). Licença: Apache-2.0 (3D-Speaker).
O reconhecimento roda no aparelho, via SpeakerEmbeddingExtractor do AAR
sherpa-onnx 1.13.8; nada sai do aparelho.
"""
from __future__ import annotations

import hashlib
import shutil
import sys
import urllib.request
from pathlib import Path

NOME = "3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx"
SHA256 = "53cab20ba8f2eb2f6e2d89ecc18e88ef3222169b61b4419cbc13666744a4574b"
TAMANHO = 28_281_165
URL = (
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/"
    f"speaker-recongition-models/{NOME}"
)
LICENCA = "Apache-2.0"
ARQUIVO_DESTINO = "locutor.onnx"


def sha256_de(arquivo: Path) -> str:
    resumo = hashlib.sha256()
    with arquivo.open("rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""):
            resumo.update(bloco)
    return resumo.hexdigest()


def baixar(destino: Path) -> None:
    print(f"Baixando {URL}")
    pedido = urllib.request.Request(URL, headers={"User-Agent": "JARVIS-Nova-build"})
    temporario = destino.with_suffix(destino.suffix + ".part")
    with urllib.request.urlopen(pedido, timeout=240) as resposta, temporario.open("wb") as saida:
        shutil.copyfileobj(resposta, saida, length=1 << 20)
    temporario.replace(destino)


def conferir(arquivo: Path) -> None:
    if not arquivo.is_file():
        raise SystemExit(f"Modelo de locutor ausente: {arquivo}")
    tamanho = arquivo.stat().st_size
    if tamanho != TAMANHO:
        raise SystemExit(
            f"Tamanho inesperado para {arquivo.name}: {tamanho} bytes "
            f"(esperado {TAMANHO})"
        )
    hash_lido = sha256_de(arquivo)
    if hash_lido != SHA256:
        raise SystemExit(
            f"SHA-256 inesperado para {arquivo.name}: {hash_lido} "
            f"(esperado {SHA256})"
        )


def main() -> None:
    app = Path(sys.argv[1] if len(sys.argv) > 1 else "android/app")
    if not app.is_dir():
        raise SystemExit(f"Pasta do app Android não encontrada: {app}")
    destino_dir = app / "src" / "main" / "assets" / "locutor"
    destino_dir.mkdir(parents=True, exist_ok=True)
    destino = destino_dir / ARQUIVO_DESTINO
    if destino.is_file():
        conferir(destino)
        print(f"Modelo de locutor já presente e conferido: {destino} ({destino.stat().st_size} bytes)")
        return
    baixar(destino)
    conferir(destino)
    print(f"Modelo de locutor pronto: {destino} ({destino.stat().st_size} bytes)")
    print(f"SHA-256: {SHA256}")
    print(f"Licença: {LICENCA} · modelo: {NOME}")


if __name__ == "__main__":
    main()
