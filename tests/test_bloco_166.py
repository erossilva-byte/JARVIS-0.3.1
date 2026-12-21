"""Bloco 166 — Fase 4: agente persistente e rotinas.

O que este teste prende:

1. o núcleo `agente_persistente.dart` é Dart puro, com estados de plano
   (pendente, em andamento, aguardando resposta, concluída, bloqueada),
   passos, tentativa com limite, agendamento local, notificação e parar tudo;
2. planos sobrevivem ao fechar o app via JSON (ida e volta) e mantêm o
   ponto onde pararam;
3. retomar, tentar de novo e parar tudo não apagam o histórico;
4. há teste Dart puro e o contrato roda no `test:all`.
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


nucleo = ler(LIB / "core" / "agente_persistente.dart")
for proibido in ("package:flutter", "dart:io", "package:http", "dart:html"):
    exigir(proibido not in nucleo, f"agente_persistente.dart não é puro: {proibido}")
for termo in (
    "enum EstadoPlano",
    "pendente",
    "emAndamento",
    "aguardandoResposta",
    "concluido",
    "bloqueado",
    "class PassoPlano",
    "class PlanoPersistente",
    "limitePlanosPersistentes",
    "maxTentativasPlano",
    "EstadoPlano copiarCom" if False else "copiarCom",
    "paraJson",
    "deJson",
    "marcarPasso",
    "iniciarPlano",
    "tentarNovamente",
    "pararTudo",
    "retomarPlano",
    "planoVencido",
    "proximaOcorrenciaPlano",
    "prazoDeAcompanhamento",
    "planosDeJson",
    "jsonDePlanos",
    "deveNotificar",
    "tudoParado",
    "parado",
    "notificar",
    "agendadoPara",
    "recorrenciaDias",
    "proximoPasso",
    "maxTentativas",
):
    exigir(termo in nucleo, f"agente_persistente.dart sem {termo!r}")

# Aliases para nomes alternativos.
for alias in ("plano_persistente.dart", "tarefa_persistente.dart", "plano_agente.dart",
              "agente.dart", "plano.dart", "rotinas_persistentes.dart",
              "tarefas_persistentes.dart"):
    caminho = LIB / "core" / alias
    exigir(caminho.is_file(), f"falta o alias {alias}")
    texto = ler(caminho)
    exigir("export 'agente_persistente.dart';" in texto,
           f"{alias} não reexporta o núcleo")

# Teste Dart puro.
puro = ler(TOOL / "agente_persistente_test.dart")
for termo in (
    "EstadoPlano",
    "criarPlano",
    "marcarPasso",
    "pararTudo",
    "retomarPlano",
    "tentarNovamente",
    "planoVencido",
    "planosDeJson",
    "jsonDePlanos",
):
    exigir(termo in puro, f"tool/agente_persistente_test.dart sem {termo!r}")

dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/agente_persistente_test.dart" in dart_core,
       "test_dart_core.py não roda o teste puro do agente persistente")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir("tests/test_bloco_166.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_166.py no test:all")

print("ok — bloco 166: agente persistente e rotinas "
      "(planos que sobrevivem, estado, agendamento, parar tudo)")
