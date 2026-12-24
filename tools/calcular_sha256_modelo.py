#!/usr/bin/env python3
"""Calcula SHA-256 e tamanho de um arquivo de modelo, para preencher
`tools/baixar_modelo_kws_ptbr.py` e `CatalogoModeloKws.ptBr`.

Uso:

    python3 tools/calcular_sha256_modelo.py caminho/para/kws-ptbr.onnx

Não baixa nem publica nada: só lê o arquivo local e imprime as constantes.
Quando o modelo pt-BR for obtido (ver seção "Como obter" em
baixar_modelo_kws_ptbr.py), rode este script sobre ele e cole os valores.

Saída: bloco pronto para colar em `baixar_modelo_kws_ptbr.py` e em
`core/modelo_kws.dart` (CatalogoModeloKws.ptBr).
"""
from __future__ import annotations

import hashlib
import sys
from pathlib import Path


def sha256_de(arquivo: Path) -> str:
    resumo = hashlib.sha256()
    with arquivo.open("rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""):
            resumo.update(bloco)
    return resumo.hexdigest()


def principal() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("Uso: calcular_sha256_modelo.py <arquivo>")
    arquivo = Path(sys.argv[1])
    if not arquivo.is_file():
        raise SystemExit(f"Arquivo não encontrado: {arquivo}")
    tamanho = arquivo.stat().st_size
    sha = sha256_de(arquivo)
    nome = arquivo.name
    print("# --- baixar_modelo_kws_ptbr.py ---")
    print(f'URL = ""  # preencher com a URL de download publicada')
    print(f'SHA_MODELO = "{sha}"  # 64 hex')
    print(f"TAMANHO_MODELO = {tamanho}")
    print(f'ARQUIVO = "{nome}"')
    print()
    print("# --- CatalogoModeloKws.ptBr (core/modelo_kws.dart) ---")
    print(f"  nomeArquivo: '{arquivo.stem}',")
    print(f"  sha256Esperado: '{sha}',")
    print(f"  tamanhoEsperado: {tamanho},")
    print()
    print(f"SHA-256: {sha}")
    print(f"Tamanho: {tamanho} bytes")


if __name__ == "__main__":
    principal()
