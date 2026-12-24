#!/usr/bin/env python3
"""Contrato do bloco 182 — ligação negada cai no discador, avisando.

O roteiro (Fase 1, item 4.2) pede: se `CALL_PHONE` for negada, cair para
`ACTION_DIAL` avisando que só abriu o discador (nunca fingir que ligou).

O contrato prende:

1. o núcleo puro lê `situacao` da resposta do Android e só confirma a ligação
   quando o Android discou;
2. a conversa usa o relato do núcleo, devolve `ok` só com discagem confirmada
   e registra o caminho até o ponto em que parou;
3. o Android pede `CALL_PHONE`; se a pessoa negar, abre `ACTION_DIAL` com o
   número e devolve `ok: false` e `situacao: discador`; se a permissão for
   concedida, disca de verdade, como antes;
4. a permissão negada não apaga a promessa do chip: com chip pedido, o
   pedido continua carregando o chip até o Android;
5. testes, contrato, relatório, inventário e registros existem.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


def contrato_do_nucleo() -> None:
    nucleo = ler(LIB / "core" / "ligacao_pelo_discador.dart")
    if not nucleo:
        return
    for marca in (
        "enum SituacaoDaLigacao",
        "SituacaoDaLigacao situacaoDaLigacao(ResultadoAparelho resultado)",
        "bool ligacaoConfirmada(SituacaoDaLigacao situacao)",
        "String explicacaoDaLigacao(SituacaoDaLigacao situacao)",
        "String dicaParaLigar(SituacaoDaLigacao situacao)",
        "String relatarLigacao({",
        "'discou' => SituacaoDaLigacao.discou,",
        "'discador' => SituacaoDaLigacao.discador,",
        "'sem_discador' => SituacaoDaLigacao.discadorIndisponivel,",
        "'recusada' => SituacaoDaLigacao.recusaDoAndroid,",
        "_ => SituacaoDaLigacao.desconhecida,",
        "situacao == SituacaoDaLigacao.discou;",
        "A permissão de telefone foi negada, então não liguei para $alvo. ",
        "Abri o discador; toque em ligar para completar.",
        "Toque em ligar no discador, ou autorize a permissão de telefone ",
    ):
        exigir(marca in nucleo, f"core/ligacao_pelo_discador.dart sem «{marca}»")

    for proibido in ("MethodChannel", "package:flutter/", "http"):
        exigir(proibido not in nucleo,
               f"o núcleo da ligação não pode usar «{proibido}»")

    # Android antigo: ok verdadeiro sem situacao continua discando.
    exigir(
        "' => resultado.ok\n        ? SituacaoDaLigacao.discou\n"
        "        : SituacaoDaLigacao.recusaDoAndroid," in nucleo,
        "sem situacao, ok verdadeiro precisa continuar discando",
    )


def contrato_do_servico() -> None:
    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if not tarefas:
        return
    for marca in (
        "import '../core/ligacao_pelo_discador.dart';",
        "return _ligar(ligacao, destino, execucao);",
        "Future<ResultadoTarefa> _ligar(",
        "PedidoLigacao ligacao,",
        "_aparelho.ligar(destino, chip: ligacao.chip)",
        "final situacao = situacaoDaLigacao(resultado);",
        "final confirmada = ligacaoConfirmada(situacao);",
        "_registrarEfeitoDaLigacao(execucao, resultado, situacao);",
        "ok: confirmada,",
        "relatarLigacao(",
        "void _registrarEfeitoDaLigacao(",
        "if (situacao == SituacaoDaLigacao.discador) {",
        "execucao.concluir(Etapa.abrir);",
    ):
        exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

    # O portão tático continua antes de discar.
    portao = tarefas.find("PortaoTatico.daLigacao()")
    chamada = tarefas.find("_aparelho.ligar(destino, chip: ligacao.chip)")
    exigir(0 <= portao < chamada,
           "o portão tático da ligação precisa vir antes de discar")

    # O ok da ligação não pode sair do Android direto.
    exigir("ok: resultado.ok,\n        acao: ligacao.chip" not in tarefas,
           "a ligação não pode devolver ok só pelo Android")


def contrato_do_android() -> None:
    aparelho = ler(APP / "android" / "JarvisAparelho.kt")
    if not aparelho:
        return
    for marca in (
        "val aoResolver: ((Boolean) -> Unit)? = null,",
        "pendentes[PEDIDO_TELEFONE] = Pendente(result, \"telefone\") { concedida ->",
        "if (concedida) discar(destino, numero, chip, result)",
        "else abrirDiscador(destino, numero, result)",
        "arrayOf(Manifest.permission.CALL_PHONE), PEDIDO_TELEFONE",
        "private fun discar(",
        "private fun abrirDiscador(",
        'Intent(Intent.ACTION_DIAL, Uri.parse("tel:${Uri.encode(numero)}"))',
        '"situacao" to "discador"',
        '"situacao" to "sem_discador"',
        '"situacao" to "discou"',
        '"situacao" to "recusada"',
        '"ok" to false,\n                "mensagem" to "Não liguei para $destino: a permissão de telefone foi "',
        "toque em ligar",
        "if (pendente.aoResolver != null) {\n            pendente.aoResolver.invoke(concedida)\n            return true\n        }",
    ):
        exigir(marca in aparelho, f"JarvisAparelho.kt sem «{marca}»")

    # A permissão de telefone é conferida antes de discar; o discador não chama ACTION_CALL.
    permissao = aparelho.find("Manifest.permission.CALL_PHONE) !=")
    discou = aparelho.find("discar(destino, numero, chip, result)\n    }")
    exigir(0 <= permissao < discou,
           "o Android precisa conferir CALL_PHONE antes de discar")
    inicio = aparelho.find("private fun abrirDiscador(")
    bloco = aparelho[inicio:inicio + 1200] if inicio >= 0 else ""
    exigir("ACTION_CALL" not in bloco,
           "o discador de fallback não pode discar sozinho (ACTION_CALL)")
    exigir("ACTION_DIAL" in bloco,
           "o fallback precisa abrir o discador (ACTION_DIAL)")

    # A resposta do discador nunca pode ser ok verdadeiro.
    exigir(
        '"ok" to false,\n                "mensagem" to "Não liguei para $destino: a permissão de telefone foi " +\n'
        '                    "negada. Abri o discador' in aparelho,
        "o discador precisa devolver ok falso",
    )

    # O caminho do chip continua usando o PhoneAccountHandle e o rótulo antigo.
    for marca in (
        "TelecomManager.EXTRA_PHONE_ACCOUNT_HANDLE",
        "conta = contas[chip - 1]",
        "O Android não confirma qual chip completou a chamada.",
        "Não liguei.",
    ):
        exigir(marca in aparelho, f"JarvisAparelho.kt sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "ligacao_pelo_discador_test.dart"
    exigir(puro.is_file(), "tool/ligacao_pelo_discador_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("situacaoDaLigacao", "ligacaoConfirmada",
                      "relatarLigacao", "dicaParaLigar",
                      "discadorIndisponivel", "sem_discador",
                      "não liguei para Bia", "Abri o discador",
                      "Toque em ligar", "nunca finge que está discando"):
            exigir(termo in texto,
                   f"ligacao_pelo_discador_test.dart sem «{termo}»")

    tarefas = ler(APP / "test" / "tarefas_execucao_test.dart")
    if tarefas:
        for termo in ("ligação negada cai no discador (bloco 182)",
                      "permissão negada abre o discador sem fingir que ligou",
                      "permissão negada sem discador diz que não abriu",
                      "ligação discou e confirma o caminho inteiro",
                      "ligação pelo chip 2 com permissão negada cai no discador",
                      "situacaoDaLigacao"):
            exigir(termo in tarefas,
                   f"tarefas_execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/ligacao_pelo_discador_test.dart" in nucleo,
           "o teste do discador não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_182.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 182", "ligacao_pelo_discador", "4.2"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-15_182-ligacao-negada-cai-no-discador.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("4.2", "ACTION_DIAL", "Limites", "sem_discador"):
            exigir(termo in texto, f"relatório 182 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 182: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 182 — sem permissão de telefone a ligação cai no discador "
          "e diz que só abriu o discador.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
