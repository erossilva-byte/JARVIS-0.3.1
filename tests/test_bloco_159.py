#!/usr/bin/env python3
"""Bloco 159 — reserva de provedores de IA e mudo persistente do microfone.

Confere o contrato do pedido:
1. A resposta comum (pesquisa, agente, Hermes, programação, resumo e voz de
   fundo) usa reserva automática entre os provedores configurados, sem parar
   quando o primeiro falha ou fica sem cota.
2. O mudo do microfone fica gravado no aparelho, para o serviço KWS e para o
   Flutter; com o mudo ligado o detector não abre nem se religa sozinho.
3. A conversa, a ponte KWS e a tela principal leem e gravam o mudo; ele só sai
   quando a pessoa desmuta pela tela, pelo botão de mudo ou pela ilha.
4. A ilha dinâmica ganha a ação rápida de microfone (mudo / desmute), com
   configuração nos dois lados, desenho do estado e testes Dart.
"""
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent


def ler(caminho):
    return (RAIZ / caminho).read_text(encoding="utf-8")


def exigir(condicao, mensagem):
    if not condicao:
        raise SystemExit("FALHA bloco 159: " + mensagem)


# 1. Reserva automática entre provedores configurados.
provider = ler("flutter_app/lib/services/provider_service.dart")
for termo in (
    "class RespostaIA",
    "Future<RespostaIA> completeWithFallback(",
    "preferidoId",
    "if (!ordem.any((p) => p.id == provider.id)) ordem.add(provider);",
    "Nenhum provedor de IA está configurado",
    "Nenhum provedor configurado conseguiu responder agora",
):
    exigir(termo in provider, f"provider_service.dart sem {termo!r}")
for arquivo, termo in (
    ("flutter_app/lib/services/pesquisa_web_service.dart", "completeWithFallback(mensagens)"),
    ("flutter_app/lib/services/agente_trabalho_service.dart", "completeWithFallback(mensagens)"),
    ("flutter_app/lib/services/hermes_page.dart", "completeWithFallback(mensagens)"),
    ("flutter_app/lib/services/programacao_page.dart", "completeWithFallback(mensagens)"),
    ("flutter_app/lib/services/resumo_ia_service.dart", "preferidoId: escolhido.id"),
    ("flutter_app/lib/services/ponte_ia_fundo.dart", "preferidoId: escolhido.id"),
):
    exigir(termo in ler(arquivo), f"{arquivo} sem {termo!r}")

# 2. Mudo persistente no serviço nativo KWS.
servico = ler("flutter_app/android/KwsForegroundService.kt")
for termo in (
    'private const val CHAVE_MUDO = "mudo"',
    "fun mudoDe(context: Context): Boolean",
    "fun definirMudo(context: Context, mudo: Boolean, retomar: Boolean = false)",
    ".putBoolean(CHAVE_MUDO, mudo)",
    "context.stopService(Intent(context, KwsForegroundService::class.java))",
    "if (mudoDe(applicationContext)) {",
    "if (!mudoDe(applicationContext) && engine?.isRunning != true) iniciarMotor(0)",
):
    exigir(termo in servico, f"KwsForegroundService.kt sem {termo!r}")
atividade = ler("flutter_app/android/MainActivity.kt")
for termo in (
    '"definirMudo" -> {',
    "KwsForegroundService.definirMudo(this, alvo, retomar = false)",
    '"mudo" to mudo,',
    '"listening" to (KwsForegroundService.isListening() && !mudo)',
    'if (mudo) "Microfone mudo; o JARVIS não escuta até você desmutar."',
    "if (KwsForegroundService.mudoDe(this)) {",
):
    exigir(termo in atividade, f"MainActivity.kt sem {termo!r}")

# 3. Ponte, controlador e tela principal respeitam o mudo.
bridge = ler("flutter_app/lib/services/kws_bridge.dart")
for termo in (
    "Future<KwsStatus> definirMudo(bool mudo);",
    "final bool mudo;",
    "mudo: map['mudo'] == true,",
    "'definirMudo', {'mudo': mudo}",
):
    exigir(termo in bridge, f"kws_bridge.dart sem {termo!r}")
controlador = ler("flutter_app/lib/services/kws_controller.dart")
for termo in (
    "bool get mudo => _status.mudo;",
    "Future<KwsStatus> start() async {",
    "if (_status.mudo) return refresh();",
    "Future<KwsStatus> definirMudo(bool mudo)",
    "if (_disposed || _status.mudo) return;",
):
    exigir(termo in controlador, f"kws_controller.dart sem {termo!r}")
casa = ler("flutter_app/lib/home_screen.dart")
for termo in (
    "if (status.mudo != mudo) setState(() => mudo = status.mudo);",
    "if (status.mudo) return;",
    "await jarvisKwsController.definirMudo(novo)",
    "if (mudo) {\n      _mostrarAvisoVoz(",
    "if (status.mudo) {\n        setState(() => mudo = true);",
    "O mudo pode ter mudado pela ilha ou pelo aviso do sistema",
):
    exigir(termo in casa, f"home_screen.dart sem {termo!r}")

# 4. Ação de microfone na ilha dinâmica, nos dois lados.
ilha_dart = ler("flutter_app/lib/core/ilha.dart")
for termo in (
    "acoesPadraoIlha = <String>['lanterna', 'musica', 'microfone', 'jarvis']",
    "if (config.acaoMicrofone) 'microfone',",
    "this.acaoMicrofone = true,",
    "final bool acaoMicrofone;",
    "this.mudo = false,",
    "final bool mudo;",
    "mudo: dados['mudo'] == true,",
):
    exigir(termo in ilha_dart, f"ilha.dart sem {termo!r}")
ilha_kt = ler("flutter_app/android/JarvisIlha.kt")
for termo in (
    "val acaoMicrofone: Boolean = true,",
    'if (cfg.acaoMicrofone) lista.add("microfone")',
    '"microfone" -> alternarMicrofone(base)',
    "private fun alternarMicrofone(base: Context)",
    "KwsForegroundService.definirMudo(base, alvo, retomar = true)",
    'if (mudo) "DESMUTAR" else "MUDO"',
    '"mudo" to (app?.let { KwsForegroundService.mudoDe(it) } ?: false)',
    "alvo.mudo = app?.let { KwsForegroundService.mudoDe(it) } ?: false",
):
    exigir(termo in ilha_kt, f"JarvisIlha.kt sem {termo!r}")
pagina = ler("flutter_app/lib/services/ilha_dinamica_page.dart")
exigir("chave: 'ilha-acao-microfone'" in pagina and
       "config.copyWith(acaoMicrofone: v)" in pagina,
       "tela da ilha sem o controle de mudo do microfone")

# 5. Testes cobrem reserva de provedor, mudo e a ilha.
teste_provider = ler("flutter_app/test/provider_service_test.dart")
for termo in (
    "resposta comum troca de provedor quando o primeiro falha",
    "reserva respeita o provedor preferido e cai no próximo se falhar",
    "sem provedor configurado a reserva explica o que falta",
    "quando todos os provedores falham a mensagem mostra o último motivo",
):
    exigir(termo in teste_provider, f"provider_service_test sem {termo!r}")
teste_kws = ler("flutter_app/test/kws_controller_test.dart")
for termo in (
    "mudo fica gravado no estado e bloqueia novo início de escuta",
    "eventos de voz são ignorados enquanto o microfone está mudo",
):
    exigir(termo in teste_kws, f"kws_controller_test sem {termo!r}")
exigir("definirMudo envia o pedido e lê o estado mudo do Android" in
       ler("flutter_app/test/kws_bridge_test.dart"),
       "kws_bridge_test sem o teste da ponte de mudo")
exigir("controle da ilha liga e desliga a ação de mudo do microfone" in
       ler("flutter_app/test/ilha_mudo_page_test.dart"),
       "ilha_mudo_page_test sem o teste do controle de mudo")

print("OK bloco 159: reserva de provedores e mudo persistente na ilha e na voz")
