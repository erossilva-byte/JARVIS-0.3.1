"""Apoio aos contratos históricos (item 2.3 do roteiro).

Os contratos antigos exigiam a versão exata do bloco no pubspec.yaml. Agora a
versão atual só precisa ser maior ou igual à versão mínima do bloco, lida do
VERSAO.json (fonte única). Assim a versão pode subir sem reescrever 40 testes,
e a regra de "não voltar atrás" continua valendo.
"""
import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def _tupla(v):
    nums = [int(x) for x in re.findall(r"\d+", str(v))[:3]]
    return tuple(nums + [0] * (3 - len(nums)))


def atual():
    j = json.loads((RAIZ / "VERSAO.json").read_text(encoding="utf-8"))
    return str(j.get("version", "0")), int(j.get("versionCode", 0))


def pubspec_versao(texto):
    m = re.search(r"^version:\s*([\d.]+)\+(\d+)\s*$", texto or "", re.M)
    return (m.group(1), int(m.group(2))) if m else ("0.0.0", 0)


def pelo_menos(texto_pubspec, minima="3.7.0", code=307000):
    v, c = pubspec_versao(texto_pubspec)
    return _tupla(v) >= _tupla(minima) and c >= int(code)
