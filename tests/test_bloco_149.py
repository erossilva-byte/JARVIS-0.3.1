#!/usr/bin/env python3
"""Contrato do bloco 149 — Fase 2: entender de vários modos.

O que este contrato prende, sem aparelho:

1. existe normalização fonética no dicionário (`VariantesFoneticas`), aplicada
   numa segunda passada do reconhecedor — quem já casava não muda de resultado;
2. a distância de edição é uma letra, só para nome com pelo menos três letras e
   mesma primeira letra (nunca chute em nome curto ou diferente);
3. o nome dito é corrigido pelo apelido ensinado antes de ligar ou mandar
   mensagem, e sem certeza fica o que foi dito;
4. frase fora do léxico com verbo de ação e nome conhecido vira pergunta
   ("Quis dizer ligar para Bia?") em vez de gastar provedor;
5. negação e correção ("não, cancela", "errado, era pra Ana", "de novo") têm
   leitura própria em `core/entendimento.dart`;
6. o catálogo do mapa da voz nasce do léxico (`Lexico.exemplo`), sem lista
   paralela de verbos;
7. os testes existem, estão registrados, e este contrato roda em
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


def contrato_da_fonetica() -> None:
    lexico = ler(CORE / "lexico.dart")
    if not lexico:
        return

    for marca in ("class VariantesFoneticas", "static const Map<String, String> palavras",
                  "static String canonizar(", "static int get total"):
        exigir(marca in lexico, f"lexico.dart sem «{marca}»")

    variantes = re.findall(r"(?m)^\s+'([a-z0-9]+)': '([a-z0-9]+)',$", lexico)
    exigir(len(variantes) >= 40,
           f"o mapa de variantes tem só {len(variantes)} palavras")
    # Toda variante precisa apontar para uma palavra que a tabela usa; senão a
    # segunda passada troca uma forma desconhecida por outra.
    for de, para in variantes:
        exigir(f"'{para}'" in lexico,
               f"variante «{de}» aponta para «{para}», que não aparece no léxico")

    # A segunda passada é aditiva: primeiro tenta o texto normal, depois o
    # canonizado.
    exigir("final direto = _reconhecer(limpo);" in lexico,
           "o reconhecedor não tenta o texto normal antes do canonizado")
    exigir("if (canonico == limpo) return null;" in lexico,
           "o reconhecedor canoniza sem comparar com o texto original")
    exigir("static Reconhecimento? _reconhecer(String limpo)" in lexico,
           "o reconhecedor não separa a passada da regra")


def contrato_do_entendimento() -> None:
    entendimento = ler(CORE / "entendimento.dart")
    if not entendimento:
        return

    for marca in ("class DistanciaDeEdicao", "static int entre(",
                  "static bool parecidas(", "class CasadorDeNomes",
                  "static String? casar(", "static String corrigirDestino(",
                  "class SugestaoDePedido", "static Sugestao? sugerir(",
                  "enum TipoDeCorrecao", "Correcao? lerCorrecao("):
        exigir(marca in entendimento, f"entendimento.dart sem «{marca}»")

    # A folga de uma letra não vale para nome curto nem para nome que começa
    # diferente.
    regra = entendimento.find("static bool parecidas(")
    trecho = entendimento[regra:regra + 700] if regra >= 0 else ""
    exigir("menor < 3" in trecho, "nome de menos de três letras ganha folga")
    exigir("de[0] != para[0]" in trecho,
           "nome que começa diferente ganha folga")

    # Sugestão nunca executa nada: só devolve pergunta.
    for pergunta in ("Quis dizer ligar para", "Quis dizer abrir o"):
        exigir(pergunta in entendimento, f"sugestão sem «{pergunta}»")
    exigir("ReconhecedorDeIntencao.reconhecer(texto) != null" in entendimento,
           "a sugestão não respeita o que o léxico já entendeu")

    # Correção: os três tipos, e corrigir antes de cancelar.
    for tipo in ("cancelar", "corrigirDestino", "repetir"):
        exigir(f"  {tipo}," in entendimento, f"TipoDeCorrecao sem «{tipo}»")
    exigir(entendimento.find("era (?:pra|para|pro)") > 0,
           "a correção não reconhece «era pra…»")


def contrato_do_uso() -> None:
    tarefas = ler(SERVICOS / "tarefas_da_voz.dart")
    if tarefas:
        for marca in ("import '../core/entendimento.dart';",
                      "_destinoCorrigido(", "CasadorDeNomes.corrigirDestino(",
                      "SugestaoDePedido.sugerir(", "_sugestao(",
                      "acao: 'sugestão de pedido'"):
            exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")
        exigir(tarefas.count("_destinoCorrigido(") >= 3,
               "ligação e mensagem deveriam corrigir o destino dito")

    mapa = ler(CORE / "mapa_voz.dart")
    if mapa:
        exigir("import 'lexico.dart';" in mapa,
               "o mapa da voz não usa o léxico")
        exigir("List<String> caminhosDaVoz({ModoTatico? modo})" in mapa,
               "o mapa não gera os caminhos a partir do léxico")
        exigir("Lexico.exemploDe(intencao)" in mapa,
               "o mapa não lê os exemplos do léxico")
        exigir("const _outrosCaminhos" not in mapa,
               "o mapa ainda guarda a lista escrita à mão")

    lexico = ler(CORE / "lexico.dart")
    if lexico:
        exigir("static const Map<Intencao, String> exemplo" in lexico,
               "o léxico não tem tabela de exemplos para o mapa")
        intencoes = re.findall(r"(?m)^  ([a-zA-Z]+),$",
                               lexico[lexico.find("enum Intencao {"):lexico.find("}", lexico.find("enum Intencao {"))])
        for intencao in intencoes:
            exigir(f"Intencao.{intencao}:" in lexico,
                   f"intenção {intencao} sem exemplo no léxico")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "entendimento_test.dart"
    exigir(puro.is_file(), "tool/entendimento_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("dificeis.length == 50", "VariantesFoneticas",
                      "DistanciaDeEdicao", "CasadorDeNomes", "SugestaoDePedido",
                      "lerCorrecao", "caminhosDaVoz()"):
            exigir(termo in texto, f"entendimento_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/entendimento_test.dart" in nucleo,
           "o teste do entendimento não está em tests/test_dart_core.py")

    flutter = APP / "test" / "tarefas_execucao_test.dart"
    if flutter.is_file():
        texto = flutter.read_text(encoding="utf-8")
        for termo in ("apelidosSalvos", "liga para a Bias", "Bia",
                      "Quis dizer ligar para Bia?"):
            exigir(termo in texto, f"tarefas_execucao_test.dart sem «{termo}»")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_149.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Variantes fonéticas", "Distância de uma letra",
                      "Sugestão de pedido", "Negação e correção"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-08_149-entender-de-varios-modos.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("Fase 2", "50 frases", "distância", "sugestão", "mapa da voz"):
            exigir(termo in texto, f"relatório 149 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_da_fonetica()
    contrato_do_entendimento()
    contrato_do_uso()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 149: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 149 — Fase 2: variantes fonéticas, distância de uma letra, "
          "sugestão determinística, correção e mapa gerado do léxico.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
