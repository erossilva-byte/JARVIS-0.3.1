# Bloco 187 — A conversa e o título do app falam a persona (2026-12-15)

Fase 5.3 do roteiro: “toda string visível vem de `persona.textos`”.

O `TextosDaPersona` já tinha nome do app, saudação, subtítulo, dica do campo e
frases de erro, mas a tela de conversa não o usava: o título do app era
“J.A.R.V.I.S. Nova” fixo, o compartilhamento assinava “J.A.R.V.I.S.”, o aviso
de geração dizia “J.A.R.V.I.S. está processando…” e o campo pedia “Digite uma
mensagem…”. Com o ULTRON no comando, tudo continuava com a voz do JARVIS.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| textos da conversa | núcleo | título do app, autor da resposta, aviso de processamento e dica do campo, derivados de `Persona.textos` | `TextosDaConversa.de` |
| persona em vigor | núcleo | `TextosDaConversa.atual` lê `PersonaAtiva.textos` | `TextosDaConversa.atual` |
| mapa para contrato | núcleo | `paraMapa()` com as quatro chaves | `TextosDaConversa.paraMapa` |
| título do app | app | `MaterialApp.title` usa `PersonaAtiva.textos.nomeApp` | `main.dart` |
| autor no compartilhamento | tela | “Você” ou o rótulo curto da persona (`JARVIS`/`ULTRON`) | `voice_conversation_page.dart` |
| aviso de geração | tela | “JARVIS está processando…” ou “ULTRON está processando…” | `voice_conversation_page.dart` |
| dica do campo | tela | “Fale ou escreva o pedido…” ou “Diga o comando.” | `voice_conversation_page.dart` |
| testes | Dart puro | 27 verificações: textos das duas personas, menção cruzada, mapa e persona em vigor | `tool/textos_da_conversa_test.dart` |

## Verificações

- `dart run --enable-asserts tool/textos_da_conversa_test.dart`: 27 verificações, 0 falhas.
- `flutter analyze --no-pub`: limpo.
- `flutter test --no-pub test/conversa_tela_test.dart test/conversa_persona_test.dart`: 12 testes OK.
- Suíte Flutter completa: 796 testes OK.
- Contratos 187, 186, 185, 184, 183, 146, timbre, personalidade Flutter,
  preflitos Android e interface, `test_ci_flutter` OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- O título do `MaterialApp` é lido quando o app abre; trocar de persona com o
  app aberto não renomeia a tarefa do Android até a próxima abertura. A
  conversa lê a persona a cada desenho.
- Saudação, subtítulo, frases de erro e nome da palavra de ativação continuam
  no `TextosDaPersona` sem uso em todas as telas; este bloco cobriu a conversa
  e o título.
- A tela inicial e as abas ainda têm textos próprios; não foram trocados aqui.
- Nada foi commitado.
