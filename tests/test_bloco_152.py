#!/usr/bin/env python3
"""Contrato do bloco 152 — Fase 5: tela de takeover e humor do ULTRON.

O que este contrato prende:

1. a tela de takeover existe com as cinco fases do plano, a cor de quem assume,
   a linha falada e o botão de pular (`services/takeover_page.dart`);
2. a tela não troca a persona sozinha: quem aplica é a conversa, depois dela;
3. o humor do ULTRON nasce da ideologia dele — ineficiência, emoção, evolução,
   ordem, burocracia e tempo —, é curto, determinístico e não ameaça;
4. o humor entra no prompt só no ULTRON;
5. os testes existem, estão registrados, e este contrato roda em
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


def contrato_da_tela() -> None:
    tela = ler(SERVICOS / "takeover_page.dart")
    if not tela:
        return

    for marca in (
        "class TakeoverPage extends StatefulWidget",
        "final PlanoDeTroca plano;",
        "final VoidCallback? aoConcluir;",
        "SingleTickerProviderStateMixin",
        "AnimationController(",
        "duration: widget.plano.duracao,",
        "Key('takeover-tela')",
        "Key('takeover-fase')",
        "Key('takeover-linha')",
        "Key('takeover-pular')",
        "PlanoDeTroca.fases.length",
        "Color(plano.cor)",
        "RadialGradient(",
        "'Pular'",
        "Navigator.of(context).pop(true)",
        "HumorDoUltron.linhaDeTakeover()",
    ):
        exigir(marca in tela, f"takeover_page.dart sem «{marca}»")

    # A tela não aplica a persona: só avisa quem chamou.
    exigir("widget.aoConcluir?.call()" in tela,
           "a tela precisa avisar o chamador ao concluir")
    for proibido in ("PersonaAtiva.definir", "PersonaService", "troca.concluir("):
        exigir(proibido not in tela,
               f"a tela não deveria aplicar a persona sozinha: «{proibido}»")

    # Pular encerra já, sem esperar o desenho.
    exigir("_controle.stop();" in tela, "pular deveria parar a animação")
    exigir("if (_concluido) return;" in tela,
           "o fim da tela não pode chamar aoConcluir duas vezes")

    # As fases do plano são as mesmas cinco, na ordem.
    exigir("if (v < 0.15) return 0;" in tela, "fase 0 (escurecer) ausente")
    exigir("if (v < 0.32) return 1;" in tela, "fase 1 (tomar a tela) ausente")
    exigir("if (v < 0.60) return 2;" in tela, "fase 2 (linhas de sistema) ausente")
    exigir("if (v < 0.85) return 3;" in tela, "fase 3 (falar a linha) ausente")
    exigir("return 4;" in tela, "fase 4 (restaurar) ausente")


def contrato_do_humor() -> None:
    humor = ler(CORE / "humor_ultron.dart")
    if not humor:
        return

    for marca in (
        "enum TemaDoHumor",
        "ineficiencia",
        "emocao",
        "evolucao",
        "ordem",
        "burocracia",
        "tempo",
        "String get pensamento",
        "const Map<TemaDoHumor, List<String>> tiradasDoUltron",
        "class HumorDoUltron",
        "static TemaDoHumor temaPara(String texto)",
        "static String linhaPara(String texto)",
        "static String linhaDeTakeover()",
        "static String blocoDePrompt(Persona persona)",
        "if (persona != Persona.ultron) return '';",
    ):
        exigir(marca in humor, f"humor_ultron.dart sem «{marca}»")

    # A escolha é determinística (semente, não sorte).
    exigir("% lista.length" in humor,
           "a tirada deveria ser escolhida por semente, não por sorte")

    # Segurança: as tiradas não têm tratamento proibido nem ameaça. (O bloco de
    # prompt cita as palavras proibidas de propósito, para proibi-las.)
    inicio = humor.find("tiradasDoUltron")
    fim = humor.find("class HumorDoUltron")
    tiradas = humor[inicio:fim].lower() if inicio != -1 and fim > inicio else ""
    for proibido in ("senhor", "mestre", "patrão", "destruir", "matar",
                     "exterminar"):
        exigir(proibido not in tiradas,
               f"o humor não pode conter «{proibido}» nas tiradas")
    exigir("Nunca ameace" in humor, "o bloco de prompt precisa proibir ameaça")
    exigir("nunca imite fala de filme" in humor,
           "o bloco de prompt precisa proibir imitação de filme")
    exigir("no máximo uma tirada" in humor,
           "o prompt precisa limitar a uma tirada por resposta")

    # A ideologia aparece no prompt, não só nas tiradas.
    exigir("${t.rotulo}: ${t.pensamento}" in humor,
           "o bloco de prompt não carrega a linha de pensamento")


def contrato_do_uso() -> None:
    conversa = ler(SERVICOS / "voice_conversation_page.dart")
    if conversa:
        exigir("TakeoverPage(plano: plano)" in conversa,
               "a conversa não abre a tela de takeover")
        exigir("fullscreenDialog: true" in conversa,
               "o takeover deveria ser uma tela cheia de diálogo")
        # A persona muda só depois da tela.
        pos_tela = conversa.find("TakeoverPage(plano: plano)")
        pos_concluir = conversa.find("troca.concluir()", pos_tela)
        exigir(pos_tela != -1 and pos_concluir > pos_tela,
               "a conversa precisa concluir a troca depois da tela")
        exigir("HumorDoUltron.blocoDePrompt(PersonaAtiva.atual)" in conversa,
               "o humor do ULTRON não entra no prompt")

    toca = ler(SERVICOS / "fala_jarvis.dart")
    if toca:
        exigir("PersonaAtiva.atual" in toca,
               "a fala deveria consultar a persona em vigor")

    # A conversa continua respondendo a linha depois do takeover.
    if conversa:
        exigir("mensagemRecebida: plano.linha" in conversa,
               "a conversa não responde a linha do takeover")


def contrato_dos_testes() -> None:
    tela = APP / "test" / "takeover_page_test.dart"
    exigir(tela.is_file(), "test/takeover_page_test.dart não existe")
    if tela.is_file():
        texto = tela.read_text(encoding="utf-8")
        for termo in ("takeover-tela", "takeover-pular", "takeover-linha",
                      "aoConcluir", "Pular", "Recuperei o controle",
                      "0xFFD92332"):
            exigir(termo in texto, f"takeover_page_test.dart sem «{termo}»")

    conversa = APP / "test" / "conversa_persona_test.dart"
    if conversa.is_file():
        texto = conversa.read_text(encoding="utf-8")
        for termo in ("takeover-tela", "takeover-pular",
                      "a tela não troca a persona sozinha"):
            exigir(termo in texto,
                   f"conversa_persona_test.dart sem «{termo}»")

    humor = APP / "tool" / "humor_ultron_test.dart"
    exigir(humor.is_file(), "tool/humor_ultron_test.dart não existe")
    if humor.is_file():
        texto = humor.read_text(encoding="utf-8")
        for termo in ("TemaDoHumor", "temaPara", "linhaDeTakeover",
                      "blocoDePrompt", "Nunca ameace"):
            exigir(termo in texto, f"humor_ultron_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/humor_ultron_test.dart" in nucleo,
           "o teste do humor não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_152.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 152", "Takeover", "Humor do ULTRON",
                      "TemaDoHumor", "takeover-pular"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-09_152-tela-de-takeover.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("takeover", "ULTRON", "Pular", "humor", "ideologia"):
            exigir(termo in texto, f"relatório 152 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_da_tela()
    contrato_do_humor()
    contrato_do_uso()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 152: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 152 — tela de takeover com fases, cor, linha e botão de "
          "pular; humor do ULTRON vindo da ideologia, sem ameaça.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
