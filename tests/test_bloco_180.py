#!/usr/bin/env python3
"""Contrato do bloco 180 — a rota começa a navegação, não só abre o mapa.

O roteiro (Fase 1, item 4.5) pede: Waze com `navigate=yes`, Maps com
`google.navigation` (e `geo:` como fallback) e, quando o app pedir toque em
«Iniciar», o executor toca — com confirmação do efeito.

O contrato prende:

1. o núcleo puro lê `situacao` da resposta do Android e só confirma a rota
   quando a navegação começou ou já estava em andamento;
2. a conversa usa o relato do núcleo, devolve `ok: false` sem confirmação e
   registra o caminho até o ponto em que parou;
3. o plano de rota inclui o toque em «Iniciar» e confirma que a navegação
   começou;
4. o Android procura «Iniciar» só no pacote do app de mapa, toca até 2 vezes,
   confere a tela e devolve `situacao` nos dois caminhos;
5. o fallback `geo:` não finge rota;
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
    nucleo = ler(LIB / "core" / "inicio_da_rota.dart")
    if not nucleo:
        return
    for marca in (
        "enum SituacaoDoInicioDaRota",
        "SituacaoDoInicioDaRota situacaoDoInicioDaRota(ResultadoAparelho resultado)",
        "bool rotaConfirmada(SituacaoDoInicioDaRota situacao)",
        "String explicacaoDoInicioDaRota(SituacaoDoInicioDaRota situacao)",
        "String dicaParaComecarARota(SituacaoDoInicioDaRota situacao)",
        "String relatarInicioDaRota({",
        "'iniciado' => SituacaoDoInicioDaRota.iniciada,",
        "'ja_navegando' => SituacaoDoInicioDaRota.jaNavegando,",
        "'sem_botao' => SituacaoDoInicioDaRota.semBotao,",
        "'recusado' => SituacaoDoInicioDaRota.toqueRecusado,",
        "'sem_confirmacao' => SituacaoDoInicioDaRota.semConfirmacao,",
        "'sem_servico' => SituacaoDoInicioDaRota.semServico,",
        "'interrompido' => SituacaoDoInicioDaRota.interrompido,",
        "'sem_rota' => SituacaoDoInicioDaRota.mapaSemRota,",
        "_ => SituacaoDoInicioDaRota.desconhecida,",
        "situacao == SituacaoDoInicioDaRota.iniciada ||",
        "situacao == SituacaoDoInicioDaRota.jaNavegando;",
        "resultado.ok\n        ? SituacaoDoInicioDaRota.desconhecida\n        : SituacaoDoInicioDaRota.appNaoAbriu",
        "em «Iniciar»",
        "return dita.isEmpty",
    ):
        exigir(marca in nucleo, f"core/inicio_da_rota.dart sem «{marca}»")

    for proibido in ("MethodChannel", "package:flutter/", "http"):
        exigir(proibido not in nucleo,
               f"o núcleo do início da rota não pode usar «{proibido}»")


def contrato_do_servico() -> None:
    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if not tarefas:
        return
    for marca in (
        "import '../core/inicio_da_rota.dart';",
        "return _rota(rota, texto);",
        "Future<ResultadoTarefa> _rota(RotaPedida rota, String texto) async {",
        "final resultado = await _aparelho.abrirComAcao(PedidoAppAcao(",
        "acao: TipoAcaoApp.navegar,",
        "final situacao = situacaoDoInicioDaRota(resultado);",
        "final confirmada = rotaConfirmada(situacao);",
        "_registrarEfeitoDaRota(execucao, resultado, situacao);",
        "ok: confirmada,",
        "relatarInicioDaRota(",
        "void _registrarEfeitoDaRota(",
    ):
        exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

    # O portão tático continua antes de qualquer chamada ao Android na rota.
    portao = tarefas.find("PortaoTatico.daRota()")
    rota = tarefas.find("return _rota(rota, texto);")
    exigir(0 <= portao < rota,
           "o portão tático da rota precisa vir antes de executar a rota")

    # O ok da rota não pode sair do Android direto.
    exigir("ok: resultado.ok,\n        acao: rota.resumo," not in tarefas,
           "a rota não pode devolver ok só pelo Android")

    # Sem confirmação, o caminho para em verificar o efeito quando houve toque.
    bloco = tarefas[tarefas.find("void _registrarEfeitoDaRota("):]
    bloco = bloco[:bloco.find("/// Manda a mensagem")] if "/// Manda a mensagem" in bloco else bloco
    for marca in (
        "if (rotaConfirmada(situacao)) {",
        "execucao.concluir(Etapa.acharAlvo);",
        "execucao.concluir(Etapa.abrir);",
        "if (situacao == SituacaoDoInicioDaRota.semConfirmacao) {",
        "execucao.concluir(Etapa.tocar);",
    ):
        exigir(marca in bloco, f"_registrarEfeitoDaRota sem «{marca}»")

    execucao = ler(LIB / "core" / "execucao.dart")
    if execucao:
        for marca in (
            "PassoDaExecucao(Etapa.tocar, 'tocar em «Iniciar» se o app pedir')",
            "PassoDaExecucao(Etapa.verificarEfeito, 'confirmar que a navegação começou')",
        ):
            exigir(marca in execucao, f"execucao.dart sem «{marca}»")


def contrato_do_android() -> None:
    inicio = ler(APP / "android" / "JarvisInicioDeRota.kt")
    if not inicio:
        return
    for marca in (
        "object JarvisInicioDeRota",
        "const val MAX_TENTATIVAS = 2",
        "fun iniciar(",
        '"sem_servico"',
        '"iniciado"',
        '"ja_navegando"',
        '"sem_botao"',
        '"recusado"',
        '"sem_confirmacao"',
        '"interrompido"',
        "JarvisAcessibilidade.servicoLigado()",
        "JarvisAcessibilidade.raizVisivel()",
        "AccessibilityNodeInfo.ACTION_CLICK",
        "toques >= MAX_TENTATIVAS",
        "restantes.none { botaoIniciar(it) }",
        "navegando(restantes)",
        '"iniciar"',
        '"ja_navegando"',
        'raiz.packageName?.toString() == pacote',
    ):
        exigir(marca in inicio, f"JarvisInicioDeRota.kt sem «{marca}»")

    # O serviço de acessibilidade é conferido antes de ler a tela.
    servico = inicio.find("JarvisAcessibilidade.servicoLigado()")
    leitura = inicio.find("JarvisAcessibilidade.raizVisivel()")
    exigir(0 <= servico < leitura,
           "o serviço de acessibilidade precisa ser conferido antes de ler a tela")

    abrir = ler(APP / "android" / "JarvisAbrirApp.kt")
    if abrir:
        for marca in (
            "val situacao: String = \"\",",
            "JarvisInicioDeRota.iniciar(contexto, pacote)",
            "private fun iniciarRota(",
            "private fun mapaSemRota(",
            "private fun explicarInicioDoMapa(",
            '"waze://?q=$alvo&navigate=yes"',
            '"google.navigation:q=$alvo"',
            '"geo:0,0?q=$alvo"',
            '"sem_rota"',
            '"iniciado"',
            '"ja_navegando"',
            '"sem_botao"',
            '"recusado"',
            '"sem_confirmacao"',
            '"sem_servico"',
            "ok = inicio.iniciou,",
            "situacao = inicio.situacao,",
        ):
            exigir(marca in abrir, f"JarvisAbrirApp.kt sem «{marca}»")

        # Rota do Maps chama iniciarRota; o fallback geo não finge sucesso.
        mapa = abrir.find("private fun mapa(")
        exigir(mapa >= 0, "JarvisAbrirApp.mapa não encontrado")
        corpo = abrir[mapa:]
        exigir(corpo.count("iniciarRota(") >= 4,
               "as rotas do Waze, do Maps e da alternativa precisam chamar iniciarRota")
        fallback = corpo.find("private fun mapaSemRota(")
        exigir(fallback >= 0, "mapaSemRota ausente")
        bloco_fallback = corpo[fallback:fallback + 900]
        exigir("Resultado(\n            false," in bloco_fallback,
               "mapaSemRota precisa devolver ok falso")
        exigir('"sem_rota"' in bloco_fallback,
               "mapaSemRota precisa marcar sem_rota")

    aparelho = ler(APP / "android" / "JarvisAparelho.kt")
    if aparelho:
        exigir('"situacao" to resposta.situacao' in aparelho,
               "JarvisAparelho.abrirComAcao precisa devolver a situacao")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "inicio_da_rota_test.dart"
    exigir(puro.is_file(), "tool/inicio_da_rota_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("situacaoDoInicioDaRota", "rotaConfirmada",
                      "relatarInicioDaRota", "dicaParaComecarARota",
                      "sem_botao", "sem_confirmacao", "sem_rota",
                      "não achei o botão «Iniciar»",
                      "a tela não confirmou"):
            exigir(termo in texto,
                   f"inicio_da_rota_test.dart sem «{termo}»")

    tarefas = ler(APP / "test" / "tarefas_execucao_test.dart")
    if tarefas:
        for termo in ("início da rota (bloco 180)",
                      "rota com Iniciar tocado confirma a navegação",
                      "rota sem botão Iniciar não afirma que começou",
                      "rota com toque recusado diz que o app recusou",
                      "rota com toque sem confirmação para em verificar o efeito",
                      "rota sem acessibilidade diz o que falta e não inventa sucesso",
                      "rota com Android antigo não afirma que começou",
                      "situacaoDaRota"):
            exigir(termo in tarefas,
                   f"tarefas_execucao_test.dart sem «{termo}»")

    execucao = ler(APP / "tool" / "execucao_test.dart")
    if execucao:
        for termo in ("rota tem o toque em «Iniciar» quando o app pede",
                      "preparar,acharAlvo,abrir,tocar,verificarEfeito,relatar",
                      "o plano deveria citar o toque em «Iniciar»"):
            exigir(termo in execucao,
                   f"tool/execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/inicio_da_rota_test.dart" in nucleo,
           "o teste do início da rota não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_180.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 180", "inicio_da_rota", "4.5"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-15_180-inicio-da-rota.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("4.5", "Iniciar", "sem_rota", "Limites"):
            exigir(termo in texto, f"relatório 180 sem «{termo}»")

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
        print(f"\nBloco 180: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 180 — a rota toca em «Iniciar» quando o app pede e só "
          "confirma a navegação depois de ver o efeito na tela.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
