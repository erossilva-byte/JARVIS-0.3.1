# Bloco 185 — A voz do aparelho só fica iniciada quando precisa (2026-12-15)

Fase 3 do roteiro: “quando a voz externa está ligada e funcionando, desligar a
voz local naquele aparelho (`TextToSpeech` só é inicializado como reserva)”.

O bloco 138 já tinha o `CanalDeFala` (uma voz por turno, externa com prazo e
local como último recurso), mas o `JarvisVoz` criava o `TextToSpeech` no
construtor: o motor do aparelho ficava iniciado o tempo todo, mesmo com a voz
externa no comando. Eram dois motores carregados e a chance de sobreposição de
timbre quando a nuvem falhava no meio da resposta.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| decisão da reserva | núcleo | voz externa desligada → aparelho principal; prazo vencido → aparelho principal; microfone aberto → aparelho pronto; externa falou → pode desligar; externa ainda não falou → aparelho pronto | `decidirReservaDaVoz` |
| papel e motivo | núcleo | `PapelDaVozDoAparelho.principal/reserva`, `DecisaoDaReserva.liberar` e motivo em português | `DecisaoDaReserva` |
| resumo | núcleo | “Voz do aparelho desligada (reserva).” ou “Voz do aparelho pronta (principal/reserva).” | `resumoDaReserva` |
| motor sob demanda | Android | o `TextToSpeech` nasce em `garantirMotor()`, chamado por `falar`, `falarEmFila` e `status`; o `init` só lê preferência e persona | `JarvisVoz` |
| desligar o motor | Android | `liberarMotor()` fecha o sintetizador, limpa fila/foco e zera `motorEmUso`, `temPortugues` e `vozEscolhida`; preferência e motor escolhido continuam | `JarvisVoz.liberarMotor` |
| canal | Android | método `liberarMotor` no canal `com.jarvis.nova/voz` | `MainActivity` |
| ponte Dart | serviço | `liberarMotor()` chama o canal e devolve `false` fora do Android | `VozJarvis` |
| aplicação na fala | serviço | depois de cada fala externa bem-sucedida (fala e fluxo), `FalaJarvis` consulta o núcleo e desliga o motor local quando a decisão permite | `FalaJarvis._liberarLocalSeReserva` |
| testes | Dart puro | 21 verificações: regras, ordem, motivos e resumo | `tool/voz_de_reserva_test.dart` |
| testes da fala | unit | 4 verificações novas: externa falando libera, externa desligada não libera, externa com erro não libera, fluxo libera | `test/fala_jarvis_test.dart` |

## Verificações

- `dart run --enable-asserts tool/voz_de_reserva_test.dart`: 21 verificações, 0 falhas.
- `flutter analyze --no-pub`: limpo.
- `flutter test --no-pub test/fala_jarvis_test.dart`: 14 testes OK.
- Suíte Flutter completa: 796 testes OK.
- Contratos 185, 184, 183, 146, timbre, preflights Android e interface,
  `test_ci_flutter` OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Kotlin não compila neste ambiente; a esteira de APK não rodou.
- O `status()` abre o motor para a tela de timbre: abrir a tela conta como uso
  e o motor fica iniciado até a próxima fala externa liberá-lo.
- A reserva é aplicada depois da fala externa; se o app for fechado no meio de
  uma fala, o motor local pode ficar iniciado até o processo terminar.
- `liberarMotor` não mexe na preferência nem no motor escolhido; a próxima
  fala local recria o `TextToSpeech` no mesmo pacote.
- Nada foi commitado.
