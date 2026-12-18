"""Bloco 141 — M5: a visão da tela e a ação que só sai com o "sim".

Confere, no texto dos arquivos:

1. a leitura da tela vira entendimento (textos, título, ações e impressão
   digital), em Dart puro;
2. o que é arriscado (enviar, apagar, pagar…) é avisado antes, sem bloquear;
3. a confirmação guarda a tela e o prazo: mudou a tela ou passaram 90 segundos,
   o toque não sai;
4. a conversa lê a tela antes de perguntar e confere antes de tocar;
5. tela protegida aponta para a visão com um print, em vez de fingir leitura;
6. testes e documentação registram o M5.

Não executa Dart, Android nem aparelho: é contrato de código.
"""
from __future__ import annotations

from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
CORE = LIB / "core"
SERVICOS = LIB / "services"


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        raise SystemExit(f"FALHOU: {caminho.relative_to(RAIZ)} não encontrado")
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Entendimento da tela, em Dart puro.
vista = ler(CORE / "tela_assistida.dart")
for termo in ("class AcaoNaTela", "class TelaVista", "TelaVista.deElementos",
              "String impressaoDaTela", "List<AcaoNaTela> acoesPropostas",
              "String propostaEmFrase", "String resumoDaTelaVista",
              "const fraseDeVisaoSemTela", "String riscoDaAcao",
              "bool get protegida"):
    exigir(termo in vista, f"tela_assistida.dart sem {termo!r}")
exigir("import 'package:flutter" not in vista,
       "a visão da tela não pode depender de Flutter")
exigir("http" not in vista and "fetch(" not in vista,
       "a visão da tela não pode ir à rede")
exigir("elemento.campo" in vista,
       "campo de texto não foi excluído das ações tocáveis")

# 2. Risco dito antes, sem bloquear.
for termo in ("'enviar'", "'apagar'", "'pagar'", "'comprar'", "'transferir'"):
    exigir(termo in vista, f"tela_assistida.dart sem risco para {termo}")

# 3. Confirmação com prazo e tela.
confirmacao = ler(CORE / "confirmacao_tela.dart")
for termo in ("const validadeConfirmacao", "Duration(seconds: 90)",
              "enum SituacaoDaConfirmacao", "podeExecutar", "expirou",
              "telaMudou", "semLeitura", "class ConfirmacaoDeToque",
              "SituacaoDaConfirmacao conferir", "String motivoDaRecusa",
              "String get pergunta"):
    exigir(termo in confirmacao, f"confirmacao_tela.dart sem {termo!r}")
exigir("DateTime.now()" not in confirmacao,
       "a confirmação não pode ler o relógio: o agora entra como parâmetro")
exigir("import 'package:flutter" not in confirmacao,
       "a confirmação não pode depender de Flutter")

# 4. Serviço e conversa.
servico = ler(SERVICOS / "acessibilidade_service.dart")
for termo in ("Future<(TelaVista?, String)> lerVista", "vista: vista",
              "this.limitada = false", "resumoDaTelaVista(vista)"):
    exigir(termo in servico, f"acessibilidade_service.dart sem {termo!r}")

conversa = ler(SERVICOS / "voice_conversation_page.dart")
for termo in ("ConfirmacaoDeToque? _confirmacaoTela", "_tela.lerVista()",
              "pendente.conferir(", "motivoDaRecusa(", "SituacaoDaConfirmacao",
              "if (decisao is PedirConfirmacao)"):
    exigir(termo in conversa, f"conversa sem {termo!r}")
# A ordem importa: conferir antes de tocar (no caminho com confirmação; o
# modo confiante tem outro método, que lê a tela antes de entrar aqui).
bloco_confirmacao = conversa[conversa.index("Future<void> _executarNaTela("):]
posicao_conferir = bloco_confirmacao.index("pendente.conferir(")
posicao_toque = bloco_confirmacao.index("await _tela.executar(comando)")
exigir(posicao_conferir < posicao_toque,
       "a conversa toca antes de conferir a tela")
exigir("_confirmacaoTela = confirmacao" in conversa,
       "a confirmação não guarda a impressão da tela lida")
exigir("Posso tocar em" in conversa or ".pergunta" in conversa,
       "a conversa não pede confirmação antes do toque")

# 5. Tela protegida aponta para a visão.
acessibilidade = ler(CORE / "acessibilidade.dart")
exigir("fraseDeVisaoSemTela" in vista and "tire um print" in acessibilidade,
       "tela sem texto não oferece o caminho da visão com print")
exigir(r"o que (posso|da|tem)" in acessibilidade,
       "“o que posso tocar aqui” não é entendido como pedido de leitura")

# 6. Teste Dart e documentação.
teste = ler(APP / "test" / "tela_assistida_test.dart")
for termo in ("impressaoDaTela", "acoesPropostas", "riscoDaAcao",
              "SituacaoDaConfirmacao.expirou", "SituacaoDaConfirmacao.telaMudou",
              "SituacaoDaConfirmacao.semLeitura"):
    exigir(termo in teste, f"teste do M5 sem {termo!r}")

historico = ler(RAIZ / "CHANGELOG.md").split("## 1.111.0")[0].lower()
for termo in ("tela", "impressão", "sim", "visão"):
    exigir(termo in historico, f"CHANGELOG sem {termo!r}")
leia = ler(RAIZ / "LEIA-ME.md").split("## 1.111.0")[0].lower()
exigir("tela" in leia and "sim" in leia, "LEIA-ME sem a tela confirmada")

print("ok — bloco 141: a tela lida e o toque só depois do sim")
