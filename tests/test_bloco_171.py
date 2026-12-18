#!/usr/bin/env python3
"""Contrato do bloco 171 — Fase 7: o PC fala a ponte assinada.

O bloco 170 deixou o celular pronto e o PC não. Este contrato prende o lado do
PC (`platforms/desktop/pareamento.js`):

1. reconhece a faixa do Tailscale e `*.ts.net`, mas só aceita o túnel com a
   opção ligada;
2. lê `jarvis/3` e o recurso `ponte` na negociação;
3. assina o comando com a mesma chave e a mesma mensagem canônica do celular
   (vetor fixo, conferido por Node);
4. na LAN, o protocolo 2 sem assinatura continua;
5. o teste Node roda e está registrado em `npm run test:all`.
"""

from __future__ import annotations

import hashlib
import hmac
import json
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
JS = RAIZ / "platforms" / "desktop" / "pareamento.js"
TESTE_JS = RAIZ / "platforms" / "desktop" / "ponte_teste.js"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


def vetor_esperado() -> tuple[str, str, str]:
    token = "token-de-teste-123"
    chave = hmac.new(token.encode(), b"jarvis/ponte/3", hashlib.sha256).hexdigest()
    base = "jarvis/3\n" + "a" * 32 + "\n2026-12-11T10:00:00.000Z\nabrir_conversa\n"
    simples = hmac.new(chave.encode(), base.encode(), hashlib.sha256).hexdigest()
    com_tela = (
        "jarvis/3\n" + "b" * 32 + "\n2026-12-11T10:01:00.000Z\nabrir_tela\nmemoria"
    )
    tela = hmac.new(chave.encode(), com_tela.encode(), hashlib.sha256).hexdigest()
    return chave, simples, tela


def contrato_do_codigo() -> None:
    codigo = ler(JS)
    if not codigo:
        return
    for marca in (
        "const PROTOCOLO_PONTE = 'jarvis/3';",
        "const RECURSO_PONTE = 'ponte';",
        "function enderecoDeTunel(host)",
        "p[0] === 100 && p[1] >= 64 && p[1] <= 127",
        "function enderecoAceitoNaPonte(host, permitirTunel = false)",
        "function chaveDaPonte(token)",
        "'jarvis/ponte/3'",
        "function mensagemAssinada(pedido = {})",
        "function assinarComando(token, pedido = {})",
        "function aceitaPonte(dados)",
        "permitirTunel = false)",
        "const permitirTunel = Boolean(opcoes.permitirTunel);",
        "pedidoAssinado.assinatura = assinarComando(registro.token, pedidoAssinado)",
        "const doTunel = permitirTunel && enderecoDeTunel(registro.ip);",
        "bruto === PROTOCOLO_PONTE",
        "lido.protocolo === PROTOCOLO_PONTE",
    ):
        exigir(marca in codigo, f"pareamento.js sem «{marca}»")

    # A assinatura não pode existir sem o cabeçalho do token: quem assina
    # continua autenticado por Bearer.
    exigir("Authorization: 'Bearer ' + registro.token" in codigo,
           "o PC não manda mais o token no cabeçalho")


def contrato_do_vetor() -> None:
    chave, simples, tela = vetor_esperado()
    caminho = RAIZ / "flutter_app" / "tool" / "ponte_remota_test.dart"
    dart = ler(caminho)
    if dart:
        exigir(chave in dart, "o teste Dart não prende o vetor da chave")
        exigir(simples in dart, "o teste Dart não prende o vetor da assinatura")

    teste_js = ler(TESTE_JS)
    if teste_js:
        for valor in (chave, simples, tela):
            exigir(valor in teste_js, f"o teste Node não prende «{valor[:12]}…»")

    # Prova executada, não só literal: Node calcula o mesmo que Python.
    if TESTE_JS.is_file():
        try:
            saida = subprocess.run(
                ["node", str(TESTE_JS)],
                capture_output=True,
                text=True,
                timeout=60,
            )
        except FileNotFoundError:
            falhas.append("Node não está instalado: o teste da ponte do PC não rodou")
            return
        except subprocess.TimeoutExpired:
            falhas.append("o teste Node da ponte passou de 60 s")
            return
        if saida.returncode != 0:
            detalhe = (saida.stderr or saida.stdout).strip().splitlines()
            falhas.append(
                "teste Node da ponte falhou: " + (detalhe[-1] if detalhe else "sem saída")
            )
        else:
            exigir("OK: ponte do PC" in saida.stdout,
                   "o teste Node não terminou com OK")


def contrato_dos_registros() -> None:
    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_171.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")

    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 171", "jarvis/3", "enderecoDeTunel"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-11_171-ponte-pc-assinada.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("Tailscale", "jarvis/3", "protocolo 2", "Limites"):
            exigir(termo in texto, f"relatório 171 sem «{termo}»")


def main() -> int:
    contrato_do_codigo()
    contrato_do_vetor()
    contrato_dos_registros()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 171: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 171 — o PC aceita o túnel com a ponte ligada e assina o "
          "comando com o mesmo vetor do celular; na LAN, o protocolo 2 continua.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
