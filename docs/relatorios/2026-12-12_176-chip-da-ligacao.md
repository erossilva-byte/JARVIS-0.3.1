# Bloco 176 — Ligar pelo chip certo

Data: 2026-12-12
Roteiro: Fase 1, item 4.2 (escolher chip quando há dois SIMs)

## O que faltava

“Liga para a Ana no chip 2” não escolhia chip nenhum. A frase inteira virava o
destino, a procura pelo contato falhava e, quando funcionava, a chamada saía no
chip padrão do aparelho.

## O que este bloco faz

- `core/chip_da_ligacao.dart` lê o chip da frase (`no chip 2`, `pelo segundo
  chip`, `sim 1`, `cartão dois`), remove a marca e o conector do texto e recusa
  chip fora da faixa 1–2 em vez de cair no chip padrão.
- `core/aparelho.dart`: `PedidoLigacao` leva `chip` e `erro`; a ligação lê o
  chip antes de procurar o contato.
- `services/aparelho_service.dart`: `ligar` aceita `chip` e só manda o campo
  quando ele foi pedido.
- `services/tarefas_da_voz.dart`: chip inválido vira recusa sem chamar o
  Android; chip válido vai junto com a ligação e o histórico diz o chip.
- `JarvisAparelho.kt`: escolhe o `PhoneAccountHandle` do chip pedido pelo
  `TelecomManager`. Para listar os chips pede `READ_PHONE_STATE` na hora. Se a
  lista não vier, se o aparelho tiver menos chips ou se o pedido estiver fora
  da faixa, nada é discado — nunca “no chip errado, sem avisar”.
- `patch_manifest.py`: declara `READ_PHONE_STATE`, com o motivo escrito.

## Verificação

- `dart run tool/chip_da_ligacao_test.dart`: 48 verificações, 0 falhas.
- `flutter test test/tarefas_execucao_test.dart`: 21 testes, 2 novos.
- `flutter test` na suíte inteira: 760 testes, todos passaram.
- `flutter analyze`: sem problemas.
- `python3 tests/test_bloco_176.py`: contrato OK.

## Limites

- O Android não devolve qual chip completou a chamada. A resposta diz “Pedi a
  ligação… pelo chip 2” e avisa que o sistema não confirma o chip final.
- A escolha vale para a ligação pedida com o app aberto. Com o app fechado, o
  serviço de segundo plano reconhece a frase, mas ainda não escolhe o chip:
  ele recusa quando não acha o contato “Ana no chip 2”.
- O Kotlin não foi compilado aqui; a compilação depende da esteira de APK.
- Nada foi testado em aparelho com dois chips. Não há evidência real.
