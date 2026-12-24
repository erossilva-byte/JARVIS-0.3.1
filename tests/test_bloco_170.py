#!/usr/bin/env python3
"""Contrato do bloco 170 — Fase 7: ponte de túnel com HMAC por comando.

O que este contrato prende:

1. a ponte reconhece a faixa do Tailscale e os nomes `*.ts.net`, sem aceitar
   mais nada fora da LAN (`core/ponte_remota.dart`);
2. a chave vem do token, e a assinatura cobre id, hora, ação e tela, em
   mensagem canônica, comparada em tempo constante;
3. o comando do túnel só passa no protocolo `jarvis/3` e com assinatura; na LAN
   o protocolo 2 continua valendo (`core/comando_remoto.dart`,
   `validarComandoNaPonte`);
4. o servidor do celular só aceita o túnel com o interruptor ligado e exige a
   assinatura nesse caminho (`services/pareamento_service.dart`);
5. a tela do pareamento tem o interruptor, com o limite do PC dito
   (`services/ponte_remota_card.dart`, `pareamento_page.dart`);
6. os testes existem, estão registrados, e este contrato roda em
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
    nucleo = ler(LIB / "core" / "ponte_remota.dart")
    if not nucleo:
        return

    for marca in (
        "const protocoloDaPonte = 'jarvis/3'",
        "const recursoPonte = 'ponte'",
        "enum CaminhoDaPonte",
        "CaminhoDaPonte? classificacaoDoHost(String host)",
        "bool enderecoDeTunel(String host)",
        "bool enderecoAceitoNaPonte(String host, {required bool permitirTunel})",
        "String chaveDaPonte(String token)",
        "String mensagemAssinada({",
        "String assinarComando({",
        "bool assinaturaConfere(Object? dados, {required String chave})",
        "Map<String, Object?> negociacaoDaPonte({required bool comando})",
        "ValidacaoDeComando validarComandoNaPonte(",
        "partes[0] == 100 && partes[1] >= 64 && partes[1] <= 127",
        "h.endsWith('.ts.net')",
        "iguaisEmTempoConstante(esperada, assinatura)",
        "Assinatura ausente ou inválida: comando recusado.",
        "codigoHttp: 401",
    ):
        exigir(marca in nucleo, f"core/ponte_remota.dart sem «{marca}»")

    exigir("'järvis'".lower() not in nucleo.lower(),
           "o núcleo não deve inventar protocolo")


def contrato_do_comando() -> None:
    comando = ler(LIB / "core" / "comando_remoto.dart")
    if comando:
        for marca in (
            "String protocoloEsperado = protocoloAtual",
            "if (protocolo != protocoloEsperado) {",
            "bruto == 'jarvis/3'",
        ):
            exigir(marca in comando, f"comando_remoto.dart sem «{marca}»")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "pareamento_service.dart")
    if servico:
        for marca in (
            "import '../core/ponte_remota.dart';",
            "bool permitirTunel = false;",
            "final daRedeLocal = enderecoDaRedeLocal(remoto);",
            "final doTunel = permitirTunel && enderecoDeTunel(remoto);",
            "validarComandoNaPonte(",
            "chaveDaPonte: registro == null ? null : chaveDaPonte(registro!.token)",
            "exigirAssinatura: doTunel",
            "negociacaoDaPonte(comando: executarComando != null)",
        ):
            exigir(marca in servico, f"pareamento_service.dart sem «{marca}»")

    exigir(servico.find("if (!daRedeLocal && !doTunel)") <
           servico.find("await _info(pedido);"),
           "a recusa de endereço precisa vir antes de atender rota")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "ponte_remota_card.dart")
    if cartao:
        for marca in (
            "class PonteRemotaCard",
            "ValueKey('ponte-remota-card')",
            "ValueKey('ponte-remota-switch')",
            "ValueKey('ponte-remota-resumo')",
            "ValueKey('ponte-remota-limite')",
            "100.64.0.0/10",
            "*.ts.net",
            "HMAC-SHA256",
            "ainda fala jarvis/2",
            "nada executa sem a assinatura",
        ):
            exigir(marca in cartao, f"ponte_remota_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "pareamento_page.dart")
    if pagina:
        for marca in (
            "import 'ponte_remota_card.dart';",
            "PonteRemotaCard(",
            "servico.permitirTunel = ativo",
        ):
            exigir(marca in pagina, f"pareamento_page.dart sem «{marca}»")

    armazenamento = ler(LIB / "services" / "ponte_remota_store.dart")
    if armazenamento:
        for marca in (
            "class PonteRemotaStore",
            "static const String chave = 'jarvis.ponte.tunel'",
            "Future<bool> carregar()",
            "Future<bool> salvar(bool ativo)",
        ):
            exigir(marca in armazenamento,
                   f"ponte_remota_store.dart sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "ponte_remota_test.dart"
    exigir(puro.is_file(), "tool/ponte_remota_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("classificacaoDoHost", "chaveDaPonte", "mensagemAssinada",
                      "assinarComando", "assinaturaConfere",
                      "validarComandoNaPonte", "negociacaoDaPonte",
                      "100.127.255.254"):
            exigir(termo in texto, f"ponte_remota_test.dart sem «{termo}»")

    widget = APP / "test" / "ponte_remota_card_test.dart"
    exigir(widget.is_file(), "test/ponte_remota_card_test.dart não existe")
    if widget.is_file():
        texto = widget.read_text(encoding="utf-8")
        for termo in ("ponte-remota-switch", "jarvis.ponte.tunel",
                      "100.64.0.0/10", "ainda fala jarvis/2"):
            exigir(termo in texto,
                   f"ponte_remota_card_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/ponte_remota_test.dart" in nucleo,
           "o teste da ponte não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_170.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 170", "Ponte de túnel", "PonteRemota",
                      "CaminhoDaPonte", "jarvis.ponte.tunel"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-11_170-ponte-tunel-assinada.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("Tailscale", "HMAC", "jarvis/2", "Limites"):
            exigir(termo in texto, f"relatório 170 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_comando()
    contrato_do_servico()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 170: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 170 — o túnel só entra com o interruptor ligado e comando "
          "assinado; a LAN continua como antes.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
