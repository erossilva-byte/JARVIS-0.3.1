"""P6 — Conferência final da voz: todos os comandos novos nas duas plataformas.

Confere que os comandos novos (academia, ENEM, Investimento, modos de
conversa, gestos de mão e cursor de mão) estão ligados à voz no PC (app.js,
hermes.js) e no celular (mapa_voz.dart, voice_conversation_page.dart), com as
mesmas frases exercitadas nos testes puros, e que nada ficou sem executor real.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


# --- arquivos envolvidos na voz ---
for rel in (
    "app.js",
    "hermes.js",
    "intencao.js",
    "comandos_compostos.js",
    "index.html",
    "flutter_app/lib/core/mapa_voz.dart",
    "flutter_app/lib/services/voice_conversation_page.dart",
    "flutter_app/lib/core/pedido_abrir.dart",
    "tests/test_intencao.js",
    "tests/test_comandos_compostos.js",
    "tests/test_p6_voz.py",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

app = ler("app.js")
hermes = ler("hermes.js")
mapa = ler("flutter_app/lib/core/mapa_voz.dart")
voz = ler("flutter_app/lib/services/voice_conversation_page.dart")

# --- gestos de mão: ligado nos dois lados ---
for termo in (
    "GESTOS_MAO.pedidoVozGestosMao",
    "executarPedidoGestosMao",
    "id: 'gestos_mao'",
):
    assert termo in app or termo in hermes, f"gestos de mão não ligado no PC: {termo}"
assert "id: 'gestos_mao'" in hermes, "hermes.js sem habilidade gestos_mao"
for termo in (
    "import '../core/gestos_mao.dart';",
    "pedidoVozGestosMao(texto)",
    "executarPedidoVozGestosMao(",
    "acao: 'gestos de mão',",
):
    assert termo in voz, f"gestos de mão não ligado no celular: {termo}"
assert "frasesGestosMao" in mapa, "mapa_voz.dart sem frasesGestosMao"
assert "gestos de mão" in mapa, "mapa_voz.dart não cita gestos de mão"

# --- cursor de mão: ligado nos dois lados (P5/P6) ---
for termo in (
    "CURSOR_MAO.pedidoVozCursorMao",
    "executarPedidoCursorMao",
    "id: 'cursor_mao'",
):
    assert termo in app or termo in hermes, f"cursor de mão não ligado no PC: {termo}"
assert "id: 'cursor_mao'" in hermes, "hermes.js sem habilidade cursor_mao"
for termo in (
    "import '../core/cursor_mao.dart';",
    "pedidoVozCursorMao(texto)",
    "executarPedidoVozCursorMao(",
    "acao: 'cursor de mão',",
):
    assert termo in voz, f"cursor de mão não ligado no celular: {termo}"
assert "frasesCursorMao" in mapa, "mapa_voz.dart sem frasesCursorMao"
assert "cursor de mão" in mapa, "mapa_voz.dart não cita cursor de mão"

# --- academia: voz nos dois lados ---
assert "intencaoAcademia" in voz, "academia não ligada no celular"
assert "executarAcademiaVoz" in voz or "AcademiaStore" in voz, "academia sem executor no celular"
assert "academia" in app.lower(), "academia não citada no PC"

# --- ENEM: voz nos dois lados ---
assert "responderEnem" in voz or "enem" in voz.lower(), "ENEM não ligado no celular"
assert "enem" in app.lower(), "ENEM não citado no PC"

# --- modos de conversa: voz nos dois lados ---
assert "intencaoModoChat" in voz, "modos de conversa não ligados no celular"
assert "responderComandoModoChat" in app, "modos de conversa não ligados no PC"

# --- intenção e comandos compostos: sem conflito com "gestos" antigo ---
intencao = ler("tests/test_intencao.js")
assert "GM.pedidoVozGestosMao('modo gestos') === null" in intencao, \
    "teste não confere conflito com gestos antigos"
assert "CM.pedidoVozCursorMao('modo gestos') === null" in intencao, \
    "teste não confere conflito do cursor com gestos antigos"

# --- frases puras exercitadas nos dois lados ---
teste_gestos_js = ler("tests/test_gestos_mao.js")
teste_gestos_dart = ler("flutter_app/tool/gestos_mao_test.dart")
teste_cursor_js = ler("tests/test_cursor_mao.js")
teste_cursor_dart = ler("flutter_app/tool/cursor_mao_test.dart")
for nome in ("FRASES_VOZ_GESTOS_MAO", "FRASES_VOZ_CURSOR_MAO"):
    assert nome in teste_gestos_js or nome in teste_cursor_js
    assert nome in teste_gestos_dart or nome in teste_cursor_dart

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
for termo in (
    "node tests/test_intencao.js",
    "node tests/test_comandos_compostos.js",
    "node tests/test_gestos_mao.js",
    "node tests/test_cursor_mao.js",
    "python3 tests/test_p6_voz.py",
):
    assert termo in scripts.get("test:all", ""), f"fora do test:all: {termo}"
assert "python3 tests/test_p6_voz.py" in scripts.get("test:syntax", ""), \
    "contrato da P6 fora do test:syntax"

# --- lista de validação no aparelho ---
checklist = ler("docs/VALIDACAO-P11-APARELHO.md")
for termo in (
    "Gestos de mão — lógica no PC e no celular (P4, local)",
    "Cursor de mão — lógica no PC e no celular (P5, local)",
):
    assert termo in checklist, f"lista de validação sem {termo}"

# --- roteiro registra a P6 ---
roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "### 11.22 P6 — CONCLUÍDA" in roteiro, "roteiro sem o registro da P6 concluída"

print("ok P6: voz final — academia, ENEM, modos, gestos de mão e cursor de mão nas duas plataformas")
