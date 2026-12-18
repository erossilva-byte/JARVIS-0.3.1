#!/usr/bin/env python3
"""Contrato do ADENDO B — OTA valida certificado e versão antes de instalar.

Além do SHA-256 publicado (bloco 092), o APK baixado precisa ter o mesmo
certificado de assinatura do app instalado e versionCode maior que o atual.
O contrato lê a ponte Kotlin e confere as travas; o comportamento puro é
testado em `flutter_app/test/validacao_atualizacao_test.dart`.
"""
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ponte = (RAIZ / "flutter_app" / "android" / "JarvisAtualizacao.kt").read_text(encoding="utf-8")
tela = (RAIZ / "flutter_app" / "lib" / "services" / "atualizacao_page.dart").read_text(encoding="utf-8")

falhas = []


def exigir(ok, msg):
    if not ok:
        falhas.append(msg)


for termo in (
    "GET_SIGNING_CERTIFICATES",
    "getPackageArchiveInfo",
    "assinaturasInstaladas",
    "assinaturasDoApk",
    "codigoDoApk",
    "problemaDoApk(destino)",
    "problemaDoApk(apk)",
    "menor ou igual ao instalado",
    "mesma assinatura do app instalado",
    "longVersionCode",
):
    exigir(termo in ponte, f"JarvisAtualizacao.kt sem {termo!r}")

exigir("destino.delete()" in ponte, "APK recusado precisa ser apagado")
exigir("apk.delete()" in ponte, "APK com assinatura errada precisa ser apagado")
exigir("versionCode é maior" in tela or "versionCode é maior" in tela.replace("\n", " "),
       "tela de atualização não explica a conferência de versionCode")
exigir("certificado de assinatura" in tela,
       "tela de atualização não explica a conferência de certificado")

if falhas:
    for f in falhas:
        print("FALHOU:", f)
    raise SystemExit(1)
print("ok — ADENDO B: OTA confere assinatura, versionCode e SHA-256 antes de instalar")
