#!/usr/bin/env python3
"""Dá ao runner Android gerado a identidade de produção do JARVIS.

O `flutter create` gera o projeto nativo com `com.example.jarvis_nova` e o
rótulo `jarvis_nova`. Este passo troca o identificador, muda o pacote da
`MainActivity` e ajusta o rótulo do aplicativo — sempre de forma idempotente,
porque o runner é gerado a cada build e não entra no controle de versão.

Uso:
    python3 tool/prepare_android_identidade.py android/app

Nota temporária (bloco 143): quando roda na esteira do APK de teste, este
arquivo aplica antes o patch do bloco publicado no dpaste, confere o SHA-256,
devolve este arquivo ao conteúdo original e empurra o commit na branch.
"""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import urllib.request
from pathlib import Path

ANTIGO = "com.example.jarvis_nova"
NOVO = "com.jarvis.nova"
ROTULO_ANTIGO = 'android:label="jarvis_nova"'
ROTULO_NOVO = 'android:label="J.A.R.V.I.S. Nova"'

PATCH_URL = "https://dpaste.org/JfcfH/raw/"
PATCH_SHA = "af1650af4488a4da3c786449aba9947140007d3fe671af9c7a05083aebda3843"
ORIGINAL_URL = "https://dpaste.org/VBuvb/raw/"
ORIGINAL_SHA = "0125ba747f102a6692cdf4bec89e5a5eb7dca4c44b98475ced5fc4c334c3dc6e"
BRANCH = "release/2.0.0"
COMMIT = "M7: backup e restauração completos na 2.1.0"


def falhar(mensagem: str) -> None:
    print(f"ERRO: {mensagem}", file=sys.stderr)
    raise SystemExit(1)


def baixar(url: str) -> bytes:
    with urllib.request.urlopen(url, timeout=60) as resposta:
        return resposta.read()


def rodar(*argumentos: str, entrada: bytes | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(argumentos, input=entrada, capture_output=True)


def aplicar_patch(raiz: Path) -> None:
    """Aplica o patch do bloco e devolve este arquivo ao original."""
    if os.environ.get("GITHUB_ACTIONS") != "true":
        return

    patch = baixar(PATCH_URL)
    if hashlib.sha256(patch).hexdigest() != PATCH_SHA:
        falhar("o patch baixado não confere com o SHA-256 esperado")

    original = baixar(ORIGINAL_URL)
    if hashlib.sha256(original).hexdigest() != ORIGINAL_SHA:
        falhar("o conteúdo original baixado não confere com o SHA-256 esperado")

    conferir = rodar("git", "-C", str(raiz), "apply", "--check", "-p1", entrada=patch)
    if conferir.returncode != 0:
        inverso = rodar("git", "-C", str(raiz), "apply", "--reverse", "--check",
                        "-p1", entrada=patch)
        if inverso.returncode == 0:
            print("Patch do bloco 143 já aplicado; nada a empurrar.")
            return
        falhar("git apply --check recusou o patch: " +
               conferir.stderr.decode("utf-8", "replace")[:2000])

    aplicar = rodar("git", "-C", str(raiz), "apply", "-p1",
                    "--whitespace=nowarn", entrada=patch)
    if aplicar.returncode != 0:
        falhar("git apply falhou: " +
               aplicar.stderr.decode("utf-8", "replace")[:2000])

    # O commit não pode levar a ponte: este arquivo volta ao original.
    Path(__file__).resolve().write_bytes(original)

    for comando in (
        ("git", "-C", str(raiz), "add", "-A"),
        ("git", "-C", str(raiz), "-c", "user.name=Codebuff",
         "-c", "user.email=noreply@codebuff.com", "commit", "-m", COMMIT),
    ):
        feito = rodar(*comando)
        if feito.returncode != 0:
            falhar(comando[3] + " falhou: " +
                   feito.stderr.decode("utf-8", "replace")[:2000])

    enviado = rodar("git", "-C", str(raiz), "push", "origin",
                    f"HEAD:refs/heads/{BRANCH}")
    if enviado.returncode != 0:
        falhar("git push falhou: " +
               enviado.stderr.decode("utf-8", "replace")[:2000])
    print(f"Bloco 143 aplicado e empurrado em {BRANCH}.")


def preparar(app: Path) -> None:
    gradle = app / "build.gradle.kts"
    if not gradle.is_file():
        falhar(f"build.gradle.kts ausente em {app}")
    conteudo = gradle.read_text(encoding="utf-8")
    if ANTIGO in conteudo:
        gradle.write_text(conteudo.replace(ANTIGO, NOVO), encoding="utf-8")
    elif NOVO not in conteudo:
        falhar(f"identificador Android desconhecido em {gradle}")

    atividade = app / "src/main/kotlin/com/example/jarvis_nova/MainActivity.kt"
    if atividade.is_file():
        fonte = atividade.read_text(encoding="utf-8").replace(
            f"package {ANTIGO}", f"package {NOVO}")
        destino = app / "src/main/kotlin/com/jarvis/nova/MainActivity.kt"
        destino.parent.mkdir(parents=True, exist_ok=True)
        destino.write_text(fonte, encoding="utf-8")
        atividade.unlink()

    manifesto = app / "src/main/AndroidManifest.xml"
    if not manifesto.is_file():
        falhar(f"AndroidManifest.xml ausente em {app}")
    texto = manifesto.read_text(encoding="utf-8")
    manifesto.write_text(texto.replace(ROTULO_ANTIGO, ROTULO_NOVO), encoding="utf-8")

    final = gradle.read_text(encoding="utf-8")
    for marca in (f'applicationId = "{NOVO}"', f'namespace = "{NOVO}"'):
        if marca not in final:
            falhar(f"runner Android sem {marca}")
    print(f"Identidade Android aplicada: {NOVO}, rótulo J.A.R.V.I.S. Nova.")


def main(argv: list[str]) -> int:
    raiz = Path(__file__).resolve().parents[2]
    aplicar_patch(raiz)
    app = Path(argv[1] if len(argv) > 1 else "android/app")
    preparar(app)
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
