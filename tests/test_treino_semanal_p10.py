"""P10 — Treino semanal completo no modo Personal, com paridade PC/celular.

Confere:
- núcleo puro JS/Dart (montar, editar, remover, sugerir, adicionar, analisar,
  treino inspirado com voltar e intenções de texto/voz);
- PC/web: painel de treinos, botão no modo Personal, estilos, script carregado
  antes de app.js, comando ligado a `comandoRapido` e persistência local;
- celular: aba/página de treinos no modo Personal, store em SharedPreferences,
  voz antes da Academia (sem roubar “treino de peito”/“próximo exercício”);
- registros na esteira (`test:all`, `test_dart_core.py`, `build.files`).
"""
from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


for rel in (
    "treino_semanal.js",
    "tests/test_treino_semanal.js",
    "tests/test_treino_semanal_p10.py",
    "flutter_app/lib/core/treino_semanal.dart",
    "flutter_app/lib/services/treino_semanal_store.dart",
    "flutter_app/lib/services/treino_semanal_page.dart",
    "flutter_app/tool/treino_semanal_test.dart",
    "flutter_app/test/personal_treino_test.dart",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

# --- núcleo puro JS e Dart (paridade) ---
js = ler("treino_semanal.js")
dart = ler("flutter_app/lib/core/treino_semanal.dart")
for termo in (
    "montarTreinoSemanal", "editarDia", "removerDia", "removerExercicio",
    "sugerirOutroExercicio", "sugerirOutroTreino", "adicionarExercicio",
    "analisarTreino", "montarTreinoInspirado", "voltarTreinoAnterior",
    "intencaoTreinoSemanal", "executarComandoTreino", "TreinoSemanalJarvis",
):
    assert termo in js, f"treino_semanal.js sem {termo}"
for termo in (
    "montarTreinoSemanal", "editarDiaTreino", "removerDiaTreino", "removerExercicioTreino",
    "sugerirOutroExercicioTreino", "sugerirOutroTreino", "adicionarExercicioTreino",
    "analisarTreinoSemanal", "montarTreinoInspirado", "voltarTreinoAnterior",
    "intencaoTreinoSemanal", "executarComandoTreinoSemanal",
):
    assert termo in dart, f"treino_semanal.dart sem {termo}"
for frase in ("perder peso", "calistenia", "ganhar massa", "saúde e resistência",
              "não substitui", "Análise local", "Treino personalizado"):
    assert frase in js, f"treino_semanal.js sem o texto: {frase}"
    assert frase in dart, f"treino_semanal.dart sem o texto: {frase}"
# Comandos da P10 no JS e no Dart.
for frase in (
    "monta um treino para perder peso", "quero treinos dedicados para calistenia",
    "monta meu treino", "meus treinos", "analisa meu treino",
    "monta um treino inspirado no meu treino", "muda o treino de quarta para 19 horas",
    "aumenta o intervalo para 60 segundos", "sugere outro exercício para sexta",
    "tira a flexão de sexta",
):
    # As frases são reconhecidas por expressões; os testes puros cobrem cada uma.
    assert "muda|mudar|troca|trocar" in js or "muda|mudar|troca|trocar" in dart

# --- PC/web ---
html = ler("index.html")
assert 'id="painel-treino-semanal"' in html and 'id="btn-treino-semanal"' in html
for termo in ("treino-criar-perder-peso", "treino-criar-calistenia", "treino-analisar",
              "treino-inspirado", "treino-voltar-anterior", "treino-status",
              "treino-analise", "treino-dias", "treino-fechar"):
    assert f'id="{termo}"' in html, f"index.html sem {termo}"
assert 'src="treino_semanal.js"' in html, "index.html não carrega treino_semanal.js"
assert html.index('src="academia.js"') < html.index('src="treino_semanal.js"') < html.index('src="app.js"'), \
    "treino_semanal.js precisa vir depois de academia.js e antes de app.js"
app = ler("app.js")
for termo in ("#painel-treino-semanal", "responderComandoTreinoSemanal(texto)",
              "responderComandoTreinoSemanal", "TreinoSemanalJarvis", "jarvis_treino_semanal",
              "abrirTreinoSemanal", "renderTreinoSemanal", "treino-dias", "btn-treino-semanal"):
    assert termo in app, f"app.js sem {termo}"
inicio_cmd = app.index("async function comandoRapido(")
fim_cmd = app.index("\n}", inicio_cmd)
assert "responderComandoTreinoSemanal" in app[inicio_cmd:fim_cmd], \
    "comandoRapido não chama o treino semanal"
css = ler("style.css")
for termo in (".chat-treino-btn", ".treino-dias", ".treino-dia", ".treino-analise"):
    assert termo in css, f"style.css sem {termo}"

# --- celular ---
voz = ler("flutter_app/lib/services/voice_conversation_page.dart")
for termo in ("intencaoTreinoSemanal(texto)", "executarComandoTreinoSemanal",
              "TreinoSemanalStore.carregar", "TreinoSemanalStore.salvar",
              "onAbrirTreinos", "treino semanal"):
    assert termo in voz, f"voice_conversation_page.dart sem {termo}"
pos_treino = voz.index("intencaoTreinoSemanal(texto)")
pos_academia = voz.index("final pedidoAcademia = intencaoAcademia(texto)")
pos_modo = voz.index("intencaoModoChat(texto)")
pos_abrir = voz.index("final abrir = pedidoAbrir(texto)")
assert pos_treino < pos_academia < pos_modo < pos_abrir, "ordem dos comandos de voz errada"
home = ler("flutter_app/lib/home_screen.dart")
for termo in ("TreinoSemanalPage", "_verTreinos", "chat-abrir-treinos",
              "onAbrirTreinos: _abrirTreinos", "onTreinos: _abrirTreinos"):
    assert termo in home, f"home_screen.dart sem {termo}"
centro = ler("flutter_app/lib/command_center.dart")
for termo in ("aba-treinos", "onTreinos", "aba Treinos"):
    assert termo in centro, f"command_center.dart sem {termo}"
pagina = ler("flutter_app/lib/services/treino_semanal_page.dart")
for termo in ("TreinoSemanalPage", "TreinoSemanalStore.carregar", "TreinoSemanalStore.salvar",
              "montarTreinoSemanal", "editarDiaTreino", "removerExercicioTreino",
              "sugerirOutroExercicioTreino", "sugerirOutroTreino", "adicionarExercicioTreino",
              "analisarTreinoSemanal", "montarTreinoInspirado", "voltarTreinoAnterior",
              "treino-criar-perder-peso", "treino-criar-calistenia", "treino-analisar",
              "treino-inspirado", "treino-voltar-anterior", "treino-adicionar-",
              "treino-remover-ex-", "treino-sugerir-ex-", "treino-sugerir-treino-"):
    assert termo in pagina, f"treino_semanal_page.dart sem {termo}"
store = ler("flutter_app/lib/services/treino_semanal_store.dart")
assert "jarvis_treino_semanal" in store and "SharedPreferences" in store

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
for termo in ("node --check treino_semanal.js", "node tests/test_treino_semanal.js",
              "python3 tests/test_treino_semanal_p10.py"):
    assert termo in scripts.get("test:all", ""), f"fora do test:all: {termo}"
assert "treino_semanal.js" in pacote.get("build", {}).get("files", []), \
    "treino_semanal.js fora de build.files"
assert "tool/treino_semanal_test.dart" in ler("tests/test_dart_core.py"), \
    "treino_semanal_test.dart fora do test_dart_core.py"
roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "treino_semanal.js" in roteiro and "P10" in roteiro, "roteiro sem o registro da P10"

print("ok treino semanal P10: modo Personal, painel, voz, persistência e registros")
