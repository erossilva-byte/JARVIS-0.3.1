# Bloco 207 — Negação e correção na conversa (2026-12-16)

Fase 2, item 5 do roteiro: “Negação e correção: ‘não, cancela’, ‘errado, era
pra Ana’, ‘de novo’”. O leitor puro `lerCorrecao` existia desde o bloco 149 e
não era chamado por ninguém; o inventário dizia isso com todas as letras.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| porta segura | núcleo | `lerCorrecaoDaConversa(texto, temPendente:)` usa `lerCorrecao`, mas só aceita frase curta de cancelamento (“não, cancela”, “deixa pra lá”), pedido puro de repetição (“de novo”, “repete isso”) e correção que começa pelo marcador (“errado, era pra Ana”, “era para Ana”, “quis dizer Murilo”); comandos como “cancela a música”, “cancela o alarme”, “cancela tudo” e “toca de novo” ficam de fora; “era pra mim” e “isso” não viram destino | `core/correcao_na_conversa.dart` |
| ações | núcleo | `AcaoDaCorrecao`: `cancelarPendente`, `nadaParaCancelar`, `repetirResposta`, `corrigirDestino`; `frase` devolve “Cancelado: não faço nada.”, “Não há nada pendente para cancelar.”, a última resposta (ou “Ainda não falei nada para repetir.”) e “Entendi: era para ana. Diga o pedido de novo com esse nome.” | `core/correcao_na_conversa.dart` |
| conversa | serviço | `_tratarCorrecao` roda depois da troca de persona e antes do apelido e dos demais comandos; com toque pendente cancela pelo `_cancelarToque`; nos outros casos limpa a confirmação pendente e conclui pelo `_concluirLocal` com o histórico | `services/voice_conversation_page.dart` |
| testes | Dart puro | novo `tool/correcao_na_conversa_test.dart`: 28 verificações | `tool/correcao_na_conversa_test.dart` |
| testes | Flutter | novo `test/correcao_na_conversa_test.dart`: 3 testes (cancelar sem pendência, corrigir destino, repetir resposta) | `test/correcao_na_conversa_test.dart` |

## Verificações

- `dart run --enable-asserts tool/correcao_na_conversa_test.dart`: 28 OK.
- `flutter test test/correcao_na_conversa_test.dart test/conversa_tela_test.dart`: 10 OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa e `python3 tests/test_dart_core.py`: resultados no fechamento.
- Contratos 207 e vizinhos, preflitos e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- A correção de destino só pede o pedido de novo com o nome certo; não guarda
  apelido nem refaz o pedido anterior sozinha.
- O cancelamento sem pendência diz que não há nada para cancelar. Outros
  fluxos com confirmação fora da tela (toque) não são cancelados por aqui.
- Nada foi rodado em aparelho físico; os testes usam voz e histórico falsos.
- Nada foi commitado.
