#!/usr/bin/env python3
"""Contrato do bloco 148 — máquina de estados em música, rota e abertura de app.

O que este contrato prende, sem aparelho:

1. `core/execucao.dart` tem plano próprio para música (com o caso de só ler o
   que está tocando), rota e abertura de app, nenhum deles com etapa de toque —
   quem age é o Android, não um botão do JARVIS;
2. `tarefas_da_voz.dart` usa a máquina nos três caminhos (música pelo
   interpretador de mídia, controles de música e rota) e conta o caminho até na
   recusa local do "enfileirar";
3. abertura de app entra pela máquina nos dois caminhos que existem: o comando
   simples (`ExecutorComandosAndroid`) e o "abrir já na tela"
   (`AbrirAppComAcao`), cada resultado com o seu caminho;
4. o erro do Android diz onde parou: app não encontrado para em achar o alvo,
   recusa ao abrir para em abrir;
5. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
CORE = LIB / "core"
SERVICOS = LIB / "services"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


def trecho_de(execucao: str, inicio: str, fim: str) -> str:
    i = execucao.find(inicio)
    if i < 0:
        return ""
    j = execucao.find(fim, i + len(inicio))
    return execucao[i:j] if j > i else execucao[i:]


def contrato_dos_planos() -> None:
    execucao = ler(CORE / "execucao.dart")
    if not execucao:
        return

    for marca in ("static PlanoDeExecucao musica(",
                  "static PlanoDeExecucao rota(",
                  "static PlanoDeExecucao abrirApp("):
        exigir(marca in execucao, f"execucao.dart sem «{marca}»")

    musica = trecho_de(execucao, "static PlanoDeExecucao musica(",
                       "static PlanoDeExecucao rota(")
    exigir("soLeitura" in musica,
           "o plano da música não distingue ler o que toca de mudar o player")
    # O toque na música só existe quando o app não confirma a busca (bloco 181).
    exigir("bool tocar = false" in musica and "if (tocar)" in musica,
           "o toque da música precisa ser opcional e nascido desligado")
    # Só leitura não abre nada; é o próprio código que decide, não o texto.
    exigir("if (soLeitura)" in musica,
           "o plano da música não separa o caminho de leitura")
    leitura = trecho_de(musica, "if (soLeitura)", "final faixa")
    exigir("Etapa.abrir" not in leitura,
           "ler o que está tocando não abre app nenhum")

    rota = trecho_de(execucao, "static PlanoDeExecucao rota(",
                     "static PlanoDeExecucao abrirApp(")
    # O bloco 181 prevê tocar em «Iniciar» quando o app de navegação pede.
    exigir("Etapa.tocar" in rota, "rota precisa prever o toque em «Iniciar»")
    exigir("Etapa.acharAlvo" in rota, "rota deveria resolver o destino antes")
    exigir("Etapa.verificarEfeito" in rota,
           "rota deveria confirmar que o app de navegação aceitou")

    abrir = trecho_de(execucao, "static PlanoDeExecucao abrirApp(", "class Execucao")
    exigir("Etapa.tocar" not in abrir, "abrir app não é toque de tela")
    ordem = ["Etapa.preparar", "Etapa.acharAlvo", "Etapa.abrir",
             "Etapa.verificarEfeito", "Etapa.relatar"]
    posicoes = [abrir.find(m) for m in ordem]
    exigir(all(p >= 0 for p in posicoes) and posicoes == sorted(posicoes),
           f"ordem do plano de abrir app inesperada: {posicoes}")


def contrato_das_tarefas() -> None:
    tarefas = ler(SERVICOS / "tarefas_da_voz.dart")
    if not tarefas:
        return

    for marca in ("PlanoDeExecucao.musica(", "PlanoDeExecucao.rota(",
                  "_planoDeMidia(", "soLeitura: true", "soLeitura: soLeitura",
                  "app: rota.app.rotulo"):
        exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

    exigir(tarefas.count("PlanoDeExecucao.musica(") >= 2,
           "música deveria passar pela máquina nos dois caminhos "
           "(mídia e controles do Spotify)")

    # A recusa local de enfileirar também conta o caminho.
    enfileirar = trecho_de(tarefas, "case TipoDeMidia.enfileirar:", "/// Plano da música")
    exigir("caminho: execucao.caminho" in enfileirar,
           "a recusa de enfileirar não devolve o caminho")
    exigir("Etapa.preparar" in enfileirar,
           "a recusa de enfileirar deveria parar em preparar")

    rota = trecho_de(tarefas, "final rota = interpretarRota(", "final musica =")
    exigir("_rota(rota, texto)" in rota, "a rota não chama o fluxo próprio")
    fluxo_rota = trecho_de(tarefas, "Future<ResultadoTarefa> _rota(", "void _registrarEfeitoDaRota(")
    exigir("final execucao = Execucao(" in fluxo_rota and
           "PlanoDeExecucao.rota(" in fluxo_rota and
           "execucao.concluir(Etapa.preparar)" in fluxo_rota,
           "o fluxo da rota não entrega a execução ao plano")


def contrato_da_abertura() -> None:
    comandos = ler(SERVICOS / "comandos_android_service.dart")
    if comandos:
        for marca in ("import '../core/execucao.dart';",
                      "PlanoDeExecucao.abrirApp(nome: comando.nome)",
                      "concluir(Etapa.preparar)", "concluirTudo()",
                      "this.caminho = ''", "caminho: execucao?.caminho ?? ''"):
            exigir(marca in comandos, f"comandos_android_service.dart sem «{marca}»")
        exigir("'app_nao_encontrado'" in comandos and "'sem_app'" in comandos,
               "o erro de app não encontrado não é separado do erro de abrir")
        exigir("Etapa.acharAlvo : Etapa.abrir" in comandos,
               "o código do erro do Android não escolhe a etapa da falha")

    abrir_app = ler(SERVICOS / "abrir_app.dart")
    if abrir_app:
        for marca in ("import '../core/execucao.dart';",
                      "PlanoDeExecucao.abrirApp(",
                      "this.caminho = ''", "concluirTudo()",
                      "caminho: execucao.caminho"):
            exigir(marca in abrir_app, f"abrir_app.dart sem «{marca}»")
        exigir("execucao.falharEm(" in abrir_app,
               "abrir_app.dart não registra a falha na máquina")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "execucao_test.dart"
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("PlanoDeExecucao.musica(", "PlanoDeExecucao.rota(",
                      "PlanoDeExecucao.abrirApp(", "soLeitura",
                      "concluirTudo"):
            exigir(termo in texto, f"execucao_test.dart sem «{termo}»")

    tarefas = APP / "test" / "tarefas_execucao_test.dart"
    if tarefas.is_file():
        texto = tarefas.read_text(encoding="utf-8")
        for termo in ("o que está tocando?", "toca a playlist rock nacional",
                      "enfileira Legião Urbana", "me leva até o mercado municipal",
                      "AbrirAppComAcao.executar("):
            exigir(termo in texto, f"tarefas_execucao_test.dart sem «{termo}»")

    comandos = APP / "test" / "comandos_execucao_test.dart"
    if comandos.is_file():
        texto = comandos.read_text(encoding="utf-8")
        for termo in ("abre o whatsapp", "app_nao_encontrado", "app_falhou",
                      "caminho"):
            exigir(termo in texto, f"comandos_execucao_test.dart sem «{termo}»")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_148.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Plano de música", "Plano de rota", "Abertura de app"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-08_148-execucao-musica-rota-e-app.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("música", "rota", "abertura de app", "Fase 1"):
            exigir(termo in texto, f"relatório 148 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_dos_planos()
    contrato_das_tarefas()
    contrato_da_abertura()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 148: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 148 — máquina de estados também em música, rota e "
          "abertura de app.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
