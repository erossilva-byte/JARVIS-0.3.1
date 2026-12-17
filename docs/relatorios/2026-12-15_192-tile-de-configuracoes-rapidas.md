# Bloco 192 — Tile de configurações rápidas para trocar a persona (2026-12-15)

Fase 5.5 do roteiro: “Gatilhos da troca: voz, botão na pílula, atalho do
sistema, tile de configurações rápidas. Troca de persona nunca apaga memória”.

O bloco 155 entregou o atalho do ícone e disse no limite que o tile continuava
pendente: precisava de um `TileService` novo e de entrada no manifesto. Era o
último gatilho da Fase 5 sem existir no código.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| dados do tile | núcleo | id, ação Android `com.jarvis.nova.ACAO_TILE`, pedido `trocarModoTile`, rótulo (quem está no comando), dica (para onde vai), estado ativo só no ULTRON e plano com origem `tileDeConfiguracoes` | `core/tile_modo.dart` |
| origem da troca | núcleo | `TrocaPelaIlha.origemDe` reconhece o pedido do tile e devolve a origem própria, sem misturar com pílula nem atalho | `core/troca_ilha.dart` |
| tile no Android | Android | `JarvisTileModo : TileService` mostra `JARVIS`/`ULTRON`, linha de baixo `Trocar para ULTRON`/`Trocar para JARVIS`, estado ativo no ULTRON e, no toque, abre o app com `ACAO_TILE` | `JarvisTileModo.kt` |
| abertura do app | Android | `MainActivity` traduz `ACAO_TILE` para `trocarModoTile`; o caminho depois é o mesmo do atalho e da pílula | `MainActivity.kt` |
| ícone | recursos | vetor 24dp `ic_tile_modo.xml` e string `tile_modo_nome` | `res/drawable/ic_tile_modo.xml`, `res/values/jarvis_sistema.xml` |
| manifesto | build | preparador copia `JarvisTileModo.kt`, declara o serviço com a permissão `android.permission.BIND_QUICK_SETTINGS_TILE` e a ação `android.service.quicksettings.action.QS_TILE`, e confere o ícone | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 37 verificações: ids, ação Android, separação das origens, rótulos iguais aos do Kotlin, estado ativo só no ULTRON, plano e volta | `tool/tile_modo_test.dart` |
| testes | Flutter | 2 testes de integração: o tile abre o takeover com origem própria e grava a persona; no ULTRON o tile volta ao JARVIS | `test/troca_ilha_service_test.dart` |

## Verificações

- `dart run --enable-asserts tool/tile_modo_test.dart`: 37 verificações, 0 falhas.
- `flutter test test/troca_ilha_service_test.dart`: OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: 798 testes OK.
- `python3 tests/test_dart_core.py`: OK (inclui o teste puro do tile). No
  caminho, o teste `tool/persona_test.dart` ainda cobrava os dois sons do JARVIS
  como ausentes (estado anterior ao bloco 190); a expectativa foi atualizada
  para os sons empacotados.
- `python3 tests/test_sistema_android.py`: OK (o preparador monta o serviço do
  tile e a verificação confere permissão e ação).
- Contratos 192, 191, 190, 189, 188, 155, 146, testes de timbre, personalidade
  Flutter, preflitos Android e interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Kotlin não compila neste ambiente e nenhum tile foi visto no painel do
  aparelho. O caminho foi conferido por contrato e pelo preparador simulado.
- O tile abre o app para desenhar o takeover; com o aparelho bloqueado o Android
  pode não abrir a atividade, e nada muda (a troca não acontece pela metade).
- Os rótulos do tile não acompanham o idioma do sistema: são em português,
  como o resto do app.
- O subtítulo do tile só aparece no Android 10 ou mais novo (`Tile.subtitle`);
  antes disso fica o rótulo e o estado.
- Nada foi commitado.
