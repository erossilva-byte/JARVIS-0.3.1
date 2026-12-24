#!/usr/bin/env python3
"""Baixa e confere o modelo de palavra de ativação em português (Fase 3).

STATUS: PENDENTE. Ainda não existe um modelo KWS pt-BR publicado com SHA-256
conferido. Este script é a estrutura (espelho de baixar_modelo_asr.py) e
falha de propósito até que URL, SHA-256 e tamanho sejam preenchidos.

Quando o modelo estiver disponível, preencher URL, SHA_MODELO e TAMANHO_MODELO
e remover o marcador PENDENTE.

Como obter um modelo KWS pt-BR (nenhum publicado hoje):

  1. Base: use o modelo inglês `sherpa-onnx-kws-zipformer-gigaspeech-3.3M`
     (k2-fsa/sherpa-onnx, release `kws-models`) ou o chinês WenetSpeech como
     ponto de partida; ambos suportam fine-tuning via icefall.
  2. Fine-tune em dados de fala pt-BR (CORAA, Common Voice pt, Multilingual
     Spoken Words Corpus) com a receita icefall KWS (Zipformer transducer).
     Referência de comunidade (espanhol): huggingface.co/jguerrisi/
     sherpa-onnx-kws-zipformer-es-3M-2026-08-08 (mesma receita, open-vocab).
  3. Exporte para ONNX (encoder/decoder/joiner + tokens.txt + bpe.model) e
     empacote como `kws-ptbr-v1.onnx` (ou mantenha os 3 arquivos).
  4. Publique em GitHub Releases (ou HuggingFace) com licença definida.
  5. Rode `tools/calcular_sha256_modelo.py <arquivo>` e cole URL, SHA-256 e
     tamanho nas constantes abaixo e em `CatalogoModeloKws.ptBr`.
  6. Atualize `test_fase_3.py` para permitir `PENDENTE = False` quando as
     constantes estiverem preenchidas.

Enquanto `PENDENTE = True`, o detector usa o GigaSpeech (inglês) com aviso na
notificação. Nunca fica surdo e nunca usa conjunto padrão silencioso.

Uso (da pasta flutter_app, como os outros scripts de preparo):

    python3 ../tools/baixar_modelo_kws_ptbr.py android/app
    python3 ../tools/baixar_modelo_kws_ptbr.py android/app --conferir

Destino: <app>/src/main/assets/kws/
  - kws-ptbr.onnx

O modelo não entra no repositório: o CI baixa antes do Gradle e confere o
SHA-256 e o tamanho. JarvisKwsEngine repete os mesmos hashes e confere de
novo na cópia dos assets para o aparelho.

Fallback: se o pt-BR não carregar, o detector usa o GigaSpeech (inglês) com
aviso na notificação. Nunca fica surdo e nunca usa conjunto padrão silencioso.
"""
from __future__ import annotations

import hashlib
import shutil
import sys
import urllib.request
from pathlib import Path

PENDENTE = True
MODELO = "kws-ptbr-v1"
ARQUIVO = "kws-ptbr.onnx"
URL = ""  # preencher quando o modelo for publicado
SHA_MODELO = ""  # 64 hex
TAMANHO_MODELO = 0
LICENCA = "a conferir"


def sha256_de(arquivo: Path) -> str:
    resumo = hashlib.sha256()
    with arquivo.open("rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""):
            resumo.update(bloco)
    return resumo.hexdigest()


def principal() -> None:
    if PENDENTE or not URL or len(SHA_MODELO) != 64 or TAMANHO_MODELO <= 0:
        raise SystemExit(
            "baixar_modelo_kws_ptbr.py: PENDENTE. Modelo pt-BR ainda não publicado "
            "com URL/SHA-256/tamanho. Preencha as constantes antes de usar."
        )
    argumentos = [a for a in sys.argv[1:] if not a.startswith("--")]
    somente_conferir = "--conferir" in sys.argv[1:]
    app = Path(argumentos[0] if argumentos else "android/app")
    if not app.is_dir():
        raise SystemExit(f"Pasta do app Android não encontrada: {app}")
    destino_dir = app / "src" / "main" / "assets" / "kws"
    destino_dir.mkdir(parents=True, exist_ok=True)
    destino = destino_dir / ARQUIVO

    if somente_conferir:
        if not destino.is_file():
            raise SystemExit(f"Arquivo de KWS ausente: {destino}")
        if destino.stat().st_size != TAMANHO_MODELO:
            raise SystemExit(
                f"Tamanho inesperado: {destino.stat().st_size} (esperado {TAMANHO_MODELO})"
            )
        if sha256_de(destino) != SHA_MODELO:
            raise SystemExit("SHA-256 inesperado para o modelo KWS pt-BR")
        print(f"Modelo KWS pt-BR conferido: {destino}")
        return

    if destino.is_file():
        if destino.stat().st_size == TAMANHO_MODELO and sha256_de(destino) == SHA_MODELO:
            print(f"Modelo KWS pt-BR já presente e conferido: {destino}")
            return

    print(f"Baixando {URL}")
    pedido = urllib.request.Request(URL, headers={"User-Agent": "JARVIS-Nova-build"})
    temporario = destino.with_suffix(destino.suffix + ".part")
    with urllib.request.urlopen(pedido, timeout=300) as resposta, temporario.open("wb") as saida:
        shutil.copyfileobj(resposta, saida, length=1 << 20)
    if temporario.stat().st_size != TAMANHO_MODELO or sha256_de(temporario) != SHA_MODELO:
        temporario.unlink(missing_ok=True)
        raise SystemExit("Download do modelo KWS pt-BR não conferiu SHA-256/tamanho")
    temporario.replace(destino)
    print(f"Modelo KWS pt-BR pronto: {destino} (SHA-256 {SHA_MODELO})")


if __name__ == "__main__":
    principal()
