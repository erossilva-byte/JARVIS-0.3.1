#!/usr/bin/env python3
"""Alinha o alvo da JVM do plugin flutter_js ao do restante do build.

O plugin publicado declara Kotlin com jvmTarget 1.8, enquanto o runner gerado
pelo Flutter 3.50 usa Java 17/11. Isso quebra a compilação de release com
"Inconsistent JVM Target Compatibility". Este passo corrige o build.gradle do
plugin no cache do pub, de forma idempotente.

Uso:
    python3 tool/prepare_android_flutter_js.py
"""
from __future__ import annotations

import glob
import os
from pathlib import Path


def main() -> int:
    base = Path(os.environ.get("PUB_CACHE", str(Path.home() / ".pub-cache")))
    padrao = str(base / "hosted" / "pub.dev" / "flutter_js-*" / "android" / "build.gradle")
    arquivos = [Path(p) for p in glob.glob(padrao)]
    if not arquivos:
        print("Plugin flutter_js não encontrado no cache do pub; nada a fazer.")
        return 0
    for arquivo in arquivos:
        texto = arquivo.read_text(encoding="utf-8")
        antigo = "jvmTarget = JavaVersion.VERSION_1_8.toString()"
        novo = 'jvmTarget = "11"'
        if antigo in texto:
            arquivo.write_text(texto.replace(antigo, novo), encoding="utf-8")
            print(f"Alvo da JVM do flutter_js corrigido em {arquivo}.")
        elif novo in texto:
            print(f"flutter_js já está alinhado em {arquivo}.")
        else:
            print(f"AVISO: padrão não encontrado em {arquivo}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
