# Fase 4 — Gmail, agenda e notícias

Versão: 3.10.0 (310000) — fechamento da Fase 4.
Data: 2026-12-24

## O que a Fase 4 entrega

- **Conta Google (OAuth 2.0 + PKCE S256)**: consentimento pelo navegador
  (`com.jarvis.nova:/oauth2redirect`), escopos incrementais
  (`gmail.readonly`, `gmail.modify`, `gmail.send`, `calendar.readonly`,
  `tasks.readonly`), tokens cifrados com AES-256-GCM no Android Keystore,
  renovação quando faltam 5 minutos ou em HTTP 401, desconectar com revogação
  e limpeza de cache.
- **Gmail (`JarvisGmail.kt` + `core/gmail.dart`)**: listar, ler, buscar, criar
  rascunho, responder em rascunho, enviar **só com confirmação explícita**,
  arquivar, etiquetar e marcar como lido. Resposta estruturada
  `ok/dados/erro/codigo` e risco por ação (0 leitura, 1 muda a caixa, 2 envio).
- **Agenda e Tarefas (`JarvisAgendaGoogle.kt` + `core/agenda_google.dart`)**:
  listar eventos do período, listar tarefas pendentes, criar evento, criar
  tarefa e concluir tarefa. Separado do `JarvisAgenda` local de alarmes.
- **Roteador e voz (`core/ferramentas_fase4.dart`)**: 8 ferramentas com risco
  e confirmação; comandos como “o que tenho de importante no e-mail?”,
  “responde pro João que chego às 14h” (rascunho + confirmação), “o que tenho
  na agenda hoje?”, “quais minhas tarefas?”, “últimas notícias” e “cria um
  evento reunião com João amanhã às 10h”. Ligado em `TarefasDaVoz`.
- **Notícias (`core/noticias_manchetes.dart` + `noticias_service.dart`)**:
  reutiliza o RSS do Google Notícias do `PalcoService`, extrai 3 manchetes
  com fonte, deduplica por título normalizado e link, e guarda cache de 30
  minutos em `jarvis.noticias.cache`. Sem conta e sem chave.
- **Ajustes ▸ Conta Google (`conta_google_page.dart`)**: conectar, estado,
  escopos, último erro, desconectar e aviso honesto quando o ID de cliente
  OAuth ainda não foi configurado.

## Como configurar o projeto Google Cloud (sem segredo no APK)

1. Crie um projeto no Google Cloud e ative **Gmail API**, **Google Calendar
   API** e **Google Tasks API**.
2. Configure a tela de consentimento OAuth (uso externo ou interno).
3. Em **Credenciais**, crie um **ID de cliente OAuth do tipo Android** com:
   - pacote: `com.jarvis.nova`;
   - impressão SHA-1 do certificado usado no build.
4. Crie `flutter_app/android/app/src/main/res/values/google_oauth.xml` com:

   ```xml
   <resources>
     <string name="google_oauth_client_id" translatable="false">SEU_ID_AQUI</string>
   </resources>
   ```

   O ID de cliente não é segredo. **Não** crie cliente do tipo “app para
   desktop” nem coloque segredo de cliente no APK ou no repositório.
5. O filtro de retorno `com.jarvis.nova:/oauth2redirect` é inserido pela
   preparação do Android (`prepare_android_kws.py`).

## Decisões e limites honestos

- Sem `google_oauth_client_id`, a tela diz que a conta não está configurada
  e não abre consentimento.
- Tokens ficam só no aparelho, cifrados com o Keystore; o Flutter recebe
  apenas estado e dados. Desconectar revoga o token, apaga o cofre nativo e
  limpa `jarvis.google.cache` e `jarvis.noticias.cache`.
- Envio de e-mail é bloqueado **duas vezes** sem `confirmado: true`: no
  serviço Flutter e na ponte Kotlin.
- As notícias não dependem da conta Google; continuam funcionando offline com
  o último cache (marcado como vencido).
- Sem Flutter/Android SDK neste ambiente, Kotlin/Java não foram compilados e
  o fluxo real com uma conta Google não foi exercitado. A prova são os testes
  Dart puros com respostas simuladas e o contrato Python.
- O resumo falado, a leitura real de e-mails e a permissão incremental de
  envio só podem ser medidos em aparelho com conta de teste.

## Critérios de aceite (checklist em aparelho)

- [ ] Conectar conta de teste, ver o e-mail no estado e desconectar.
- [ ] Desconectar revoga o acesso e apaga tokens/cache (conferir em Ajustes).
- [ ] “o que tenho de importante no e-mail?” fala o resumo real.
- [ ] “responde pro João que chego às 14h” cria rascunho e só envia após
      confirmação.
- [ ] “últimas notícias” traz 3 manchetes com fonte, sem repetir.
- [ ] Sem conta conectada, a resposta diz que falta conectar.
