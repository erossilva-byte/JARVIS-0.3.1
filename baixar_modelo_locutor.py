"""Baixa e confere o modelo ONNX do locutor (WeSpeaker ResNet34-LM).

O modelo não vai versionado no repositório: são 26,5 MB. Este script baixa uma
vez, confere o SHA-256 fixado e só então coloca o arquivo no destino. Um
download interrompido ou adulterado fica em `.part` e é apagado, nunca vira o
modelo final.

    python3 baixar_modelo_locutor.py modelos/voxceleb_resnet34_LM.onnx

Fonte oficial: WeSpeaker/wespeaker-voxceleb-resnet34-LM no Hugging Face
(licença CC BY 4.0), revisão fixada em `REVISAO`. O nome do arquivo é o mesmo
de `NEURAL_MODELO` em `voz_motor.js`.
"""
from __future__ import annotations

import hashlib
import sys
import urllib.request
from pathlib import Path

NOME = "voxceleb_resnet34_LM.onnx"
REVISAO = "f0c48c298fd835726c27956a5d617bad7115627e"
URL = (
    "https://huggingface.co/Wespeaker/wespeaker-voxceleb-resnet34-LM"
    f"/resolve/{REVISAO}/{NOME}"
)
SHA256 = "7bb2f06e9df17cdf1ef14ee8a15ab08ed28e8d0ef5054ee135741560df2ec068"
BYTES = 26530309
LIMITE_BYTES = 64 * 1024 * 1024


class ErroDownload(Exception):
    """O arquivo baixado ou presente no destino não confere."""


def sha256_de(arquivo: Path) -> str:
    resumo = hashlib.sha256()
    with open(arquivo, "rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""):
            resumo.update(bloco)
    return resumo.hexdigest()


def conferir(
    arquivo: Path,
    sha256: str = SHA256,
    tamanho: int | None = BYTES,
) -> dict:
    """Confere tamanho e SHA-256 do arquivo; devolve os dados ou lança ErroDownload."""
    caminho = Path(arquivo)
    if not caminho.is_file():
        raise ErroDownload(f"Arquivo não encontrado: {caminho}")
    achado = caminho.stat().st_size
    if tamanho is not None and achado != tamanho:
        raise ErroDownload(
            f"Tamanho inesperado para {caminho.name}: {achado} bytes (esperado {tamanho})"
        )
    resumo = sha256_de(caminho)
    if resumo != sha256.lower():
        raise ErroDownload(
            f"SHA-256 inesperado para {caminho.name}: {resumo} (esperado {sha256.lower()})"
        )
    return {"caminho": str(caminho), "bytes": achado, "sha256": resumo}


def _abrir_padrao(url: str, timeout: int):
    pedido = urllib.request.Request(url, headers={"User-Agent": "JARVIS-Nova-build"})
    return urllib.request.urlopen(pedido, timeout=timeout)


def baixar(
    destino: Path,
    url: str = URL,
    *,
    abrir=None,
    sha256: str = SHA256,
    tamanho: int | None = BYTES,
    timeout: int = 120,
    limite: int = LIMITE_BYTES,
) -> dict:
    """Baixa para `.part`, confere e só troca pelo destino quando tudo conferir."""
    alvo = Path(destino)
    alvo.parent.mkdir(parents=True, exist_ok=True)
    temporario = alvo.with_name(alvo.name + ".part")
    abridora = abrir or _abrir_padrao
    lido = 0
    try:
        with abridora(url, timeout) as resposta:
            esperado = None
            cabecalhos = getattr(resposta, "headers", {}) or {}
            try:
                bruto = cabecalhos.get("Content-Length")
            except AttributeError:
                bruto = None
            if bruto is not None:
                try:
                    esperado = int(bruto)
                except (TypeError, ValueError):
                    esperado = None
            if esperado is not None and tamanho is not None and esperado != tamanho:
                raise ErroDownload(
                    f"Servidor anunciou {esperado} bytes; esperado {tamanho}."
                )
            with open(temporario, "wb") as saida:
                while True:
                    bloco = resposta.read(1 << 16)
                    if not bloco:
                        break
                    lido += len(bloco)
                    if lido > limite:
                        raise ErroDownload(
                            f"Download passou do limite de {limite} bytes."
                        )
                    saida.write(bloco)
        if lido == 0:
            raise ErroDownload("O download veio vazio.")
        if tamanho is not None and lido != tamanho:
            raise ErroDownload(
                f"Download incompleto: {lido} bytes (esperado {tamanho})."
            )
        resumo = sha256_de(temporario)
        if resumo != sha256.lower():
            raise ErroDownload(
                f"SHA-256 do download não confere: {resumo} (esperado {sha256.lower()})."
            )
        temporario.replace(alvo)
        return {
            "ok": True,
            "caminho": str(alvo),
            "bytes": lido,
            "sha256": resumo,
            "baixou": True,
        }
    except Exception as erro:
        temporario.unlink(missing_ok=True)
        if isinstance(erro, ErroDownload):
            raise
        raise ErroDownload(f"Falha ao baixar {url}: {erro}") from erro


def garantir(
    destino: Path,
    url: str = URL,
    *,
    abrir=None,
    sha256: str = SHA256,
    tamanho: int | None = BYTES,
    timeout: int = 120,
) -> dict:
    """Mantém o modelo no destino: usa se já confere, senão baixa e confere."""
    alvo = Path(destino)
    if alvo.is_file():
        try:
            dados = conferir(alvo, sha256=sha256, tamanho=tamanho)
            return {**dados, "ok": True, "baixou": False}
        except ErroDownload:
            # Arquivo corrompido ou de outra versão: apaga antes de tentar de novo.
            alvo.unlink(missing_ok=True)
    return baixar(
        alvo,
        url,
        abrir=abrir,
        sha256=sha256,
        tamanho=tamanho,
        timeout=timeout,
    )


def main() -> None:
    destino = Path(sys.argv[1] if len(sys.argv) > 1 else f"modelos/{NOME}")
    try:
        print(f"Baixando {URL}")
        resultado = garantir(destino)
    except ErroDownload as erro:
        raise SystemExit(str(erro))
    if resultado.get("baixou"):
        print(
            f"Modelo pronto: {resultado['caminho']} "
            f"({resultado['bytes']} bytes, SHA-256 {resultado['sha256']})"
        )
    else:
        print(
            f"Modelo já presente e conferido: {resultado['caminho']} "
            f"({resultado['bytes']} bytes)"
        )


if __name__ == "__main__":
    main()
