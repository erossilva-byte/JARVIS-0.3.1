#!/usr/bin/env python3
"""Contrato do bloco 147 — máquina de estados de execução única (Fase 1).

O que este contrato prende, sem aparelho:

1. existe `core/execucao.dart` com as sete etapas na ordem do roteiro
   (preparar, achar alvo, abrir, conferir, tocar, verificar efeito, relatar);
2. a execução anda em ordem: `concluir` só aceita a próxima etapa, e sucesso só
   existe com o efeito verificado e o relato cumprido;
3. ligação e mensagem têm plano próprio, e a ligação não inventa a etapa de
   toque (quem disca é o Android);
4. `tarefas_da_voz.dart` usa a máquina nos dois caminhos e conta no resultado
   em que etapa parou quando falha;
5. o caso "abriu a conversa mas não enviou" não conta como efeito verificado;
6. os testes (Dart puro e Flutter) existem e estão registrados, e este contrato
   roda em `npm run test:all`.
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


ETAPAS = [
    "preparar",
    "acharAlvo",
    "abrir",
    "conferir",
    "tocar",
    "verificarEfeito",
    "relatar",
]


def contrato_da_maquina() -> None:
    execucao = ler(CORE / "execucao.dart")
    if not execucao:
        return

    inicio = execucao.find("enum Etapa {")
    fim = execucao.find("}", inicio)
    corpo = execucao[inicio:fim] if inicio >= 0 and fim > inicio else ""
    nomes = re.findall(r"(?m)^\s+([a-zA-Z]+),$", corpo)
    exigir(nomes == ETAPAS,
           f"enum Etapa fora da ordem do roteiro: {nomes}")

    for marca in ("class PlanoDeExecucao", "static PlanoDeExecucao ligacao(",
                  "static PlanoDeExecucao mensagem(", "class Execucao",
                  "bool concluir(", "bool falharEm(", "String get caminho",
                  "String get resumo", "bool get efeitoVerificado",
                  "bool get podeRelatarSucesso", "String rotuloDaEtapa("):
        exigir(marca in execucao, f"execucao.dart sem «{marca}»")

    # O efeito verificado é a única base do sucesso.
    regra = execucao.find("bool get efeitoVerificado")
    trecho = execucao[regra:regra + 300] if regra >= 0 else ""
    exigir("Etapa.verificarEfeito" in trecho,
           "efeitoVerificado não depende de verificar o efeito")
    exigir("!falhou" in trecho,
           "execução falhada não pode ter efeito verificado")

    regra = execucao.find("bool get podeRelatarSucesso")
    trecho = execucao[regra:regra + 200] if regra >= 0 else ""
    exigir("efeitoVerificado" in trecho and "Etapa.relatar" in trecho,
           "podeRelatarSucesso não exige efeito verificado e relato")

    # Pular etapa é recusado, e a recusa não muda o caminho.
    regra = execucao.find("bool concluir(")
    trecho = execucao[regra:regra + 500] if regra >= 0 else ""
    exigir("if (etapa != null && etapa != esperada) return false;" in trecho,
           "concluir aceita etapa fora de ordem")
    exigir("return false" in trecho, "concluir não recusa avanço inválido")

    # Ligação sem toque; número já dito não procura contato.
    plano = execucao.find("static PlanoDeExecucao ligacao(")
    trecho = execucao[plano:execucao.find("static PlanoDeExecucao mensagem(", plano)]
    exigir("Etapa.tocar" not in trecho,
           "o plano de ligação inventa uma etapa de toque")
    exigir("procurarContato" in trecho,
           "o plano de ligação não distingue contato de número já dito")
    exigir("Etapa.verificarEfeito" in trecho,
           "o plano de ligação não verifica a chamada")

    plano = execucao.find("static PlanoDeExecucao mensagem(")
    trecho = execucao[plano:execucao.find("class Execucao", plano)]
    for marca in ("porNotificacao", "Etapa.conferir", "Etapa.tocar",
                  "Etapa.verificarEfeito", "Etapa.relatar"):
        exigir(marca in trecho, f"o plano de mensagem não tem «{marca}»")


def contrato_do_uso() -> None:
    tarefas = ler(SERVICOS / "tarefas_da_voz.dart")
    if not tarefas:
        return

    for marca in ("import '../core/execucao.dart';",
                  "PlanoDeExecucao.ligacao(",
                  "PlanoDeExecucao.mensagem(",
                  "Execucao? execucao",
                  "execucao?.concluir(Etapa.preparar)",
                  "_registrarEfeito(",
                  "execucao?.falharEm(motivo)",
                  "caminho: execucao?.caminho ?? ''",
                  "this.caminho = ''",
                  "porNotificacao: true",
                  "porNotificacao: false"):
        exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

    # Ligação e mensagem criam a execução e marcam cada etapa (os blocos 182 e
    # 189 trocaram o _rodar por um fluxo próprio, mas a máquina continua).
    exigir("final execucao = Execucao(\n        PlanoDeExecucao.ligacao(" in tarefas,
           "a ligação não cria a execução do plano")
    exigir("final execucao = _planoDeMensagem(pedido, porNotificacao: false);\n    execucao.concluir(Etapa.preparar);" in tarefas,
           "a mensagem não cria a execução do plano")
    exigir("execucao.concluir(Etapa.preparar);\n    try {\n      final resultado = await _aparelho.ligar(" in tarefas,
           "a ligação não entrega a execução ao fluxo")

    # "Abriu mas não enviou" não vira sucesso verificado.
    pendencia = tarefas.find("String? _pendenciaDoResultado(")
    trecho = tarefas[pendencia:pendencia + 400] if pendencia >= 0 else ""
    exigir("'enviado'" in trecho,
           "a pendência do envio não confere a chave `enviado` do Android")
    exigir("não confirmou o envio" in trecho,
           "a pendência do envio não é dita em palavras")
    exigir(tarefas.find("execucao.falharEm(pendencia") > 0,
           "a pendência do envio não registra falha antes do toque")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "execucao_test.dart"
    exigir(puro.is_file(), "tool/execucao_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("Etapa.values", "podeRelatarSucesso", "concluir(",
                      "falharEm(", "PlanoDeExecucao.ligacao(",
                      "PlanoDeExecucao.mensagem("):
            exigir(termo in texto, f"execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/execucao_test.dart" in nucleo,
           "tool/execucao_test.dart não está registrado em tests/test_dart_core.py")

    servico = APP / "test" / "tarefas_execucao_test.dart"
    exigir(servico.is_file(), "test/tarefas_execucao_test.dart não existe")
    if servico.is_file():
        texto = servico.read_text(encoding="utf-8")
        for termo in ("liga para a Ana", "manda mensagem para a Ana",
                      "caminho", "tocar (parou)"):
            exigir(termo in texto, f"tarefas_execucao_test.dart sem «{termo}»")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_147.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        exigir("execucao.dart" in inventario,
               "o inventário de funções não registra a máquina de estados")
        exigir("máquina de estados" in inventario,
               "o inventário não explica o que a máquina de estados garante")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-08_147-maquina-de-estados-de-execucao.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("máquina de estados", "Fase 1", "verificarEfeito",
                      "tarefas_da_voz.dart"):
            exigir(termo in texto, f"relatório 147 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_da_maquina()
    contrato_do_uso()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 147: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 147 — máquina de estados de execução única, ligação e "
          "mensagem com efeito conferido antes do relato.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
