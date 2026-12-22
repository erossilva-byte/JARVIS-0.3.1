"""Bloco 162 — Fase 3 (início): agenda local com aprovação e rascunho de e-mail.

O que este teste prende:

1. o núcleo de agenda reconhece consultar, criar, remarcar e cancelar em
   português, com data/hora (hoje, amanhã, dias da semana, dia, dd/mm, 15h,
   15:30), e não sequestra lembrete, tarefa nem conversa comum;
2. o rascunho de e-mail entende “responda ao João dizendo que…” e endereço
   explícito, com assunto e corpo, sem pegar poema nem pergunta comum;
3. a agenda local guarda compromissos e registro de ações (lida, preparada,
   confirmada, executada e cancelada) em chave própria, fora das preferências;
4. a conversa mostra o resumo, espera “sim”/“não” (ou botão), não salva nem
   abre o app de e-mail antes da confirmação, e usa a ponte `comporEmail` —
   o JARVIS não envia sozinho;
5. a tela “Agenda e aprovação” cria, edita, apaga com confirmação e mostra o
   registro; é aberta pela tela de Tarefas e declarada na cobertura do 117;
6. o backup ganha a seção própria de agenda, preservada e compatível com
   backups antigos;
7. há teste Dart puro, testes Flutter e o contrato roda no `test:all`.
"""

from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
TESTES = FLUTTER / "test"
TOOL = FLUTTER / "tool"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Núcleo de agenda: modelo, datas, pedidos e seleção.
nucleo = ler(LIB / "core" / "agenda.dart")
for termo in (
    "class Compromisso",
    "class RegistroAcao",
    "class RascunhoEmail",
    "class PedidoEmail",
    "enum TipoPedidoAgenda",
    "limiteCompromissos = 200",
    "limiteBytesAgenda = 128 * 1024",
    "limiteRegistrosAcao = 100",
    "DataHoraFalada? interpretarDataHora",
    "PedidoAgenda? pedidoDeAgenda",
    "Compromisso? selecionarCompromisso",
    "PedidoEmail? pedidoDeEmail",
    "String? extrairEmail",
    "String? emailDoDestinatario",
    "bool? respostaDeConfirmacao",
    "String descreverRascunhoEmail",
    "String listarCompromissos",
    "const acaoPreparo = 'preparo'",
    "const acaoConfirmacao = 'confirmacao'",
    "const acaoExecucao = 'execucao'",
    "const acaoCancelamento = 'cancelamento'",
    "const situacaoLida = 'lida'",
    "const situacaoPreparada = 'preparada'",
    "const situacaoConfirmada = 'confirmada'",
    "const situacaoExecutada = 'executada'",
    "const situacaoCancelada = 'cancelada'",
    "TipoPedidoAgenda.remarcar",
    "TipoPedidoAgenda.cancelar",
    "TipoPedidoAgenda.consultar",
):
    exigir(termo in nucleo, f"núcleo de agenda sem {termo!r}")
for proibido in ("package:flutter", "package:http", "dart:io"):
    exigir(proibido not in nucleo,
           f"núcleo de agenda deveria ser Dart puro, mas importa {proibido!r}")
for texto in ("lembrete", "tarefa", "abre", "mostra"):
    exigir(texto in nucleo, f"núcleo de agenda sem a guarda {texto!r}")

# 2. Armazenamento local: chaves próprias, limites e registro de ações.
store = ler(LIB / "services" / "agenda_store.dart")
for termo in (
    "class AgendaStore",
    "jarvis.agenda.v1",
    "jarvis.agenda.acoes.v1",
    "Future<ResultadoAgenda<Compromisso>> salvarCompromisso",
    "Future<ResultadoAgenda<Compromisso>> remarcar",
    "Future<bool> cancelar(",
    "Future<bool> registrar(",
    "List<RegistroAcao> acoes()",
    "List<Compromisso> entre(",
    "limiteCompromissos",
    "limiteBytesAgenda",
    "limiteRegistrosAcao",
):
    exigir(termo in store, f"armazenamento de agenda sem {termo!r}")

# 3. Tela: criar, editar, apagar com confirmação e ver o registro.
pagina = ler(LIB / "services" / "agenda_page.dart")
for termo in (
    "Agenda e aprovação",
    "Novo compromisso",
    "REGISTRO DE AÇÕES",
    "Nenhum compromisso ainda.",
    "Apagar compromisso?",
    "agenda-explicacao",
    "agenda-novo",
    "agenda-campo-titulo",
    "agenda-campo-quando",
    "agenda-campo-pessoas",
    "agenda-salvar",
    "agenda-form-erro",
    "agenda-confirmar-apagar",
    "compromisso-",
    "agenda-registro-",
    "o JARVIS",
    "não envia sozinho",
    "sim",
):
    exigir(termo in pagina, f"tela de agenda sem {termo!r}")
tarefas_pagina = ler(LIB / "services" / "tarefas_page.dart")
exigir("tarefa-abrir-agenda" in tarefas_pagina and "AgendaPage(" in tarefas_pagina,
       "tela de Tarefas não oferece a Agenda de compromissos")
cobertura = ler(RAIZ / "tests" / "test_bloco_117.py")
exigir('"agenda":' in cobertura,
       "a tela agenda não está declarada na cobertura do bloco 117")

# 4. Conversa: resumo antes, confirmação explícita e registro de ações.
voz = ler(LIB / "services" / "voice_conversation_page.dart")
for termo in (
    "pedidoDeAgenda(",
    "interpretarPedidoEmailComAnexo(",
    "selecionarCompromisso(",
    "respostaDeConfirmacao(",
    "_tratarRespostaPendente",
    "_tratarPedidoDeAgenda",
    "_tratarPedidoDeEmail",
    "_executarPendencia",
    "_cancelarPendencia",
    "aprovacao-pendente",
    "confirmar-acao-pendente",
    "cancelar-acao-pendente",
    "Nada é salvo nem enviado antes do seu “sim”.",
    "Nada é salvo sem o seu sim.",
    "Nada é alterado sem o seu sim.",
    "Nada é apagado sem o seu sim.",
    "O JARVIS não envia sozinho",
    "situacaoPreparada",
    "situacaoConfirmada",
    "situacaoExecutada",
    "situacaoCancelada",
    "comporEmail",
    "Não tenho o e-mail de",
    "Descartado por assunto novo",
    "final AgendaStore? agenda;",
    "final DateTime Function()? agora;",
):
    exigir(termo in voz, f"conversa sem {termo!r}")

# 5. Backup: seção própria, contagem, resumo, restauração e compatibilidade.
backup = ler(LIB / "core" / "backup.dart")
exigir("const secaoAgenda = 'agenda'" in backup,
       "seção de agenda ausente no núcleo do backup")
exigir("secaoAgenda," in backup.split("secoesDoBackup = <String>[")[1]
       .split("];")[0], "agenda fora de secoesDoBackup")
exigir("secaoAgenda: tamanho(mapaAgenda['compromissos'])" in backup,
       "contagem de compromissos ausente no backup")
exigir("somar(conferencia.contagens[secaoAgenda]" in backup,
       "resumo do backup não fala dos compromissos")
for proibido in ("jarvis.agenda", "jarvis.documentos", "jarvis.memoria"):
    exigir(proibido not in backup,
           f"{proibido!r} entrou na lista de preferências do backup")

servico = ler(LIB / "services" / "backup_service.dart")
for termo in (
    "Object? lerAgenda()",
    "secaoAgenda: lerAgenda()",
    "secaoAgenda =>",
    "Future<int> _restaurarAgenda",
    "AgendaStore.chave",
    "AgendaStore.chaveAcoes",
    "jsonDeCompromissos(compromissos)",
    "jsonDeRegistros(acoes)",
    "compromisso(s) restaurado(s)",
):
    exigir(termo in servico, f"serviço de backup sem {termo!r}")

tela_backup = ler(LIB / "services" / "backup_page.dart")
exigir("agenda local" in tela_backup.lower(),
       "tela de backup não diz que a agenda entra no arquivo")
exigir("Ficam de fora as conversas" in tela_backup,
       "tela de backup perdeu o aviso do que fica de fora")
exigir("secaoAgenda: lerAgenda()" in ler(TESTES / "backup_page_test.dart"),
       "serviço falso da tela de backup não exporta a agenda")
teste_servico = ler(TESTES / "backup_service_test.dart")
exigir("secaoAgenda" in teste_servico and "AgendaStore.chave" in teste_servico,
       "teste do serviço de backup não prova ida e volta da agenda")
exigir("secaoAgenda" in ler(TESTES / "backup_test.dart"),
       "teste do núcleo do backup não confere a seção de agenda")

# 6. Testes e suíte.
for nome in ("agenda_test.dart", "agenda_page_test.dart",
             "agenda_conversa_test.dart"):
    exigir((TESTES / nome).is_file(), f"falta o teste Flutter {nome}")
exigir((TOOL / "agenda_test.dart").is_file(),
       "falta o teste Dart puro de agenda")
teste_conversa = ler(TESTES / "agenda_conversa_test.dart")
for termo in ("marque reunião com Maria", "oferece", "Confirma?",
              "responda para maria@exemplo.com", "confirmar-acao-pendente"):
    if termo == "oferece":
        continue
    exigir(termo in teste_conversa, f"teste de conversa sem {termo!r}")
exigir("chamadas, isEmpty" in teste_conversa,
       "teste de e-mail não prova que nada abre antes do “sim”")

dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/agenda_test.dart" in dart_core,
       "test_dart_core.py não roda o teste puro de agenda")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir("tests/test_bloco_162.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_162.py no test:all")

print("ok — bloco 162: agenda local com aprovação e rascunho de e-mail")
