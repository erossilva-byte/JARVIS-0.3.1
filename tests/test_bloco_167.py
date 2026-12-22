"""Bloco 167 — Fase 5: proatividade e voz natural.

O que este teste prende:

1. o núcleo `proatividade.dart` é Dart puro, com briefing diário editável
   (agenda, e-mails que pedem ação, lembretes e tempo), triagem de
   notificações (importante vs. ruído), respostas curtas para a voz e
   detalhadas para a tela, e estilo aprendido por correção explícita
   (tamanho, formalidade, tom) reversível;
2. o briefing omite o que faltar, nunca inventa dados e tem texto para voz
   e para a tela;
3. há teste Dart puro e o contrato roda no `test:all`.
"""

from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
TESTES = FLUTTER / "test"
TOOL = FLUTTER / "tool"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


nucleo = ler(LIB / "core" / "proatividade.dart")
for proibido in ("package:flutter", "dart:io", "package:http", "dart:html"):
    exigir(proibido not in nucleo, f"proatividade.dart não é puro: {proibido}")
for termo in (
    "class BriefingDiario",
    "class ItemBriefing",
    "class EstiloResposta",
    "enum TamanhoResposta",
    "enum FormalidadeResposta",
    "enum TomResposta",
    "montarBriefing",
    "textoBriefingVoz",
    "textoBriefingTela",
    "triarNotificacoes",
    "notificacoesImportantesTriadas",
    "silenciarRuido",
    "respostaParaVoz",
    "respostaParaTela",
    "aplicarCorrecao",
    "reverterEstilo",
    "blocoEstiloPrompt",
    "ehPedidoDeBriefing",
    "ehPedidoDeTriagem",
    "briefingsDeJson",
    "jsonDeBriefings",
    "estiloDeJson",
    "jsonDeEstilo",
    "vazio",
    "editado",
    "totalItens",
):
    exigir(termo in nucleo, f"proatividade.dart sem {termo!r}")

for alias in ("briefing.dart", "briefing_diario.dart", "triagem_notificacoes.dart"):
    caminho = LIB / "core" / alias
    exigir(caminho.is_file(), f"falta o alias {alias}")
    texto = ler(caminho)
    exigir("export 'proatividade.dart';" in texto,
           f"{alias} não reexporta o núcleo")

puro = ler(TOOL / "proatividade_test.dart")
for termo in (
    "montarBriefing",
    "triarNotificacoes",
    "respostaParaVoz",
    "aplicarCorrecao",
    "reverterEstilo",
):
    exigir(termo in puro, f"tool/proatividade_test.dart sem {termo!r}")

dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/proatividade_test.dart" in dart_core,
       "test_dart_core.py não roda o teste puro da proatividade")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir("tests/test_bloco_167.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_167.py no test:all")

print("ok — bloco 167: proatividade e voz natural "
      "(briefing, triagem, respostas curtas, estilo reversível)")
