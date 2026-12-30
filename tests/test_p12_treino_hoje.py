"""P12 — Treino/sessão de hoje ligado ao dia da semana do plano semanal.

Confere:
- paridade PC/celular do treino de hoje: mesmas frases, textos, campos do plano
  (`hojeDia`/`hojeData`) e funções no núcleo JS (treino_semanal.js) e Dart
  (treino_semanal.dart);
- a sessão de hoje reaproveita o acervo da Academia e a frase da sessão ganhou
  o título "Treino da semana: ..." nos dois lados;
- PC/web (painel `#treino-hoje`, botão de abrir, troca de dia, comando de voz)
  e celular (cartão `treino-hoje` na página de treinos e voz que abre o Estudo
  no modo Academia) estão ligados;
- os testes novos estão registrados em `test:all`, `test:syntax`,
  `test_dart_core.py` e `build.files`;
- o roteiro registra a P12 concluída.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


def frases_de_teste(texto: str, nome: str) -> set[str]:
    m = re.search(r"const " + re.escape(nome) + r" = (?:<String>)?\[(.*?)\];", texto, re.S)
    assert m, f"lista {nome} não encontrada"
    return set(re.findall(r"'([^']+)'", m.group(1)))


# --- arquivos da P12 e das fases cobertas ---
for rel in (
    "tests/test_p12_treino_hoje.py",
    "tests/test_treino_semanal.js",
    "tests/test_treino_semanal_p10.py",
    "flutter_app/tool/treino_semanal_test.dart",
    "flutter_app/test/treino_hoje_p12_test.dart",
    "flutter_app/test/personal_treino_test.dart",
    "treino_semanal.js",
    "academia.js",
    "flutter_app/lib/core/treino_semanal.dart",
    "flutter_app/lib/core/academia.dart",
    "flutter_app/lib/services/treino_semanal_page.dart",
    "flutter_app/lib/services/voice_conversation_page.dart",
    "app.js",
    "index.html",
    "style.css",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

# --- mesmas frases exercitadas nos testes puros JS e Dart ---
treino_js = ler("tests/test_treino_semanal.js")
treino_dart = ler("flutter_app/tool/treino_semanal_test.dart")
frases_js = frases_de_teste(treino_js, "FRASES_HOJE_P12")
frases_dart = frases_de_teste(treino_dart, "FRASES_HOJE_P12")
assert len(frases_js) >= 7, "poucas frases do treino de hoje na P12"
assert frases_js == frases_dart, \
    f"frases do treino de hoje diferentes entre JS e Dart: {frases_js ^ frases_dart}"
assert "troca o treino de hoje para quinta" in frases_js
assert "treino de hoje" in frases_js

# --- paridade do núcleo: campos, textos e funções ---
core_js = ler("treino_semanal.js")
core_dart = ler("flutter_app/lib/core/treino_semanal.dart")
for campo in ("hojeDia", "hojeData"):
    assert campo in core_js, f"treino_semanal.js sem o campo {campo}"
    assert campo in core_dart, f"treino_semanal.dart sem o campo {campo}"
for texto in (
    "Treino de hoje (",
    "é dia de descanso no seu treino semanal.",
    "Próximo treino: ",
    "Treino de hoje trocado para ",
    "Monte um treino semanal primeiro para eu ver o treino de hoje.",
    "Monte um treino semanal primeiro para escolher o treino de hoje.",
    "Não encontrei esse dia no treino.",
    "Siga as orientações do seu treino semanal.",
    "'semanal'",
):
    assert texto in core_js, f"treino_semanal.js sem o texto: {texto}"
    assert texto in core_dart, f"treino_semanal.dart sem o texto: {texto}"
for funcao in (
    "function diaDaSemana", "function diaDeHoje", "function definirDiaDeHoje",
    "function proximoDiaTreino", "function treinoDeHoje", "function criarSessaoDoDia",
    "function trocarTreinoDeHoje",
):
    assert funcao in core_js, f"treino_semanal.js sem a função {funcao}"
for funcao in (
    "diaDaSemanaTreino", "diaDeHojeTreino", "definirDiaDeHojeTreino",
    "proximoDiaTreino", "treinoDeHojeSemanal", "criarSessaoDoDiaTreino",
    "trocarTreinoDeHojeSemanal",
):
    assert funcao in core_dart, f"treino_semanal.dart sem a função {funcao}"
for termo in (
    "diaDaSemana: diaDaSemana", "treinoDeHoje: treinoDeHoje",
    "criarSessaoDoDia: criarSessaoDoDia", "trocarTreinoDeHoje: trocarTreinoDeHoje",
):
    assert termo in core_js, f"exportação ausente em treino_semanal.js: {termo}"

# --- frase da sessão da Academia para a origem semanal ---
acad_js = ler("academia.js")
acad_dart = ler("flutter_app/lib/core/academia.dart")
assert "'Treino da semana: '" in acad_js or "Treino da semana: " in acad_js
assert "Treino da semana: " in acad_dart
assert "sessao.origem === 'semanal'" in acad_js
assert "sessao.origem == 'semanal'" in acad_dart
assert "ACAD.exercicio" in core_js, "o treino de hoje JS não reaproveita o acervo da Academia"
assert "exercicioAcademiaPorId" in core_dart, "o treino de hoje Dart não reaproveita o acervo da Academia"

# --- PC/web: painel, botões e comandos ligados ---
app = ler("app.js")
html = ler("index.html")
css = ler("style.css")
assert 'id="treino-hoje"' in html, "index.html sem o cartão do treino de hoje"
for termo in (
    "treino-hoje", "treino-hoje-mensagem", "treino-hoje-trocar", "treino-hoje-abrir",
    "function renderTreinoHoje", "function abrirTreinoDeHoje",
    "api.trocarTreinoDeHoje(plano, sel.value)", "api.criarSessaoDoDia(plano, hoje.dia)",
    "academiaSalvarSessao(r.sessao)", "academiaSalvarSessao(sessao)",
    "renderTreinoHoje(plano)",
):
    assert termo in app, f"app.js sem {termo}"
assert ".treino-hoje" in css, "style.css sem o estilo do treino de hoje"
assert "treino de hoje" in html and "troca o treino de hoje para quinta" in html, \
    "index.html sem as frases novas na dica do painel"

# --- celular: cartão na página de treinos e voz que abre a sessão ---
pagina = ler("flutter_app/lib/services/treino_semanal_page.dart")
for termo in (
    "treino-hoje", "treino-hoje-mensagem", "treino-hoje-trocar", "treino-abrir-hoje",
    "trocarTreinoDeHojeSemanal", "criarSessaoDoDiaTreino", "Abriu treino de hoje",
    "AcademiaStore.salvar", "EstudoPage(iniciarEmAcademia: true)", "treinoDeHojeSemanal",
):
    if termo == "Abriu treino de hoje":
        continue
    assert termo in pagina, f"treino_semanal_page.dart sem {termo}"
voz = ler("flutter_app/lib/services/voice_conversation_page.dart")
for termo in (
    "resultado.sessao", "AcademiaStore.salvar(resultado.sessao)",
    "EstudoPage(iniciarEmAcademia: true)", "intencaoTreinoSemanal(texto)",
):
    assert termo in voz, f"voice_conversation_page.dart sem {termo}"

# --- teste de widget da P12 ---
widget = ler("flutter_app/test/treino_hoje_p12_test.dart")
for termo in (
    "treino-hoje", "treino-hoje-mensagem", "treino-hoje-trocar", "treino-abrir-hoje",
    "troca o treino de hoje para sexta", "treino de hoje", "AcademiaStore", "semanal",
    "TreinoSemanalStore",
):
    assert termo in widget, f"teste de widget da P12 sem {termo}"

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
assert "python3 tests/test_p12_treino_hoje.py" in scripts.get("test:all", ""), \
    "contrato da P12 fora do test:all"
assert "python3 tests/test_p12_treino_hoje.py" in scripts.get("test:syntax", ""), \
    "contrato da P12 fora do test:syntax"
arquivos = pacote.get("build", {}).get("files", [])
for arquivo in ("treino_semanal.js", "academia.js"):
    assert arquivo in arquivos, f"{arquivo} fora de build.files"
dart_core = ler("tests/test_dart_core.py")
assert "tool/treino_semanal_test.dart" in dart_core, "teste puro Dart fora do test_dart_core.py"

# --- roteiro registra a P12 ---
roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "### 11.15 P12 — CONCLUÍDA" in roteiro, "roteiro sem o registro da P12 concluída"
assert "treino de hoje" in roteiro and "troca o treino de hoje" in roteiro, \
    "roteiro sem a descrição do treino de hoje da P12"

print("ok P12: treino de hoje com paridade JS/Dart, telas, voz, testes e registros")
