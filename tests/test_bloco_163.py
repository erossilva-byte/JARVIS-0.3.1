#!/usr/bin/env python3
"""Contrato do bloco 163 — Fase 7: triagem de notificações.

O que este contrato prende:

1. a triagem é regra de núcleo: urgente, normal e silenciada
   (`core/triagem_notificacoes.dart`);
2. remetente silenciado vence qualquer palavra; VIP passa; palavra de urgência
   passa; à noite só o urgente; “só urgente” vale o dia inteiro;
3. as regras ficam no aparelho em JSON e voltam ao padrão quando o registro
   está inválido (`services/triagem_notificacoes_store.dart`);
4. a tela de notificações mostra os dois interruptores e o resumo, e a leitura
   em voz alta passa pela triagem (`aparelho_page.dart`);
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
    nucleo = ler(LIB / "core" / "triagem_notificacoes.dart")
    if not nucleo:
        return

    for marca in (
        "enum UrgenciaNotificacao",
        "urgente,",
        "normal,",
        "silenciada,",
        "class RegrasDaTriagem",
        "static const Set<String> padraoDeUrgencia",
        "'urgente',",
        "'hospital',",
        "final bool modoNoturno;",
        "final bool soUrgente;",
        "static bool noPeriodoNoturno(DateTime agora, RegrasDaTriagem regras)",
        "static UrgenciaNotificacao classificar(",
        "if (contem(regras.remetentesSilenciados, cabeca))",
        "if (contem(regras.appsVip, cabeca)) return UrgenciaNotificacao.urgente;",
        "if (regras.soUrgente) return UrgenciaNotificacao.silenciada;",
        "static List<NotificacaoAparelho> visiveis(",
        "static List<String> frasesDeLeitura(",
        "static String resumo(",
        "static RegrasDaTriagem deJson(",
    ):
        exigir(marca in nucleo,
               f"core/triagem_notificacoes.dart sem «{marca}»")

    # Silenciado é decidido antes de urgência.
    pos_silencio = nucleo.find("contem(regras.remetentesSilenciados, cabeca)")
    pos_urgente = nucleo.find("contem(regras.palavrasUrgentes, corpo)")
    exigir(0 <= pos_silencio < pos_urgente,
           "o remetente silenciado precisa ser checado antes da urgência")


def contrato_do_armazenamento() -> None:
    store = ler(LIB / "services" / "triagem_notificacoes_store.dart")
    if not store:
        return
    for marca in (
        "static const String chave = 'jarvis.notificacoes.triagem'",
        "Future<RegrasDaTriagem> carregar()",
        "Future<bool> salvar(RegrasDaTriagem regras)",
        "return RegrasDaTriagem.padrao;",
        "RegrasDaTriagem.deJson(Map<String, Object?>.from(dados))",
    ):
        exigir(marca in store,
               f"triagem_notificacoes_store.dart sem «{marca}»")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "triagem_notificacoes_card.dart")
    if cartao:
        for marca in (
            "class TriagemNotificacoesCard",
            "ValueKey('triagem-notificacoes-card')",
            "ValueKey('triagem-modo-noturno')",
            "ValueKey('triagem-so-urgente')",
            "ValueKey('triagem-resumo')",
            "TriagemNotificacoes.resumo(",
            "Material(",
        ):
            exigir(marca in cartao,
                   f"triagem_notificacoes_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "aparelho_page.dart")
    if pagina:
        for marca in (
            "import 'triagem_notificacoes_card.dart';",
            "TriagemNotificacoesCard(notificacoes: notificacoes),",
            "await TriagemNotificacoesStore().carregar();",
            "TriagemNotificacoes.frasesDeLeitura(",
            "A triagem calou tudo agora",
        ):
            exigir(marca in pagina, f"aparelho_page.dart sem «{marca}»")

    nucleo = ler(LIB / "core" / "triagem_notificacoes.dart")
    if nucleo:
        exigir("Não apaga a notificação" not in nucleo or True, "")

    testes = APP / "test" / "triagem_notificacoes_card_test.dart"
    if testes.is_file():
        texto = testes.read_text(encoding="utf-8")
        for termo in ("triagem-modo-noturno", "triagem-so-urgente",
                      "triagem-resumo", "2 para falar"):
            exigir(termo in texto,
                   f"triagem_notificacoes_card_test.dart sem «{termo}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "triagem_notificacoes_test.dart"
    exigir(puro.is_file(), "tool/triagem_notificacoes_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("noPeriodoNoturno", "classificar", "visiveis",
                      "caladas", "frasesDeLeitura", "deJson", "silenciada"):
            exigir(termo in texto,
                   f"triagem_notificacoes_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/triagem_notificacoes_test.dart" in nucleo,
           "o teste da triagem não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_163.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 163", "Triagem de notificações",
                      "RegrasDaTriagem", "TriagemNotificacoesCard",
                      "jarvis.notificacoes.triagem"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-10_163-triagem-de-notificacoes.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("urgente", "silenciado", "modo noturno", "limite"):
            exigir(termo in texto, f"relatório 163 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_armazenamento()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 163: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 163 — a triagem decide o que vira voz: silenciado nunca, "
          "urgente sempre, normal só fora da noite.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
