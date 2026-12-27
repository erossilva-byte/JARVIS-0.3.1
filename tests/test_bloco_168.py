"""Bloco 168 — Fase 6: administração ampliada e ecossistema.

O que este teste prende:

1. o núcleo `administracao.dart` é Dart puro e cobre, em ordem de risco:
   arquivos e notas (pastas autorizadas, pesquisa e resumo), agenda e e-mail
   (respostas em lote com revisão item a item), PC conectado (transferência de
   tarefa assinada e com prazo), casa e rotinas (cenas só depois do “sim”),
   plugins e habilidades (declarativos, com escopos permitidos) e modelo local
   opcional (escolha honesta entre local e nuvem);
2. a regra de ouro vale aqui: ler/resumir/pesquisar roda; mudar ou apagar algo
   de terceiros exige confirmação; comprar, pagar, transferir dinheiro, assinar
   contrato e gravar áudio contínuo para a nuvem ficam bloqueados;
3. nada no núcleo envia e-mail, mensagem ou comando: o lote só prepara, a cena
   só executa com `confirmado: true` e a pasta fora da lista é recusada;
4. há teste Dart puro, aliases e o contrato roda no `test:all`, na versão 3.7.0.
"""

from __future__ import annotations

from _versao import atual, pelo_menos

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
TOOL = FLUTTER / "tool"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Núcleo puro da administração ampliada. ----------------------------------
nucleo = ler(LIB / "core" / "administracao.dart")
for proibido in ("package:flutter", "dart:io", "package:http", "dart:html"):
    exigir(proibido not in nucleo, f"administracao.dart não é puro: {proibido}")
for termo in (
    "enum NivelRisco",
    "enum AreaAdministracao",
    "class PedidoAdministracao",
    "classificarPedido(String descricao)",
    "podeExecutarPedido(",
    "class PastaAutorizada",
    "normalizarCaminho(",
    "caminhoEmPasta(",
    "validarAcessoArquivo(",
    "PermissaoPasta",
    "class NotaLocal",
    "validarNota(",
    "resumirNota(",
    "pesquisarNotas(",
    "class SugestaoOrganizacao",
    "sugerirOrganizacao(",
    "class ItemLoteResposta",
    "class LoteRespostas",
    "criarLoteRespostas(",
    "revisarItemLote(",
    "aprovarItemLote(",
    "rejeitarItemLote(",
    "prepararLoteRespostas(",
    "class PreparacaoLote",
    "podePreparar",
    "Nada é enviado sem o seu “sim”.",
    "lotesDeJson(",
    "jsonDeLotes(",
    "class TransferenciaTarefa",
    "assinaturaDeTransferencia(",
    "criarTransferenciaTarefa(",
    "conferirTransferencia(",
    "validadeTransferenciaMinutos",
    "class CenaCasa",
    "class AcaoCasa",
    "validarCenaCasa(",
    "cenasQueCasam(",
    "executarCenaCasa(",
    "aguardando_confirmacao",
    "class PluginHabilidade",
    "escoposPluginPermitidos",
    "validarPlugin(",
    "registrarPlugin(",
    "pluginPodeAcessar(",
    "class PoliticaModeloLocal",
    "decidirMotorResposta(",
    "MotorResposta.local",
    "MotorResposta.nuvem",
    "MotorResposta.nenhum",
    "comprar",
    "pagar",
    "transferir dinheiro",
    "assinar contrato",
    "áudio contínuo",
    "Nada aqui executa nem envia",
):
    exigir(termo in nucleo, f"administracao.dart sem {termo!r}")

# Nada de envio no núcleo: o lote só prepara, a cena só executa com confirmação.
for proibido in ("messages/send", "drafts/send", "gmail.send",
                 "enviarEmail(", "enviarMensagem(", "HttpClient"):
    exigir(proibido not in nucleo,
           f"administracao.dart tem caminho proibido: {proibido}")
exigir("if (!confirmado)" in nucleo,
       "executarCenaCasa precisa recusar sem confirmação")
exigir("if (item.destinatario.trim().isEmpty)" in nucleo
       or "destinatario.trim().isEmpty" in nucleo,
       "lote precisa validar destinatário")

# 2. Aliases reexportam o núcleo. --------------------------------------------
for alias in ("administracao_ampliada.dart", "ecossistema.dart",
              "respostas_lote.dart"):
    caminho = LIB / "core" / alias
    exigir(caminho.is_file(), f"falta o alias {alias}")
    exigir("export 'administracao.dart';" in ler(caminho),
           f"{alias} não reexporta o núcleo")

# 3. Teste Dart puro. ---------------------------------------------------------
puro = ler(TOOL / "administracao_test.dart")
for termo in (
    "classificarPedido(",
    "validarAcessoArquivo(",
    "pesquisarNotas(",
    "sugerirOrganizacao(",
    "prepararLoteRespostas(",
    "criarTransferenciaTarefa(",
    "conferirTransferencia(",
    "executarCenaCasa(",
    "registrarPlugin(",
    "pluginPodeAcessar(",
    "decidirMotorResposta(",
    "aguardando_confirmacao",
    "Nada é enviado",
):
    exigir(termo in puro, f"tool/administracao_test.dart sem {termo!r}")

# 4. Versão 3.7.0 e esteira. --------------------------------------------------
version, code = atual()
versao = json.loads(ler(RAIZ / "VERSAO.json"))
exigir(versao.get("version") == version, "VERSAO.json fora da versão vigente")
exigir(versao.get("versao") == version, "campo 'versao' divergente no VERSAO.json")
exigir(versao.get("versionCode") == code and code >= 307000, "versionCode fora da versão vigente")
pubspec = ler(FLUTTER / "pubspec.yaml")
exigir(pelo_menos(pubspec), "pubspec.yaml abaixo da versão mínima do bloco")
pacote = json.loads(ler(RAIZ / "package.json"))
exigir(pacote.get("version") == version, "package.json fora da versão vigente")
exigir(("const VERSAO_APP = '%s'" % version) in ler(RAIZ / "app.js"),
       "app.js com VERSAO_APP antigo")
changelog = ler(RAIZ / "CHANGELOG.md")
exigir(changelog.lstrip().startswith("## " + version),
       "CHANGELOG sem a seção da versão vigente no topo")
exigir(ler(RAIZ / "LEIA-ME.md").startswith("# J.A.R.V.I.S. Nova " + version),
       "LEIA-ME com título fora da versão vigente")

dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/administracao_test.dart" in dart_core,
       "test_dart_core.py não roda o teste puro da administração ampliada")
exigir("tests/test_bloco_168.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_168.py no test:all")

print("ok — bloco 168: administração ampliada e ecossistema "
      "(pastas, lote revisado, PC assinado, cenas, plugins, modelo local)")
