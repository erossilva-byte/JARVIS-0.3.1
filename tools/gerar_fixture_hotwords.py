#!/usr/bin/env python3
"""Gera/confere a fixture de tokenização das palavras de ativação — Fases 0 e 1.

Usa o tokenizador oficial do sherpa-onnx (mesma versão da esteira, 1.13.8) e o
modelo KWS GigaSpeech 3.3M para transformar ULTRON, UTRON, ALTRON e JARVIS em
tokens. O resultado fica em
`flutter_app/test/fixtures/kws/hotwords_esperadas.json` e é comparado com:

- `flutter_app/assets/hotwords/keywords_ultron.txt` (as três linhas do ULTRON);
- `variantesUltron` em `flutter_app/lib/core/hotword_por_modo.dart`;
- `tokens.txt` do modelo (todo token precisa existir no vocabulário).

Uso:
    python3 tools/gerar_fixture_hotwords.py            # confere (falha se divergir)
    python3 tools/gerar_fixture_hotwords.py --gerar    # regrava a fixture
    python3 tools/gerar_fixture_hotwords.py --modelo-dir /caminho/do/modelo \\
        --cli /caminho/sherpa-onnx-cli

Sem `--modelo-dir`, baixa o zip do modelo oficial para uma pasta temporária.
O comando oficial executado é:
    sherpa-onnx-cli text2token --tokens tokens.txt --tokens-type cjkchar+bpe \\
        --bpe-model bpe.model palavras.txt saida.txt
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FIXTURE = RAIZ / "flutter_app/test/fixtures/kws/hotwords_esperadas.json"
TOKENS_FIXTURE = RAIZ / "flutter_app/test/fixtures/kws/tokens.txt"
ASSET_ULTRON = RAIZ / "flutter_app/assets/hotwords/keywords_ultron.txt"
DART = RAIZ / "flutter_app/lib/core/hotword_por_modo.dart"

MODELO = "sherpa-onnx-kws-zipformer-gigaspeech-3.3M-2024-01-01"
URL = (
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/kws-models/"
    f"{MODELO}.tar.bz2"
)
PALAVRAS = ["ULTRON", "UTRON", "ALTRON", "JARVIS"]


def sha256(caminho: Path) -> str:
    return hashlib.sha256(caminho.read_bytes()).hexdigest()


def baixar_modelo(destino: Path) -> Path:
    arquivo = destino / f"{MODELO}.tar.bz2"
    print(f"Baixando {URL}")
    pedido = urllib.request.Request(URL, headers={"User-Agent": "JARVIS-Nova-build"})
    with urllib.request.urlopen(pedido, timeout=180) as resposta, open(arquivo, "wb") as saida:
        shutil.copyfileobj(resposta, saida)
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(
            ["tar", "xjf", str(arquivo), "-C", tmp], check=True
        )
        pasta = Path(tmp) / MODELO
        final = destino / MODELO
        if not final.exists():
            shutil.copytree(pasta, final)
    return final


def tokenizar(cli: str, modelo_dir: Path, palavras: list[str]) -> dict[str, str]:
    tokens = modelo_dir / "tokens.txt"
    bpe = modelo_dir / "bpe.model"
    if not tokens.is_file() or not bpe.is_file():
        raise SystemExit(f"modelo incompleto em {modelo_dir}: faltam tokens.txt/bpe.model")
    with tempfile.TemporaryDirectory() as tmp:
        entrada = Path(tmp) / "palavras.txt"
        saida = Path(tmp) / "saida.txt"
        entrada.write_text("\n".join(palavras) + "\n", encoding="utf-8")
        subprocess.run(
            [cli, "text2token", "--tokens", str(tokens), "--tokens-type", "cjkchar+bpe",
             "--bpe-model", str(bpe), str(entrada), str(saida)],
            check=True,
        )
        linhas = [linha.strip() for linha in saida.read_text(encoding="utf-8").splitlines() if linha.strip()]
    if len(linhas) != len(palavras):
        raise SystemExit(f"tokenizador devolveu {len(linhas)} linhas para {len(palavras)} palavras")
    return dict(zip(palavras, linhas))


def linhas_do_asset() -> list[str]:
    saida = []
    for crua in ASSET_ULTRON.read_text(encoding="utf-8").splitlines():
        linha = " ".join(crua.split())
        if linha and not linha.startswith("#"):
            saida.append(linha)
    return saida


def tokens_do_dart() -> dict[str, str]:
    texto = DART.read_text(encoding="utf-8")
    achados = re.findall(
        r"id: '(\w+)',\s*frase: '(\w+)',\s*tokens: '([^']+)'", texto
    )
    return {frase.upper(): tokens for _, frase, tokens in achados}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Gera/confere a fixture de tokenização das hotwords.")
    parser.add_argument("--gerar", action="store_true", help="regrava a fixture")
    parser.add_argument("--modelo-dir", default="", help="pasta do modelo já extraído")
    parser.add_argument("--cli", default="sherpa-onnx-cli", help="executável sherpa-onnx-cli")
    parser.add_argument("--manter-modelo", default="", help="pasta para baixar o modelo")
    args = parser.parse_args(argv)

    if args.modelo_dir:
        modelo_dir = Path(args.modelo_dir)
    else:
        destino = Path(args.manter_modelo or tempfile.mkdtemp(prefix="kws-modelo-"))
        modelo_dir = destino / MODELO
        if not (modelo_dir / "tokens.txt").is_file():
            modelo_dir = baixar_modelo(destino)

    tokens = tokenizar(args.cli, modelo_dir, PALAVRAS)

    for palavra, linha in tokens.items():
        for token in linha.split():
            if not re.search(r"^" + re.escape(token) + r"\s", (modelo_dir / "tokens.txt").read_text(encoding="utf-8"), re.M):
                raise SystemExit(f"token {token!r} de {palavra} não existe no tokens.txt do modelo")

    esperado = {
        "modelo": MODELO,
        "versao_sherpa_onnx": "1.13.8",
        "tokens_type": "cjkchar+bpe",
        "tokens_sha256": sha256(modelo_dir / "tokens.txt"),
        "comando": (
            "sherpa-onnx-cli text2token --tokens tokens.txt --tokens-type cjkchar+bpe "
            "--bpe-model bpe.model palavras.txt saida.txt"
        ),
        "palavras": tokens,
        "ultron_linhas": [tokens["ULTRON"], tokens["UTRON"], tokens["ALTRON"]],
    }

    if args.gerar:
        FIXTURE.write_text(json.dumps(esperado, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"Fixture gravada: {FIXTURE.relative_to(RAIZ)}")
    elif not FIXTURE.is_file():
        raise SystemExit(f"fixture ausente: {FIXTURE.relative_to(RAIZ)} (rode com --gerar)")
    else:
        atual = json.loads(FIXTURE.read_text(encoding="utf-8"))
        if atual != esperado:
            raise SystemExit("fixture diverge do tokenizador oficial; rode com --gerar e revise")

    problemas: list[str] = []
    if linhas_do_asset() != esperado["ultron_linhas"]:
        problemas.append(
            f"keywords_ultron.txt {linhas_do_asset()} != {esperado['ultron_linhas']}"
        )
    do_dart = tokens_do_dart()
    for palavra in ("ULTRON", "UTRON", "ALTRON"):
        if do_dart.get(palavra) != tokens[palavra]:
            problemas.append(
                f"variantesUltron.{palavra} = {do_dart.get(palavra)!r} != {tokens[palavra]!r}"
            )
    if TOKENS_FIXTURE.is_file() and sha256(TOKENS_FIXTURE) != esperado["tokens_sha256"]:
        problemas.append("tokens.txt do fixture difere do tokens.txt do modelo")
    if problemas:
        for p in problemas:
            print(f"FALHA: {p}", file=sys.stderr)
        return 1
    print("OK: fixture de hotwords confere com o tokenizador oficial, o asset e o Dart.")
    print(json.dumps(tokens, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
