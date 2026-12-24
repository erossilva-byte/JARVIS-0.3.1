# Fase 5 — Proatividade e aviso ao abrir (infraestrutura)

Data: 2026-12-24
Versão: 3.11.0 (311000) — fechamento da Fase 5

## O que foi feito

- **Regras puras — `core/briefing.dart`**:
  - `BriefingConfig`: `avisarAoAbrir`, seções (`emails`, `agenda`, `tarefas`,
    `noticias`, `clima`), horário do aviso (padrão `07:00`), silêncio até a
    meia-noite (`silenciarHoje`), VIPs e palavras-chave; JSON da chave
    `jarvis.briefing.config.v1`.
  - `BriefingEstado`: itens vistos no dia (`jaVisto`, `marcarVistos`), virada
    de dia e último resumo; JSON da chave `jarvis.briefing.estado.v1`.
  - `BriefingItem` e `Briefing`: itens por seção, avisos honestos, seções com
    falha, `semConta`, marca de cache; JSON da chave `jarvis.briefing.cache.v1`.
  - Classificação de e-mail importante (`emailImportante`): rótulo IMPORTANT,
    estrela, remetente VIP ou palavra-chave no assunto/resumo.
  - Resumo extrativo local (`resumoExtrativo`): sem IA, sem rede, sem provedor.
  - Montagem (`montarBriefing`) com seções desligadas respeitadas e aviso
    “Conta Google não conectada” quando falta conta e alguma seção de conta está
    ligada.
  - Fala curta (`falaCurta`), “ler o primeiro” (`falaDoPrimeiro`) e texto da
    notificação (`textoDaNotificacao`).
  - Timeouts: 6 s por fonte e 12 s no total; cache válido por 30 minutos.

- **Coletor puro — `core/briefing_coletor.dart`**:
  - `coletarBriefing` chama as fontes em paralelo com `BriefingFontes`
    (funções injetáveis), marca `timeout` por fonte, `offline` sem chamar
    ninguém, `tentou/ok/erro` por seção e `tudoFalhou` quando todas falham.
  - Fonte nula (sem conta conectada) não é chamada nem contada como falha.

- **Serviços**:
  - `services/briefing_store.dart`: lê/grava configuração, estado do dia e cache
    nas três chaves `jarvis.briefing.*.v1`.
  - `services/briefing_service.dart`: reutiliza `GmailService`,
    `AgendaGoogleService`, `NoticiasService`, `ClimaService`,
    `ContaGoogleService` e `AparelhoService` (não há segundo cliente HTTP nem
    segundo relógio). Respeita:
    - **ligado/desligado**, horário e “silenciar hoje”;
    - **offline** (detectado por `AparelhoService.infoDispositivo().rede ==
      'offline'`): nenhuma fonte é chamada; usa o cache válido (30 min) marcado
      como `CACHE`; sem cache, aviso honesto;
    - **sem conta conectada**: e-mails/agenda/tarefas ficam de fora, notícias e
      clima continuam, e o briefing avisa que falta conectar;
    - **discrição e mídia**: com `Discreicao` ligada ou mídia tocando
      (`EstadoDaMusica.tocando`), a fala curta não sai; o cartão continua com o
      texto;
    - **sem repetição**: itens já mostrados hoje não aparecem de novo;
    - **sem envio**: o briefing só lê; não chama `enviar` nem cria rascunho.
    - Notificação nativa pelo canal `com.jarvis.nova/briefing`.
  - `services/briefing_ao_abrir.dart`: roda uma vez na abertura, sem segurar a
    tela, no mesmo desenho de `RotinasAoAbrir`. Chamado em `main.dart` antes de
    `runApp`.
  - `services/ferramentas_fase5_service.dart`: executa “resumo do dia”,
    “desligar aviso de e-mail” (ou de outra seção) e “silenciar hoje”.
  - `services/briefing_page.dart`: Ajustes ▸ **Avisar ao abrir** — interruptor,
    seções individuais, horário, silenciar hoje, VIPs, palavras-chave e
    “Gerar resumo agora”.
  - `services/briefing_card.dart`: cartão na home (`CommandCenter`) com fala
    curta, até três itens, “Ler o primeiro”, “Responder” (quando o primeiro
    item é e-mail com remetente; abre a Conta Google), “Abrir no app” (Gmail
    ou Agenda) e “Silenciar hoje”.

- **Voz — `core/ferramentas_fase5.dart` + `TarefasDaVoz`**:
  - “resumo do dia” / “briefing” → gera e fala o resumo;
  - “desligar aviso de e-mail” (e agenda/tarefas/notícias/clima) → desliga só a
    seção pedida, sem confirmação falada (ajuste reversível em Ajustes);
  - “silenciar os avisos hoje” → silencia até a meia-noite.

- **Android**:
  - `android/JarvisBriefing.kt`: notificação nativa do resumo do dia, com canal
    próprio, `PendingIntent` que abre o app, `notificar`/`cancelar` e resposta
    estruturada `ok/mensagem` (falha de permissão não finge sucesso).
  - `MainActivity.kt`: canal `com.jarvis.nova/briefing` (`notificar`,
    `cancelar`).
  - `tool/prepare_android_sistema.py`: copia `JarvisBriefing.kt`.

- **Documentação e contrato**:
  - `tests/test_fase_5.py` no `npm run test:all`;
  - `tests/test_dart_core.py` com `briefing_test`, `briefing_coletor_test` e
    `ferramentas_fase5_test`;
  - `tests/test_bloco_117.py`: `briefing_page.dart` declarada em `EXCLUIDOS`
    (tela de ajustes, aberta a partir de Ajustes).

## Regras de privacidade

- O cache do briefing (que pode conter assunto de e-mail) fica em
  `jarvis.briefing.cache.v1` e **não** entra no backup (`prefixosDePreferencia`
  em `core/backup.dart` não inclui `jarvis.briefing`).
- Nada sai do aparelho além das chamadas já existentes às APIs da Fase 4
  (Gmail, Calendar, Tasks, RSS do Google Notícias e Open-Meteo).

## Limites declarados

- Com o app fechado, o Flutter não roda: a coleta acontece ao abrir/retomar o
  app. A notificação nativa avisa o resumo do momento da abertura; não há
  coleta em segundo plano com o app morto (seria preciso WorkManager +
  revalidação de OAuth, fora do escopo médio desta fase).
- No Android 13+, a notificação depende da permissão de notificações; sem ela
  a resposta nativa é `ok=false` e o cartão na tela continua mostrando o
  resumo.
- O resumo é extrativo local (corte do assunto/resumo); não há resumo por IA
  nesta fase — a IA opcional com consentimento fica para depois.
- “Em ligação” não foi detectado por não haver método nativo de leitura de
  chamada ativa; a discrição e a mídia tocando são respeitadas.
- Sem Flutter/Android SDK neste ambiente, Kotlin/Java não foi compilado,
  `flutter analyze`, `flutter test` e build do APK não rodaram; o cartão, a
  página e a notificação não foram vistos em aparelho.

## Como conferir sem aparelho

```bash
cd flutter_app
dart --enable-asserts tool/briefing_test.dart
dart --enable-asserts tool/briefing_coletor_test.dart
dart --enable-asserts tool/ferramentas_fase5_test.dart
cd ..
python3 tests/test_fase_5.py
python3 tests/test_bloco_117.py
python3 tests/test_fase_4.py
```

## Checklist de aceite em aparelho (quando houver build)

1. Com “Avisar ao abrir” desligado, nada aparece nem fala ao abrir.
2. Com tudo ligado e conta conectada, o cartão mostra o resumo, a notificação
   aparece e a fala curta sai (fora do modo discrição).
3. Em modo avião, o resumo usa o cache (marcado `CACHE`) ou avisa que não há
   resumo guardado.
4. Sem conta conectada, o cartão avisa que falta conectar e ainda mostra
   notícias/clima.
5. Reabrir no mesmo dia não repete os mesmos itens.
6. “Silenciar hoje” some com o cartão até a meia-noite.
7. “Resumo do dia” e “desligar aviso de e-mail” funcionam pela voz.
8. Nenhum e-mail é enviado ou respondido sozinho.
