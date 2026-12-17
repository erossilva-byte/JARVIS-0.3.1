# Bloco 146 — léxico único de intenções e canal de fala com foco de áudio

Data: 2026-12-08. Versão: **não anda neste bloco** (2.2.0 continua publicada).
O bump e a seção nova do CHANGELOG acontecem no passo de publicação, como o
bloco 144 exige. Até lá, este relatório é o registro do bloco.

## O que foi feito

### Fase 0 — dicionário único de intenções

- `flutter_app/lib/core/lexico.dart`: 19 intenções, **300 formas** faladas,
  `ordemDePrioridade` explícita, `riscoDaIntencao` (0–3) e normalização de fala
  num lugar só (acento, caixa, contração `pra`/`pro`/`primas`, erros do
  reconhecedor como `diska` → `disque`).
- Ordem de prioridade resolve os casos que antes dependiam da ordem das regexes
  de cada módulo: "desliga a ligação" é encerrar (não lanterna), "para a
  música" é pausar (não parar tudo), "toca em Enviar" é toque na tela (não
  música), "liga a lanterna" não é ligação.
- Pergunta não vira comando ("como ligo a lanterna?", "quando é o feriado?"),
  com a exceção de "como chego", que é pedido de rota.
- Fim das cópias: `comandos_android.dart`, `acessibilidade.dart`,
  `aparelho.dart` e `pedido_abrir.dart` passaram a usar `Lexico`; a tabela de
  acentos duplicada nesses quatro arquivos saiu.

### Fase 3 — canal único de fala e foco de áudio

- `flutter_app/lib/core/canal_fala.dart`: `DonoDaVoz` (externa/aparelho/silêncio)
  e `CanalDeFala`, com prazo da voz externa, desistência válida para o resto da
  resposta, volta da externa na resposta seguinte e a regra "uma voz por turno".
- `FalaJarvis` passou a guardar esse estado no canal em vez de num campo
  próprio; a decisão de quem fala e a queda para a voz do aparelho não mudaram.
- `flutter_app/android/JarvisFocoAudio.kt`: pedido de
  `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK` com tags nomeadas e contagem — a música
  do aparelho abaixa enquanto o JARVIS fala e volta quando a última frase
  termina, no gesto de parar e no encerramento do serviço. **Antes deste bloco
  o repositório não tinha um único pedido de foco de áudio.**
- `JarvisVoz.kt`: foco pedido/solto no ciclo real do áudio (fala, fila, MP3
  externo, `parar`, `shutdown`), a síntese do aparelho é calada antes de o MP3
  da voz externa tocar, e o estado do foco entrou no `status()`.
- `tool/prepare_android_sistema.py` copia e confere o arquivo nativo novo.

## Testes

| Verificação | Resultado |
|---|---|
| `flutter analyze` | sem problemas (0 issues) |
| `flutter test` (suíte completa) | 576 testes, "All tests passed!" |
| `dart run tool/lexico_test.dart` | 217 casos, 300 formas, 19 intenções |
| `dart run tool/canal_fala_test.dart` | regra do canal aprovada |
| `python3 tests/test_dart_core.py` | 62 testes puros aprovados, incluindo os dois novos |
| `python3 ci/preflight_android.py` | 23 classes, 6 workflows, consistente |
| `python3 ci/preflight_interface.py` | 200 arquivos Dart, consistente |
| `python3 ci/contratos_python.py` (146 comandos) | ver relatório de execução |

## O que este bloco NÃO faz

- Não foi exercitado em aparelho físico: nenhum toque, nenhuma chamada e nenhum
  MP3 real. A evidência é análise estática, `analyze`, testes e contratos.
- O foco de áudio é best-effort: se o Android negar, o áudio toca como antes.
- Modo ULTRON, pílula do topo, segunda chave do Fish Audio e palavra de ativação
  por modo continuam pendentes (Fases 4, 5 e 6 do roteiro).
- O léxico ainda não é o **executor**: quem executa continua sendo o módulo de
  cada intenção. Ligar o léxico ao executor (e reduzir a dependência da IA para
  decidir comando) é a Fase 1.
