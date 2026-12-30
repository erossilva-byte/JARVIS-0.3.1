"""P2 — Chat visual por voz (PC e celular, sem tela nem módulo novos).

Confere:
- PC/web: `hermes.js` reconhece "o que você vê" e variações (RX_VISAO +
  `Hermes.visao.pedido`); `app.js` espera o primeiro quadro da câmera, analisa,
  desenha os balões e devolve a fala do resumo (fluxo real de `analisarVisao`);
- celular: `mapa_voz.dart` (`frasesChatVisual` e `pedeChatVisual`) e
  `voice_conversation_page.dart` abrem a visão pelo chat visual; `abrir_tela.dart`
  abre `VisaoPage(analisarAoAbrir: true)`; `visao_page.dart` abre a câmera, tira
  a foto, analisa, mostra os balões e fala o resumo (`resumoFaladoVisao`), sem
  olhar sem consentimento e sem provedor;
- as mesmas frases são exercitadas nos testes puros JS e Dart
  (`FRASES_CHAT_VISUAL` em `tests/test_visao_nova.js` e
  `flutter_app/tool/mapa_voz_test.dart`);
- o teste de widget `flutter_app/test/chat_visual_test.dart` cobre o fluxo real
  com câmera e analisador falsos;
- P2.3: não há módulo nem tela `chat_visual` novos (a visão existente é usada);
- o contrato entra em `test:all` e `test:syntax`, a lista de validação no
  aparelho cobre o chat visual e o roteiro registra a P2 concluída.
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
    "tests/test_p2_chat_visual.py",
    "tests/test_visao_nova.js",
    "flutter_app/tool/mapa_voz_test.dart",
    "flutter_app/test/chat_visual_test.dart",
    "hermes.js",
    "app.js",
    "flutter_app/lib/core/mapa_voz.dart",
    "flutter_app/lib/core/visao_estruturada.dart",
    "flutter_app/lib/services/visao_page.dart",
    "flutter_app/lib/services/abrir_tela.dart",
    "flutter_app/lib/services/voice_conversation_page.dart",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

# --- P2.3: decisão registrada — sem chat_visual novo ---
for rel in (
    "chat_visual.js",
    "flutter_app/lib/core/chat_visual.dart",
    "flutter_app/lib/services/chat_visual_page.dart",
):
    assert not (RAIZ / rel).exists(), f"módulo/tela chat_visual novo não foi pedido: {rel}"

# --- mesmas frases nos testes puros JS e Dart ---
frases_js = frases_de_teste(ler("tests/test_visao_nova.js"), "FRASES_CHAT_VISUAL")
frases_dart = frases_de_teste(ler("flutter_app/tool/mapa_voz_test.dart"), "FRASES_CHAT_VISUAL")
assert len(frases_js) >= 8, "poucas frases do chat visual na cobertura"
assert frases_js == frases_dart, f"frases do chat visual diferentes entre JS e Dart: {frases_js ^ frases_dart}"
for frase in (
    "o que você vê",
    "o que você está vendo",
    "o que você tá vendo",
    "me diz o que você vê",
    "fala o que você vê",
    "o que vc vê?",
    "abre a câmera e fala o que você vê",
):
    assert frase in frases_js, f"frase do chat visual fora do teste puro: {frase}"

# --- PC/web: Hermes reconhece e executa o fluxo real da visão ---
hermes = ler("hermes.js")
for termo in (
    "o que (?:voce |vc )?(?:esta |ta )?vendo",
    "o que (?:voce |vc )?(?:esta |ta )?ve\\b",
    "pedido: (texto) => RX_VISAO.test(norm(texto))",
    "id: 'visao'",
    "const r = await cap.analisarVisao({ texto });",
    "await cap.falar(fala);",
):
    assert termo in hermes, f"hermes.js sem {termo}"

app = ler("app.js")
for termo in (
    "async function esperarQuadroVisao(maxMs)",
    "await esperarQuadroVisao(2000);",
    "async function analisarVisao(opcoes)",
    "abrirVisao();",
    "const pronta = await ligarCamera();",
    "const r = await analisarQuadro(o.texto || '');",
    "desenharBaloes(r.objetos);",
    "return { fala: r.fala, objetos: r.objetos, textoLegivel: r.textoLegivel || [] };",
    "analisarVisao: (o) => analisarVisao(o),",
):
    assert termo in app, f"app.js sem {termo}"
assert app.index("await esperarQuadroVisao(2000);") < app.index("const r = await analisarQuadro(o.texto || '');"), \
    "app.js precisa esperar o quadro antes de analisar"

# --- celular: frases, roteamento e abertura ---
mapa = ler("flutter_app/lib/core/mapa_voz.dart")
for termo in (
    "const frasesChatVisual = <String>[",
    "bool pedeChatVisual(String texto)",
    "return _pedeOlhar.hasMatch(limpo);",
    "r'\\bo que (?:voce |vc )?(?:esta |ta )?(?:vendo|ve)\\b'",
):
    assert termo in mapa, f"mapa_voz.dart sem {termo}"

voz = ler("flutter_app/lib/services/voice_conversation_page.dart")
for termo in (
    "if (pedeChatVisual(texto)) {",
    "await AbrirTela.abrir(TelaJarvis.visao, assunto: 'olhar');",
    "acao: 'chat visual',",
):
    assert termo in voz, f"voice_conversation_page.dart sem {termo}"
assert voz.index("if (pedeChatVisual(texto)) {") < voz.index("final abrir = pedidoAbrir(texto);"), \
    "chat visual precisa vir antes do pedido genérico de abrir tela"

abrir = ler("flutter_app/lib/services/abrir_tela.dart")
for termo in (
    "VisaoPage(analisarAoAbrir: assunto == 'olhar')",
    "assunto == 'olhar' ? 'chat visual' : acao",
    "'Abrindo a visão e olhando o que está à frente.'",
):
    assert termo in abrir, f"abrir_tela.dart sem {termo}"

pagina = ler("flutter_app/lib/services/visao_page.dart")
for termo in (
    "typedef FalarVisao = Future<void> Function(String texto);",
    "this.analisarAoAbrir = false,",
    "this.falar,",
    "Future<void> _talvezOlharAgora() async {",
    "if (!widget.analisarAoAbrir || _chatVisualFeito) return;",
    "if (!consentimento) {",
    "if (provedor == null) {",
    "await _abrirCamera();",
    "await _tirarFoto();",
    "await falarResumo(resumoFaladoVisao(lida));",
    "unawaited(_talvezOlharAgora());",
):
    assert termo in pagina, f"visao_page.dart sem {termo}"

estruturada = ler("flutter_app/lib/core/visao_estruturada.dart")
for termo in (
    "String resumoFaladoVisao(AnaliseVisao analise",
    "Identifiquei $contagem",
    "Não identifiquei objetos reconhecíveis",
):
    assert termo in estruturada, f"visao_estruturada.dart sem {termo}"

# --- teste de widget ---
widget = ler("flutter_app/test/chat_visual_test.dart")
for termo in (
    "analisarAoAbrir: true",
    "balao-0",
    "Identifiquei",
    "autorize o envio de imagens",
    "Nenhum provedor com visão está configurado",
    "abre a câmera, analisa, mostra balões e fala",
    "resumoFaladoVisao",
):
    assert termo in widget, f"teste de widget do chat visual sem {termo}"

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
for nome in ("test:all", "test:syntax"):
    assert "python3 tests/test_p2_chat_visual.py" in scripts.get(nome, ""), \
        f"contrato da P2 fora do {nome}"
assert "tool/mapa_voz_test.dart" in ler("tests/test_dart_core.py"), \
    "teste puro Dart do mapa da voz fora do test_dart_core.py"

# --- lista de validação no aparelho cobre o chat visual ---
checklist = ler("docs/VALIDACAO-P11-APARELHO.md")
for termo in (
    "chat visual por voz",
    "Jarvis, o que você vê?",
    "o que você está vendo",
    "balões",
    "fala o resumo",
    "abre a câmera e fala o que você vê",
    "Sem autorização",
):
    assert termo in checklist, f"lista de validação sem o item da P2: {termo}"

# --- roteiro registra a P2 ---
roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "### 11.18 P2 — CONCLUÍDA" in roteiro, "roteiro sem o registro da P2 concluída"
assert "chat visual por voz" in roteiro and "sem arquivo novo" in roteiro, \
    "roteiro sem a descrição da P2"

print("ok P2: chat visual por voz — comando, câmera, análise, balões e fala nas duas plataformas")
