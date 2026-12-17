# Bloco 203 — Uso de tokens de IA do dia na pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra **“uso de dados/tokens do dia”** ganha uma
linha no painel expandido da pílula com as respostas de IA e os tokens que os
provedores informaram hoje.

O número não é estimado. Quando o provedor manda `usage`, a chamada soma
`prompt_tokens` e `completion_tokens`; quando não manda, a chamada entra na
contagem de respostas e a linha diz “tokens não informados”. Ao virar o dia
local, a contagem recomeça.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| contagem | núcleo | `UsoDoDia`: `chaveDoDia` (`AAAA-MM-DD` local), `registrar` soma chamadas e tokens e zera na virada do dia, negativos viram zero, `paraMapa`/`deMapa` com dia vencido ou inválido virando vazio, `formatarInteiro` com ponto de milhar | `core/uso_do_dia.dart` |
| linha | núcleo | `texto()`: “hoje: N respostas de IA · X tokens”, “hoje: 1 resposta de IA · tokens não informados” ou vazio sem respostas | `core/uso_do_dia.dart` |
| SSE | núcleo | `SseParser(aoUso:)` lê `usage` em qualquer bloco `data:` (inclusive com `choices` vazio) e repassa entrada e saída sem virar texto | `core/sse.dart` |
| armazenamento | serviço | `UsoDoDiaStore` grava JSON em `SharedPreferences` (`jarvis.uso.ia.dia`), lê o dia e ignora falha de armazenamento | `services/uso_do_dia_store.dart` |
| provedor | serviço | `ProviderService` anota o uso em `complete` (bloco `usage` ou só a chamada), pede `stream_options.include_usage` no fluxo, repete o pedido sem ele se o provedor responder 400 e anota tokens do SSE ao fim do fluxo | `services/provider_service.dart` |
| pílula | núcleo | `RetratoDaIlha.usoDoDia` entra em `linhasDoPainel` e no mapa; `LeituraDaPilula.usoDoDia`; `PilulaViva.montar(usoDoDia:)` e comparação em `mudou`; `PilulaService.lerUsoDoDia` lê o armazenamento | `core/ilha.dart`, `core/leitura_da_pilula.dart`, `core/pilula_viva.dart`, `services/pilula_service.dart` |
| Android | Android | `textoUsoDoDia` no painel expandido, depois dos últimos comandos e antes dos botões; `View.GONE` quando vazio | `android/JarvisIlha.kt` |
| testes | Dart puro | novo `tool/uso_do_dia_test.dart`: 44 verificações | `tool/uso_do_dia_test.dart` |
| testes | Flutter | 4 testes novos em `test/provider_service_test.dart`, 1 em `test/pilula_service_test.dart` (18 testes) e novo `test/uso_do_dia_store_test.dart` (3 testes) | `test/provider_service_test.dart`, `test/pilula_service_test.dart`, `test/uso_do_dia_store_test.dart` |

## Verificações

- `dart run --enable-asserts tool/uso_do_dia_test.dart`: OK (44 verificações).
- `flutter test test/provider_service_test.dart test/pilula_service_test.dart test/uso_do_dia_store_test.dart`: OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: 838 testes OK.
- `python3 tests/test_dart_core.py`: OK (com “uso do dia: tokens, virada do dia,
  SSE e painel da pílula”).
- Contratos 203, 202, 201, 200, 197, `test_sistema_android`,
  preflitos Android/interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico; o Kotlin (`JarvisIlha`) não compila neste
  ambiente. A linha do painel foi conferida por contrato e teste puro.
- “Uso de dados” móvel (bytes de rede) não foi medido; a linha cobre somente
  respostas de IA e tokens. O armazenamento é o `SharedPreferences` do app, não
  há banco nem histórico por dia além de hoje.
- O pedido `stream_options.include_usage` segue o padrão OpenAI. Se o provedor
  recusar com 400, o pedido é repetido sem ele (um envio extra nesse caso); se
  o provedor aceitar mas não mandar `usage`, a resposta conta sem tokens.
- A contagem só vale para chamadas feitas pelo `ProviderService` do Flutter;
  chamadas de outros caminhos que não passam por ele não entram.
- Nada foi commitado.
