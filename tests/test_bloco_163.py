"""Bloco 163 — Fase 3: conexão opcional com Gmail e Google Agenda.

O que este teste prende:

1. o núcleo `conta_google.dart` é Dart puro, pede só escopos mínimos
   (ler e-mails, criar rascunhos e gerenciar eventos — sem envio, sem
   exclusão de e-mails, sem agenda completa) e entende login por dispositivo,
   tokens, e-mails, rascunho e eventos;
2. o serviço de login/correio/agenda usa OAuth 2.0 gratuito pelo fluxo de
   dispositivo (sem servidor e sem segredo de cliente), renova o acesso e
   nunca chama o envio do Gmail;
3. os tokens ficam no cofre seguro do aparelho (`jarvis.google.tokens.v1`),
   fora das preferências e fora do backup — revogar apaga os tokens locais;
4. a tela “Agenda e aprovação” mostra a conexão como opcional, mantém a
   alternativa sem conta, valida o ID do cliente, conecta pelo código e
   desconecta com confirmação;
5. na conversa, com conta conectada: “resuma os e-mails importantes de hoje”
   lista remetente, assunto e o que cada um quer; rascunho vai para o Gmail
   só depois do “sim” (nunca envia); agenda real é consultada/criada/remarcada/
   cancelada só depois do “sim”; desconectar pede confirmação. Sem conta, os
   caminhos locais e o app de e-mail do aparelho continuam iguais;
6. há teste Dart puro, testes Flutter e o contrato roda no `test:all`.
"""

from __future__ import annotations

import json
import re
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


# 1. Núcleo puro: escopos mínimos, login, e-mails, rascunho e agenda.
nucleo = ler(LIB / "core" / "conta_google.dart")
for termo in (
    "class ConexaoGoogle",
    "class SolicitacaoDispositivo",
    "class RespostaToken",
    "class EmailImportante",
    "enum EstadoToken",
    "const escopoGmailLeitura = 'https://www.googleapis.com/auth/gmail.readonly'",
    "const escopoGmailRascunho = 'https://www.googleapis.com/auth/gmail.compose'",
    "const escopoAgendaGoogle = 'https://www.googleapis.com/auth/calendar.events'",
    "const escoposGoogle = <String>[",
    "const escoposGoogleTexto",
    "const descricaoEscoposGoogle",
    "const urlDispositivoGoogle",
    "const urlTokenGoogle",
    "const urlRevogarGoogle",
    "const tipoDispositivoGoogle",
    "RespostaDispositivo interpretarSolicitacaoDispositivo",
    "RespostaToken interpretarRespostaToken",
    "String mensagemDeErroGoogle",
    "String? erroDeClienteId",
    "({String nome, String email}) separarRemetente",
    "EmailImportante? emailDeMensagemGmail",
    "List<EmailImportante> ordenarEmailsImportantes",
    "String resumoDeEmails",
    "String consultaGmailImportantes",
    "String consultaGmailNaoLidos",
    "bool parecePedirResposta",
    "String mimeDeRascunho",
    "Map<String, Object?> corpoDeRascunhoGmail",
    "String rfc3339ComFuso",
    "Map<String, Object?> corpoEventoGoogle",
    "Compromisso? eventoDeGoogle",
    "List<Compromisso> eventosDeGoogle",
    "bool ehPedidoDeResumoDeEmails",
    "bool ehPedidoDeRevogarGoogle",
    "só depois do seu sim",
):
    exigir(termo in nucleo, f"núcleo Google sem {termo!r}")
for proibido in ("package:flutter", "package:http", "dart:io"):
    exigir(proibido not in nucleo,
           f"núcleo Google deveria ser Dart puro, mas importa {proibido!r}")
for amplo in ("gmail.send", "mail.google.com",
              "auth/calendar'", "auth/calendar\"", "userinfo.email",
              "auth/drive", "auth/contacts"):
    exigir(amplo not in nucleo, f"escopo amplo proibido no núcleo: {amplo!r}")
bloco_escopos = nucleo.split("const escoposGoogle = <String>[")[1].split("];")[0]
lista_escopos = [x.strip() for x in bloco_escopos.replace("\n", " ").split(",")
                 if x.strip()]
exigir(len(lista_escopos) == 4,
       f"devem ser exatamente 4 escopos mínimos, achei {lista_escopos}")
exigir(set(lista_escopos) == {"escopoGmailLeitura", "escopoGmailRascunho",
                              "escopoGmailLixeira", "escopoAgendaGoogle"},
       f"escopos diferentes do mínimo: {lista_escopos}")
exigir("GOCSPX-" in nucleo,
       "núcleo não avisa que o segredo do cliente não deve ser colado")
exigir("authorization_pending" in nucleo and "slow_down" in nucleo,
       "núcleo não trata espera e pedido de intervalo do login")

# 2. Serviço: login OAuth por dispositivo, Gmail e Google Agenda sem envio.
servico = ler(LIB / "services" / "google_service.dart")
for termo in (
    "class GoogleService",
    "class GoogleErro",
    "Future<SolicitacaoDispositivo> iniciarLogin()",
    "Future<ConexaoGoogle> aguardarLogin(",
    "Future<ConexaoGoogle?> conexao()",
    "Future<ConexaoGoogle> garantirToken()",
    "Future<ConexaoGoogle> _renovar(",
    "Future<List<EmailImportante>> emailsImportantes(",
    "Future<String> criarRascunho(RascunhoEmail rascunho,",
    "{List<int>? anexoBytes}) async",
    "Future<List<Compromisso>> eventos(",
    "Future<Compromisso> criarEvento(Compromisso c)",
    "Future<Compromisso> atualizarEvento(Compromisso c)",
    "Future<void> cancelarEvento(String id)",
    "Future<bool> revogar()",
    "Authorization",
    "Bearer ",
    "users/me/profile",
    "users/me/messages",
    "users/me/drafts",
    "calendars/primary/events",
    "urlRevogarGoogle",
    "error",
    "Future<String> enviarEmail(", "Future<void> apagarEmail(", 
    "/messages/send", "/trash",
):
    exigir(termo in servico, f"serviço Google sem {termo!r}")
for proibido in ("drafts/send", "gmail.send", "messages/delete",
                 "batchDelete", "upload/gmail", "importar", "client_secret"):
    exigir(proibido not in servico,
           f"serviço Google não pode usar {proibido!r}")
exigir("WebView" not in servico,
       "serviço Google não deve abrir tela web")

# 3. Cofre seguro dos tokens, fora das preferências e do backup.
cofre = ler(LIB / "services" / "conta_google_store.dart")
for termo in (
    "abstract interface class CofreGoogle",
    "class CofreGoogleSeguro",
    "class ContaGoogleStore",
    "class ConfiguracaoGoogle",
    "static const chave = 'jarvis.google.tokens.v1'",
    "static const chave = 'jarvis.google.cliente.v1'",
    "FlutterSecureStorage",
    "Future<ConexaoGoogle?> ler()",
    "Future<bool> salvar(ConexaoGoogle conexao)",
    "Future<bool> apagar()",
    "static const esperaMaxima",
    "preparar()",
):
    exigir(termo in cofre, f"cofre Google sem {termo!r}")
antes_config = cofre.split("class ConfiguracaoGoogle")[0]
exigir("SharedPreferences" not in antes_config and "setString" not in antes_config,
       "tokens não podem ser guardados em SharedPreferences")
backup = ler(LIB / "core" / "backup.dart")
backup_servico = ler(LIB / "services" / "backup_service.dart")
for texto, nome in ((backup, "core/backup.dart"),
                    (backup_servico, "services/backup_service.dart")):
    for proibido in ("jarvis.google", "ContaGoogleStore", "ConexaoGoogle",
                     "google.tokens", "accessToken", "refreshToken"):
        exigir(proibido not in texto,
               f"{nome}: token/chave do Google não pode entrar no backup ({proibido!r})")

# 4. Tela: conexão opcional, código, status e desconexão com confirmação.
pagina = ler(LIB / "services" / "agenda_page.dart")
for termo in (
    "final GoogleService? google;",
    "_DialogoLoginGoogle",
    "CONEXÃO OPCIONAL COM O GOOGLE",
    "google-conexao",
    "google-estado",
    "google-cliente-id",
    "google-cliente-erro",
    "google-ajuda",
    "google-conectar",
    "google-desconectar",
    "google-codigo",
    "google-url",
    "google-abrir",
    "google-copiar-codigo",
    "google-aguardando",
    "google-cancelar",
    "Desconectar o Google?",
    "google-confirmar-desconectar",
    "Não conectada.",
    "sem conta",
    "Conectar é opcional e grátis",
    "Permissões mínimas:",
    "erroDeClienteId(",
    "iniciarLogin()",
    "aguardarLogin(",
    "revogar()",
    "SistemaAndroid.abrirUrl",
    "urlConsoleGoogle",
    "Nada é enviado nem apagado sem o seu “sim”.",
    "Tokens apagados e acesso revogado.",
    "Não consegui avisar o ",
    "Conexão com o Google desconectada pela tela.",
):
    exigir(termo in pagina, f"tela de agenda sem {termo!r}")
exigir("A tela não tem conexão com Gmail" not in pagina,
       "docstring antiga ainda diz que a tela não tem conexão com o Google")

# 5. Conversa: resumo, rascunho, agenda real, revogar e o local preservado.
voz = ler(LIB / "services" / "voice_conversation_page.dart")
for termo in (
    "final GoogleService? google;",
    "this.google,",
    "_googleSeConectado",
    "_tratarGoogle",
    "_tratarPedidoDeAgendaGoogle",
    "ehPedidoDeResumoDeEmails(",
    "ehPedidoDeRevogarGoogle(",
    "emailsImportantes(",
    "resumoDeEmails(",
    "criarRascunho(",
    "criarEvento(",
    "atualizarEvento(",
    "cancelarEvento(",
    "eventos(",
    "revogar()",
    "Google Agenda",
    "Fonte: Google Agenda.",
    "Nada é salvo no Google Agenda sem o seu sim.",
    "Nada é alterado no Google Agenda sem o seu sim.",
    "Nada é apagado do Google Agenda sem o seu sim.",
    "rascunho é criado no Gmail",
    "Rascunho criado no Gmail",
    "o JARVIS não enviou nada",
    "não está conectada",
    "opcional e gratuita",
    "responda ao João dizendo que…",
    "Desconectar a conta Google",
    "Nada é apagado sem o seu sim.",
    "Desconexão do Google preparada",
    "Google desconectado. Tokens apagados e acesso revogado.",
    "Nenhuma conta Google está conectada",
    "Não consegui consultar o Google Agenda agora",
    "Não consegui ler o Google Agenda agora",
    # Alternativa sem conta preservada:
    "comporEmail",
    "_definirPendenciaEmail(pronto, descricao, anexoBytes: bytes)",
    "o app de e-mail abre com o",
):
    exigir(termo in voz, f"conversa sem {termo!r}")
exigir("if (await _tratarGoogle(texto)) return;" in voz,
       "conversa não chama o tratador do Google")
exigir("if (await _tratarPedidoDeAgenda(texto)) return;" in voz
       and "if (await _tratarPedidoDeEmail(texto)) return;" in voz,
       "fluxos locais de agenda/e-mail sumiram da conversa")

# 6. Testes e suíte.
for nome in ("conta_google_store_test.dart", "google_service_test.dart",
             "agenda_page_test.dart", "agenda_conversa_test.dart"):
    exigir((TESTES / nome).is_file(), f"falta o teste Flutter {nome}")
exigir((TOOL / "conta_google_test.dart").is_file(),
       "falta o teste Dart puro da conta Google")

teste_loja = ler(TESTES / "conta_google_store_test.dart")
for termo in ("jarvis.google.tokens.v1", "salvar(conexao())", "apagar()",
              "cofre indisponível", "GOCSPX-segredo"):
    exigir(termo in teste_loja, f"teste do cofre sem {termo!r}")
teste_servico = ler(TESTES / "google_service_test.dart")
for termo in ("authorization_pending", "slow_down", "escoposGoogleTexto",
              "users/me/drafts", "users/me/profile", "is:important",
              "consultaGmailNaoLidos", "calendars/primary/events", "PATCH", "DELETE",
              "invalid_grant", "urlRevogarGoogle", "/send", "401"):
    exigir(termo in teste_servico, f"teste do serviço sem {termo!r}")
teste_pagina = ler(TESTES / "agenda_page_test.dart")
for termo in ("google-conectar", "google-cliente-id", "google-codigo",
              "google-desconectar", "google-confirmar-desconectar",
              "Não conectada.", "Conectada como maria@gmail.com.",
              "Conexão com o Google desconectada pela tela", "revogou",
              "loginCompleter"):
    exigir(termo in teste_pagina, f"teste da tela sem {termo!r}")
teste_conversa = ler(TESTES / "agenda_conversa_test.dart")
for termo in ("resuma os e-mails importantes de hoje",
              "responda para maria@exemplo.com",
              "rascunho é criado no Gmail",
              "marque reunião com Maria na terça às 15h",
              "o que tenho amanhã?",
              "Fonte: Google Agenda.",
              "remarque a reunião com Maria para quinta às 10h",
              "cancele a reunião com Maria",
              "desconecte o Gmail",
              "Google desconectado", "eventosCriados",
              "eventosAtualizados", "eventosCancelados", "revogou",
              "falhar", "Nenhuma conta Google está conectada"):
    exigir(termo in teste_conversa, f"teste de conversa sem {termo!r}")
exigir("chamadas, isEmpty" in teste_conversa,
       "teste de conversa não prova que o app de e-mail não abre com a conta Google")

dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/conta_google_test.dart" in dart_core,
       "test_dart_core.py não roda o teste puro da conta Google")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir("tests/test_bloco_163.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_163.py no test:all")

print("ok — bloco 163: conexão opcional com Gmail e Google Agenda (login gratuito, escopos mínimos e alternativa sem conta)")
