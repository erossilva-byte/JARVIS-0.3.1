"""P8 — Área de Chat na tela principal e modos do JARVIS.

Confere o contrato das duas plataformas:
- celular: Central de Comando sem os cartões antigos, chat embutido na tela
  principal (sem abrir outra tela), botão de Mudo visível, modos na conversa,
  acessos compactos na gaveta e troca automática com aviso;
- PC/web: barra de modos na Área de Chat, Normal como padrão e detecção de
  assunto de academia com aviso;
- registros: núcleo JS/Dart, testes novos e entradas na esteira.
"""
from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


for rel in (
    "modos_chat.js",
    "tests/test_modos_chat.js",
    "tests/test_chat_area_p8.py",
    "flutter_app/lib/core/modos_chat.dart",
    "flutter_app/lib/services/modo_chat_store.dart",
    "flutter_app/tool/modos_chat_test.dart",
    "flutter_app/test/chat_principal_test.dart",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

# --- celular: Central de Comando ---
centro = ler("flutter_app/lib/command_center.dart")
for termo in ("modos-chat", "modo-chat-", "chat-area-principal", "ValueKey('mute-button')",
              "composer-chat", "enviar-chat", "sugestao-chat-", "onModo", "sugestoesModoChat"):
    assert termo in centro, f"command_center.dart sem {termo}"
for antigo in ("Núcleo de IA", "Voz e palavra de ativação", "Módulos do sistema",
               "COMANDOS RÁPIDOS", "MICROFONE", "mute-cartao"):
    assert antigo not in centro, f"command_center.dart ainda tem o cartão antigo: {antigo}"

# --- celular: tela principal embute a conversa e troca de modo ---
home = ler("flutter_app/lib/home_screen.dart")
for termo in ("_chatAberto", "_chatEmbutido", "embutida: true", "chat-voltar-central",
              "mute-button-chat", "ModoChatStore", "detectarTrocaModoChat",
              "avisoTrocaModoChat", "rotuloVoltarModoChat", "onModo: _selecionarModoChat",
              "mudo: mudo", "onMute: _alternarMudo"):
    assert termo in home, f"home_screen.dart sem {termo}"
inicio = home.index("void _openConversation(")
fim = home.index("void _refreshKws", inicio)
trecho = home[inicio:fim]
assert "Navigator.of(context).push" not in trecho, "_openConversation ainda abre outra tela"
assert "_chatAberto = true" in trecho, "_openConversation não embute a conversa na tela principal"

# --- celular: acessos mais compactos na gaveta ---
gaveta = ler("flutter_app/lib/drawer.dart")
for termo in ("gaveta-ia-core", "gaveta-voz", "gaveta-modulos", "Núcleo de IA",
              "Voz e palavra de ativação", "Módulos do sistema"):
    assert termo in gaveta, f"drawer.dart sem {termo}"

# --- celular: conversa aceita ser embutida ---
voz = ler("flutter_app/lib/services/voice_conversation_page.dart")
assert "this.embutida = false" in voz and "final bool embutida;" in voz
assert "widget.embutida" in voz, "voice_conversation_page.dart sem o modo embutido"

# --- núcleo puro ---
js = ler("modos_chat.js")
for termo in ("MODO_PADRAO", "detectarModoPorAssunto", "mensagemTrocaModo", "sugestoesModo"):
    assert termo in js, f"modos_chat.js sem {termo}"
dart = ler("flutter_app/lib/core/modos_chat.dart")
for termo in ("modoChatPadrao", "detectarModoPorAssunto", "mensagemTrocaModoChat", "sugestoesModoChat"):
    assert termo in dart, f"modos_chat.dart sem {termo}"

# --- PC/web: barra de modos na Área de Chat ---
html = ler("index.html")
assert 'id="chat-modos"' in html and 'id="modo-chat-status"' in html
for modo in ("normal", "estudo", "personal", "enem", "investimento"):
    assert f'data-modo-chat="{modo}"' in html, f"index.html sem o modo {modo}"
normal_html = html[html.index('id="chat-modos"'):html.index('id="chat-area"')]
assert 'data-modo-chat="normal" aria-pressed="true"' in normal_html, "Normal não é o padrão no web"
assert 'src="modos_chat.js"' in html, "index.html não carrega modos_chat.js"
assert html.index('src="modos_chat.js"') < html.index('src="app.js"'), "modos_chat.js precisa vir antes de app.js"
app = ler("app.js")
for termo in ("talvezTrocarModoChat(t)", "CHAVE_MODO_CHAT", "jarvis_modo_auto_troca",
              "aplicarModoChat", "data-modo-chat"):
    assert termo in app, f"app.js sem {termo}"
css = ler("style.css")
for termo in (".chat-modos", ".chat-modo-btn", ".modo-chat-status"):
    assert termo in css, f"style.css sem {termo}"

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
assert "node tests/test_modos_chat.js" in scripts.get("test:all", ""), "test_modos_chat.js fora do test:all"
assert "python3 tests/test_chat_area_p8.py" in scripts.get("test:all", ""), "test_chat_area_p8.py fora do test:all"
arquivos_build = pacote.get("build", {}).get("files", [])
assert "modos_chat.js" in arquivos_build, "modos_chat.js fora de build.files"
dart_core = ler("tests/test_dart_core.py")
assert "tool/modos_chat_test.dart" in dart_core, "modos_chat_test.dart fora do test_dart_core.py"
assert (APP / "test" / "chat_principal_test.dart").is_file()

print("ok chat P8: Área de Chat embutida, Mudo, modos, gaveta compacta e registros")
