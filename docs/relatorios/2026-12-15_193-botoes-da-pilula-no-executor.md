# Bloco 193 — Botões e gestos da pílula ligados ao executor (2026-12-15)

Fase 4 do roteiro: a pílula do topo é conteúdo **e controles**, com os quatro
botões (lanterna, música, silêncio, falar agora) e os gestos (toque duplo,
arrasto para cima pausa a escuta, deslize para próxima faixa).

Desde o bloco 150 a pílula já desenhava os botões e enviava os ids pelo canal,
mas o bloco 150 e o 153 registraram o fio solto: o id chegava ao Dart com a
frase pronta e nenhuma tela executava nada. Além disso, a partir do bloco 154,
`PilulaService` e a troca de modo criavam dois `IlhaService` para o mesmo
canal; o segundo sobrescrevia o `aoAcao` do primeiro, e os toques podiam se
perder.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| tradução dos ids | núcleo | `AcaoDaPilula`: lanterna, música e silêncio viram a frase de `BotaoDaIlha.frase` com o estado atual; `proximaFaixa` vira “próxima música”; `falarAgora` e `pausarEscuta` têm tipo próprio; o botão de modo vira `trocaDeModo`; `expandir` e id desconhecido são ignorados | `core/acoes_da_pilula.dart` |
| execução | serviço | `AcoesDaPilulaService.receber`: tenta `ExecutorComandosAndroid`, depois `TarefasDaVoz`, e fala o resultado com `FalaJarvis`; falha também é falada, e “ninguém executou” não vira sucesso | `services/acoes_da_pilula_service.dart` |
| estado dos botões | serviço | lê lanterna e volume por `ExecutorComandosAndroid.estado()` e se há música tocando por `AparelhoService.midiaAtual`; sem resposta do Android usa o estado desligado e diz o que faltou | `comandos_android_service.dart` |
| pausar escuta | serviço | chama `jarvisKwsController.stop()` e relata `Escuta pausada.` ou a falha; não fala em voz alta | `acoes_da_pilula_service.dart` |
| ouvinte único | serviço | `AcoesDaPilulaService.ligar()` usa `IlhaService.compartilhada`, manda ids de troca para o takeover e o resto para as ações; a troca para ULTRON ou a volta ao JARVIS continua com o mesmo takeover, e o atalho do sistema usa o mesmo ouvinte | `main.dart` |
| canal único | serviço | `IlhaService.compartilhada`; `PilulaService` e `TrocaPelaIlhaService` passam a usar a mesma instância e não sobrescrevem mais o `aoAcao` | `ilha_service.dart`, `pilula_service.dart`, `troca_ilha_service.dart` |
| falar agora no Android | Android | `JarvisIlha.abrirVoz()` abre o app com `MainActivity.ACAO_VOZ` no botão e no toque duplo, mantendo o aviso no canal | `JarvisIlha.kt` |
| testes | Dart puro | 38 verificações: botões com estado, gestos, troca de modo, espaços e ignorados | `tool/acoes_da_pilula_test.dart` |
| testes | Flutter | 13 testes com fakes: lanterna, estados, queda para tarefas, falha honesta, pausa, microfone, troca, ignorados, ouvinte único, dono único do canal e leitura do estado | `test/acoes_da_pilula_service_test.dart` |

## Verificações

- `dart run --enable-asserts tool/acoes_da_pilula_test.dart`: 38 verificações, 0 falhas.
- `flutter test test/acoes_da_pilula_service_test.dart`: 13 testes OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: 811 testes OK.
- `python3 tests/test_dart_core.py`: OK (inclui o teste puro novo).
- Contratos 193, 192, 191, 190, 155, 154, 150, testes de timbre e
  personalidade Flutter, preflitos Android e interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Kotlin não compila neste ambiente e nenhum botão foi tocado em aparelho. O
  caminho do “falar agora” pelo `ACTION_VOZ` foi conferido por contrato.
- O estado dos botões é lido na hora do toque; o rótulo da pílula só muda
  quando o retrato é atualizado (o relógio de 30 s continua como antes, e o
  áudio/bateria reais do retrato seguem parcialmente ligados).
- “Pausar a escuta” chama `JarvisKwsController.stop()`; não há um estado
  “pausado” separado de “parado” no aparelho.
- O resultado falado depende do canal de voz; se a fala falhar, o comando já
  executado continua valendo e o resultado fica `falou: false`.
- Nada foi commitado.
