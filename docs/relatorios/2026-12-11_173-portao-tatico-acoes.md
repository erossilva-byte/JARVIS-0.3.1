# Bloco 173 — o modo tático fecha as ações do aparelho

Data: 2026-12-11. Sem bump de versão: o CHANGELOG só ganha seção antes da publicação.

## O que faltava

O bloco 169 filtrou telas e catálogo da voz e **disse no relatório** que
ligar, mandar mensagem e tocar música continuavam valendo em qualquer modo.
O portão existia no núcleo (`bloqueioDaIntencao`), mas ninguém o chamava antes
de pedir algo ao Android. No modo Engenharia, “liga para a Bia” ainda discava.

## O que este bloco entrega

- **`core/portao_tatico.dart`** — uma decisão por caminho: ligação, mensagem,
  rota, música (inclusive ler o que está tocando), núcleo flutuante e cada
  comando Android (lanterna, volume, abrir app, alarme, localização). A regra é
  o grupo do modo; a recusa diz o modo, o grupo e como liberar.
- **`services/tarefas_da_voz.dart`** — consulta o portão antes de falar com o
  Android em ligação, mensagem (inclusive pela notificação), música, rota e
  núcleo. A recusa volta como tarefa falhada, sem caminho inventado.
- **`services/comandos_android_service.dart`** — consulta o portão logo depois
  de interpretar o comando e antes da ponte. O Android nem recebe o pedido.
- **Cartão do modo** — o limite antigo saiu; agora diz que o filtro vale para a
  voz e para as rotinas, e que o toque direto nas telas continua fora dele.

## Testes

- `tool/portao_tatico_test.dart` — 39 verificações: os quatro modos, cada
  caminho, cada comando Android, o rótulo certo da recusa e a volta ao Livre.
- `test/tarefas_execucao_test.dart` — quatro testes novos: Estudos recusa
  ligação, Engenharia recusa mensagem, Engenharia recusa música e Casa libera,
  Estudos recusa rota e núcleo. Em todos, o aparelho falso fica sem chamada.
- `test/comandos_execucao_test.dart` — dois testes: Estudos recusa a lanterna
  antes da ponte; Engenharia libera.
- `test/modo_tatico_card_test.dart` — o teste do limite agora cobra o texto novo.
- `tests/test_bloco_173.py` — prende a ordem “portão antes da ponte” e os
  registros.

## Limites, ditos sem enfeite

- **O toque direto nas telas do app continua fora do portão.** Quem abre
  Música ou Ligações pela gaveta executa normalmente. O portão vale para a voz,
  para o segundo plano que usa os mesmos executores e para as rotinas.
- **Nada rodado em aparelho físico.** As recusas foram provadas com aparelho
  falso e com o executor sem canal; nenhum Android recebeu ou deixou de receber
  um pedido de verdade.
- **Rotinas antigas não são reescritas.** Uma rotina que liga música roda no
  modo em vigor quando executa; se o modo bloquear, o passo falha com a frase
  do portão.
- **A conversa por IA não é filtrada por assunto.** O modo tático decide quais
  caminhos existem, não o que a IA pode responder.
- **Não há senha para trocar de modo.** Quem tem o aparelho na mão troca para
  Livre no mapa da voz; o modo é foco, não controle parental.
