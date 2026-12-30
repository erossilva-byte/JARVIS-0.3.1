"""Modo ENEM — matérias, temas, perguntas e contas passo a passo.

Confere:
- paridade PC/celular do núcleo JS (enem.js) e Dart (core/enem.dart): mesmas
  12 matérias, mesmos nomes, temas e perguntas, mesmas funções e textos;
- as mesmas frases de comando nos testes puros JS e Dart (`FRASES_ENEM`);
- PC/web (script carregado, comando rápido e resposta local no modo ENEM) e
  celular (comando local e resposta sem provedor no modo ENEM) estão ligados;
- sugestões e resposta local do modo ENEM em modos_chat JS/Dart atualizadas;
- os testes novos estão registrados em `test:all`, `test:syntax`,
  `test_dart_core.py` e `build.files`;
- o roteiro registra o modo ENEM concluído.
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


# --- arquivos ---
for rel in (
    "enem.js",
    "tests/test_enem.js",
    "tests/test_enem_paridade.py",
    "flutter_app/lib/core/enem.dart",
    "flutter_app/tool/enem_test.dart",
    "flutter_app/test/enem_modo_test.dart",
    "modos_chat.js",
    "flutter_app/lib/core/modos_chat.dart",
    "flutter_app/lib/services/voice_conversation_page.dart",
    "app.js",
    "index.html",
    "package.json",
    "tests/test_dart_core.py",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

# --- paralelismo do núcleo JS/Dart ---
core_js = ler("enem.js")
core_dart = ler("flutter_app/lib/core/enem.dart")
materias = [
    "Matemática", "Português", "Biologia", "História", "Geografia", "Artes",
    "Filosofia", "Sociologia", "Inglês", "Física", "Química", "Redação",
]
for nome in materias:
    assert f"'{nome}'" in core_js, f"enem.js sem a matéria {nome}"
    assert f"'{nome}'" in core_dart, f"enem.dart sem a matéria {nome}"
for termo in (
    "Porcentagem e juros simples", "Razão e proporção", "Regra de três",
    "Funções do 1º e 2º grau", "Geometria plana: áreas e perímetros",
    "Interpretação de texto", "Figuras de linguagem", "Citologia", "Genética",
    "Era Vargas", "Ditadura militar", "Climatologia", "Geopolítica",
    "Semana de Arte Moderna", "Ética e moral", "Contrato social",
    "Movimentos sociais", "Phrasal verbs", "Leis de Newton", "Cinemática",
    "Estequiometria", "Química orgânica", "As 5 competências",
    "Proposta de intervenção",
    "Como resolver porcentagem passo a passo?",
    "Como montar uma regra de três?", "Quais fórmulas de geometria mais caem?",
    "Como interpretar um texto do ENEM?", "O que mais cai em ecologia?",
    "Como estudar a Era Vargas?", "Como estudar geopolítica para o ENEM?",
    "Como estudar a Semana de Arte Moderna?", "Como estudar ética e moral?",
    "Como estudar cidadania e direitos?",
    "Como interpretar textos em inglês no ENEM?",
    "Como resolver questões de cinemática?",
    "Como resolver cálculo estequiométrico?",
    "Quais são as 5 competências da redação?",
):
    assert termo in core_js, f"enem.js sem o texto: {termo}"
    assert termo in core_dart, f"enem.dart sem o texto: {termo}"
for texto in (
    "Matérias do ENEM: Matemática, Português, Biologia, ",
    "Artes, Filosofia, Sociologia, Inglês, Física, Química e Redação. ",
    "Principais temas de ",
    "Perguntas de ",
    "Sugestões de perguntas do ENEM: ",
    "Não entendi a conta. Diga assim: quanto é 25% de 80, ",
    "Não dá para dividir por zero.",
    "Para resolver uma conta passo a passo, diga por exemplo: quanto é 25% de 80.",
    "Resultado: ",
):
    assert texto in core_js, f"enem.js sem o texto: {texto}"
    assert texto in core_dart, f"enem.dart sem o texto: {texto}"
for funcao in (
    "function listarMaterias", "function acharMateria", "function temasMateria",
    "function perguntasMateria", "function intencaoEnem", "function responderEnem",
    "function resolverContaEnem",
):
    assert funcao in core_js, f"enem.js sem a função {funcao}"
for funcao in (
    "listarMateriasEnem", "acharMateriaEnem", "temasEnem", "perguntasEnem",
    "intencaoEnem", "responderEnem", "resolverContaEnem",
):
    assert funcao in core_dart, f"enem.dart sem a função {funcao}"
for exportado in (
    "listarMaterias: listarMaterias", "acharMateria: acharMateria",
    "temasMateria: temasMateria", "perguntasMateria: perguntasMateria",
    "intencaoEnem: intencaoEnem", "responderEnem: responderEnem",
    "resolverContaEnem: resolverContaEnem",
):
    assert exportado in core_js, f"exportação ausente em enem.js: {exportado}"

# --- mesmas frases exercitadas nos testes puros ---
enem_js = ler("tests/test_enem.js")
enem_dart = ler("flutter_app/tool/enem_test.dart")
frases_js = frases_de_teste(enem_js, "FRASES_ENEM")
frases_dart = frases_de_teste(enem_dart, "FRASES_ENEM")
assert len(frases_js) >= 14, "poucas frases do ENEM na cobertura"
assert frases_js == frases_dart, f"frases do ENEM diferentes entre JS e Dart: {frases_js ^ frases_dart}"
for frase in (
    "matérias do ENEM", "o que mais cai em matemática?",
    "me dá uma pergunta de química", "sugere questões do enem",
    "como resolver 25% de 80?", "quanto é 12 + 7 * 3",
    "passo a passo (12 + 8) × 2", "calcula 48 dividido por 6",
):
    assert frase in frases_js, f"frase do ENEM fora do teste puro: {frase}"

# --- modos de conversa atualizados (paridade) ---
modos_js = ler("modos_chat.js")
modos_dart = ler("flutter_app/lib/core/modos_chat.dart")
for texto in (
    "Matérias do ENEM", "O que mais cai em Matemática?",
    "Me dá uma pergunta de Química", "Como resolver 25% de 80?",
    "listar as matérias, sugerir temas e perguntas do ENEM e ",
    "resolver contas passo a passo. Diga “matérias do ENEM”, “o que mais cai em Matemática?” ",
    "Para resolver questões completas ou corrigir uma redação, ",
):
    assert texto in modos_js, f"modos_chat.js sem o texto: {texto}"
    assert texto in modos_dart, f"modos_chat.dart sem o texto: {texto}"

# --- PC/web ---
app = ler("app.js")
html = ler("index.html")
for termo in (
    "window.EnemJarvis", "function apiEnem", "function responderComandoEnem",
    "if (await responderComandoEnem(texto)) return true;",
    "apiModo.normalizarModo(modoAtual) === 'enem'",
    "apiEnem().responderEnem(texto, 'enem')",
    "registrar('enem',",
):
    assert termo in app, f"app.js sem {termo}"
assert '<script src="enem.js"></script>' in html, "index.html sem o script enem.js"
assert '<script src="app.js"></script>' in html, "index.html sem o script app.js"
assert html.index('<script src="enem.js"></script>') < html.index('<script src="app.js"></script>'), \
    "enem.js deve carregar antes de app.js"
assert html.index('<script src="modos_chat.js"></script>') < html.index('<script src="enem.js"></script>')

# --- celular ---
voz = ler("flutter_app/lib/services/voice_conversation_page.dart")
for termo in (
    "import '../core/enem.dart';", "responderEnem(texto, modo: modoEnemAtual)",
    "if (modoAtual == 'enem')", "responderEnem(texto, modo: modoAtual)",
    "acao: 'modo ENEM'",
):
    assert termo in voz, f"voice_conversation_page.dart sem {termo}"

# --- teste de widget ---
widget = ler("flutter_app/test/enem_modo_test.dart")
for termo in (
    "matérias do ENEM", "o que mais cai em matemática?", "me dá uma pergunta de química",
    "sugere questões do enem", "como resolver 25% de 80?", "quanto é 12 + 7 * 3",
    "Resultado: 20.", "Resultado: 33.", "ModoChatStore.chaveModo: 'enem'",
    "modo ENEM", "listar as matérias",
):
    assert termo in widget, f"teste de widget do ENEM sem {termo}"

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
for nome in ("test:all", "test:syntax"):
    assert "node tests/test_enem.js" in scripts.get(nome, ""), f"teste JS do ENEM fora do {nome}"
    assert "node --check enem.js" in scripts.get(nome, ""), f"checagem de sintaxe do enem.js fora do {nome}"
    assert "python3 tests/test_enem_paridade.py" in scripts.get(nome, ""), \
        f"contrato do ENEM fora do {nome}"
arquivos = pacote.get("build", {}).get("files", [])
assert "enem.js" in arquivos, "enem.js fora de build.files"
dart_core = ler("tests/test_dart_core.py")
assert "tool/enem_test.dart" in dart_core, "teste puro Dart do ENEM fora do test_dart_core.py"

# --- lista de validação no aparelho cobre o Modo ENEM ---
checklist = ler("docs/VALIDACAO-P11-APARELHO.md")
for termo in (
    "Modo ENEM", "Matérias do ENEM", "O que mais cai em Matemática?",
    "Me dá uma pergunta de Química", "Sugere questões do ENEM",
    "Como resolver 25% de 80?", "passo a passo (12 + 8) × 2",
    "calcula 48 dividido por 0", "Não dá para dividir por zero.",
    "quanto é 12 + 7 * 3",
):
    assert termo in checklist, f"lista de validação sem o item do ENEM: {termo}"

# --- roteiro registra o modo ENEM ---
roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "### 11.16 ENEM — CONCLUÍDA" in roteiro, "roteiro sem o registro do ENEM concluído"
assert "contas passo a passo" in roteiro and "Matérias do ENEM" in roteiro, \
    "roteiro sem a descrição do modo ENEM"

print("ok ENEM: matérias, temas, perguntas, contas passo a passo e paridade JS/Dart")
