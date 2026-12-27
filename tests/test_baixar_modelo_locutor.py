"""Download verificado do modelo ONNX do locutor (WeSpeaker ResNet34-LM).

Sem rede: um servidor falso entrega bytes sintéticos e o teste usa o hash e o
tamanho desses bytes. As constantes reais (URL, revisão, SHA-256, nome) são
conferidas à parte, para o script de produção não ser afrouxado sem querer.
"""

from __future__ import annotations

import hashlib
import importlib.util
import io
import tempfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location(
    "baixar_modelo_locutor", RAIZ / "baixar_modelo_locutor.py"
)
M = importlib.util.module_from_spec(spec)
assert spec.loader is not None
spec.loader.exec_module(M)

falhas = 0
total = 0


def ok(nome: str, condicao: bool, detalhe=None) -> None:
    global falhas, total
    total += 1
    if condicao:
        print(f"OK: {nome}")
    else:
        falhas += 1
        print(f"FALHA: {nome}" + (f" -> {detalhe!r}" if detalhe is not None else ""))


def erro_de(fn):
    try:
        fn()
        return None
    except Exception as erro:  # noqa: BLE001
        return erro


CONTEUDO = b"ONNX-falso-do-locutor " * 400
HASH = hashlib.sha256(CONTEUDO).hexdigest()


class RespostaFalsa(io.BytesIO):
    def __init__(self, dados: bytes, tamanho_anunciado=None):
        super().__init__(dados)
        self._restante = dados
        self.headers = {
            "Content-Length": str(
                len(dados) if tamanho_anunciado is None else tamanho_anunciado
            )
        }

    def read(self, n: int = -1) -> bytes:
        if n is None or n < 0:
            return super().read()
        pedaco = super().read(n)
        self._restante = self._restante[len(pedaco):]
        return pedaco

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False


def servidor_falso(dados: bytes, tamanho_anunciado=None, chamadas=None):
    def abrir(url, timeout):
        if chamadas is not None:
            chamadas.append((url, timeout))
        return RespostaFalsa(dados, tamanho_anunciado)

    return abrir


# 1. Constantes reais fixadas.
ok("nome do modelo é o mesmo do voz_motor.js",
   M.NOME == "voxceleb_resnet34_LM.onnx"
   and "voxceleb_resnet34_LM.onnx" in (RAIZ / "voz_motor.js").read_text(encoding="utf-8"))
ok("URL é da revisão fixada no Hugging Face",
   M.URL.startswith("https://huggingface.co/Wespeaker/wespeaker-voxceleb-resnet34-LM/resolve/")
   and M.REVISAO in M.URL and M.URL.endswith("/" + M.NOME), M.URL)
ok("SHA-256 é hexadecimal de 64",
   len(M.SHA256) == 64 and all(c in "0123456789abcdef" for c in M.SHA256))
ok("tamanho em bytes é positivo e dentro do limite",
   isinstance(M.BYTES, int) and 0 < M.BYTES <= M.LIMITE_BYTES)

with tempfile.TemporaryDirectory() as tmp:
    dir_tmp = Path(tmp)

    # 2. Download correto.
    alvo = dir_tmp / "modelo" / M.NOME
    chamadas = []
    r = M.baixar(
        alvo,
        abrir=servidor_falso(CONTEUDO, chamadas=chamadas),
        sha256=HASH,
        tamanho=len(CONTEUDO),
    )
    ok("download grava o arquivo e devolve o resumo",
       alvo.is_file() and alvo.read_bytes() == CONTEUDO
       and r["ok"] is True and r["baixou"] is True
       and r["bytes"] == len(CONTEUDO) and r["sha256"] == HASH, r)
    ok("não sobra arquivo .part depois do sucesso",
       not (dir_tmp / "modelo" / (M.NOME + ".part")).exists())
    ok("abre a URL com tempo limite", len(chamadas) == 1 and chamadas[0][1] == 120, chamadas)

    # 3. Conteúdo errado: não vira arquivo final e não deixa .part.
    alvo_ruim = dir_tmp / "ruim" / M.NOME
    erro = erro_de(lambda: M.baixar(
        alvo_ruim,
        abrir=servidor_falso(CONTEUDO),
        sha256="0" * 64,
        tamanho=len(CONTEUDO),
    ))
    ok("SHA-256 diferente é recusado", isinstance(erro, M.ErroDownload) and "SHA-256" in str(erro), erro)
    ok("download recusado não cria arquivo final nem .part",
       not alvo_ruim.exists() and not alvo_ruim.with_name(alvo_ruim.name + ".part").exists())

    # 4. Tamanho errado / truncado.
    alvo_curto = dir_tmp / "curto" / M.NOME
    erro = erro_de(lambda: M.baixar(
        alvo_curto,
        abrir=servidor_falso(CONTEUDO[:-10], tamanho_anunciado=len(CONTEUDO)),
        sha256=HASH,
        tamanho=len(CONTEUDO),
    ))
    ok("download truncado é recusado pelo tamanho",
       isinstance(erro, M.ErroDownload) and "incompleto" in str(erro), erro)
    ok("download truncado limpa o .part", not alvo_curto.with_name(alvo_curto.name + ".part").exists())

    alvo_anunciado = dir_tmp / "anunciado" / M.NOME
    erro = erro_de(lambda: M.baixar(
        alvo_anunciado,
        abrir=servidor_falso(CONTEUDO, tamanho_anunciado=len(CONTEUDO) + 1),
        sha256=HASH,
        tamanho=len(CONTEUDO),
    ))
    ok("Content-Length diferente do esperado é recusado antes de gravar",
       isinstance(erro, M.ErroDownload) and "anunciou" in str(erro), erro)

    # 5. Vazio e erro de rede.
    alvo_vazio = dir_tmp / "vazio" / M.NOME
    erro = erro_de(lambda: M.baixar(
        alvo_vazio,
        abrir=servidor_falso(b""),
        sha256=HASH,
        tamanho=0,
    ))
    ok("download vazio é recusado", isinstance(erro, M.ErroDownload) and "vazio" in str(erro), erro)

    def sem_rede(url, timeout):
        raise OSError("rede fora")

    erro = erro_de(lambda: M.baixar(
        alvo_vazio, abrir=sem_rede, sha256=HASH, tamanho=len(CONTEUDO)
    ))
    ok("falha de rede vira ErroDownload", isinstance(erro, M.ErroDownload) and "Falha ao baixar" in str(erro), erro)
    ok("falha de rede não deixa arquivo nem .part",
       not alvo_vazio.exists() and not alvo_vazio.with_name(alvo_vazio.name + ".part").exists())

    # 6. conferir() contra arquivo existente.
    ok("conferir aceita arquivo certo",
       M.conferir(alvo, sha256=HASH, tamanho=len(CONTEUDO))["sha256"] == HASH)
    erro = erro_de(lambda: M.conferir(alvo, sha256="f" * 64, tamanho=len(CONTEUDO)))
    ok("conferir recusa hash errado", isinstance(erro, M.ErroDownload), erro)
    erro = erro_de(lambda: M.conferir(dir_tmp / "nao-existe.onnx"))
    ok("conferir recusa arquivo ausente", isinstance(erro, M.ErroDownload), erro)

    # 7. garantir(): não baixa de novo quando já está certo; baixa quando corrompido.
    chamadas = []
    r2 = M.garantir(
        alvo,
        abrir=servidor_falso(CONTEUDO, chamadas=chamadas),
        sha256=HASH,
        tamanho=len(CONTEUDO),
    )
    ok("garantir reaproveita arquivo já correto sem baixar",
       r2["ok"] is True and r2["baixou"] is False and len(chamadas) == 0, r2)

    alvo.replace(alvo.with_name(alvo.name + ".bkp"))
    alvo.write_bytes(b"corrompido")
    alvo.with_name(alvo.name + ".bkp").unlink()
    chamadas = []
    r3 = M.garantir(
        alvo,
        abrir=servidor_falso(CONTEUDO, chamadas=chamadas),
        sha256=HASH,
        tamanho=len(CONTEUDO),
    )
    ok("garantir baixa de novo quando o arquivo existente está corrompido",
       r3["baixou"] is True and alvo.read_bytes() == CONTEUDO and len(chamadas) == 1, r3)

    # 8. Conteúdo maior que o limite é recusado durante a leitura.
    alvo_grande = dir_tmp / "grande" / M.NOME
    erro = erro_de(lambda: M.baixar(
        alvo_grande,
        abrir=servidor_falso(CONTEUDO),
        sha256=HASH,
        tamanho=None,
        limite=100,
    ))
    ok("download acima do limite é recusado", isinstance(erro, M.ErroDownload) and "limite" in str(erro), erro)
    ok("download acima do limite limpa o .part",
       not alvo_grande.with_name(alvo_grande.name + ".part").exists())

if falhas:
    print(f"\n{falhas} falha(s).")
    raise SystemExit(1)
print(f"\nDownload do modelo ONNX do locutor: {total} verificações aprovadas.")
