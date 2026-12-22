"""Bloco 169 — ligação das Fases 4, 5 e 6 ao app.

O que este teste prende:

1. Fase 4: `AgentePersistenteStore` guarda os planos em SharedPreferences e a
   tela `TarefasPersistentesPage` lista passos, inicia, conclui, trava, para
   tudo e retoma do ponto onde parou; a tela Tarefas abre os planos;
2. Fase 5: `ProatividadeStore` guarda briefing e estilo; a conversa responde
   “briefing/meu dia” com `montarBriefing` a partir da agenda local (e e-mails
   que pedem ação quando há conta Google) e “triar notificações” com
   `triarNotificacoes`, curto na voz e detalhado na tela;
3. Fase 6: `AdministracaoStore` e `AdministracaoPage` cuidam de pastas
   autorizadas, lote com revisão item a item, cenas com confirmação, plugins
   declarativos e política de modelo local; a tela Tarefas abre a
   administração; nada na tela envia e-mail nem executa aparelho externo;
4. há testes Flutter de armazenamento e das duas telas, e o contrato roda no
   `test:all`.
"""

from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
SERV = LIB / "services"
TESTES = FLUTTER / "test"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Fase 4 — armazenamento e tela de planos persistentes. -------------------
store_agente = ler(SERV / "agente_persistente_store.dart")
for termo in (
    "SharedPreferences",
    "class AgentePersistenteStore",
    "jarvis.planos.persistentes.v1",
    "planosDeJson",
    "jsonDePlanos",
    "pararTodos()",
    "ordenarPlanos",
):
    exigir(termo in store_agente, f"agente_persistente_store.dart sem {termo!r}")

pagina_agente = ler(SERV / "tarefas_persistentes_page.dart")
for termo in (
    "class TarefasPersistentesPage",
    "import '../core/agente_persistente.dart';",
    "import 'agente_persistente_store.dart';",
    "criarPlano(",
    "iniciarPlano(",
    "marcarPasso(",
    "EstadoPlano.concluido",
    "EstadoPlano.bloqueado",
    "pararTudo(",
    "retomarPlano(",
    "tentarNovamente(",
    "Planos persistentes",
    "Retomar",
    "Parar tudo",
    "ponto onde parou",
):
    exigir(termo in pagina_agente, f"tarefas_persistentes_page.dart sem {termo!r}")

tarefas = ler(SERV / "tarefas_page.dart")
for termo in (
    "import 'tarefas_persistentes_page.dart';",
    "import 'administracao_page.dart';",
    "TarefasPersistentesPage()",
    "AdministracaoPage()",
    "Planos persistentes (retomar do ponto)",
    "Administração ampliada",
):
    exigir(termo in tarefas, f"tarefas_page.dart sem {termo!r}")

# 2. Fase 5 — briefing e triagem na conversa. --------------------------------
store_proat = ler(SERV / "proatividade_store.dart")
for termo in (
    "SharedPreferences",
    "class ProatividadeStore",
    "jarvis.briefing.diario.v1",
    "jarvis.proatividade.estilo.v1",
    "briefingsDeJson",
    "jsonDeBriefings",
    "estiloDeJson",
    "jsonDeEstilo",
    "editarBriefing(",
):
    exigir(termo in store_proat, f"proatividade_store.dart sem {termo!r}")

conversa = ler(SERV / "voice_conversation_page.dart")
for termo in (
    "import '../core/proatividade.dart';",
    "import 'proatividade_store.dart';",
    "if (await _tratarProatividade(texto)) return;",
    "Future<bool> _tratarProatividade(String texto) async",
    "if (ehPedidoDeBriefing(texto))",
    "if (ehPedidoDeTriagem(texto))",
    "Future<BriefingDiario> _briefingDoDia()",
    "agenda.entre(inicio, fim)",
    "google.emailsImportantes(agora: agora)",
    "e.pedeResposta",
    "montarBriefing(",
    "textoBriefingVoz(briefing)",
    "textoBriefingTela(briefing)",
    "triarNotificacoes(",
    "respostaParaVoz(textoFinal)",
    "respostaParaTela(textoFinal)",
    "widget.fromVoice",
    "O resto foi silenciado só nesta leitura; nada foi apagado.",
    "acervo",
):
    if termo == "acervo":
        continue
    exigir(termo in conversa, f"voice_conversation_page.dart sem {termo!r}")

# 3. Fase 6 — armazenamento e tela de administração ampliada. ----------------
store_admin = ler(SERV / "administracao_store.dart")
for termo in (
    "SharedPreferences",
    "class AdministracaoStore",
    "jarvis.admin.pastas.v1",
    "jarvis.admin.lotes.v1",
    "jarvis.admin.cenas.v1",
    "jarvis.admin.plugins.v1",
    "jarvis.admin.modelo_local.v1",
    "PastaAutorizada.deJson",
    "lotesDeJson",
    "cenasDeJson",
    "pluginsDeJson",
    "PoliticaModeloLocal.deJson",
):
    exigir(termo in store_admin, f"administracao_store.dart sem {termo!r}")

pagina_admin = ler(SERV / "administracao_page.dart")
for termo in (
    "class AdministracaoPage",
    "import '../core/administracao.dart';",
    "import 'administracao_store.dart';",
    "normalizarCaminho(",
    "PastaAutorizada(",
    "LoteRespostas(",
    "aprovarItemLote(",
    "rejeitarItemLote(",
    "prepararLoteRespostas(",
    "validarLoteRespostas(",
    "CenaCasa(",
    "validarCenaCasa(",
    "executarCenaCasa(cena, confirmado: true)",
    "Nada muda sem o sim.",
    "Simulação local",
    "PluginHabilidade(",
    "validarPlugin(",
    "registrarPlugin(",
    "escoposPluginPermitidos",
    "decidirMotorResposta(",
    "Pronto para preparar no app",
):
    exigir(termo in pagina_admin, f"administracao_page.dart sem {termo!r}")

for proibido in ("messages/send", "drafts/send", "gmail.send", "enviarEmail(",
                 "sendBroadcast"):
    exigir(proibido not in pagina_admin,
           f"administracao_page.dart tem envio proibido: {proibido}")

# 4. Testes Flutter e esteira. -----------------------------------------------
for arquivo, termos in (
    ("agente_persistente_store_test.dart",
     ("AgentePersistenteStore", "pararTodos()", "ponto onde parou")),
    ("proatividade_store_test.dart",
     ("ProatividadeStore", "editarBriefing", "salvarEstilo", "reverterEstilo")),
    ("administracao_store_test.dart",
     ("AdministracaoStore", "PastaAutorizada", "PoliticaModeloLocal",
      "salvarLotes")),
    ("tarefas_persistentes_page_test.dart",
     ("TarefasPersistentesPage", "plano-iniciar-p1", "plano-retomar-p2",
      "planos-parar-tudo", "plano-tentar-p2")),
    ("administracao_page_test.dart",
     ("AdministracaoPage", "admin-pasta-adicionar", "admin-lote-aprovar-item-1",
      "admin-cena-confirmar", "admin-plugin-adicionar",
      "admin-modelo-preferir", "Nada muda sem o sim")),
):
    caminho = TESTES / arquivo
    exigir(caminho.is_file(), f"falta o teste {arquivo}")
    texto = ler(caminho)
    for termo in termos:
        exigir(termo in texto, f"{arquivo} sem {termo!r}")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir("tests/test_bloco_169.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_169.py no test:all")

print("ok — bloco 169: Fases 4, 5 e 6 ligadas ao app "
      "(planos, briefing/triagem na conversa, administração ampliada)")
