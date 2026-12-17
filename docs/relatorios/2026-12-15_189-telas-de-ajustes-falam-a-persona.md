# Bloco 189 — Ajustes, módulos, bloqueio e tarefas falam a persona (2026-12-15)

Fase 5.3 do roteiro: “toda string visível vem de `Persona.textos`”.

Depois dos blocos 186 (notificação do serviço), 187 (conversa e título do app)
e 188 (tela inicial e menu), sobravam rótulos fixos no JARVIS em telas de
ajustes: a lista de módulos dizia “Capacidades do J.A.R.V.I.S.”, a tela de
personalidade dizia “COMO O J.A.R.V.I.S. FALA”, o bloqueio dizia “J.A.R.V.I.S.
BLOQUEADO”, o app de visita mostrava “J.A.R.V.I.S.”, os textos do envio sem
toque e do limite de acessibilidade citavam o JARVIS, e os títulos de tarefa
começavam com “JARVIS · ”.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| textos de telas | núcleo | títulos de módulos, personalidade, bloqueio, visita, prefixo de tarefa, envio sem toque e limite de acessibilidade derivados de `Persona` | `TextosDasTelas.daPersona` |
| persona em vigor | núcleo | `TextosDasTelas.atual` lê `PersonaAtiva.atual` | `TextosDasTelas.atual` |
| mapa para contrato | núcleo | `paraMapa()` com as oito chaves | `TextosDasTelas.paraMapa` |
| lista de módulos | tela | “Capacidades do J.A.R.V.I.S.” ou “Capacidades do ULTRON” | `systems_view.dart` |
| personalidade | tela | “COMO O J.A.R.V.I.S. FALA” ou “COMO O ULTRON FALA” | `personalidade_page.dart` |
| bloqueio e visita | tela | “J.A.R.V.I.S. BLOQUEADO” ou “ULTRON BLOQUEADO”; nome no app de visita | `bloqueio_page.dart`, `modo_visita_page.dart` |
| acessibilidade | tela | envio sem toque ligado/desligado e limite de leitura citam a persona | `acessibilidade_page.dart` |
| títulos de tarefa | tela | “JARVIS · ” ou “ULTRON · ” nas notificações e avisos de tarefa | `tarefas_page.dart` |
| testes | Dart puro | 46 verificações: textos das duas personas, menção cruzada, mapa e persona em vigor | `tool/textos_das_telas_test.dart` |

## Verificações

- `dart run --enable-asserts tool/textos_das_telas_test.dart`: 46 verificações, 0 falhas.
- `flutter analyze --no-pub`: limpo.
- `flutter test --no-pub test/widget_test.dart test/bloqueio_page_test.dart test/modo_visita_page_test.dart test/personalidade_page_test.dart test/acessibilidade_page_test.dart`: 26 testes OK.
- `flutter test --no-pub test/tarefas_page_test.dart`: OK.
- Suíte Flutter completa: 796 testes OK.
- Contratos 189, 188, 187, 186, 146, timbre, personalidade Flutter, preflitos
  Android e interface, `test_ci_flutter` OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Os sons do takeover (Fase 5.4) continuam fora: o JARVIS ainda não tem os dois
  arquivos próprios e não há reprodução de áudio ligada à tela de takeover.
- Sobram textos neutros e estáticos em outras telas (ajustes de notificações,
  tutorial, pareamento, backup); só as telas citadas foram trocadas aqui.
- O título da tarefa é lido quando o aviso é montado; trocar de persona depois
  não reescreve avisos já criados.
- Nada foi commitado.
