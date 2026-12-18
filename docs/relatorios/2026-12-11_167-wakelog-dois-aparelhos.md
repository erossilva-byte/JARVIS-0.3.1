# Bloco 167 — Fase 7: diário da ativação e teste em dois aparelhos

Data: 2026-12-11. Sem bump de versão: o CHANGELOG só ganha seção antes da publicação.

## O que faltava na Fase 7

A tabela da fase pede o `WakeLog` e o teste da palavra de ativação **em dois
aparelhos**, para medir a taxa de erro de verdade. O JARVIS já tinha o registro
dos últimos 20 disparos (bloco 157) e a medição de 50 falas por modo (bloco
162). Faltava uma coisa simples e decisiva: saber **de qual celular** veio cada
tentativa e comparar os dois lado a lado. Sem isso, a medição de dois aparelhos
virava duas listas anônimas no mesmo arquivo.

## O que este bloco entrega

- **Aparelho na tentativa** (`core/medicao_ativacao.dart`,
  `services/medicao_ativacao_store.dart`): cada `FalaMedida` ganha o nome do
  aparelho, com JSON e leitura antiga preservada. Registro sem nome continua
  válido e cai no grupo “sem nome”.
- **Comparação no núcleo** (`core/wakelog_aparelhos.dart`):
  - `medir` agrupa as tentativas da persona por aparelho, na ordem em que
    aparecem, e calcula tentativas, acertos e taxa com uma casa;
  - `minimoPorAparelho = 20` — abaixo disso a taxa balança demais;
  - `vencedor` só devolve nome com dois aparelhos, amostra suficiente e taxa
    diferente; empate devolve nulo;
  - `comparacao` escreve a frase da tela: sem tentativa, um aparelho só,
    amostra curta, empate ou “Fulano acordou mais, diferença de X pontos”.
- **Nome deste aparelho** (`services/aparelho_do_teste_store.dart`): chave
  `jarvis.hotword.aparelho`, nome limpo e cortado em 40 caracteres.
- **Cartão** (`services/wakelog_aparelhos_card.dart`): campo de nome, botão de
  gravar, linhas por aparelho e a frase da comparação. O cartão diz que a conta
  é manual, que usa os dois primeiros aparelhos e que falso positivo fica no
  registro de disparos.
- **Medição marcada** (`services/medicao_ativacao_card.dart`): as próximas
  tentativas entram com o nome gravado, e o cartão mostra “Aparelho: …”.
- **Tela de ativação** (`kws_settings_page.dart`): o cartão novo fica logo
  abaixo da medição.

## Testes

- `tool/wakelog_aparelhos_test.dart` — 37 verificações: limpeza do nome,
  agrupamento, taxa, amostra mínima, vencedor, empate, três aparelhos, persona
  e as frases da comparação. Registrado em `tests/test_dart_core.py`.
- `test/wakelog_aparelhos_card_test.dart` — 7 testes de widget: cartão vazio,
  nome gravado, nome vazio recusado, dois aparelhos, um aparelho, amostra curta
  e tentativa do JARVIS fora da conta do ULTRON.
- `tests/test_bloco_167.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada medido em aparelho físico.** Não houve nenhuma fala real em dois
  celulares. Toda taxa deste bloco é sintética; a comparação de verdade
  continua sem número.
- **A conta é manual.** Quem decide se o detector acordou é a pessoa, e quem
  digita o nome do aparelho também. Esquecer de nomear mistura as tentativas no
  grupo “sem nome”.
- **Falso positivo não entra.** O registro de disparos conta os acordares, mas
  não sabe quantos foram sem ninguém falar. Separar isso exige escuta contínua
  com marcação, que ainda não existe.
- **Só dois aparelhos por vez.** O terceiro fica fora da frase até virar o
  primeiro par; comparar três de uma vez confunde o relato.
- **O nome não separa tentativas antigas.** Ele vale para as próximas; o que já
  foi gravado sem nome continua assim.
