from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
kws = (ROOT / "flutter_app" / "android" / "KwsForegroundService.kt").read_text(encoding="utf-8")
app = (ROOT / "app.js").read_text(encoding="utf-8")
html = (ROOT / "index.html").read_text(encoding="utf-8")
pkg = (ROOT / "package.json").read_text(encoding="utf-8")

issues = []

if "RECICLAGEM_MS = 8 * 60 * 1000L" not in kws:
    issues.append("constante de reciclagem 8 min ausente")
if "iniciarReciclagem()" not in kws:
    issues.append("iniciarReciclagem nao chamado")
if "pararReciclagem()" not in kws:
    issues.append("pararReciclagem ausente")
if "pararReciclagem()" not in kws.split("onDestroy", 1)[-1]:
    issues.append("reciclagem nao parada no onDestroy")

if "retomada_escuta.js" not in html:
    issues.append("script retomada_escuta nao carregado")
if "retomada_escuta.js" not in pkg:
    issues.append("retomada_escuta nao no build")
if "tentativasRetomada" not in app:
    issues.append("contador de retomada ausente no app.js")
if "window.RetomadaEscuta" not in app:
    issues.append("app nao usa modulo RetomadaEscuta")

if issues:
    print("FALHA Fase B:")
    for i in issues:
        print(" - " + i)
    raise SystemExit(1)

print("Fase B (segundo plano): reciclagem 8 min e retomada automatica verificados.")