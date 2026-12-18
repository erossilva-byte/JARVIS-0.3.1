"""Bloco 139 — M3: execução real por voz.

Confere, no texto dos arquivos:

1. a mensagem escolhe o caminho antes de abrir o app: notificação respondível
   (RemoteInput) só daquele app e daquela pessoa; senão acessibilidade; senão
   aviso claro — nunca responder no chat errado;
2. a conversa da voz usa essa escolha e só afirma envio com resposta do Android;
3. a rota tem app próprio (Waze ou Maps), link por app, CEP normalizado e
   desiste quando o pedido é de música;
4. o Kotlin tenta o link do Waze antes do Maps e diz quando caiu no Maps;
5. mídia: “o que está tocando” lê a sessão, “toca a playlist X” toca a
   playlist, “enfileira” é explicado em vez de fingido;
6. os arquivos puros existem e os testes deles também;
7. CHANGELOG e LEIA-ME registram o M3.

Não compila nem executa Dart/Android: é contrato de código.
"""
from __future__ import annotations

from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
CORE = LIB / "core"
SERVICOS = LIB / "services"
ANDROID = APP / "android"


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        raise SystemExit(f"FALHOU: {caminho.relative_to(RAIZ)} não encontrado")
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Entrega da mensagem.
entrega = ler(CORE / "entrega_mensagem.dart")
for termo in ("enum CanalEntrega", "class EntregaDeMensagem",
              "EntregaDeMensagem escolherEntrega", "notificacaoServe",
              "primeiroNome", "entregaSozinha"):
    exigir(termo in entrega, f"entrega_mensagem.dart sem {termo!r}")
exigir("notificacao.respondivel" in entrega,
       "a entrega não confere se a notificação tem campo de resposta")
exigir("conversa.split(' ').contains(nome)" in entrega,
       "a notificação não é casada pelo nome da pessoa")
exigir("Responder no chat errado seria pior" in entrega,
       "a regra de não responder no chat errado não está escrita")
exigir("CanalEntrega.nenhum" in entrega and "não está instalado" in entrega,
       "app ausente não é dito")

# 2. Uso na conversa da voz.
tarefas = ler(SERVICOS / "tarefas_da_voz.dart")
for termo in ("escolherEntrega(", "responderNotificacao(", "enviarMensagem(",
              "appsDisponiveis()", "notificacoes()", "CanalEntrega.nenhum",
              "_mensagem(PedidoMensagem"):
    exigir(termo in tarefas, f"tarefas_da_voz.dart sem {termo!r}")
exigir("if (resposta.ok)" in tarefas,
       "a resposta da notificação não é conferida antes de dizer enviado")
exigir("sem abrir o app" in tarefas,
       "o envio por notificação não é anunciado como tal")

# 3. Rota.
rota = ler(CORE / "rota_voz.dart")
for termo in ("enum AppDeRota", "class RotaPedida", "RotaPedida? interpretarRota",
              "String normalizarDestino", "String uriDaRota",
              "waze://?q=", "google.navigation:q="):
    exigir(termo in rota, f"rota_voz.dart sem {termo!r}")
exigir("(\\d{5})-?(\\d{3})" in rota, "CEP não é normalizado")
exigir("_naoEhRota" in rota and "musica" in rota,
       "pedido de música não é excluído da rota")
exigir("AppDeRota.waze" in rota, "Waze não é uma opção de app")

# 4. Kotlin: link do Waze primeiro.
abrir = ler(ANDROID / "JarvisAbrirApp.kt")
exigir('"maps", "waze" -> mapa(' in abrir,
       "dispatch do Kotlin não conhece o Waze")
exigir('"waze://?q=$alvo&navigate=yes"' in abrir,
       "Kotlin não usa o link próprio do Waze")
exigir("O Waze não abriu, então tracei a rota" in abrir,
       "queda para o Maps não é explicada")
exigir('"waze" to "o Waze"' in abrir, "nome falado do Waze ausente")

# 5. Mídia.
midia = ler(CORE / "midia_voz.dart")
for termo in ("enum TipoDeMidia", "class PedidoDeMidia",
              "PedidoDeMidia? interpretarMidia", "TipoDeMidia.estado",
              "TipoDeMidia.playlist", "TipoDeMidia.enfileirar"):
    exigir(termo in midia, f"midia_voz.dart sem {termo!r}")
intencao = ler(CORE / "intencao.dart")
exigir("interpretarMidia" in intencao and "IntencaoDeMidia" in tarefas
       and "_midia(pedido)" in tarefas,
       "a conversa não usa os pedidos de mídia")
exigir("midiaAtual" in tarefas and
       "Future<ResultadoAparelho> midiaAtual()" in ler(SERVICOS / "aparelho_service.dart"),
       "“o que está tocando” não é ligado ao Android")
exigir("a fila é só do app" in tarefas,
       "enfileirar é fingido em vez de explicado")
aparelho_kt = ler(ANDROID / "JarvisAparelho.kt")
exigir('if (acao == "estado")' in aparelho_kt,
       "Kotlin não responde o estado da mídia")
exigir("Tocando agora: $titulo, de $artista." in aparelho_kt,
       "estado da mídia não diz título e artista")
exigir('"acao" to "estado"' in ler(SERVICOS / "aparelho_service.dart") or
       "'acao': 'estado'" in ler(SERVICOS / "aparelho_service.dart"),
       "serviço não pede a ação de estado")

# 6. Testes dos núcleos novos.
teste = ler(APP / "test" / "m3_execucao_test.dart")
for termo in ("escolherEntrega", "interpretarRota", "interpretarMidia",
              "CanalEntrega.notificacao", "waze://?q="):
    exigir(termo in teste, f"teste do M3 sem {termo!r}")

# 7. Documentação.
historico = ler(RAIZ / "CHANGELOG.md").split("## 1.111.0")[0]
exigir("Waze" in historico, "CHANGELOG sem a rota no Waze")
exigir("RemoteInput" in historico or "notificação" in historico,
       "CHANGELOG sem a mensagem pela notificação")
leia = ler(RAIZ / "LEIA-ME.md").split("## 1.111.0")[0]
exigir("Waze" in leia, "LEIA-ME sem o Waze")

print("ok — bloco 139: mensagem que sai, rota no Waze/Maps e mídia controlada")
