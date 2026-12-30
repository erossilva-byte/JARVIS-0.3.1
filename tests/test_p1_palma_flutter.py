"""P1 — Ligar a palma ao Flutter e validar (paridade PC/celular).

Confere:
- núcleo puro Dart (`core/palma_voz.dart`) com a mesma chave do PC
  (`palma_ativar`), a mesma regra de conflito (`palmaPermitida` = ligada, sem
  KWS nem Groq, sem mudo e sem microfone ocupado), conversão PCM16 e o
  `DetectorPalmaPcm` alimentado em blocos;
- serviço (`services/palma_service.dart`): microfone real PCM16 16 kHz mono,
  opção desligada por padrão e gravada em `palma_ativar`, solta o microfone ao
  detectar ou ao perder a condição;
- tela "Voz e palavra de ativação": opção "Acordar com uma palma" visível,
  com o mesmo texto do PC, e salva no aparelho;
- tela principal: arma só quando permitido, solta ao sair, bipe + vibração e
  abre a conversa ouvindo ao detectar a palma; KWS (listening) e conversa
  aberta bloqueiam a palma;
- testes puros (`tool/palma_voz_test.dart` ampliado) e de tela
  (`test/palma_flutter_test.dart`) registrados;
- contrato em `test:all` e `test:syntax`; lista de validação no aparelho com a
  palma; roteiro com a P1 concluída.
"""
from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def ler(rel: str) -> str:
    return (RAIZ / rel).read_text(encoding="utf-8")


# --- arquivos ---
for rel in (
    "tests/test_p1_palma_flutter.py",
    "flutter_app/lib/core/palma_voz.dart",
    "flutter_app/lib/services/palma_service.dart",
    "flutter_app/lib/services/kws_settings_page.dart",
    "flutter_app/lib/home_screen.dart",
    "flutter_app/lib/services/voice_conversation_page.dart",
    "flutter_app/lib/ui_common.dart",
    "flutter_app/lib/main.dart",
    "flutter_app/tool/palma_voz_test.dart",
    "flutter_app/test/palma_flutter_test.dart",
    "escuta_voz.js",
    "app.js",
    "index.html",
):
    assert (RAIZ / rel).is_file(), f"arquivo ausente: {rel}"

# --- paridade PC/celular: chave, texto e regra ---
app = ler("app.js")
html = ler("index.html")
dart_palma = ler("flutter_app/lib/core/palma_voz.dart")
servico = ler("flutter_app/lib/services/palma_service.dart")
tela_kws = ler("flutter_app/lib/services/kws_settings_page.dart")

assert "Acordar com uma palma" in html, "tela do PC sem a opção de palma"
assert "Acordar com uma palma" in tela_kws, "tela do celular sem a opção de palma"
descricao = (
    "Com o aplicativo aberto e em espera, o microfone fica aberto e procura o som de uma palma: "
    "silêncio antes, subida forte e queda rápida, sem confundir tom contínuo com palma. "
    "Desligado por padrão; consome bateria enquanto armado e não funciona junto com a palavra de "
    "ativação nem com a escuta pela Groq. Nenhum áudio é gravado nem enviado."
)
assert descricao in html, "descrição da palma mudou no PC"
assert descricao in tela_kws, "descrição da palma diferente no celular"

assert "store.get('palma_ativar', '0') === '1'" in app, "PC: palma precisa vir desligada por padrão"
assert "const String chavePalmaAtivar = 'palma_ativar';" in dart_palma, \
    "Dart: chave da palma diferente do PC"
assert "(prefs.getString(chavePalmaAtivar) ?? '0') == '1'" in servico, \
    "Dart: palma precisa vir desligada por padrão"
assert "prefs.setString(chavePalmaAtivar, valor ? '1' : '0')" in servico, \
    "Dart: opção da palma não é gravada"

for termo in (
    "if (wakeLigado() || escutaGroqLigada()) return;",
    "if (!palmaLigada() || ocupado || wakeLigado() || escutaGroqLigada()) { fecharPalma(est); return; }",
    "function armarPalma()",
    "function fecharPalma(",
):
    assert termo in app, f"PC sem a regra de conflito da palma: {termo}"

for termo in (
    "bool palmaPermitida(",
    "ligada && !ocupado && !wakeLigado && !escutaGroqLigada && !mudo",
    "mesma condição do PC em `armarPalma`",
    "Converte PCM16 little-endian em amostras",
    "microfone do PC, que entrega amostras normalizadas",
):
    assert termo in dart_palma, f"palma_voz.dart sem {termo}"

# --- detector Dart recebe o áudio do microfone ---
for termo in (
    "AudioEncoder.pcm16bits",
    "sampleRate: 16000",
    "numChannels: 1",
    "autoGain: false",
    "DetectorPalmaPcm()",
    "final evento = _detector?.alimentar(bytes);",
    "await parar();",
    "aoDetectar?.call(evento);",
    "Future<void> atualizar({",
    "if (!pode) {",
):
    assert termo in servico, f"palma_service.dart sem {termo}"

for termo in (
    "class DetectorPalmaPcm",
    "Map<String, dynamic>? alimentar(List<int> bytes)",
    "List<double> pcm16ParaAmostrasPalma(List<int> bytes)",
    "final List<double> _resto = <double>[];",
    "int? _byteImpar;",
):
    assert termo in dart_palma, f"DetectorPalmaPcm sem {termo}"

# --- tela de voz: opção visível, salva e sem conflito ---
for termo in (
    "this.palma});",
    "palma = widget.palma ?? jarvisPalmaController;",
    "unawaited(palma.carregar());",
    "Future<void> _alternarPalma(bool valor) async {",
    "await palma.definirLigada(valor);",
    "wakeLigado: status.listening,",
    "escutaGroqLigada: false,",
    "mudo: status.mudo,",
    "key: const ValueKey('palma-ativar'),",
    "title: const Text('Acordar com uma palma'),",
    "onChanged: controller.busy ? null : _alternarPalma,",
):
    assert termo in tela_kws, f"kws_settings_page.dart sem {termo}"

# --- tela principal: arma, solta e abre a conversa ouvindo ---
home = ler("flutter_app/lib/home_screen.dart")
for termo in (
    "jarvisPalmaController.aoDetectar = _aoDetectarPalma;",
    "unawaited(jarvisPalmaController\n        .carregar()\n        .then((_) => _atualizarPalma()));",
    "void _atualizarPalma() {",
    "void _aoDetectarPalma(Map<String, dynamic> evento) {",
    "SystemSound.play(SystemSoundType.alert)",
    "HapticFeedback.mediumImpact()",
    "void _abrirConversaPorPalma() {",
    "ouvirAoAbrir: _ouvirAoAbrir,",
    "jarvisKwsController.phase == KwsPhase.listening ||\n          status.listening,",
    "escutaGroqLigada: false,",
    "ocupado: _chatAberto || _verTreinos,",
    "mudo: mudo || status.mudo,",
    "estado == AppLifecycleState.paused ||",
    "unawaited(jarvisPalmaController.parar());",
    "setState(() => mudo = status?.mudo ?? novo);\n    _atualizarPalma();",
):
    assert termo in home, f"home_screen.dart sem {termo}"

voz = ler("flutter_app/lib/services/voice_conversation_page.dart")
for termo in (
    "this.ouvirAoAbrir = false});",
    "final bool ouvirAoAbrir;",
    "if (widget.ouvirAoAbrir) unawaited(_iniciarReconhecimentoVoz());",
):
    assert termo in voz, f"voice_conversation_page.dart sem {termo}"

ui = ler("flutter_app/lib/ui_common.dart")
assert "final jarvisPalmaController = PalmaController();" in ui, "controlador único da palma ausente"
assert "jarvisPalmaController" in ler("flutter_app/lib/main.dart"), "palma não é exportada"

# --- testes puros e de tela ---
puro = ler("flutter_app/tool/palma_voz_test.dart")
for termo in (
    "palmaPermitida(",
    "chavePalmaAtivar == 'palma_ativar'",
    "DetectorPalmaPcm()",
    "PCM16 fatiado em pedaços ímpares detecta a palma",
    "byte ímpar entre pedaços não perde a amostra",
    "não roda junto com KWS",
    "não roda junto com a escuta Groq",
):
    assert termo in puro, f"teste puro de palma sem {termo}"

widget = ler("flutter_app/test/palma_flutter_test.dart")
for termo in (
    "opção desligada por padrão, salvada em palma_ativar",
    "detector recebe o áudio do microfone e dispara uma vez",
    "não roda junto com KWS, Groq, mudo ou microfone ocupado",
    "sem permissão de microfone, avisa e não arma",
    "tela Voz e palavra de ativação mostra e salva a palma",
    "prefs.getString('palma_ativar'), '1'",
    "find.text('Acordar com uma palma')",
):
    assert termo in widget, f"teste de tela da palma sem {termo}"

# --- registros na esteira ---
pacote = json.loads(ler("package.json"))
scripts = pacote.get("scripts", {})
for nome in ("test:all", "test:syntax"):
    assert "python3 tests/test_p1_palma_flutter.py" in scripts.get(nome, ""), \
        f"contrato da P1 fora do {nome}"
assert "tool/palma_voz_test.dart" in ler("tests/test_dart_core.py"), \
    "teste puro Dart da palma fora do test_dart_core.py"

# --- lista de validação no aparelho cobre a palma ---
checklist = ler("docs/VALIDACAO-P11-APARELHO.md")
for termo in (
    "Acordar com uma palma",
    "desligada por padrão",
    "palavra de ativação",
    "Parar escuta",
    "palma ligada",
    "bipe",
    "microfone",
    "bateria",
    "falso disparo",
):
    assert termo in checklist, f"lista de validação sem o item da P1: {termo}"

# --- roteiro registra a P1 ---
roteiro = ler("docs/ROTEIRO-PROPOSTAS-USUARIO.md")
assert "### 11.19 P1 — CONCLUÍDA" in roteiro, "roteiro sem o registro da P1 concluída"
assert "P1" in roteiro and "KWS" in roteiro and "Groq" in roteiro and "palma" in roteiro, \
    "roteiro sem a descrição da P1"

print("ok P1: palma ligada ao Flutter — detector, opção salva, sem conflito com KWS/Groq e paridade com o PC")
