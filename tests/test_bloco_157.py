#!/usr/bin/env python3
"""Bloco 157 — agente de trabalho (tarefas, notificações, e-mail e Hermes).

Confere o contrato do pedido:
1. Existe um núcleo Dart puro que interpreta pedidos, analisa o contexto das
   tarefas e separa notificações/e-mails importantes do ruído.
2. Existe um serviço que grava tarefas, resume o dia, prepara e-mail e executa
   trabalhos difíceis pelo plano do Hermes com o provedor configurado.
3. O Android abre o app de e-mail com destinatário, assunto e corpo, sem
   prometer envio silencioso.
4. A central é alcançável pela tela de Tarefas e pela voz, e tem teste Dart.
"""
from pathlib import Path
import re

RAIZ = Path(__file__).resolve().parent.parent


def ler(caminho):
    return (RAIZ / caminho).read_text(encoding="utf-8")


def exigir(condicao, mensagem):
    if not condicao:
        raise SystemExit("FALHA bloco 157: " + mensagem)


# 1. Núcleo puro: interpretação, análise e triagem local.
core = ler("flutter_app/lib/core/agente_trabalho.dart")
for termo in (
    "enum TipoPedidoTrabalho",
    "criarTarefa,",
    "resumirImportantes,",
    "prepararEmail,",
    "executarTrabalho,",
    "PedidoDeTrabalho interpretarPedidoDeTrabalho(",
    "AnaliseTarefa analisarContextoTarefa(",
    "List<NotificacaoImportante> notificacoesImportantes(",
    "ResumoDeTrabalho resumoDeTrabalho(",
    "ProximoPasso",
    "ehPedidoDeAgenteDeTrabalho(",
):
    if termo == "ProximoPasso":
        exigir("proximoPasso" in core, "análise sem próximo passo")
        continue
    exigir(termo in core, f"agente_trabalho.dart sem {termo!r}")
exigir("import 'package:flutter" not in core and
       "import 'package:flutter" not in core,
       "o núcleo do agente precisa continuar sem Flutter")
for ruido in ("promocao", "cupom", "desconto", "curtida"):
    exigir(ruido in core, f"triagem local sem o filtro de ruído {ruido!r}")

# 2. Serviço: grava, analisa, prepara e-mail e executa trabalho difícil.
servico = ler("flutter_app/lib/services/agente_trabalho_service.dart")
for termo in (
    "class AgenteTrabalhoService",
    "Future<DadosDoTrabalho> carregarTrabalho(",
    "Future<ResultadoAgenteTrabalho> executarPedido(",
    "Future<ResultadoAgenteTrabalho> criarTarefa(",
    "Future<ResultadoAgenteTrabalho> alternarTarefa(",
    "Future<ResultadoAgenteTrabalho> prepararEmail(",
    "planejarPedido(texto)",
    "completeWithFallback(mensagens)",
    "completeWithFallback(",
    "analisarContextoTarefa(tarefa, agora: quando)",
    "resumoDeTrabalho(",
    "comporEmail(",
):
    exigir(termo in servico, f"agente_trabalho_service.dart sem {termo!r}")
exigir("Nenhum provedor de IA está configurado" in servico,
       "trabalho difícil precisa dizer quando falta provedor")
exigir("não envia sozinho" in servico or "nunca é enviado sozinho" in servico,
       "serviço precisa deixar claro que o e-mail não é enviado sozinho")

# 3. Ponte Android: rascunho de e-mail com campos prontos e confirmação humana.
aparelho = ler("flutter_app/lib/services/aparelho_service.dart")
exigir("Future<ResultadoAparelho> comporEmail(" in aparelho,
       "AparelhoService sem comporEmail")
exigir("'comporEmail'" in aparelho, "comporEmail não chama o canal nativo")
kotlin = ler("flutter_app/android/JarvisAparelho.kt")
for termo in (
    '"comporEmail" -> comporEmail(',
    "private fun comporEmail(",
    "Intent.ACTION_SENDTO",
    'Uri.parse("mailto:")',
    "Intent.EXTRA_EMAIL",
    "Intent.EXTRA_SUBJECT",
    "Intent.EXTRA_TEXT",
    "Confira e toque em Enviar",
    "O JARVIS não envia sozinho",
):
    exigir(termo in kotlin, f"JarvisAparelho.kt sem {termo!r}")
exigir("mailto:?subject" not in kotlin and "mailto:?body" not in kotlin,
       "o e-mail deve usar extras, não montar mailto gigante")

# 4. Tela, rotas de entrada, Hermes com pedido inicial e voz.
pagina = ler("flutter_app/lib/services/agente_trabalho_page.dart")
for termo in (
    "class AgenteTrabalhoPage",
    "agente-pedido",
    "agente-executar-pedido",
    "agente-tarefa-titulo",
    "agente-tarefa-salvar",
    "agente-email-para",
    "agente-email-assunto",
    "agente-email-corpo",
    "agente-email-abrir",
    "agente-abrir-hermes",
    "HermesPage(textoInicial: _pedido.text)",
    "O agente não lê a caixa de entrada inteira nem envia e-mail sozinho",
):
    exigir(termo in pagina, f"agente_trabalho_page.dart sem {termo!r}")
tarefas_pagina = ler("flutter_app/lib/services/tarefas_page.dart")
exigir("import 'agente_trabalho_page.dart';" in tarefas_pagina and
       "AgenteTrabalhoPage()" in tarefas_pagina and
       "tarefa-abrir-agente" in tarefas_pagina,
       "TarefasPage precisa abrir a central do agente")
hermes = ler("flutter_app/lib/services/hermes_page.dart")
exigir("this.textoInicial = ''" in hermes and
       "widget.textoInicial.trim().isNotEmpty" in hermes and
       "plano = planejarPedido(campo.text)" in hermes,
       "HermesPage precisa aceitar o pedido inicial vindo do agente")
voz = ler("flutter_app/lib/services/tarefas_da_voz.dart")
exigir("ehPedidoDeAgenteDeTrabalho(texto)" in voz and
       "agente.executarPedido(texto)" in voz and
       "AgenteTrabalhoService" in voz,
       "TarefasDaVoz precisa encaminhar pedidos explícitos ao agente")

# 5. Teste Dart cobre interpretação, análise, triagem, serviço e honestidade.
teste = ler("flutter_app/test/agente_trabalho_test.dart")
for termo in (
    "interpretar pedido de trabalho",
    "análise de tarefa",
    "notificações e resumo",
    "serviço do agente",
    "trabalho difícil executa todos os passos do plano",
    "preparar e-mail chama o app de e-mail e não promete envio",
    "falha do provedor é dita, não inventada",
):
    exigir(termo in teste, f"teste Dart do agente sem {termo!r}")

# 6. Sem promessas de leitura de caixa de entrada ou envio silencioso no texto.
for arquivo in (
    "flutter_app/lib/core/agente_trabalho.dart",
    "flutter_app/lib/services/agente_trabalho_service.dart",
    "flutter_app/lib/services/agente_trabalho_page.dart",
):
    texto = ler(arquivo).lower()
    for proibido in ("envia sozinho", "envia sem confirma", "lê a caixa de entrada inteira"):
        for achado in re.finditer(proibido, texto):
            antes = texto[max(0, achado.start() - 24):achado.start()]
            if "não " not in antes and "nao " not in antes and "nem " not in antes:
                raise SystemExit(
                    f"FALHA bloco 157: {arquivo} promete {proibido!r}")

print("OK bloco 157: agente de trabalho com tarefas, notificações, e-mail e Hermes")
