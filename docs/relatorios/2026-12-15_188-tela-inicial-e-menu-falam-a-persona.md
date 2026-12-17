# Bloco 188 — A tela inicial e o menu falam a persona (2026-12-15)

Fase 5.3 do roteiro: “trocar de modo troca tudo — abas, títulos, rótulos…”.

Depois dos blocos 186 (notificação do serviço) e 187 (conversa e título do
app), a tela inicial continuava fixa no JARVIS: a barra dizia “J.A.R.V.I.S.
NOVA” e “PERSONAL AI SYSTEM”, as faixas de microfone diziam “JARVIS MUDO” e
“JARVIS ATIVO”, e o menu lateral dizia “COMMAND CENTER” e “J.A.R.V.I.S. Nova”.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| textos da tela inicial | núcleo | nome na barra e no menu, subtítulo, rótulo do menu e faixas de microfone derivados de `Persona.textos` | `TextosDaInicio.de` |
| persona em vigor | núcleo | `TextosDaInicio.atual` lê `PersonaAtiva.textos` | `TextosDaInicio.atual` |
| mapa para contrato | núcleo | `paraMapa()` com as seis chaves | `TextosDaInicio.paraMapa` |
| barra do topo | tela | nome e subtítulo vêm da persona; JARVIS mantém “J.A.R.V.I.S. NOVA” e o subtítulo da persona | `home_screen.dart` |
| faixas de microfone | tela | “JARVIS MUDO/ATIVO …” ou “ULTRON MUDO/ATIVO …” | `home_screen.dart` |
| menu lateral | tela | “COMMAND CENTER / J.A.R.V.I.S. Nova” ou “CONTROLE ULTRON / ULTRON” | `drawer.dart` |
| testes | Dart puro | 35 verificações: textos das duas personas, menção cruzada, mapa e persona em vigor | `tool/textos_da_inicio_test.dart` |

## Verificações

- `dart run --enable-asserts tool/textos_da_inicio_test.dart`: 35 verificações, 0 falhas.
- `flutter analyze --no-pub`: limpo.
- `flutter test --no-pub test/widget_test.dart`: 6 testes OK (a barra do JARVIS
  continua a mesma).
- Suíte Flutter completa: 796 testes OK.
- Contratos 188, 187, 186, 185, 146, timbre, personalidade Flutter, preflitos
  Android e interface, `test_ci_flutter` OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- O subtítulo do JARVIS mudou de “PERSONAL AI SYSTEM” para “ASSISTENTE PESSOAL”,
  que é o `subtitulo` de `Persona.textos`; era o único texto fixo que não vinha
  da persona.
- Outras telas (ajustes, acessibilidade, tarefas, bloqueio, menu de módulos)
  ainda têm rótulos próprios com “JARVIS”; não foram trocados aqui.
- A cor da interface não muda com a persona; só o texto. A cor da pílula e do
  takeover já segue a persona.
- Nada foi commitado.
