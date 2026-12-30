"""P13 — Troca automática de modo saindo de qualquer modo.

Confere:
- núcleo puro (JS e Dart) com `detectarTrocaModo`, `rotuloVoltarModo` e
  `avisoTrocaModo` (Dart: `detectarTrocaModoChat`, `rotuloVoltarModoChat`,
  `avisoTrocaModoChat`) e os mesmos textos de aviso e de voltar;
- PC/web: `talvezTrocarModoChat` não exige mais o modo Normal e usa a nova
  detecção e o aviso com o modo anterior; comandos explícitos de modo não
  passam pela troca automática;
- celular: `home_screen.dart` troca saindo de qualquer modo, avisa e o botão
  volta ao modo anterior (guardado no aparelho), sem a trava do Normal;
- os testes puros JS/Dart e o teste de widget foram ampliados e o contrato
  está registrado em `test:all` e `test:syntax`;
- o roteiro registra a P13 concluída.
"""
from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


# --- arquivos ---
for rel in (
    "tests/test_troca_modo_auto.py",
    "flutter_app/test/troca_modo_auto_test.dart",
    "modos_chat.js",
    "flutter_app/lib/core/modos_chat.dart",
    "app.js",
    "flutter_app/lib/home_screen.dart",
    "tests/test_modos_chat.js",
    "flutter_app/tool/modos_chat_test.dart",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

# --- núcleo puro com paridade JS/Dart ---
modos_js = ler("modos_chat.js")
modos_dart = ler("flutter_app/lib/core/modos_chat.dart")
for termo in (
    "function detectarTrocaModo", "function rotuloVoltarModo", "function avisoTrocaModo",
    "detectarTrocaModo: detectarTrocaModo", "rotuloVoltarModo: rotuloVoltarModo",
    "avisoTrocaModo: avisoTrocaModo",
    "Devolve o modo detectado quando é diferente do atual; '' quando não troca.",
    "return 'Voltar ao ' + nomeModo(anterior);",
    "' Toque em ' + nomeModo(anterior) + ' para voltar.'",
):
    assert termo in modos_js, f"modos_chat.js sem {termo}"
for termo in (
    "detectarTrocaModoChat", "rotuloVoltarModoChat", "avisoTrocaModoChat",
    "Devolve o modo detectado quando é diferente do atual; '' quando não troca.",
    "'Voltar ao ${nomeModoChat(anterior)}'",
    "Toque em ${nomeModoChat(anterior)} para voltar.'",
):
    assert termo in modos_dart, f"modos_chat.dart sem {termo}"

# --- testes puros ampliados (mesmas frases e textos nos dois lados) ---
teste_js = ler("tests/test_modos_chat.js")
teste_dart = ler("flutter_app/tool/modos_chat_test.dart")
for trecho in (
    "detectarTrocaModoChat",
    "me explique fotossíntese', 'enem') == 'estudo'",
    "avisoTrocaModoChat('personal', 'estudo')",
    "Modo Personal ativado porque o assunto é academia. Toque em Estudo para voltar.",
    "Modo Estudo ativado. Toque em Personal para voltar.",
    "Modo ENEM ativado. Toque em Investimento para voltar.",
    "rotuloVoltarModoChat('enem') == 'Voltar ao ENEM'",
    "rotuloVoltarModoChat('normal') == 'Voltar ao Normal'",
    "ok modos chat P13",
):
    assert trecho in teste_dart, f"teste puro Dart sem {trecho}"
for trecho in (
    "M.detectarTrocaModo(",
    "me explique fotossíntese', 'enem'), 'estudo'",
    "M.avisoTrocaModo('personal', 'estudo')",
    "Modo Personal ativado porque o assunto é academia. Toque em Estudo para voltar.",
    "Modo Estudo ativado. Toque em Personal para voltar.",
    "Modo ENEM ativado. Toque em Investimento para voltar.",
    "M.rotuloVoltarModo('enem'), 'Voltar ao ENEM'",
    "M.rotuloVoltarModo('normal'), 'Voltar ao Normal'",
    "ok modos P13: troca automática saindo de qualquer modo, aviso e voltar",
):
    assert trecho in teste_js, f"teste puro JS sem {trecho}"

# --- PC/web: talvezTrocarModoChat sem a trava do Normal ---
app = ler("app.js")
inicio = app.index("function talvezTrocarModoChat(t)")
fim = app.index("document.querySelectorAll('[data-modo-chat]')", inicio)
bloco = app[inicio:fim]
assert "MODO_PADRAO" not in bloco, "talvezTrocarModoChat ainda exige o modo Normal"
assert "detectarModoPorAssunto" not in bloco, "PC ainda usa a detecção antiga"
for termo in (
    "api.detectarTrocaModo(t, atual)",
    "api.avisoTrocaModo(detectado, atual)",
    "api.intencaoModoChat(t)",
    "aplicarModoChat(detectado",
):
    assert termo in bloco, f"talvezTrocarModoChat sem {termo}"

# --- celular: home_screen troca de qualquer modo e volta ao anterior ---
home = ler("flutter_app/lib/home_screen.dart")
for proibido in (
    "normalizarModoChat(_modoChat) == modoChatPadrao",
    "_voltarModoNormal",
    "Voltar ao Normal",
    "detectarModoPorAssunto(texto)",
):
    assert proibido not in home, f"home_screen.dart ainda tem o comportamento antigo: {proibido}"
for termo in (
    "void _voltarModoAnterior(String modo)",
    "if (_autoTrocaModo && intencaoModoChat(texto) == null)",
    "final atual = normalizarModoChat(_modoChat);",
    "final detectado = detectarTrocaModoChat(texto, atual);",
    "avisoTrocaModoChat(detectado, atual)",
    "label: rotuloVoltarModoChat(atual)",
    "_voltarModoAnterior(atual)",
    "ModoChatStore.salvarModo(alvo)",
):
    assert termo in home, f"home_screen.dart sem {termo}"

# --- teste de widget ---
widget = ler("flutter_app/test/troca_modo_auto_test.dart")
for termo in (
    "detectarTrocaModoChat", "avisoTrocaModoChat", "rotuloVoltarModoChat",
    "BancadaAuto('estudo')", "BancadaAuto('enem')", "BancadaAuto('personal')",
    "Toque em Estudo para voltar.", "Voltar ao Estudo", "Voltar ao ENEM",
    "ModoChatStore.carregarModo()",
):
    assert termo in widget, f"teste de widget sem {termo}"

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
for nome in ("test:all", "test:syntax"):
    assert "python3 tests/test_troca_modo_auto.py" in scripts.get(nome, ""), \
        f"contrato da P13 fora do {nome}"

# --- lista de validação no aparelho cobre a troca automática de qualquer modo ---
checklist = ler("docs/VALIDACAO-P11-APARELHO.md")
for termo in (
    "troca automática saindo de qualquer modo",
    "Modo Personal ativado porque o assunto é academia. Toque em Estudo para voltar.",
    "Voltar ao Estudo", "Voltar ao ENEM", "Voltar ao Personal",
    "Voltar ao Investimento",
    "Modo Estudo ativado. Toque em Personal para voltar.",
    "Mesmo assunto não troca", "Comando explícito de modo não troca sozinho",
):
    assert termo in checklist, f"lista de validação sem o item da P13: {termo}"

# --- roteiro registra a P13 ---
roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "### 11.17 P13 — CONCLUÍDA" in roteiro, "roteiro sem o registro da P13 concluída"
assert "saindo de qualquer modo" in roteiro and "Voltar ao" in roteiro, \
    "roteiro sem a descrição da troca automática de qualquer modo"

print("ok P13: troca automática saindo de qualquer modo, aviso, voltar e paridade JS/Dart")
