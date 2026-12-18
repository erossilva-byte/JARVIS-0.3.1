# Bloco 190 — Sons do takeover por persona (2026-12-15)

Fase 5.4 do roteiro: “JARVIS → ULTRON: som `sfx_mode_switch` + takeover …
ULTRON → JARVIS: mesma estrutura, azul … o ULTRON já tem `sfx_mode_switch.wav`
e `sfx_jarvis_takeover.wav`; o JARVIS precisa de dois sons próprios (ou licença
equivalente)”.

Antes deste bloco, o núcleo marcava os dois sons do JARVIS como indisponíveis,
os três arquivos não estavam no repositório e nenhuma tela tocava som na troca:
o takeover era só visual.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| sons próprios do JARVIS | assets | `sfx_jarvis_retake.wav` (varredura descendente de 660 → 220 Hz) e `sfx_mode_switch.wav` (dois bipes), sintetizados com `wave` do Python; sem licença de terceiros | `assets/sons/` |
| som do ULTRON | assets | `sfx_jarvis_takeover.wav` (varredura ascendente de 200 → 660 Hz) e o mesmo `sfx_mode_switch.wav` | `assets/sons/` |
| empacotamento | build | `pubspec.yaml` inclui `assets/sons/` | `pubspec.yaml` |
| lista fechada | núcleo | três nomes conhecidos; nome fora da lista ou com `..` não é aceito | `SonsDaTroca.arquivoDisponivel` |
| ordem de toque | núcleo | troca de modo primeiro, som da persona depois; som indisponível no plano não entra | `SonsDaTroca.emOrdem` |
| plano de troca | núcleo | `TrocaDePersona.entre` marca os três sons como disponíveis para as duas personas | `troca_persona.dart` |
| reprodução no Flutter | serviço | `SomDaTrocaService.tocar(plano)` manda os arquivos ao canal `com.jarvis.nova/som`; fora do Android devolve 0 sem erro | `SomDaTrocaService` |
| tela de takeover | tela | toca os sons ao abrir; para ao pular e ao fechar | `TakeoverPage` |
| reprodução no Android | Android | `JarvisSonsDaTroca` confere a lista, copia o asset do APK para o cache e toca com `MediaPlayer` em sequência; erro em um som passa para o próximo | `JarvisSonsDaTroca` |
| canal | Android | métodos `tocarTroca` e `pararTroca` no canal `com.jarvis.nova/som` | `MainActivity` |
| preparador do APK | build | copia `JarvisSonsDaTroca.kt` | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 19 verificações: lista fechada, caminho com `..`, plano das duas personas, ordem, plano vazio, som indisponível e um só som | `tool/sons_da_troca_test.dart` |

## Verificações

- `dart run --enable-asserts tool/sons_da_troca_test.dart`: 19 verificações, 0 falhas.
- `flutter analyze --no-pub`: limpo.
- `flutter test --no-pub test/conversa_persona_test.dart test/troca_ilha_service_test.dart`: 10 testes OK.
- Suíte Flutter completa: 796 testes OK.
- Contratos 190, 189, 188, 187, 186, 146, timbre, personalidade Flutter,
  preflitos Android e interface, `test_ci_flutter` OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Kotlin não compila neste ambiente e a esteira de APK não rodou; nenhum som
  foi ouvido em aparelho.
- Os arquivos são tons sintetizados (bipes e varreduras), não o pacote de sons
  licenciado do ULTRON; servem como sons próprios até uma licença melhor.
- O Android copia o WAV do APK para o cache a cada toque; se o cache falhar, o
  takeover segue em silêncio, sem erro.
- O `MediaPlayer` toca em sequência; o botão pular e o fechamento da tela param
  o som, mas não há mistura com a música do aparelho (o foco de áudio do
  takeover não foi pedido).
- Nada foi commitado.
