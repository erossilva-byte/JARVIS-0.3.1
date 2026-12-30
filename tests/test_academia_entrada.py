"""Contrato do modo Academia (fase P3) dentro de Estudo/Cultura, no PC e no celular.

Confere o caminho estático: núcleo puro igual nos dois lados, painel de estudo
com a seção visível de Academia, imagem pelo palco/Wikimedia Commons, voz para
abrir, treinar por foco, pedir o próximo exercício e o atual, persistência no
aparelho, entrada no mapa de áreas e na gaveta (pelo Modo de estudo) e todos os
testes novos registrados na esteira (`test:all` e `test_dart_core`).

Contrato estático: não abre tela, não acessa rede e não roda no aparelho.
"""
from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
html = (RAIZ / "index.html").read_text(encoding="utf-8")
app = (RAIZ / "app.js").read_text(encoding="utf-8")
ui = (RAIZ / "interface.js").read_text(encoding="utf-8")
css = (RAIZ / "style.css").read_text(encoding="utf-8")
academia_js = (RAIZ / "academia.js").read_text(encoding="utf-8")
compostos = (RAIZ / "comandos_compostos.js").read_text(encoding="utf-8")
hermes = (RAIZ / "hermes.js").read_text(encoding="utf-8")
pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
teste_all = pacote["scripts"]["test:all"]
dart_core = (RAIZ / "tests" / "test_dart_core.py").read_text(encoding="utf-8")

core_dart = (LIB / "core" / "academia.dart").read_text(encoding="utf-8")
estudo_page = (LIB / "services" / "estudo_page.dart").read_text(encoding="utf-8")
estudo_store = (LIB / "services" / "academia_store.dart").read_text(encoding="utf-8")
abrir_tela = (LIB / "services" / "abrir_tela.dart").read_text(encoding="utf-8")
pedido_abrir = (LIB / "core" / "pedido_abrir.dart").read_text(encoding="utf-8")
voz_flutter = (LIB / "services" / "voice_conversation_page.dart").read_text(encoding="utf-8")

# 1. Núcleo puro no PC/web (academia.js): dados, foco, treino, imagem e voz.
for termo in (
    "window", "AcademiaJarvis", "FOCOS", "EXERCICIOS", "focoDoTexto",
    "exerciciosDoFoco", "treinosDeCultura", "CulturaJarvis", "criarSessao",
    "exercicioAtual", "proximoExercicio", "descreverExercicio", "fraseSessao",
    "consultaImagem", "intencaoAcademia", "sessaoParaMapa", "sessaoDeMapa",
    "'corpo todo'", "'peito'", "'costas'", "'pernas'", "'ombros e bracos'",
    "'abdomen'", "'mobilidade'", "próximo exercício", "treino de", "modo academia",
):
    assert termo in academia_js, f"academia.js sem {termo}"
for foco in ("corpo todo", "peito", "costas", "pernas", "ombros e bracos", "abdomen", "mobilidade"):
    assert f"id: '{foco}'" in academia_js, f"foco ausente em academia.js: {foco}"

# 2. Núcleo puro no celular (Dart) com os mesmos dados e funções.
for termo in (
    "focosAcademia", "exerciciosAcademia", "FocoAcademia", "ExercicioAcademia",
    "focoAcademiaDoTexto", "exerciciosDoFocoAcademia", "treinosDeCulturaAcademia",
    "criarSessaoAcademia", "exercicioAtualAcademia", "proximoExercicioAcademia",
    "descreverExercicioAcademia", "fraseSessaoAcademia", "consultaImagemAcademia",
    "intencaoAcademia", "SessaoAcademia", "paraMapa", "deMapa", "cultura.dart",
):
    assert termo in core_dart, f"core/academia.dart sem {termo}"
for foco in ("corpo todo", "peito", "costas", "pernas", "ombros e bracos", "abdomen", "mobilidade"):
    assert f"'{foco}'" in core_dart, f"foco ausente em academia.dart: {foco}"
# Mesmos ids de exercício e mesmos termos de imagem nos dois núcleos.
import re
ids_js = set(re.findall(r"id: '([^']+)', nome: '[^']+', series:", academia_js))
ids_dart = set(re.findall(r"id: '([^']+)', nome: '[^']+', series:", core_dart))
assert ids_js and ids_js == ids_dart, f"ids diferentes entre JS e Dart: {ids_js ^ ids_dart}"
assert len(ids_js) >= 18, f"poucos exercícios: {len(ids_js)}"

# 3. PC/web: registro do script, seção visível dentro do painel de estudo, botões e fluxo.
assert html.index('<script src="academia.js"></script>') < html.index('<script src="app.js"></script>'), \
    "academia.js precisa carregar antes de app.js"
assert html.index('<script src="cultura.js"></script>') < html.index('<script src="academia.js"></script>'), \
    "academia.js depende de cultura.js"
inicio_painel = html.index('id="painel-estudo"')
fim_painel = html.index('</aside>', inicio_painel)
painel = html[inicio_painel:fim_painel]
for termo in (
    'id="academia-secao"', 'id="academia-abrir"', 'id="academia-foco"',
    'id="academia-treino"', 'id="academia-montar"', 'id="academia-proximo"',
    'id="academia-imagem"', 'id="academia-status"', 'id="academia-saida"',
    'id="academia-imagem-caixa"', 'Modo Academia',
):
    assert termo in painel, f"painel de estudo sem {termo}"
for termo in (
    "window.AcademiaJarvis", "academiaIniciarUI()", "function abrirAcademia",
    "function academiaMontar", "function academiaProximo", "function academiaMostrarImagem",
    "function executarAcademiaVoz", "academia_sessao", "sessaoParaMapa", "sessaoDeMapa",
    "commons.wikimedia.org", "fetch(", "academia-foco", "academia-treino",
    "case 'academia': abrirAcademia(); break;",
):
    assert termo in app, f"app.js sem {termo}"
assert "abrirEstudo" in app and "academiaIniciarUI();" in app.split("function abrirEstudo()", 1)[1].split("function ", 1)[0], \
    "abrirEstudo não inicializa a Academia"
assert "intencaoAcademia" in app, "voz da Academia não ligada em comandoRapido"
assert "abrirAcademia: () => abrirAcademia()" in app and "academia: window.AcademiaJarvis" in app, \
    "Hermes sem capacidade da Academia"
assert "{ rot: 'Modo academia', acao: 'academia'" in ui, "mapa de áreas sem Modo academia"
assert ".academia" in css or "academia" in css, "style.css sem estilo da Academia"

# 4. Voz no PC/web: comando composto e habilidade do Hermes.
assert "'abrir-academia'" in compostos and "'modo academia'" in compostos, \
    "comandos_compostos.js sem abrir-academia"
assert "id: 'academia'" in hermes and "Hermes.cap.academia" in hermes, \
    "hermes.js sem habilidade do modo academia"
# A frase canônica do comando composto precisa ser reconhecida pelo comandoRapido.
assert "academia" in academia_js and "intencaoAcademia" in app

# 5. Celular: tela de estudo com a Academia visível, imagem pelo palco, persistência e voz.
for termo in (
    "core/academia.dart", "academia_store.dart", "palco.dart", "palco_service.dart",
    "'academia'", "'progresso', 'academia'", "MODO ACADEMIA", "Modo Academia",
    "ValueKey('academia-foco')", "ValueKey('academia-treino')", "ValueKey('academia-montar')",
    "ValueKey('academia-proximo')", "ValueKey('academia-imagem')", "ValueKey('academia-status')",
    "ValueKey('academia-exercicio')", "ValueKey('academia-imagem-preview')",
    "criarSessaoAcademia", "proximoExercicioAcademia", "consultaImagemAcademia",
    "AcademiaStore.carregar", "AcademiaStore.salvar", "PalcoService().buscar",
    "TipoPalco.imagem", "Image.network", "errorBuilder",
    "iniciarEmAcademia", "focoInicial", "buscarImagem",
):
    assert termo in estudo_page, f"estudo_page.dart sem {termo}"
assert "chaveSessao = 'jarvis_academia_sessao'" in estudo_store, "chave de persistência ausente"
assert "SharedPreferences" in estudo_store and "jsonEncode" in estudo_store and "jsonDecode" in estudo_store
assert "case TelaJarvis.academia:" in abrir_tela and \
    "return const EstudoPage(iniciarEmAcademia: true);" in abrir_tela, \
    "abrir_tela.dart sem a tela da Academia"
assert "academia('academia', 'o modo academia')" in pedido_abrir, "TelaJarvis.academia ausente"
assert "'modo academia': TelaJarvis.academia" in pedido_abrir, "alias 'modo academia' ausente"
assert "'academia': TelaJarvis.academia" in pedido_abrir, "alias 'academia' ausente"
for termo in (
    "core/academia.dart", "academia_store.dart", "intencaoAcademia(texto)",
    "_executarAcademiaVoz", "criarSessaoAcademia", "proximoExercicioAcademia",
    "AcademiaStore.salvar", "AcademiaStore.carregar",     "EstudoPage(", "iniciarEmAcademia: true", "focoInicial: pedido.foco",
):
    assert termo in voz_flutter, f"voice_conversation_page.dart sem {termo}"

# 6. Testes novos registrados na esteira.
for caminho in ("tests/test_academia.js", "tests/test_academia_entrada.py",
                "flutter_app/tool/academia_test.dart", "flutter_app/test/academia_page_test.dart",
                "flutter_app/test/conversa_academia_test.dart",
                "flutter_app/lib/services/academia_store.dart"):
    assert (RAIZ / caminho).is_file(), f"arquivo ausente: {caminho}"
# Fluxo de voz do celular: “treino de peito” e “próximo exercício” pela conversa.
conversa_academia = (APP / "test" / "conversa_academia_test.dart").read_text(encoding="utf-8")
for termo in ("VoiceConversationPage", "EstudoPage", "AcademiaStore.carregar",
              "treino de peito", "próximo exercício", "Flexão de braço",
              "Flexão inclinada", "academia-proximo", "indice, 1"):
    assert termo in conversa_academia, f"conversa_academia_test.dart sem {termo}"
for termo in ("node --check academia.js", "node tests/test_academia.js",
              "python3 tests/test_academia_entrada.py"):
    assert termo in teste_all, f"fora do test:all: {termo}"
assert "tool/academia_test.dart" in dart_core, "teste Dart puro fora de test_dart_core.py"

# 7. Documentação: o roteiro registra o que a fase P3 entregou.
roteiro = (RAIZ / "docs" / "ROTEIRO-PROPOSTAS-USUARIO.md").read_text(encoding="utf-8")
assert "academia.js" in roteiro and "modo academia" in roteiro.lower(), \
    "roteiro sem registro da Academia"

print("ok academia: contrato PC/celular, voz, imagem e persistência")
