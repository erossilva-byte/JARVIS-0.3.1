#!/usr/bin/env python3
"""Contrato do bloco 151 — Fase 5: modo ULTRON.

O que este contrato prende, sem aparelho:

1. as duas personas existem em Dart puro com nome, cor, timbre, ID de voz,
   palavra de ativação, diretiva e textos de interface (`core/persona.dart`);
2. o ULTRON responde mais curto e tem tratamento proibido explícito
   ("senhor", "mestre", "patrão"), com uma correção de texto como rede;
3. a troca tem plano de takeover de 2,5 a 4 s, fases, botão de pular e a regra
   de que memória nunca é apagada (`core/troca_persona.dart`);
4. os gatilhos da voz são estreitos: "modo Ultron" troca, "o que é o Ultron?"
   não troca;
5. há duas chaves de voz (principal e do ULTRON), com ordem por persona e
   rotação em 402/429 antes de cair para a voz local (`core/rotacao_voz.dart`);
6. a ponte fala com duas chaves, diz qual foi usada e tem campos de ID/chave do
   ULTRON na tela de voz externa;
7. "modo ultron"/"volta jarvis" na conversa troca a persona, grava a escolha e
   responde com a linha do takeover; a diretiva da persona entra no prompt;
8. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
"""

from __future__ import annotations

import json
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


def contrato_da_persona() -> None:
    persona = ler(CORE / "persona.dart")
    if not persona:
        return

    for marca in (
        "enum Persona",
        "class TextosDaPersona",
        "class PersonaAtiva",
        "final String nome;",
        "final int cor;",
        "final String timbre;",
        "final String vozId;",
        "final String palavraDeAtivacao;",
        "final int limiteDePalavras;",
        "final TextosDaPersona textos;",
        "List<String> get tratamentosProibidos",
        "String get diretiva",
        "String get diretivaCompleta",
        "String corrigirTratamento(",
        "bool contemTratamentoProibido(",
    ):
        exigir(marca in persona, f"core/persona.dart sem «{marca}»")

    exigir("0xFF3E8FBF" in persona, "falta o azul do JARVIS")
    exigir("0xFFD92332" in persona, "falta o vermelho do ULTRON")
    exigir("'grave'" in persona, "falta o timbre grave do JARVIS")
    exigir("'rapida'" in persona, "falta o timbre seco/rápido do ULTRON")

    # ULTRON: mais curto e sem os tratamentos do roteiro.
    trecho_ultron = persona[persona.find("ultron("):persona.find("const Persona({")]
    exigir("limiteDePalavras: 90" in trecho_ultron,
           "o ULTRON deveria ter teto curto de palavras")
    exigir("'senhor'" in persona and "'mestre'" in persona and "'patrão'" in persona,
           "a lista de tratamentos proibidos não cobre senhor/mestre/patrão")

    # Textos de interface numa fonte só.
    for campo in ("nomeApp", "saudacao", "subtitulo", "placeholderConversa",
                  "notificacaoServico", "palavraDeAtivacao", "erroSemChave",
                  "erroDeVoz", "despedida", "rotuloModo", "rotuloPilula"):
        exigir(f"this.{campo}" in persona,
               f"TextosDaPersona sem o campo «{campo}»")

    # Persona ativa global, sem cópia espalhada.
    exigir("static Persona get atual" in persona,
           "PersonaAtiva sem leitura da persona atual")
    exigir("static void definir(Persona persona)" in persona,
           "PersonaAtiva sem definir()")
    exigir("static void reiniciarParaTeste()" in persona,
           "PersonaAtiva sem reinício para teste")

    # Correção de tratamento usa replaceAllMapped (replaceAll não expande $1).
    exigir("replaceAllMapped(" in persona,
           "a correção de tratamento precisa de replaceAllMapped")


def contrato_da_troca() -> None:
    troca = ler(CORE / "troca_persona.dart")
    if not troca:
        return

    for marca in (
        "enum OrigemDaTroca",
        "class SomDaTroca",
        "class PlanoDeTroca",
        "class GatilhoDePersona",
        "class TrocaDePersona",
        "static const Duration duracaoMinima = Duration(milliseconds: 2500);",
        "static const Duration duracaoMaxima = Duration(seconds: 4);",
        "bool get podePular => true;",
        "bool get preservaMemoria => true;",
        "static const bool preservaMemoria = true;",
    ):
        exigir(marca in troca, f"core/troca_persona.dart sem «{marca}»")

    # As falas do roteiro, palavra por palavra.
    exigir("J.A.R.V.I.S. não está mais no comando. Eu assumi." in troca,
           "falta a linha do takeover para o ULTRON")
    exigir("Recuperei o controle do sistema." in troca,
           "falta a linha da volta ao JARVIS")
    exigir("Todos os módulos estão sob meu" in troca,
           "a linha da volta ao JARVIS está incompleta")

    # A ordem dos sons e a honestidade dos que faltam.
    exigir("'sfx_mode_switch.wav'" in troca, "falta o som de troca")
    exigir("'sfx_jarvis_takeover.wav'" in troca,
           "falta o som de takeover do ULTRON")
    exigir("sonsPendentes" in troca,
           "o plano não diz quais sons ainda faltam no aparelho")

    # Gatilhos: as ordens do roteiro e a guarda contra pergunta.
    for gatilho in ("modo", "ultron", "assuma", "volta", "jarvis"):
        exigir(gatilho in troca, f"gatilhos sem «{gatilho}»")
    exigir("_pergunta" in troca, "não há guarda contra pergunta")
    exigir("(o que|quem|como|por que|porque|quando|onde)" in troca,
           "a guarda não cobre as perguntas comuns")

    for metodo in ("PlanoDeTroca? ler(", "PlanoDeTroca? iniciar(",
                   "PlanoDeTroca? concluir()", "PlanoDeTroca? pular()",
                   "void cancelar()"):
        exigir(metodo in troca, f"TrocaDePersona sem «{metodo}»")


def contrato_das_chaves() -> None:
    rotacao = ler(CORE / "rotacao_voz.dart")
    if not rotacao:
        return

    for marca in (
        "class ChavesDeVoz",
        "static const String nomePrincipal = 'vozExterna';",
        "static const String nomeSecundaria = 'vozExternaUltron';",
        "class RotacaoDeVoz",
        "static bool erroDeCota(int status) => status == 402 || status == 429;",
        "String chaveDeCacheDaFala(",
        "static const String cache = 'cache';",
    ):
        exigir(marca in rotacao, f"core/rotacao_voz.dart sem «{marca}»")

    # O JARVIS não herda a cota do ULTRON; o ULTRON usa a dele e depois a principal.
    exigir("if (persona == Persona.jarvis)" in rotacao,
           "a ordem das chaves não separa o JARVIS")
    exigir("if (secundaria) nomeSecundaria," in rotacao,
           "o ULTRON não tenta a chave dele primeiro")
    exigir("if (principal) nomePrincipal," in rotacao,
           "o ULTRON não cai para a chave principal")


def contrato_da_ponte() -> None:
    servico = ler(SERVICOS / "voz_externa_service.dart")
    if not servico:
        return

    for marca in (
        "const chaveSegredoVozUltron = 'vozExternaUltron';",
        "Future<String?> lerChaveUltron()",
        "Future<void> gravarChaveUltron(String chave)",
        "abstract interface class VozExternaUltronStore",
        "Future<String> idDaPersona(Persona persona)",
        "RotacaoDeVoz.erroDeCota(resposta.statusCode)",
        "rotacao.proxima();",
        "final String qualChave;",
        "static bool prontaPara(Persona persona)",
        "Future<ResultadoVozExterna> gerar(String texto, {Persona? persona})",
    ):
        exigir(marca in servico, f"voz_externa_service.dart sem «{marca}»")

    fala = ler(SERVICOS / "fala_jarvis.dart")
    if fala:
        exigir("VozExternaConfig.prontaPara(PersonaAtiva.atual)" in fala,
               "a fala não consulta a chave da persona em vigor")

    pagina = ler(SERVICOS / "voz_externa_page.dart")
    if pagina:
        for marca in ("voz-ultron-id-campo", "voz-ultron-chave-campo",
                      "Salvar chave do ULTRON", "gravarChaveUltron",
                      "temChaveUltron"):
            exigir(marca in pagina, f"voz_externa_page.dart sem «{marca}»")


def contrato_do_uso() -> None:
    conversa = ler(SERVICOS / "voice_conversation_page.dart")
    if conversa:
        for marca in ("TrocaDePersona()", "troca.ler(texto)",
                      "TakeoverPage(plano: plano)", "troca.concluir()",
                      "PersonaService().gravar(plano.para)",
                      "'modo ${plano.para.curto.toLowerCase()}'",
                      "PersonaAtiva.atual.diretivaCompleta"):
            exigir(marca in conversa, f"a conversa não usa «{marca}»")

    principal = ler(LIB / "main.dart")
    if principal:
        exigir(principal.count("PersonaService.carregarAtiva()") == 2,
               "a persona deveria carregar na tela e no motor de fundo")

    backup = ler(CORE / "backup.dart")
    if backup:
        exigir("'jarvis.persona'" in backup,
               "a persona escolhida não entra no backup de preferências")

    persona = ler(CORE / "persona.dart")
    if persona:
        exigir("idVozPadrao" in persona,
               "o JARVIS deveria continuar com o ID de voz padrão")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "persona_test.dart"
    exigir(puro.is_file(), "tool/persona_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("GatilhoDePersona.ler", "PlanoDeTroca.entre",
                      "TrocaDePersona", "corrigirTratamento",
                      "ChavesDeVoz", "RotacaoDeVoz.erroDeCota",
                      "o que é o Ultron?"):
            exigir(termo in texto, f"persona_test.dart sem «{termo}»")

    servico = APP / "test" / "voz_persona_test.dart"
    exigir(servico.is_file(), "test/voz_persona_test.dart não existe")
    if servico.is_file():
        texto = servico.read_text(encoding="utf-8")
        for termo in ("MockClient", "chaveSegredoVozUltron", "402", "429",
                      "Nenhuma das chaves", "prontaPara"):
            exigir(termo in texto, f"voz_persona_test.dart sem «{termo}»")

    conversa = APP / "test" / "conversa_persona_test.dart"
    exigir(conversa.is_file(), "test/conversa_persona_test.dart não existe")
    if conversa.is_file():
        texto = conversa.read_text(encoding="utf-8")
        for termo in ("modo ultron", "volta jarvis", "PersonaAtiva.atual",
                      "o que é o Ultron?"):
            exigir(termo in texto, f"conversa_persona_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/persona_test.dart" in nucleo,
           "o teste das personas não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_151.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 151", "Modo ULTRON", "Dados da persona",
                      "Gatilhos da troca", "Duas chaves de voz"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-08_151-modo-ultron.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("Fase 5", "ULTRON", "takeover", "duas chaves",
                      "tratamento", "gatilhos"):
            exigir(termo in texto, f"relatório 151 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_da_persona()
    contrato_da_troca()
    contrato_das_chaves()
    contrato_da_ponte()
    contrato_do_uso()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 151: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 151 — Fase 5: personas, tratamento do ULTRON, takeover, "
          "gatilhos e rotação das duas chaves de voz.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
