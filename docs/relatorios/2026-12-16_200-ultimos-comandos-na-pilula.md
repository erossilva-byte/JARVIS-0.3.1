# Bloco 200 — Lista dos 3 últimos comandos no painel da pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra **“lista dos 3 últimos comandos”** da
pílula do topo passa a aparecer no painel expandido.

O histórico de execuções já existe no aparelho (`JarvisFundo.historico`,
canal `com.jarvis.nova/fundo`, método `historicoExecucoes`): cada comando
executado por voz, segundo plano ou digitação guarda horário, pedido, ação,
resultado e mensagem, com o PIN mascarado antes de gravar. O que faltava era
mostrar os três mais recentes na pílula.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| linhas | núcleo | `linhaDoUltimoComando`: `✓ ação` quando executou, `✗ ação` quando não; usa a ação decidida, cai no pedido se a ação vier vazia, colapsa espaços e corta acima de 40 caracteres com `…` | `core/ultimos_comandos.dart` |
| lista | núcleo | `linhasDosUltimosComandos(registros)`: `null` (sem leitura) vira lista vazia; lista vazia vira `sem comandos recentes`; ordena pelo horário e pega os 3 mais recentes | `core/ultimos_comandos.dart` |
| leitura honesta | serviço | `HistoricoVozService.recentes()` devolve `null` quando o canal não existe ou recusa, separando “não deu para ler” de “não há comandos” | `services/historico_voz_service.dart` |
| leitura da pílula | núcleo | `LeituraDaPilula.deFontes` recebe `registros` e guarda `ultimosComandos` | `core/leitura_da_pilula.dart` |
| retrato e painel | núcleo | `PilulaViva.montar` leva `ultimosComandos`; `RetratoDaIlha.ultimosComandos` entra em `linhasDoPainel` e no mapa; `PilulaViva.mudou` compara o conteúdo da lista (não a identidade) | `core/pilula_viva.dart`, `core/ilha.dart` |
| serviço | serviço | `PilulaService` lê os registros com injetor `lerUltimosComandos` (padrão: `HistoricoVozService().recentes`) e passa à leitura; falha vira `null` | `services/pilula_service.dart` |
| Android | Android | `JarvisIlha` lê `ultimosComandos` como lista de textos e mostra em `textoUltimosComandos`, uma linha por comando, escondido quando vazio | `android/JarvisIlha.kt` |
| testes | Dart puro | novo `tool/ultimos_comandos_test.dart`: limites, marcas, corte, ordem, painel, roundtrip e reenvio | `tool/ultimos_comandos_test.dart` |
| testes | Flutter | 1 teste novo em `test/pilula_service_test.dart` (3 comandos no painel e reenvio quando mudam) e expectativa de lista vazia no teste de falha do ambiente | `test/pilula_service_test.dart` |

## Verificações

- `dart run --enable-asserts tool/ultimos_comandos_test.dart`: OK.
- `flutter test test/pilula_service_test.dart`: OK (17 testes).
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: OK.
- `python3 tests/test_dart_core.py`: OK.
- Contratos 200, 199, 198, 197, 195, 193, 190, 154, 150,
  `test_historico_voz_flutter`, `test_sistema_android`, preflitos
  Android/interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico; o Kotlin (`JarvisIlha`) não compila neste
  ambiente. A linha `textoUltimosComandos` foi conferida por contrato e pela
  leitura do código, não por toque real.
- A lista reflete o que o histórico do aparelho tem no momento da leitura; ela
  atualiza no relógio da pílula (30 s), não no instante do comando.
- Comandos executados com o app fechado via `JarvisFundo` entram no histórico e
  aparecem quando a pílula ler de novo; sem leitura (canal ausente ou erro) a
  linha some do painel em vez de dizer “sem comandos recentes”.
- O texto mostra a ação decidida, não o pedido original; o pedido só aparece
  quando a ação veio vazia e já vai mascarado pelo canal quando há PIN.
- Nada foi commitado.
