"""Contrato de versão e proteção contra status falsamente concluído.

Nasceu na 1.46.0, mas a versão não fica presa aqui: o teste lê o VERSAO.json e exige
que package.json, VERSAO.json e VERSAO_APP digam a mesma coisa, com versionCode
coerente. Assim a versão pode subir sem reescrever este arquivo, e continua valendo a
regra de nunca declarar build concluído sem evidência.
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
pkg = json.loads((ROOT / "package.json").read_text(encoding="utf-8"))
version = json.loads((ROOT / "VERSAO.json").read_text(encoding="utf-8"))
app = (ROOT / "app.js").read_text(encoding="utf-8")
service = (ROOT / "JarvisService.java").read_text(encoding="utf-8")
engine = (ROOT / "JarvisKwsEngine.java").read_text(encoding="utf-8")
html = (ROOT / "index.html").read_text(encoding="utf-8")
pubspec = (ROOT / "flutter_app" / "pubspec.yaml").read_text(encoding="utf-8")
release = (ROOT / ".github/workflows/flutter-release-apk.yml").read_text(encoding="utf-8")
ci = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
docs = (ROOT / "docs/DIAGNOSTICO-1.46-FLUTTER-DART.md").read_text(encoding="utf-8")

checks = {
    "package e VERSAO.json concordam": pkg["version"] == version["version"] == version.get("versao"),
    # O versionCode do build sai do `+NNNN` do pubspec; aqui ele precisa ser o mesmo.
    "versionCode acompanha o pubspec": version["versionCode"] == int(re.search(r"version:\s*[\d.]+\+(\d+)", pubspec).group(1)),
    "versionCode é pelo menos 10460": version["versionCode"] >= 10460,
    "app.js usa a mesma versão": ("const VERSAO_APP = '%s';" % version["version"]) in app,
    "interface mostra a mesma versão": ('v' + version["version"]) in html,
    # Pendente ou publicado — mas publicado exige prova: o build real deixa
    # SHA-256 (64 dígitos hexadecimais) e tamanho no VERSAO.json. Assim
    # ninguém declara build concluído sem a esteira ter compilado e publicado.
    "APK pendente ou publicado com prova":
        version["build"]["resultado"] == "pendente"
        or (
            version["build"]["resultado"] == "success"
            and re.fullmatch(
                r"[0-9a-f]{64}", str(version["build"].get("sha256", ""))) is not None
            and isinstance(version["build"].get("bytes"), int)
            and version["build"]["bytes"] > 0
        ),
    # Pendente ou publicado — publicado exige a mesma prova do APK (SHA-256 e bytes).
    "PC pendente ou publicado com prova":
        version["pc"]["build"]["resultado"] == "pendente"
        or (
            version["pc"]["build"]["resultado"] == "success"
            and re.fullmatch(
                r"[0-9a-f]{64}", str(version["pc"]["build"].get("sha256", ""))) is not None
            and isinstance(version["pc"]["build"].get("bytes"), int)
            and version["pc"]["build"]["bytes"] > 0
        ),
    "KWS não usa SpeechRecognizer no serviço de wake": "SpeechRecognizer.create" not in service,
    "AudioRecord e sherpa estão conectados": "new AudioRecord(" in engine and "new KeywordSpotter(null, config)" in engine,
    "UI informa que o modelo KWS é inglês": "treinado em inglês" in html,
    "workflow instala o tokenizer": "sherpa-onnx==1.13.8" in release,
    "workflow prepara o modelo KWS": "preparar_kws.py android/app" in release and "baixar_sherpa.py android/app" in release,
    "CI tem job de compilação Android": "android-build:" in ci and "./gradlew assembleDebug" in ci,
    "documentação não declara validação física concluída": "precisão PT-BR" in docs and "ainda precisa ser medida" in docs,
}
for nome, ok in checks.items():
    print(("OK" if ok else "FALHA") + ": " + nome)
if not all(checks.values()):
    raise SystemExit(1)
print(f"{sum(checks.values())}/{len(checks)} verificações de versão e status aprovadas ({version['version']}).")
