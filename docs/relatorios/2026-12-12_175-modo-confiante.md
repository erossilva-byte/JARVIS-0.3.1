# Bloco 175 — Modo confiante do toque na tela

Data: 2026-12-12
Roteiro: Fase 1, item 4.7 (confirmação sem atrito)

## O que faltava

O roteiro diz: “modo confiante: para risco ≤ 1 dentro de apps conhecidos,
executar e relatar (o usuário pediu ‘a única confirmação seria a do APP’)”.

Até o bloco 174, todo toque de tela pedia o “sim” por voz ou toque, inclusive
“tocar em Abrir” e “tocar em Próxima”. A pergunta protege o envio e o pagamento,
mas atrapalha a navegação que o usuário pediu.

## O que este bloco faz

- `core/modo_confiante.dart`: lista de 15 apps conhecidos com nome falado e a
  decisão `executar` / `perguntar`. A decisão só é `executar` quando todas as
  condições valem: interruptor ligado, consentimento de acessibilidade, tela
  lida e não protegida, app conhecido, alvo presente na tela e sem aviso de
  risco (`enviar`, `apagar`, `pagar`, `ligar`, `confirmar`…).
- `services/modo_confiante_store.dart`: preferência `jarvis.toque.confiante`,
  desligada por padrão.
- `services/modo_confiante_card.dart`: interruptor na tela de acessibilidade,
  com os casos em que vale e o que ele não faz.
- `services/voice_conversation_page.dart`: quando a decisão é `executar`, o
  toque sai, a tela é relida e a impressão digital é comparada com a de antes.
  O relato só afirma sucesso quando a tela mudou.

## Verificação

- `dart run tool/modo_confiante_test.dart`: 42 verificações, 0 falhas.
- `flutter test test/modo_confiante_card_test.dart`: 4 testes.
- `flutter test test/conversa_tela_test.dart`: 7 testes, 2 novos (lê antes e
  relê depois do toque).
- `flutter test` na suíte inteira: 758 testes, todos passaram.
- `flutter analyze`: sem problemas.
- `python3 tests/test_bloco_175.py`: contrato OK.

## Limites

- Só a lista escrita no núcleo ganha o atalho. App novo exige acrescentar o
  pacote e repetir o teste.
- O risco é o do texto do botão (`tela_assistida.dart`), não uma análise da
  consequência: um botão chamado “Continuar” num app de banco não é reconhecido
  como arriscado — por isso bancos e apps de pagamento ficam fora da lista.
- “A tela mudou” é a impressão digital, não a leitura do efeito real. Se o app
  redesenha sem mudar de conteúdo, o relato diz que não viu o efeito.
- Nada disto foi testado num aparelho físico. O comportamento depende do
  serviço de acessibilidade do Android e não foi observado aqui.
- O interruptor não vale para o toque pedido com o botão da tela do pedido de
  confirmação: esse continua sendo o caminho manual, com o “sim”.
