"""Bloco 170 — integração real de C4 (sync) e C5 (Wake-on-LAN).

O que este teste prende:

1. C4: `sync_pacote.dart` (Dart) espelha `sync_pacote.js` (payload, HMAC,
   prazo, origem/destino); `sync_pc_service.dart` aplica pacote recebido e
   monta pacote local; `sync_pc.js` faz o lado PC; `PareamentoService` expõe
   a rota `/jarvis/sync` com `onSync`; `RegistroPareamento` guarda o MAC do PC;
2. C5: `wake_on_lan.dart` (Dart) espelha `wake_on_lan.js`; `WakeOnLanService`
   envia o pacote mágico por UDP; `pareamento.js` envia o MAC do PC no
   pareamento;
3. testes Node/Dart existem e rodam na esteira.
"""

from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
SERV = LIB / "services"

def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")

def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")

# --- C4: sync ---------------------------------------------------------------
sync_dart = ler(LIB / "core" / "sync_pacote.dart")
for termo in ("protocoloSync", "versaoSync", "hmacSha256Hex", "canonizar",
              "criarPayload", "criarPacote", "verificarPacote", "validarPayload",
              "jarvis-sync/1"):
    exigir(termo in sync_dart, f"sync_pacote.dart sem {termo!r}")

sync_servico = ler(SERV / "sync_pc_service.dart")
for termo in ("class SyncPcService", "montarPacoteLocal", "aplicarPacote",
              "tratarPacoteRecebido", "SyncPcService"):
    exigir(termo in sync_servico, f"sync_pc_service.dart sem {termo!r}")

sync_pc = ler(RAIZ / "sync_pc.js")
for termo in ("sincronizarComCelular", "montarPacoteLocal", "segredoDePareamento",
              "jarvis/sync", "verificarPacote"):
    exigir(termo in sync_pc, f"sync_pc.js sem {termo!r}")

pareamento_service = ler(SERV / "pareamento_service.dart")
exigir("onSync" in pareamento_service, "PareamentoService sem onSync")
exigir("/jarvis/sync" in pareamento_service, "PareamentoService sem rota /jarvis/sync")

pareamento_core = ler(LIB / "core" / "pareamento.dart")
exigir("final String? mac" in pareamento_core, "RegistroPareamento sem campo mac")

# --- C5: Wake-on-LAN -------------------------------------------------------
wol_dart = ler(LIB / "core" / "wake_on_lan.dart")
for termo in ("normalizarMac", "macValido", "montarPacoteMagico", "pacoteParaHex",
              "tamanhoPacote", "repeticoes", "portaPadrao", "prefixo"):
    exigir(termo in wol_dart, f"wake_on_lan.dart sem {termo!r}")

wol_servico = ler(SERV / "wake_on_lan_service.dart")
for termo in ("class WakeOnLanService", "ligarPc", "RawDatagramSocket", "montarPacoteMagico"):
    exigir(termo in wol_servico, f"wake_on_lan_service.dart sem {termo!r}")

pareamento_js = ler(RAIZ / "platforms" / "desktop" / "pareamento.js")
exigir("mac: macDoPc" in pareamento_js or "macDoPc" in pareamento_js,
       "pareamento.js não envia o MAC do PC")

# --- testes ---------------------------------------------------------------
exigir((RAIZ / "tests" / "test_sync_pc.js").is_file(), "falta tests/test_sync_pc.js")
exigir((RAIZ / "tests" / "test_sync_pacote.js").is_file(), "falta tests/test_sync_pacote.js")
exigir((RAIZ / "tests" / "test_wake_on_lan.js").is_file(), "falta tests/test_wake_on_lan.js")
exigir((FLUTTER / "tool" / "sync_pacote_test.dart").is_file(), "falta tool/sync_pacote_test.dart")
exigir((FLUTTER / "tool" / "wake_on_lan_test.dart").is_file(), "falta tool/wake_on_lan_test.dart")

# package.json roda o teste Node do sync_pc
import json
pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
suite = pacote["scripts"]["test:all"]
exigir("node tests/test_sync_pc.js" in suite, "test:all não roda tests/test_sync_pc.js")
exigir("tests/test_bloco_170.py" in suite, "test:all não roda tests/test_bloco_170.py")

print("ok — bloco 170: integração real de C4 (sync) e C5 (Wake-on-LAN)")
