#!/usr/bin/env python3
"""Contrato do bloco 181 — tocar a faixa certa na busca do Spotify.

O roteiro (Fase 1, item 4.4) pede: manter `verificarFaixa` (8 s) e, quando
não conferir, abrir `spotify:search:<faixa>`, achar o primeiro resultado e
tocar (acessibilidade), conferindo depois.

O contrato prende:

1. o núcleo puro lê `situacao` da resposta do Android e só confirma a faixa
   quando a sessão de mídia confirmou;
2. a conversa usa o relato do núcleo, devolve `ok` só com confirmação e
   registra o caminho até o ponto em que parou;
3. o plano da faixa inclui o toque no primeiro resultado e confirma que a
   sessão ficou tocando a faixa, sem mudar o plano das outras ações de música;
4. o Android procura o resultado só no pacote do Spotify, exclui campo de
   busca e rótulos genéricos, toca uma vez e confere a sessão de novo;
5. `JarvisAparelho.verificarFaixa` devolve `situacao` nos dois caminhos e
   devolve a mensagem honesta quando a faixa não foi confirmada;
6. testes, contrato, relatório, inventário e registros existem.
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
    nucleo = ler(LIB / "core" / "tocar_faixa.dart")
    if not nucleo:
        return
    for marca in (
        "enum SituacaoDaFaixa",
        "SituacaoDaFaixa situacaoDaFaixa(ResultadoAparelho resultado)",
        "bool faixaConfirmada(SituacaoDaFaixa situacao)",
        "String explicacaoDaFaixa(SituacaoDaFaixa situacao)",
        "String dicaParaTocarAFaixa(SituacaoDaFaixa situacao)",
        "String relatarFaixa({",
        "'confirmada' => SituacaoDaFaixa.confirmada,",
        "'tocado' => SituacaoDaFaixa.tocadaSemConfirmacao,",
        "'sem_resultado' => SituacaoDaFaixa.semResultado,",
        "'recusado' => SituacaoDaFaixa.toqueRecusado,",
        "'sem_servico' => SituacaoDaFaixa.semServico,",
        "'interrompido' => SituacaoDaFaixa.interrompido,",
        "'sem_confirmacao' => SituacaoDaFaixa.semConfirmacao,",
        "_ => SituacaoDaFaixa.desconhecida,",
        "SituacaoDaFaixa.recusaDoAndroid",
        "situacao == SituacaoDaFaixa.confirmada;",
        "toquei no primeiro resultado",
        "spotify:track:",
    ):
        exigir(marca in nucleo, f"core/tocar_faixa.dart sem «{marca}»")

    for proibido in ("MethodChannel", "package:flutter/"):
        exigir(proibido not in nucleo,
               f"o núcleo da faixa não pode usar «{proibido}»")

    # Android antigo: ok verdadeiro sem situacao continua confirmado.
    exigir(
        "' => resultado.ok\n        ? SituacaoDaFaixa.confirmada\n"
        "        : SituacaoDaFaixa.recusaDoAndroid," in nucleo,
        "sem situacao, ok verdadeiro precisa continuar confirmado",
    )


def contrato_do_servico() -> None:
    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if not tarefas:
        return
    for marca in (
        "import '../core/tocar_faixa.dart';",
        "if (musica.acao == AcaoSpotify.tocar) {\n        return _tocarFaixa(musica, texto);",
        "Future<ResultadoTarefa> _tocarFaixa(",
        "final situacao = situacaoDaFaixa(resultado);",
        "final confirmada = faixaConfirmada(situacao);",
        "_registrarEfeitoDaFaixa(execucao, resultado, situacao);",
        "ok: confirmada,",
        "relatarFaixa(",
        "void _registrarEfeitoDaFaixa(",
        "tocar: true,",
        "if (situacao == SituacaoDaFaixa.tocadaSemConfirmacao) {",
        "execucao.concluir(Etapa.tocar);",
    ):
        exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

    # O portão tático continua antes de tocar a faixa.
    portao = tarefas.find("PortaoTatico.daMusica()")
    faixa = tarefas.find("return _tocarFaixa(musica, texto);")
    exigir(0 <= portao < faixa,
           "o portão tático da música precisa vir antes de tocar a faixa")

    # O ok da faixa não pode sair do Android direto.
    exigir("ok: resultado.ok,\n        acao: pedido.resumo," not in tarefas,
           "a faixa não pode devolver ok só pelo Android")

    execucao = ler(LIB / "core" / "execucao.dart")
    if execucao:
        for marca in (
            "bool tocar = false,",
            "'tocar no primeiro resultado da busca se o app não confirmar'",
            "'confirmar que a sessão de mídia ficou tocando a faixa'",
        ):
            exigir(marca in execucao, f"execucao.dart sem «{marca}»")


def contrato_do_android() -> None:
    faixa = ler(APP / "android" / "JarvisFaixaSemToque.kt")
    if not faixa:
        return
    for marca in (
        "object JarvisFaixaSemToque",
        "fun tocar(",
        "JarvisAcessibilidade.servicoLigado()",
        "JarvisAcessibilidade.raizVisivel()",
        'raiz.packageName?.toString() == pacote',
        "AccessibilityNodeInfo.ACTION_CLICK",
        "no.isEditable",
        '"tocado"',
        '"sem_resultado"',
        '"recusado"',
        '"sem_servico"',
        '"interrompido"',
        "private val GENERICOS",
        '"musicas"',
        '"mostrar tudo"',
        "nos.firstOrNull { resultadoDaFaixa(it, alvo) }",
    ):
        exigir(marca in faixa, f"JarvisFaixaSemToque.kt sem «{marca}»")

    # O serviço de acessibilidade é conferido antes de ler a tela.
    servico = faixa.find("JarvisAcessibilidade.servicoLigado()")
    leitura = faixa.find("JarvisAcessibilidade.raizVisivel()")
    exigir(0 <= servico < leitura,
           "o serviço de acessibilidade precisa ser conferido antes de ler a tela")

    # Toca uma vez só: não há laço de repetição do toque.
    exigir("MAX_TENTATIVAS" not in faixa,
           "o toque no resultado é uma vez só; uma segunda vez poderia tocar outro controle")

    aparelho = ler(APP / "android" / "JarvisAparelho.kt")
    if aparelho:
        for marca in (
            "JarvisFaixaSemToque.tocar(\n                        activity, pacote, alvo",
            "private fun esperarFaixa(",
            "private fun explicarFalhaDaFaixa(",
            "alvo.isNotBlank() && (abriuBusca || abriuBuscaApp)",
            '"situacao" to "confirmada",',
            '"situacao" to situacao,',
            '"tocado"',
            '"sem_servico"',
            '"sem_resultado"',
            '"recusado"',
            '"interrompido"',
            "toquei no primeiro resultado, mas a sessão de mídia não ",
            "achei \\\"$alvo\\\" na busca, mas o $nomeApp recusou o toque",
            "não achei na tela um resultado",
        ):
            exigir(marca in aparelho, f"JarvisAparelho.kt sem «{marca}»")

        # A verificação antiga continua com o nome e a comparação de faixa.
        for marca in ("private fun verificarFaixa(", "private fun confereFaixa(",
                      "confereFaixa(alvo, titulo, estado[\"artista\"]"):
            exigir(marca in aparelho, f"JarvisAparelho.kt sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "tocar_faixa_test.dart"
    exigir(puro.is_file(), "tool/tocar_faixa_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("situacaoDaFaixa", "faixaConfirmada",
                      "relatarFaixa", "dicaParaTocarAFaixa",
                      "tocadaSemConfirmacao", "sem_resultado", "sem_servico",
                      "toquei no primeiro resultado",
                      "não achei", "primeiro resultado da busca"):
            exigir(termo in texto,
                   f"tocar_faixa_test.dart sem «{termo}»")

    tarefas = ler(APP / "test" / "tarefas_execucao_test.dart")
    if tarefas:
        for termo in ("faixa certa na busca (bloco 181)",
                      "faixa confirmada pela sessão termina o caminho",
                      "toque no resultado sem confirmação para em verificar o efeito",
                      "sem resultado na busca não diz que tocou",
                      "sem acessibilidade diz o que falta e não inventa sucesso",
                      "toque recusado diz que o Spotify recusou",
                      "Android antigo sem situação e ok verdadeiro continua confirmado",
                      "situacaoDaFaixa"):
            exigir(termo in tarefas,
                   f"tarefas_execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/tocar_faixa_test.dart" in nucleo,
           "o teste da faixa não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_181.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 181", "tocar_faixa", "4.4"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-15_181-faixa-certa-na-busca.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("4.4", "spotify:search", "Limites", "sem_resultado"):
            exigir(termo in texto, f"relatório 181 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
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
        print(f"\nBloco 181: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 181 — a faixa certa é tocada na busca do Spotify quando "
          "a sessão não confirma, e só vale com a sessão confirmando.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
