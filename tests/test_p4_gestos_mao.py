"""P4 — Módulo puro de gestos de mão no PC e no celular (sem detector real).

Confere:
- `gestos_mao.js` (PC/web) e `flutter_app/lib/core/gestos_mao.dart` com os
  mesmos 4 gestos (pinça, mão direita, mão esquerda, dois toques), as mesmas 4
  ações (zoom, avançar, voltar, clique), o mapeamento gesto → ação, o timeout
  de 5 minutos, o feedback visual em texto e os limites honestos (MediaPipe
  Hands não instalado, sem acessar a câmera, nenhuma imagem gravada);
- os testes puros `tests/test_gestos_mao.js` e
  `flutter_app/tool/gestos_mao_test.dart` rodam as mesmas 79 verificações e as
  mesmas frases de voz (`FRASES_VOZ_GESTOS_MAO`);
- PC/web: `index.html` carrega `gestos_mao.js`; `app.js` ativa, desativa e
  consulta o modo por voz; `hermes.js` tem a habilidade própria `gestos_mao`;
- celular: `core/mapa_voz.dart` registra as frases e o mapa cita os gestos de
  mão; `voice_conversation_page.dart` reconhece e executa pelo núcleo puro,
  antes de abrir tela (não confunde com “Gestos e modo noturno”);
- registros: `index.html`, `package.json` (`build.files`, `test:all`,
  `test:syntax`), `tests/test_dart_core.py`, `tests/test_intencao.js`;
- lista de validação no aparelho e roteiro (11.20) com a P4 concluída.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


def lista_de_teste(texto: str, nome: str) -> list[str]:
    m = re.search(r"const\s+(?:List<String>\s+)?" + re.escape(nome) +
                  r"\s*=\s*(?:<String>)?\[(.*?)\];", texto, re.S)
    assert m, f"lista {nome} não encontrada"
    return [x for x in re.findall(r"'([^']*)'", m.group(1)) if x != ""]


# --- arquivos ---
for rel in (
    "tests/test_p4_gestos_mao.py",
    "gestos_mao.js",
    "tests/test_gestos_mao.js",
    "flutter_app/lib/core/gestos_mao.dart",
    "flutter_app/tool/gestos_mao_test.dart",
    "app.js",
    "hermes.js",
    "index.html",
    "package.json",
    "tests/test_dart_core.py",
    "tests/test_intencao.js",
    "flutter_app/lib/core/mapa_voz.dart",
    "flutter_app/lib/services/voice_conversation_page.dart",
    "flutter_app/tool/mapa_voz_test.dart",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

js = ler("gestos_mao.js")
dart = ler("flutter_app/lib/core/gestos_mao.dart")

# --- os 4 gestos e as 4 ações, com os mesmos textos nos dois lados ---
for termo in (
    "'pinca'", "'Pinça'",
    "Junta o polegar e o indicador para aproximar ou afastar o conteúdo.",
    "'direita'", "'Mão direita'",
    "Mão direita aberta e virada para o lado: avança para o próximo item ou tela.",
    "'esquerda'", "'Mão esquerda'",
    "Mão esquerda aberta e virada para o lado: volta para o item ou tela anterior.",
    "'dois_toques'", "'Dois toques'",
    "Dois toques rápidos com o indicador no ar: confirma o clique no alvo em foco.",
):
    assert termo in js, f"gestos_mao.js sem {termo}"
    assert termo in dart, f"gestos_mao.dart sem {termo}"

for termo in (
    "'zoom'", "'Zoom'", "Aproxima ou afasta o conteúdo.",
    "'avancar'", "'Avançar'", "Avança para o próximo item ou tela.",
    "'voltar'", "'Voltar'", "Volta para o item ou tela anterior.",
    "'clique'", "'Clique'", "Confirma o alvo em foco.",
):
    assert termo in js, f"gestos_mao.js sem a ação {termo}"
    assert termo in dart, f"gestos_mao.dart sem a ação {termo}"

for termo in (
    "id: 'pinca'", "id: 'direita'", "id: 'esquerda'", "id: 'dois_toques'",
    "id: 'zoom'", "id: 'avancar'", "id: 'voltar'", "id: 'clique'",
    "acao: 'zoom'", "acao: 'avancar'", "acao: 'voltar'", "acao: 'clique'",
):
    assert termo in js, f"gestos_mao.js sem {termo}"

# --- timeout, textos e limites honestos (paridade exata) ---
textos = (
    "Detecção de mãos requer modelo que não está instalado.",
    "Modo gestos de mão desativado.",
    "Modo gestos de mão desligado sozinho depois de 5 minutos.",
    "Gesto não reconhecido.",
    "Modo gestos de mão desligado.",
    "Não entendi o pedido de gestos de mão.",
)
for texto in textos:
    assert texto in js, f"gestos_mao.js sem o texto: {texto}"
    assert texto in dart, f"gestos_mao.dart sem o texto: {texto}"
for trecho in (
    "Modo gestos de mão ativado. ",
    "Gestos: pinça para zoom, mão direita para avançar, mão esquerda para voltar e dois toques para clique. ",
    "O modo desliga sozinho em 5 minutos.",
):
    assert trecho in js, f"gestos_mao.js sem o trecho: {trecho}"
    assert trecho in dart, f"gestos_mao.dart sem o trecho: {trecho}"

for termo in (
    "A detecção real de mãos (MediaPipe Hands) não está disponível: o modo gestos de mão só define e mapeia os gestos, sem acessar a câmera.",
    "O modo gestos de mão desliga sozinho depois de 5 minutos.",
    "Nenhuma imagem é gravada nem enviada.",
    "Não confundir com “Gestos e modo noturno”: virar o celular para calar a voz é outro recurso.",
):
    assert termo in js, f"gestos_mao.js sem o limite: {termo}"
    assert termo in dart, f"gestos_mao.dart sem o limite: {termo}"

assert "TEMPO_LIMITE_MS = 5 * 60 * 1000" in js, "timeout JS diferente de 5 minutos"
assert "const int tempoLimiteGestosMaoMs = 300000;" in dart, "timeout Dart diferente de 5 minutos"

# --- funções e regras nos dois lados ---
for termo in (
    "function estadoInicialGestosMao()",
    "function tempoRestanteGestosMao(",
    "function ativarModoGestosMao(",
    "function desativarModoGestosMao(",
    "function expirarGestosMao(",
    "function mapearGestoGestosMao(",
    "function reconhecerGestoGestosMao(",
    "function feedbackGestosMao(",
    "function pedidoVozGestosMao(",
    "function textoEstadoGestosMao(",
    "function executarPedidoVozGestosMao(",
    "gesto → ação",
):
    assert termo in js, f"gestos_mao.js sem {termo}"

for termo in (
    "EstadoGestosMao estadoInicialGestosMao()",
    "int tempoRestanteGestosMao(",
    "EstadoGestosMao ativarModoGestosMao(",
    "EstadoGestosMao desativarModoGestosMao(",
    "EstadoGestosMao expirarGestosMao(",
    "GestoMapeado? mapearGestoGestosMao(",
    "ResultadoGestoMao reconhecerGestoGestosMao(",
    "String feedbackGestosMao(",
    "String? pedidoVozGestosMao(",
    "String textoEstadoGestosMao(",
    "RespostaGestosMao executarPedidoVozGestosMao(",
    "gesto →",
):
    assert termo in dart, f"gestos_mao.dart sem {termo}"

# Sem detector real nem câmera: o módulo puro não pode pedir mídia.
for proibido in ("getUserMedia", "mediaDevices", "MediaStream", "camera"):
    assert proibido not in js.replace("sem acessar a câmera", "").replace("câmera", ""), \
        f"gestos_mao.js tenta usar câmera: {proibido}"

# --- testes puros: mesmas 79 verificações e mesmas frases nos dois lados ---
teste_js = ler("tests/test_gestos_mao.js")
teste_dart = ler("flutter_app/tool/gestos_mao_test.dart")
frases_js = lista_de_teste(teste_js, "FRASES_VOZ_GESTOS_MAO")
frases_dart = lista_de_teste(teste_dart, "FRASES_VOZ_GESTOS_MAO")
assert len(frases_js) >= 8, "poucas frases de voz dos gestos de mão"
assert frases_js == frases_dart, \
    f"frases de gestos de mão diferentes entre JS e Dart: {set(frases_js) ^ set(frases_dart)}"
resultados_js = lista_de_teste(teste_js, "RESULTADOS_VOZ_GESTOS_MAO")
resultados_dart = lista_de_teste(teste_dart, "RESULTADOS_VOZ_GESTOS_MAO")
assert resultados_js == resultados_dart and len(resultados_js) == len(frases_js), \
    "resultados de voz diferentes entre JS e Dart"
for frase in (
    "Jarvis, modo gestos de mão",
    "Jarvis, ativar gestos de mão",
    "Jarvis, desativar gestos de mão",
    "Jarvis, estado dos gestos de mão",
):
    assert frase in frases_js, f"frase fora do teste puro: {frase}"

for termo in (
    "modo começa desligado",
    "ativar liga o modo e marca o início",
    "tempo restante depois de 1 minuto",
    "expirar no limite desliga",
    "pinça reconhecida",
    "feedback visual da pinça",
    "mão direita avança",
    "mão esquerda volta",
    "dois toques clicam",
    "gesto desconhecido é recusado",
    "gesto não renova o timeout",
    "gesto depois do timeout é recusado",
    "não é comando de gestos de mão",
    "pedido estado informa minutos restantes e limite",
    "pedido inválido é recusado sem mudar o estado",
):
    assert termo in teste_js, f"teste puro JS sem: {termo}"
    assert termo in teste_dart, f"teste puro Dart sem: {termo}"
assert "test_gestos_mao:" in teste_js and "test_gestos_mao:" in teste_dart, \
    "os testes puros não imprimem o total"
assert "79 de 79" not in teste_js, "total não deve ficar fixo no teste JS"
assert "${total - falhas} de $total" in teste_dart, "teste Dart não imprime o total"

# --- PC/web: app.js, hermes.js e index.html ---
app = ler("app.js")
for termo in (
    "const GESTOS_MAO = (typeof window !== 'undefined' && window.GestosMaoJarvis) ? window.GestosMaoJarvis : null;",
    "let modoGestosMao = GESTOS_MAO ? GESTOS_MAO.estadoInicialGestosMao() : null;",
    "function executarPedidoGestosMao(pedido) {",
    "const pedidoGestosMao = GESTOS_MAO.pedidoVozGestosMao(n);",
    "const rGestos = executarPedidoGestosMao(pedidoGestosMao);",
    "await falar(rGestos.fala);",
    "registrar('gestos', rGestos.registro);",
    "gestosMao: GESTOS_MAO ? {",
    "pedido: (texto) => GESTOS_MAO.pedidoVozGestosMao(texto),",
    "executar: async (pedido) => {",
):
    assert termo in app, f"app.js sem {termo}"

hermes = ler("hermes.js")
for termo in (
    "id: 'gestos_mao'",
    "nome: 'Modo gestos de mão'",
    "quando: (n) => !!Hermes.cap.gestosMao && Hermes.cap.gestosMao.pedido(n) != null,",
    "const pedido = cap.gestosMao.pedido(texto);",
    "const r = await cap.gestosMao.executar(pedido);",
):
    assert termo in hermes, f"hermes.js sem {termo}"

html = ler("index.html")
assert '<script src="gestos_mao.js"></script>' in html, "index.html não carrega gestos_mao.js"
assert html.index('gestos_mao.js') < html.index('<script src="app.js"></script>'), \
    "gestos_mao.js precisa ser carregado antes de app.js"

# --- celular: mapa da voz e conversa por voz ---
mapa = ler("flutter_app/lib/core/mapa_voz.dart")
for termo in (
    "const frasesGestosMao = <String>[",
    "'Jarvis, modo gestos de mão',",
    "'Jarvis, desativar gestos de mão',",
    "'modo gestos de mão e desativar gestos de mão',",
):
    assert termo in mapa, f"mapa_voz.dart sem {termo}"

voz = ler("flutter_app/lib/services/voice_conversation_page.dart")
for termo in (
    "import '../core/gestos_mao.dart';",
    "EstadoGestosMao _modoGestosMao = estadoInicialGestosMao();",
    "final pedidoGestosMao = pedidoVozGestosMao(texto);",
    "final resposta = executarPedidoVozGestosMao(_modoGestosMao,",
    "pedidoGestosMao, _agora().millisecondsSinceEpoch);",
    "_modoGestosMao = resposta.estado;",
    "acao: 'gestos de mão',",
):
    assert termo in voz, f"voice_conversation_page.dart sem {termo}"
assert voz.index("final pedidoGestosMao = pedidoVozGestosMao(texto);") < \
    voz.index("if (pedeChatVisual(texto)) {"), \
    "gestos de mão precisam vir antes do chat visual"
assert voz.index("final pedidoGestosMao = pedidoVozGestosMao(texto);") < \
    voz.index("final abrir = pedidoAbrir(texto);"), \
    "gestos de mão precisam vir antes de abrir tela (não confundir com gestos antigos)"

mapa_teste = ler("flutter_app/tool/mapa_voz_test.dart")
for termo in (
    "import 'package:jarvis_nova/core/gestos_mao.dart';",
    "frasesGestosMao.length == 8",
    "pedidoVozGestosMao('Jarvis, modo gestos de mão') == 'ativar'",
    "pedidoVozGestosMao('Jarvis, desativar gestos de mão') == 'desativar'",
    "o mapa da voz não cita os gestos de mão",
):
    assert termo in mapa_teste, f"mapa_voz_test.dart sem {termo}"

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
for nome in ("test:all", "test:syntax"):
    assert "node --check gestos_mao.js" in scripts.get(nome, ""), \
        f"node --check gestos_mao.js fora do {nome}"
    assert "node tests/test_gestos_mao.js" in scripts.get(nome, ""), \
        f"teste JS dos gestos de mão fora do {nome}"
    assert "python3 tests/test_p4_gestos_mao.py" in scripts.get(nome, ""), \
        f"contrato da P4 fora do {nome}"
assert "gestos_mao.js" in pacote.get("build", {}).get("files", []), \
    "gestos_mao.js fora do pacote do PC (build.files)"
assert "tool/gestos_mao_test.dart" in ler("tests/test_dart_core.py"), \
    "teste puro Dart dos gestos de mão fora do test_dart_core.py"
intencao = ler("tests/test_intencao.js")
for termo in (
    "const GM = require('../gestos_mao.js');",
    "GM.pedidoVozGestosMao('Jarvis, modo gestos de mão') === 'ativar'",
    "GM.pedidoVozGestosMao('Jarvis, desativar gestos de mão') === 'desativar'",
    "hermes.indexOf(\"id: 'gestos_mao'\") >= 0",
    "html.indexOf('gestos_mao.js') >= 0",
):
    assert termo in intencao, f"test_intencao.js sem {termo}"

# --- lista de validação no aparelho e roteiro ---
checklist = ler("docs/VALIDACAO-P11-APARELHO.md")
for termo in (
    "Gestos de mão — lógica no PC e no celular (P4, local)",
    "Jarvis, modo gestos de mão",
    "Detecção de mãos requer modelo que não está instalado.",
    "pinça para zoom",
    "mão direita para avançar",
    "mão esquerda para voltar",
    "dois toques para clique",
    "5 minutos",
    "estado dos gestos de mão",
    "desativar gestos de mão",
    "MediaPipe Hands",
    "nada abre a câmera",
    "Gestos e modo noturno",
):
    assert termo in checklist, f"lista de validação sem o item da P4: {termo}"

roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "### 11.20 P4 — CONCLUÍDA" in roteiro, "roteiro sem o registro da P4 concluída"
for termo in ("gestos_mao.js", "gestos_mao.dart", "MediaPipe Hands", "5 minutos", "P4"):
    assert termo in roteiro, f"roteiro sem a descrição da P4: {termo}"

print("ok P4: gestos de mão — 4 gestos, 4 ações, modo com timeout, voz nas duas plataformas e paridade JS/Dart")
