"""P11 — Conferência de paridade PC/celular e de registros na esteira.

Confere:
- paridade dos modos de conversa e do treino semanal entre JS (PC) e Dart (celular):
  mesmos ids, nomes, dias, objetivos, chaves de armazenamento e textos;
- as mesmas frases de comando são exercitadas nos testes puros dos dois lados;
- testes de fluxo e de tela das fases P8–P11 existem e cobrem o combinado;
- tudo está registrado em `test:all`, `test:syntax`, `test_dart_core.py` e
  `build.files`;
- a lista de validação no aparelho (`docs/VALIDACAO-P11-APARELHO.md`) existe e
  cobre fala ao vivo, teclado, rolagem e troca de modo.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


def frases_de_teste(texto: str, nome: str) -> set[str]:
    m = re.search(r"const " + re.escape(nome) + r" = (?:<String>)?\[(.*?)\];", texto, re.S)
    assert m, f"lista {nome} não encontrada"
    return set(re.findall(r"'([^']+)'", m.group(1)))


# --- arquivos da P11 e das fases cobertas ---
for rel in (
    "tests/test_p11_paridade_registros.py",
    "tests/test_modos_chat.js",
    "tests/test_treino_semanal.js",
    "tests/test_chat_area_p8.py",
    "tests/test_modos_postura_p9.py",
    "tests/test_treino_semanal_p10.py",
    "flutter_app/tool/modos_chat_test.dart",
    "flutter_app/tool/treino_semanal_test.dart",
    "flutter_app/test/chat_principal_test.dart",
    "flutter_app/test/modos_chat_p9_test.dart",
    "flutter_app/test/personal_treino_test.dart",
    "flutter_app/test/fluxo_modos_treino_p11_test.dart",
    "docs/VALIDACAO-P11-APARELHO.md",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

# --- mesmas frases exercitadas nos testes puros JS e Dart ---
modos_js = ler("tests/test_modos_chat.js")
modos_dart = ler("flutter_app/tool/modos_chat_test.dart")
frases_modos_js = frases_de_teste(modos_js, "FRASES_MODOS_P11")
frases_modos_dart = frases_de_teste(modos_dart, "FRASES_MODOS_P11")
assert len(frases_modos_js) >= 15, "poucas frases de modo na P11"
assert frases_modos_js == frases_modos_dart, \
    f"frases de modo diferentes entre JS e Dart: {frases_modos_js ^ frases_modos_dart}"

treino_js = ler("tests/test_treino_semanal.js")
treino_dart = ler("flutter_app/tool/treino_semanal_test.dart")
frases_treino_js = frases_de_teste(treino_js, "FRASES_TREINO_P11")
frases_treino_dart = frases_de_teste(treino_dart, "FRASES_TREINO_P11")
assert len(frases_treino_js) >= 12, "poucas frases de treino na P11"
assert frases_treino_js == frases_treino_dart, \
    f"frases de treino diferentes entre JS e Dart: {frases_treino_js ^ frases_treino_dart}"

# --- paridade dos modos: textos, posturas e respostas locais ---
modos_core_js = ler("modos_chat.js")
modos_core_dart = ler("flutter_app/lib/core/modos_chat.dart")
for texto in (
    "Normal", "Estudo", "Personal", "ENEM", "Investimento",
    "Conversa geral do JARVIS.", "O JARVIS ensina e aprofunda o assunto.",
    "O JARVIS conversa sobre academia e monta treinos.",
    "O JARVIS foca no ENEM e na redação.",
    "O JARVIS explica investimentos e riscos, sem prometer rendimento.",
    "Modo Estudo ativo.", "Modo ENEM ativo.", "Modo Investimento ativo.",
    "Modo Personal ativo.",
    "MODO ESTUDO ATIVO", "MODO ENEM ATIVO", "MODO INVESTIMENTO ATIVO",
    "MODO PERSONAL ATIVO", "Nunca prometa rendimento", "garantia de retorno",
    "Não faça diagnóstico médico", "professor", "educador financeiro", "treinador",
):
    assert texto in modos_core_js, f"modos_chat.js sem o texto: {texto}"
    assert texto in modos_core_dart, f"modos_chat.dart sem o texto: {texto}"
for sugestao in (
    "Bom dia", "Me explique fotossíntese", "Meu foco é perder peso",
    "Quero treinos dedicados para calistenia", "Monta meu treino",
    "Como cai porcentagem no ENEM?", "Explique renda fixa e renda variável",
):
    assert sugestao in modos_core_js and sugestao in modos_core_dart, \
        f"sugestão de modo diferente entre JS e Dart: {sugestao}"

# --- paridade do treino semanal: dias, objetivos e textos ---
treino_core_js = ler("treino_semanal.js")
treino_core_dart = ler("flutter_app/lib/core/treino_semanal.dart")
for dia, rotulo in (
    ("segunda", "Segunda"), ("terca", "Terça"), ("quarta", "Quarta"),
    ("quinta", "Quinta"), ("sexta", "Sexta"), ("sabado", "Sábado"),
    ("domingo", "Domingo"),
):
    assert f"id: '{dia}', rotulo: '{rotulo}'" in treino_core_js or f"'{dia}', '{rotulo}'" in treino_core_js or f"id: '{dia}'" in treino_core_js
    assert dia in treino_core_js and rotulo in treino_core_js, f"JS sem o dia {dia}/{rotulo}"
    assert dia in treino_core_dart and rotulo in treino_core_dart, f"Dart sem o dia {dia}/{rotulo}"
for objetivo in ("perder peso", "calistenia", "ganhar massa", "saúde e resistência"):
    assert objetivo in treino_core_js and objetivo in treino_core_dart, \
        f"objetivo diferente entre JS e Dart: {objetivo}"
for texto in (
    "Treino semanal montado", "Análise local do treino", "não substitui",
    "Treino personalizado", "Treino inspirado de", "Monte um treino semanal primeiro",
    "Removi ", "Sugeri trocar o exercício por", "Horário de ",
    "Intervalo entre exercícios mudado para", "Abrindo a aba de treinos do modo Personal",
    "Não encontrei esse exercício", "Não há exercício", "Nenhum dia de treino definido",
):
    assert texto in treino_core_js, f"treino_semanal.js sem o texto: {texto}"
    assert texto in treino_core_dart, f"treino_semanal.dart sem o texto: {texto}"
assert "ACAD.exerciciosDoFoco" in treino_core_js and "ACAD.exercicio" in treino_core_js, \
    "treino semanal JS não reaproveita o acervo da Academia"
assert "exerciciosDoFocoAcademia" in treino_core_dart and "exercicioAcademiaPorId" in treino_core_dart, \
    "treino semanal Dart não reaproveita o acervo da Academia"

# --- mesmas chaves de armazenamento no PC e no celular ---
app = ler("app.js")
store_modo = ler("flutter_app/lib/services/modo_chat_store.dart")
store_treino = ler("flutter_app/lib/services/treino_semanal_store.dart")
for chave in ("jarvis_modo_chat", "jarvis_modo_auto_troca"):
    assert chave in app, f"app.js sem a chave {chave}"
    assert chave in store_modo, f"modo_chat_store.dart sem a chave {chave}"
assert "jarvis_treino_semanal" in app, "app.js sem a chave jarvis_treino_semanal"
assert "jarvis_treino_semanal" in store_treino, "treino_semanal_store.dart sem a chave jarvis_treino_semanal"

# --- testes de fluxo cobrem o combinado ---
fluxo = ler("flutter_app/test/fluxo_modos_treino_p11_test.dart")
for termo in (
    "aba-treinos", "modo-chat-personal", "TreinoSemanalPage", "VoiceConversationPage",
    "modo Personal", "monta meu treino", "monta um treino para calistenia",
    "analisa meu treino", "monta um treino inspirado no meu treino",
    "embutida: true", "mensagemTrocaModoChat", "Volta", "Normal",
):
    assert termo in fluxo, f"teste de fluxo sem {termo}"
# O fluxo da conversa não abre outra tela e cobre digitação na tela principal.
assert "observador.rotas.length" in fluxo and "AppBar" in fluxo

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
for termo in (
    "node tests/test_modos_chat.js", "node tests/test_treino_semanal.js",
    "python3 tests/test_chat_area_p8.py", "python3 tests/test_modos_postura_p9.py",
    "python3 tests/test_treino_semanal_p10.py", "python3 tests/test_p11_paridade_registros.py",
):
    assert termo in scripts.get("test:all", ""), f"fora do test:all: {termo}"
assert "python3 tests/test_p11_paridade_registros.py" in scripts.get("test:syntax", ""), \
    "contrato da P11 fora do test:syntax"
arquivos = pacote.get("build", {}).get("files", [])
for arquivo in ("modos_chat.js", "treino_semanal.js", "academia.js"):
    assert arquivo in arquivos, f"{arquivo} fora de build.files"
dart_core = ler("tests/test_dart_core.py")
for caso in ("tool/modos_chat_test.dart", "tool/treino_semanal_test.dart"):
    assert caso in dart_core, f"{caso} fora do test_dart_core.py"
# Os testes de widget são descobertos por `flutter test`; a pasta precisa existir.
assert (APP / "test" / "fluxo_modos_treino_p11_test.dart").is_file()

# --- lista de validação no aparelho ---
checklist = ler("docs/VALIDACAO-P11-APARELHO.md")
for termo in (
    "Antes de começar", "Celular", "Computador",
    "fala ao vivo", "Teclado", "Rolagem", "troca", "Normal", "Personal",
    "monta um treino para calistenia", "analisa meu treino", "treino inspirado",
    "modo Academia", "Como registrar problemas",
):
    assert termo in checklist, f"lista de validação sem {termo}"
assert checklist.count("- [ ]") >= 25, "lista de validação com poucos itens conferíveis"

# --- roteiro registra a P11 ---
roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "### 11.14 P11 — CONCLUÍDA" in roteiro, \
    "roteiro sem o registro da P11 concluída"
assert "VALIDACAO-P11-APARELHO.md" in roteiro, "roteiro sem a lista de validação da P11"

print("ok P11: frases iguais JS/Dart, paridade dos modos e do treino, fluxos, registros e lista de validação")
