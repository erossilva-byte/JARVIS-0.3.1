#!/usr/bin/env python3
"""Contrato do bloco 165 — Fase 7: continuidade da resposta longa.

O que este contrato prende:

1. o resto da fala é regra de núcleo: de onde parou, validade de 20 minutos,
   partes curtas, resumo e JSON (`core/continuidade_resposta.dart`);
2. o pendente fica no aparelho em JSON e expira sozinho
   (`services/continuidade_resposta_store.dart`);
3. a fala guarda o trecho que realmente foi falado e a conversa grava o resto
   (`fala_jarvis.dart`, `voice_conversation_page.dart`);
4. a tela de segundo plano mostra o cartão “continuar de onde parou”, com
   descartar e aviso de voz que não respondeu
   (`services/continuidade_resposta_card.dart`, `segundo_plano_page.dart`);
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
    nucleo = ler(LIB / "core" / "continuidade_resposta.dart")
    if not nucleo:
        return

    for marca in (
        "class RespostaPendente",
        "String get restante",
        "bool get pendente",
        "String get amostra",
        "RespostaPendente comMaisFalado(String trecho)",
        "static RespostaPendente? deJson(",
        "class ContinuidadeDaResposta",
        "static const Duration validade = Duration(minutes: 20)",
        "static const int limiteDaParte = 300",
        "static RespostaPendente? deFala({",
        "static bool viva(",
        "static List<String> emPartes(",
        "static List<String> partesPendentes(",
        "static String resumo(",
    ):
        exigir(marca in nucleo,
               f"core/continuidade_resposta.dart sem «{marca}»")

    # Sem achar o trecho falado no texto, nada é guardado.
    exigir("if (posicao < 0) return null;" in nucleo,
           "o núcleo precisa recusar o pendente quando não acha o trecho falado")
    exigir("RegExp(r'…+\\s*$')" in nucleo,
           "o núcleo precisa aceitar as reticências do recorte de fala")


def contrato_da_fala() -> None:
    fala = ler(LIB / "services" / "fala_jarvis.dart")
    if fala:
        for marca in (
            "String ultimoFalado = '';",
            "ultimoFalado = limpo;",
        ):
            exigir(marca in fala, f"fala_jarvis.dart sem «{marca}»")
        exigir(fala.count("ultimoFalado = limpo;") >= 2,
               "a fala precisa registrar o trecho nas duas formas de falar")

    pagina = ler(LIB / "services" / "voice_conversation_page.dart")
    if pagina:
        for marca in (
            "import '../core/continuidade_resposta.dart';",
            "import 'continuidade_resposta_store.dart';",
            "if (falou) await _guardarContinuidade(texto);",
            "ContinuidadeDaResposta.deFala(",
            "await ContinuidadeRespostaStore().guardar(pendente);",
        ):
            exigir(marca in pagina, f"voice_conversation_page.dart sem «{marca}»")


def contrato_do_armazenamento() -> None:
    store = ler(LIB / "services" / "continuidade_resposta_store.dart")
    if not store:
        return
    for marca in (
        "class ContinuidadeRespostaStore",
        "static const String chave = 'jarvis.resposta.continuidade'",
        "Future<RespostaPendente?> carregar()",
        "Future<bool> guardar(RespostaPendente pendente)",
        "Future<bool> limpar()",
        "ContinuidadeDaResposta.viva(pendente, agora: _agora())",
        "await prefs.remove(chave);",
    ):
        exigir(marca in store,
               f"continuidade_resposta_store.dart sem «{marca}»")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "continuidade_resposta_card.dart")
    if cartao:
        for marca in (
            "class ContinuidadeRespostaCard",
            "ValueKey('continuidade-resposta-card')",
            "ValueKey('continuidade-resumo')",
            "ValueKey('continuidade-texto')",
            "ValueKey('continuidade-continuar')",
            "ValueKey('continuidade-descartar')",
            "ValueKey('continuidade-aviso')",
            "ContinuidadeDaResposta.partesPendentes(",
            "await _store.limpar();",
        ):
            exigir(marca in cartao,
                   f"continuidade_resposta_card.dart sem «{marca}»")
        # Falha de voz não apaga o pendente.
        pos_falha = cartao.find("if (!falou)")
        pos_limpar = cartao.find("await _store.limpar();")
        exigir(0 <= pos_falha < pos_limpar,
               "o cartão precisa sair antes de limpar quando a voz falha")

    pagina = ler(LIB / "services" / "segundo_plano_page.dart")
    if pagina:
        for marca in (
            "import 'continuidade_resposta_card.dart';",
            "const ContinuidadeRespostaCard(),",
        ):
            exigir(marca in pagina, f"segundo_plano_page.dart sem «{marca}»")

    testes = APP / "test" / "continuidade_resposta_card_test.dart"
    if testes.is_file():
        texto = testes.read_text(encoding="utf-8")
        for termo in ("continuidade-continuar", "continuidade-descartar",
                      "continuidade-resumo", "continua guardado"):
            exigir(termo in texto,
                   f"continuidade_resposta_card_test.dart sem «{termo}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "continuidade_resposta_test.dart"
    exigir(puro.is_file(), "tool/continuidade_resposta_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("deFala", "viva", "emPartes", "partesPendentes",
                      "resumo", "comMaisFalado", "deJson", "validade"):
            exigir(termo in texto,
                   f"continuidade_resposta_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/continuidade_resposta_test.dart" in nucleo,
           "o teste da continuidade não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_165.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 165", "Continuidade da resposta",
                      "RespostaPendente", "ContinuidadeRespostaCard",
                      "jarvis.resposta.continuidade"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-10_165-continuidade-da-resposta.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("20 minutos", "partes", "voz", "Limites"):
            exigir(termo in texto, f"relatório 165 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_da_fala()
    contrato_do_armazenamento()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 165: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 165 — a resposta cortada pela fala deixa o resto guardado e "
          "pode continuar de onde parou.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
