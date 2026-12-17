# Bloco 195 — A pílula respeita tela bloqueada, privacidade e app em foco (2026-12-15)

Fase 4 do roteiro: as regras de convivência da pílula do topo passam a receber
o estado real do ambiente da tela (tela de senha, app em foco e microfone/
câmera em uso).

O bloco 194 declarou nos limites que o retrato ainda não tinha tela bloqueada,
microfone/câmera em uso e app em foco. O Android já conferia a tela bloqueada no
desenho e o serviço de acessibilidade já guardava o último pacote visto; agora
os dois chegam ao retrato junto com a vigilância de microfone/câmera.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| ambiente da tela | núcleo | `AmbienteDaPilula` (tela bloqueada, app em foco, microfone/câmera em uso, disponibilidade) com `deMapa` e `paraMapa`; sem mapa tudo fica falso/vazio | `core/ambiente_da_pilula.dart` |
| leitura da pílula | núcleo | `LeituraDaPilula.deFontes` aceita `ambiente` e repassa os quatro campos; fonte ausente fica neutra | `core/leitura_da_pilula.dart` |
| leitura no serviço | serviço | `PilulaService` ganha `lerAmbiente` (padrão `IlhaService.lerAmbiente`), lê o ambiente em separado no `lerRetrato()` com queda própria e monta o retrato com tela bloqueada, app em foco e privacidade | `services/pilula_service.dart` |
| canal | serviço | `IlhaService.lerAmbiente()` chama o método `ambiente` do canal `com.jarvis.nova/ilha` | `services/ilha_service.dart` |
| ambiente no Android | Android | `JarvisAmbiente.ler` lê `KeyguardManager.isKeyguardLocked`, o último pacote visto (`JarvisAcessibilidade.pacoteEmFoco()`) e microfone/câmera por `AppOpsManager.startWatchingActive` (API 30+); sem API ou recusa, `privacidadeDisponivel` fica falso | `android/JarvisAmbiente.kt` |
| pacote em foco | Android | `JarvisAcessibilidade` expõe `pacoteEmFoco()` com o último pacote fora do app | `android/JarvisAcessibilidade.kt` |
| canal | Android | método `ambiente` no canal da ilha devolve o mapa de `JarvisAmbiente.ler` | `android/MainActivity.kt` |
| preparador do APK | build | copia `JarvisAmbiente.kt` | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 37 verificações: `deMapa`/`paraMapa`, leitura, tela bloqueada, app em vídeo, app comum, indicador de privacidade e reenvio do retrato | `tool/ambiente_da_pilula_test.dart` |
| testes | Flutter | 3 novos testes: tela bloqueada e vídeo escondem, microfone em uso aparece e reenvia, falha do ambiente não esconde nem lança | `test/pilula_service_test.dart` |

## Verificações

- `dart run --enable-asserts tool/ambiente_da_pilula_test.dart`: 37 verificações, 0 falhas.
- `flutter test test/pilula_service_test.dart`: 15 testes OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: 817 testes OK.
- `python3 tests/test_dart_core.py`: OK (inclui o teste puro novo).
- Contratos 195, 194, 193, 192, 190, 154, 150, `test_sistema_android`,
  `test_personalidade_flutter`, preflitos Android/interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico: o teste usa ambiente falso e o Kotlin
  não compila neste ambiente.
- `startWatchingActive` é API 30+. Em Android sem a permissão privilegiada
  `WATCH_APPOPS` o sistema pode informar só o uso do próprio app; o ponto verde
  do Android continua sendo a fonte oficial para outros apps. O indicador só
  acende quando o Android de fato informou (`privacidadeDisponivel`).
- O app em foco vem do último pacote visto pelo serviço de acessibilidade: com
  o serviço desligado o pacote fica vazio e a pílula não esconde nada. O estado
  é atualizado a cada tique de 30 s, não no instante em que o app abre.
- O pacote do próprio app (`com.jarvis.nova`) não é gravado pela acessibilidade,
  então abrir o JARVIS não conta como app em foco.
- Se `startWatchingActive` falhar na primeira leitura, o estado de microfone e
  câmera fica falso; não há nova tentativa de assinatura a cada leitura.
- Nada foi commitado.
