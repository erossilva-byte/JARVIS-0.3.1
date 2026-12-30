"""P9 — Postura de conversa dos modos e troca por texto e voz.

Confere o contrato das duas plataformas:
- núcleo puro JS/Dart: instrução de postura, intenção de troca por texto/voz e
  resposta local sem provedor (Estudo, ENEM, Investimento, Personal);
- PC/web: prompt de sistema recebe a postura do modo ativo, comando por texto
  e voz troca o modo e o cérebro local responde conforme o modo;
- celular: `montarMensagens` recebe a instrução do modo, a conversa troca o
  modo por texto/voz e, sem provedor, responde localmente;
- registros na esteira.
"""
from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


for rel in (
    "flutter_app/test/modos_chat_p9_test.dart",
    "tests/test_modos_postura_p9.py",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

# --- núcleo puro JS ---
js = ler("modos_chat.js")
for termo in ("instrucaoModo", "intencaoModoChat", "respostaLocalModo", "descricaoModo"):
    assert termo in js, f"modos_chat.js sem {termo}"
for frase in ("professor", "MODO ENEM", "educador financeiro", "Nunca prometa rendimento",
              "garantia de retorno", "treinador", "cuidados", "riscos"):
    assert frase in js, f"modos_chat.js sem a postura: {frase}"
assert "Modo Personal ativado porque o assunto é academia." in js

# --- núcleo puro Dart (paridade) ---
dart = ler("flutter_app/lib/core/modos_chat.dart")
for termo in ("instrucaoModoChat", "intencaoModoChat", "respostaLocalModoChat", "descricaoModoChat"):
    assert termo in dart, f"modos_chat.dart sem {termo}"
for frase in ("professor", "MODO ENEM", "educador financeiro", "Nunca prometa rendimento",
              "garantia de retorno", "treinador", "riscos"):
    assert frase in dart, f"modos_chat.dart sem a postura: {frase}"

# --- PC/web ---
app = ler("app.js")
assert "instrucaoModo(modoAtualPrompt)" in app, "promptSistema não injeta a postura do modo"
trecho_prompt = app[app.index("function promptSistema()"):app.index("const ESTRATEGIAS")]
assert "instrucaoModo" in trecho_prompt, "promptSistema fora do bloco de postura"
for termo in ("responderComandoModoChat", "api.intencaoModoChat(texto)",
              "respostaLocalModo(lerModoChat(), texto)", "aplicarModoChat(intencao.modo"):
    assert termo in app, f"app.js sem {termo}"
assert "responderComandoModoChat(texto)" in app, "comando de modo não está ligado ao comandoRapido"
inicio_cmd = app.index("async function comandoRapido(")
fim_cmd = app.index("\n}", inicio_cmd)
assert "responderComandoModoChat" in app[inicio_cmd:fim_cmd], "comandoRapido não chama o modo"
# “modo academia” não pode ser capturado como troca de modo.
assert "academia" not in js.split("function intencaoModoChat")[1].split("function respostaLocalModo")[0], \
    "intencaoModoChat não pode capturar 'modo academia'"
inicio_brain = app.index("async function brainLocal(texto)")
assert "respostaLocalModo" in app[inicio_brain:inicio_brain + 900], "brainLocal não usa a resposta local do modo"

# --- celular ---
voz = ler("flutter_app/lib/services/voice_conversation_page.dart")
for termo in ("intencaoModoChat(texto)", "_executarModoChatVoz", "ModoChatStore.salvarModo",
              "ModoChatStore.salvarAutoTroca", "respostaLocalModoChat(modoAtual, texto)",
              "instrucaoModoChat(modoConversa)", "modo: instrucaoModoConversa",
              "onModoChat", "Modo ${nomeModoChat(alvo)} ativado"):
    assert termo in voz, f"voice_conversation_page.dart sem {termo}"
# A troca por modo vem depois da Academia e antes de abrir telas.
pos_academia = voz.index("pedidoAcademia")
pos_modo = voz.index("intencaoModoChat(texto)")
pos_abrir = voz.index("final abrir = pedidoAbrir(texto)")
assert pos_academia < pos_modo < pos_abrir, "ordem dos comandos de voz errada no celular"
home = ler("flutter_app/lib/home_screen.dart")
assert "onModoChat:" in home, "home_screen.dart não repassa a troca de modo do chat"
busca = ler("flutter_app/lib/core/memoria_busca.dart")
assert "String? modo," in busca and "{'role': 'system', 'content': modo.trim()}" in busca, \
    "montarMensagens não inclui a postura do modo"

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
assert "node tests/test_modos_chat.js" in scripts.get("test:all", ""), "test_modos_chat.js fora do test:all"
assert "python3 tests/test_modos_postura_p9.py" in scripts.get("test:all", ""), "test_modos_postura_p9.py fora do test:all"
assert "tool/modos_chat_test.dart" in ler("tests/test_dart_core.py")

print("ok modos P9: postura, troca por texto e voz, resposta local e registros")
