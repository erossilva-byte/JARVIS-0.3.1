"""P5 — Módulo puro de cursor de mão no PC e no celular (sem detector real).

Confere:
- `cursor_mao.js` (PC/web) e `flutter_app/lib/core/cursor_mao.dart` com as
  mesmas 5 ações (mover, clicar, arrastar, tocar por coordenada, zoom), a
  lógica de posição/clique/arrasto, o mapeamento gesto → cursor, os limites
  honestos (dispatchGesture, MediaPipe, sem câmera, nenhuma imagem gravada);
- os testes puros `tests/test_cursor_mao.js` e
  `flutter_app/tool/cursor_mao_test.dart` rodam as mesmas frases de voz
  (`FRASES_VOZ_CURSOR_MAO`);
- PC/web: `index.html` carrega `cursor_mao.js` depois de `gestos_mao.js`;
- integração com `gestos_mao.js` (pinça → zoom, dois toques → clique, mão
  direita/esquerda → mover);
- registros: `index.html`, `package.json` (`build.files`, `test:all`,
  `test:syntax`), `tests/test_dart_core.py`;
- lista de validação no aparelho e roteiro (11.21) com a P5 concluída.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


def lista_de_teste(texto: str, nome: str) -> list[str]:
    m = re.search(r"const\s+(?:List<String>\s+)?"
                  + re.escape(nome) +
                  r"\s*=\s*(?:<String>)?\[(.*?)\];", texto, re.S)
    assert m, f"lista {nome} não encontrada"
    return [x for x in re.findall(r"'([^']*)'", m.group(1)) if x != ""]


# --- arquivos ---
for rel in (
    "cursor_mao.js",
    "tests/test_cursor_mao.js",
    "flutter_app/lib/core/cursor_mao.dart",
    "flutter_app/tool/cursor_mao_test.dart",
    "index.html",
    "package.json",
    "tests/test_dart_core.py",
    "tests/test_v1_32_0.py",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

js = ler("cursor_mao.js")
dart = ler("flutter_app/lib/core/cursor_mao.dart")

# --- as 5 ações do cursor nos dois lados ---
for termo in (
    "'mover'", "'Mover'", "Move o cursor para a posição indicada.",
    "'clicar'", "'Clique'", "Clica na posição atual do cursor.",
    "'arrastar'", "'Arrastar'", "Arrasta do ponto inicial até o ponto final.",
    "'tocar'", "'Toque por coordenada'", "Toca na coordenada indicada (requer dispatchGesture).",
    "'zoom'", "'Zoom'", "Aproxima ou afasta o conteúdo (pinça).",
):
    assert termo in js, f"cursor_mao.js sem {termo}"
    assert termo in dart, f"cursor_mao.dart sem {termo}"

# --- funções e regras nos dois lados ---
for termo in (
    "function estadoInicialCursorMao(",
    "function moverCursorMao(",
    "function clicarCursorMao(",
    "function iniciarArrastoCursorMao(",
    "function soltarArrastoCursorMao(",
    "function tocarCoordenadaCursorMao(",
    "function definirAlvoCursorMao(",
    "function gestoParaAcaoCursorMao(",
    "function aplicarGestoCursorMao(",
    "function feedbackCursorMao(",
    "function pedidoVozCursorMao(",
    "function textoEstadoCursorMao(",
    "function integrarGestosCursorMao(",
):
    assert termo in js, f"cursor_mao.js sem {termo}"

for termo in (
    "EstadoCursorMao estadoInicialCursorMao(",
    "ResultadoCursorMao moverCursorMao(",
    "ResultadoCursorMao clicarCursorMao(",
    "ResultadoCursorMao iniciarArrastoCursorMao(",
    "ResultadoCursorMao soltarArrastoCursorMao(",
    "ResultadoCursorMao tocarCoordenadaCursorMao(",
    "EstadoCursorMao definirAlvoCursorMao(",
    "GestoCursorMapeado? gestoParaAcaoCursorMao(",
    "ResultadoCursorMao aplicarGestoCursorMao(",
    "String feedbackCursorMao(",
    "String? pedidoVozCursorMao(",
    "String textoEstadoCursorMao(",
    "bool integrarGestosCursorMao(",
):
    assert termo in dart, f"cursor_mao.dart sem {termo}"

# --- textos e limites honestos (paridade) ---
textos = (
    "Detecção de mãos requer modelo que não está instalado.",
    "Toque por coordenada requer serviço de acessibilidade (dispatchGesture), que não está disponível neste ambiente.",
    "Cursor de mão desligado.",
    "Coordenada fora da área visível.",
    "Gesto não reconhecido para o cursor.",
    "Não entendi o pedido do cursor de mão.",
)
for texto in textos:
    assert texto in js, f"cursor_mao.js sem o texto: {texto}"
    assert texto in dart, f"cursor_mao.dart sem o texto: {texto}"

for trecho in (
    "Cursor de mão pronto. ",
):
    assert trecho in js, f"cursor_mao.js sem o trecho: {trecho}"
    assert trecho in dart, f"cursor_mao.dart sem o trecho: {trecho}"

for termo in (
    "O controle real do celular com a mão requer serviço de acessibilidade (dispatchGesture) e detecção de mãos (MediaPipe), que não estão disponíveis neste ambiente.",
    "O módulo define apenas a lógica de posição, clique e arrasto; a execução real depende do ambiente.",
    "Nenhuma imagem é gravada nem enviada.",
    "Não confundir com “Gestos e modo noturno”: virar o celular para calar a voz é outro recurso.",
):
    assert termo in js, f"cursor_mao.js sem o limite: {termo}"
    assert termo in dart, f"cursor_mao.dart sem o limite: {termo}"

assert "LARGURA_PADRAO = 1920" in js, "largura padrão JS diferente"
assert "larguraPadraoCursorMao = 1920" in dart, "largura padrão Dart diferente"
assert "ALTURA_PADRAO = 1080" in js, "altura padrão JS diferente"
assert "alturaPadraoCursorMao = 1080" in dart, "altura padrão Dart diferente"
assert "PASSO_MOVER = 40" in js, "passo mover JS diferente"
assert "passoMoverCursorMao = 40" in dart, "passo mover Dart diferente"

# --- sem detector real nem câmera ---
for proibido in ("getUserMedia", "mediaDevices", "MediaStream", "camera"):
    assert proibido not in js.replace("sem acessar a câmera", "").replace("câmera", ""), \
        f"cursor_mao.js tenta usar câmera: {proibido}"

# --- integração com gestos_mao: mapeamento gesto → cursor ---
for gesto, acao in (
    ("'pinca'", "'zoom'"),
    ("'dois_toques'", "'clicar'"),
    ("'direita'", "'mover'"),
    ("'esquerda'", "'mover'"),
):
    assert gesto in js and acao in js, f"cursor_mao.js sem mapeamento {gesto} → {acao}"

# --- testes puros: mesmas frases de voz nos dois lados ---
teste_js = ler("tests/test_cursor_mao.js")
teste_dart = ler("flutter_app/tool/cursor_mao_test.dart")
frases_js = lista_de_teste(teste_js, "FRASES_VOZ_CURSOR_MAO")
frases_dart = lista_de_teste(teste_dart, "FRASES_VOZ_CURSOR_MAO")
assert len(frases_js) >= 8, "poucas frases de voz do cursor de mão"
assert frases_js == frases_dart, \
    f"frases de cursor de mão diferentes entre JS e Dart: {set(frases_js) ^ set(frases_dart)}"
resultados_js = lista_de_teste(teste_js, "RESULTADOS_VOZ_CURSOR_MAO")
resultados_dart = lista_de_teste(teste_dart, "RESULTADOS_VOZ_CURSOR_MAO")
assert resultados_js == resultados_dart and len(resultados_js) == len(frases_js), \
    "resultados de voz diferentes entre JS e Dart"
for frase in (
    "Jarvis, modo cursor de mão",
    "Jarvis, ativar cursor de mão",
    "Jarvis, desativar cursor de mão",
    "Jarvis, estado do cursor de mão",
):
    assert frase in frases_js, f"frase fora do teste puro: {frase}"

for termo in (
    "5 ações do cursor definidas",
    "mover ok",
    "clique ok",
    "iniciar arrasto ok",
    "soltar arrasto ok",
    "toque por coordenada ok",
    "pinça mapeia para zoom",
    "dois toques mapeiam para clique",
    "mão direita mapeia para mover à direita",
    "mão esquerda mapeia para mover à esquerda",
    "aplicar dois toques clica",
    "aplicar mão direita move",
    "aplicar pinça registra zoom",
    "texto estado inativo",
):
    assert termo in teste_js, f"teste puro JS sem: {termo}"
    assert termo in teste_dart, f"teste puro Dart sem: {termo}"

# --- PC/web: index.html carrega cursor_mao.js depois de gestos_mao.js ---
html = ler("index.html")
assert '<script src="cursor_mao.js"></script>' in html, "index.html não carrega cursor_mao.js"
assert html.index('gestos_mao.js') < html.index('cursor_mao.js'), \
    "cursor_mao.js precisa vir depois de gestos_mao.js"
assert html.index('cursor_mao.js') < html.index('<script src="app.js"></script>'), \
    "cursor_mao.js precisa ser carregado antes de app.js"

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
for nome in ("test:all", "test:syntax"):
    assert "node --check cursor_mao.js" in scripts.get(nome, ""), \
        f"node --check cursor_mao.js fora do {nome}"
    assert "node tests/test_cursor_mao.js" in scripts.get(nome, ""), \
        f"teste JS do cursor de mão fora do {nome}"
    assert "python3 tests/test_p5_cursor_mao.py" in scripts.get(nome, ""), \
        f"contrato da P5 fora do {nome}"
assert "cursor_mao.js" in pacote.get("build", {}).get("files", []), \
    "cursor_mao.js fora do pacote do PC (build.files)"
assert "tool/cursor_mao_test.dart" in ler("tests/test_dart_core.py"), \
    "teste puro Dart do cursor de mão fora do test_dart_core.py"

# --- P5.0: regra do clique por coordenada revisada ---
v132 = ler("tests/test_v1_32_0.py")
assert "cursor_mao" in v132 or "cursor" in v132.lower(), \
    "test_v1_32_0.py não registra a autorização do cursor de mão"

# --- lista de validação no aparelho e roteiro ---
checklist = ler("docs/VALIDACAO-P11-APARELHO.md")
for termo in (
    "Cursor de mão — lógica no PC e no celular (P5, local)",
    "dispatchGesture",
    "MediaPipe",
    "posição, clique, arrasto",
    "toque por coordenada",
):
    assert termo in checklist, f"lista de validação sem o item da P5: {termo}"

roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "### 11.21 P5 — CONCLUÍDA" in roteiro, "roteiro sem o registro da P5 concluída"
for termo in ("cursor_mao.js", "cursor_mao.dart", "dispatchGesture", "MediaPipe", "P5"):
    assert termo in roteiro, f"roteiro sem a descrição da P5: {termo}"

print("ok P5: cursor de mão — posição, clique, arrasto, toque por coordenada, gestos e paridade JS/Dart")
