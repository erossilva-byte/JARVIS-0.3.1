# Bloco 199 — Próximo alarme no painel da pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra **“próximo alarme”** da pílula do topo
passa a aparecer no painel expandido, lida do Android e formatada em Dart puro.

Antes disto a pílula não dizia nada sobre despertador. O painel mostrava hora,
data, estado, faixa, privacidade e os botões; o próximo alarme do aparelho não
chegava ao retrato.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| leitura no Android | Android | `JarvisAmbiente.lerProximoAlarme`: `AlarmManager.nextAlarmClock?.triggerTime` e `Settings.System.NEXT_ALARM_FORMATTED`; entra no mapa do método `ambiente` como `proximoAlarme` com `disponivel`, `quandoMs` e `rotulo` | `android/JarvisAmbiente.kt` |
| núcleo | núcleo | `ProximoAlarme.deMapa` lê o mapa; sem `disponivel: true` fica “não sei” (texto vazio); `paraMapa` devolve o mesmo formato | `core/proximo_alarme.dart` |
| texto | núcleo | `texto(agora)`: `alarme 07:30 (em 2 h 10 min)`, `alarme amanhã 07:00 (em 1 d)`, `alarme 18/12 09:00`, `alarme 07:30` para alarme passado, `nenhum alarme ligado` quando o Android respondeu sem alarme, vazio quando não houve leitura | `core/proximo_alarme.dart` |
| distância | núcleo | `distancia(agora)`: `em 2 h 10 min`, `em 40 min`, `em menos de 1 min`; vazio quando já passou ou não há horário | `core/proximo_alarme.dart` |
| ambiente e leitura | núcleo | `AmbienteDaPilula.proximoAlarme` (deMapa/paraMapa) e `LeituraDaPilula.deFontes` levam o alarme do método `ambiente` | `core/ambiente_da_pilula.dart`, `core/leitura_da_pilula.dart` |
| retrato e painel | núcleo | `PilulaViva.montar` formata o alarme com a hora do retrato; `RetratoDaIlha.proximoAlarme` entra em `linhasDoPainel`, no mapa e na comparação de “mudou” | `core/pilula_viva.dart`, `core/ilha.dart` |
| serviço | serviço | `PilulaService` passa o alarme da última leitura para o retrato | `services/pilula_service.dart` |
| Android | Android | `JarvisIlha` ganha `textoAlarme` no painel, escondido quando o texto vem vazio | `android/JarvisIlha.kt` |
| testes | Dart puro | novo `tool/proximo_alarme_test.dart`: leitura, roundtrip, textos por dia, distância e retrato/painel | `tool/proximo_alarme_test.dart` |
| testes | Flutter | 1 teste novo em `test/pilula_service_test.dart` (alarme no painel e reenvio quando muda) e expectativas de linha ausente no teste de falha do ambiente | `test/pilula_service_test.dart` |

## Verificações

- `dart run --enable-asserts tool/proximo_alarme_test.dart`: OK.
- `flutter test test/pilula_service_test.dart`: OK (16 testes).
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: OK.
- `python3 tests/test_dart_core.py`: OK.
- Contratos 199, 198, 197, 195, 194, 193, 190, 154, 150,
  `test_sistema_android`, preflitos Android/interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico; o Kotlin (`JarvisAmbiente`, `JarvisIlha`)
  não compila neste ambiente. A leitura do alarme e a linha do painel foram
  conferidas por contrato e pela leitura do código, não por toque real.
- `AlarmManager.nextAlarmClock` só devolve horário quando o app do relógio usa
  `AlarmClockInfo`; alarmes criados por outros apps podem chegar só como rótulo
  (`NEXT_ALARM_FORMATTED`), e o texto mostra o rótulo do sistema sem inventar
  horário.
- Os dois modos não têm permissão extra; se o Android esconder o rótulo ou não
  houver alarme, a linha diz “nenhum alarme ligado”. Se o método `ambiente`
  falhar, a linha some do painel (não afirma nada).
- A atualização do alarme segue o relógio da pílula (30 s); um alarme criado
  agora aparece na próxima atualização.
- Nada foi commitado.
