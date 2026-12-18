"""Contrato do bloco 146 — "ligue para" sem permissão de telefone abre o discador.

O que este contrato prende, sem aparelho:

1. o APK declara CALL_PHONE (F2, 2.3.0) e continua sem SEND_SMS;
2. o canal `ligar` do app confere se a permissão está declarada antes de pedi-la;
3. sem a permissão declarada, abre o discador com o número pronto em vez de
   responder "permissão negada";
4. a mensagem é honesta: o toque em ligar continua sendo da pessoa;
5. o contrato roda na esteira (`test:all`).
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ANDROID = RAIZ / "flutter_app" / "android"
TOOL = RAIZ / "flutter_app" / "tool"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: object, mensagem: str) -> None:
    if not condicao:
        raise SystemExit("FALHOU: " + mensagem)


aparelho = ler(ANDROID / "JarvisAparelho.kt")
manifesto = ler(TOOL / "prepare_android_sistema.py") + ler(TOOL / "prepare_android_kws.py")
pacote = json.loads(ler(RAIZ / "package.json"))

# 1. CALL_PHONE entrou no F2 (2.3.0) para ligar de verdade; SEND_SMS fica fora.
exigir("android.permission.CALL_PHONE" in manifesto,
       "CALL_PHONE saiu do manifesto gerado pelo app")
exigir("android.permission.SEND_SMS" not in manifesto,
       "SEND_SMS voltou ao manifesto gerado pelo app")

# 2. O caminho da ligação no app pergunta antes se a permissão existe.
exigir("private fun permissaoDeclarada(permissao: String): Boolean" in aparelho,
       "JarvisAparelho.kt sem a conferência de permissão declarada")
exigir("requestedPermissions?.contains(permissao) == true" in aparelho,
       "a conferência não lê as permissões pedidas no manifesto")

pos_declarada = aparelho.find("if (!permissaoDeclarada(Manifest.permission.CALL_PHONE))")
pos_pedir = aparelho.find("pedir(Manifest.permission.CALL_PHONE, PEDIDO_TELEFONE")
exigir(0 < pos_declarada < pos_pedir,
       "a conferência de permissão declarada precisa vir antes do pedido de permissão")

# 3. Sem permissão declarada, o discador abre com o número e não há erro.
trecho = aparelho[pos_declarada:pos_declarada + 260]
exigir("abrirDiscador(destino, numero, result)" in trecho,
       "sem permissão declarada a ligação não abre o discador")
exigir("Intent(Intent.ACTION_DIAL" in aparelho,
       "o discador não usa ACTION_DIAL")
exigir("tel:${Uri.encode(numero)}" in aparelho,
       "o discador não leva o número pronto")
exigir(re.search(r"Intent\(Intent\.ACTION_CALL", aparelho) is not None,
       "a chamada direta sumiu para quem declara a permissão")

# 4. A volta é honesta com a pessoa.
exigir("Falta tocar em ligar: o JARVIS não tem permissão de ligar sozinho." in aparelho,
       "a mensagem do discador não diz que o toque é da pessoa")

# 5. O contrato roda na esteira.
exigir("python3 tests/test_bloco_146.py" in pacote["scripts"]["test:all"],
       "test:all não roda o contrato do bloco 146")

print('ok — bloco 146: "ligue para" abre o discador quando a permissão não existe')
sys.exit(0)
