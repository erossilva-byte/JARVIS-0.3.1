# Bloco 201 — Trocar timbre pela pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra **“trocar timbre”** da pílula do topo ganha
um botão no painel expandido que avança o perfil de timbre da voz sem abrir o
app.

Os perfis de timbre já existem (`core/timbre_voz.dart`: Grave, Natural, Ágil e
Rápida; tela de timbre; canal de voz com `timbre` e `definirTimbre`). O que
faltava era o controle na pílula, com um caminho direto para avançar o perfil e
um relato honesto do que a síntese respondeu.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| ciclo | núcleo | `proximoTimbre(atualId)` avança Grave → Natural → Ágil → Rápida → Grave; id vazio ou desconhecido cai no padrão (Grave) e o próximo é Natural | `core/proximo_timbre.dart` |
| relato | núcleo | `relatoDoTimbre`: “Timbre Natural: tom 1.00 e ritmo 1.28. Aplicado agora.” quando a síntese confirmou; falso diz “Gravado, mas a síntese ainda não aplicou agora; a próxima fala já usa o novo timbre.” | `core/proximo_timbre.dart` |
| falha | núcleo | `falhaAoTrocarTimbre(motivo)` diz o motivo quando o canal explicou; sem motivo usa “Não consegui trocar o timbre agora.” | `core/proximo_timbre.dart` |
| pílula | núcleo | id `trocarTimbre` vira `TipoDeAcaoDaPilula.trocarTimbre` (sem frase de comando) | `core/acoes_da_pilula.dart` |
| execução | serviço | `AcoesDaPilulaService._trocarTimbre`: lê o perfil atual, grava o próximo com `VozJarvis.definirTimbre`, monta o relato e fala; injetores `lerTimbre`/`definirTimbre`; `TimbreIndisponivel` vira falha com o motivo | `services/acoes_da_pilula_service.dart` |
| Android | Android | botão “Trocar timbre” no painel expandido envia `trocarTimbre` (antes de “Parar tudo”) | `android/JarvisIlha.kt` |
| testes | Dart puro | novo `tool/proximo_timbre_test.dart`: ciclo completo, id desconhecido, relato aplicado/não aplicado, falha e pílula | `tool/proximo_timbre_test.dart` |
| testes | Dart puro | 2 verificações novas em `tool/acoes_da_pilula_test.dart` | `tool/acoes_da_pilula_test.dart` |
| testes | Flutter | 3 testes novos em `test/acoes_da_pilula_service_test.dart`: troca aplicada, gravado sem aplicação e falha honesta | `test/acoes_da_pilula_service_test.dart` |

## Verificações

- `dart run --enable-asserts tool/proximo_timbre_test.dart`: OK.
- `dart run --enable-asserts tool/acoes_da_pilula_test.dart`: OK.
- `flutter test test/acoes_da_pilula_service_test.dart`: OK (17 testes).
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: OK.
- `python3 tests/test_dart_core.py`: OK.
- Contratos 201, 200, 199, 198, 197, 193, `test_timbre_flutter`,
  `test_sistema_android`, preflitos Android/interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico; o Kotlin (`JarvisIlha`) não compila neste
  ambiente. O botão do painel foi conferido por contrato e pela leitura do
  código, não por toque real.
- A troca depende do motor Flutter ligado para receber o id e chamar o canal de
  voz, como os outros botões da pílula.
- O botão só avança o perfil; escolher um perfil específico continua na tela
  “Perfis de timbre”. A voz externa (Fish) não é afetada — o timbre é do TTS do
  aparelho.
- Fora do Android (`TimbreIndisponivel`) a troca falha com a frase do canal; o
  timbre não muda e o relato diz isso.
- Nada foi commitado.
