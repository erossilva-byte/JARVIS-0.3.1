# Bloco 149 — Fase 2: entender de vários modos

Data: 2026-12-08. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O problema

A Fase 0 deu um dicionário único e a Fase 1 uma máquina de execução. Faltava o
meio do caminho: a fala do dia a dia. O reconhecedor entrega conjugações
("retomei", "disquei", "mandei"), nomes pela metade ("Bias" para Bia) e frases
fora da tabela. Quando nada casava, o pedido inteiro ia para o provedor de IA —
pagando uma chamada para descobrir que o usuário queria ligar para a Bia.

## O que entrou

### Normalização fonética (dentro de `lexico.dart`)

`VariantesFoneticas` — 55 palavras que o reconhecedor devolve fora da forma da
tabela (`disquei` → `disque`, `retomei` → `retoma`, `mandei` → `manda`,
`colokei` → `coloca`, `telefona` → `telefone`) e `canonizar`, que aplica o mapa
palavra por palavra, preservando pontuação e espaços.

A aplicação é uma **segunda passada** do `ReconhecedorDeIntencao`: primeiro o
texto normal, depois o canonizado. Quem já casava não muda de resultado — é
aditivo por construção.

Duas formas que faltavam entraram na tabela: `clica no` (toque na tela) e
`continua o som` / `continue o som` (música).

### Distância de edição — `core/entendimento.dart`

- `DistanciaDeEdicao.entre` (Levenshtein com teto) e `parecidas`;
- a folga de uma letra só vale para palavra com **pelo menos três letras** e
  **mesma primeira letra**: "Bias"/"Bia" são a mesma pessoa, "Ana"/"Bia" não
  são. Nome curto não vira chute;
- `CasadorDeNomes.casar` devolve o nome certo quando há um só parecido; empate
  é motivo para perguntar, não para escolher.

### Nome dito corrigido pelo apelido

`CasadorDeNomes.corrigirDestino` usa o mapa de apelidos já ensinado no aparelho
(`apelidos()` do Kotlin). `tarefas_da_voz.dart` corrige o destino antes de
**ligar** e de **mandar mensagem**. Sem apelidos, sem ponte ou sem certeza,
fica exatamente o que foi dito.

Os apelidos são lidos **fora do turno da fala** (`carregarApelidos`, chamado
pela conversa ao abrir). Isso não é detalhe: a primeira versão lia o mapa
dentro de `executar`, e uma ponte que não respondesse segurava a conversa antes
do circuito, do provedor e de tudo o mais — os testes de circuito pegaram isso.
Agora o turno não espera o Android para responder.

### Sugestão determinística

`SugestaoDePedido.sugerir` só age quando: o léxico **não** entendeu, existe um
verbo de ação conhecido (com a mesma folga de uma letra, só em verbo longo) e
existe um nome conhecido (apelido ou contato). Aí devolve pergunta — "Quis dizer
ligar para Bia?" — em vez de mandar para a IA. A sugestão nunca disca nem manda
nada: é pergunta.

### Negação e correção

`lerCorrecao` lê "não, cancela" / "deixa pra lá" (cancelar), "errado, era pra
Ana" / "quis dizer Murilo" (corrigir destino, com o alvo), "de novo" / "repete"
(repetir). Corrigir vem antes de cancelar porque "não, era pra Ana" continua o
pedido; cancelar vem antes de repetir.

Essa leitura está pronta e testada, mas **ainda não está ligada na confirmação
da Fase 1** — a confirmação vive na tela, e mudar o fluxo dela não era o pedido
deste bloco. Fica registrado como pendência honesta.

### Uma fonte de verdade para o catálogo

`mapa_voz.dart`: no mapa da voz, a categoria "Apps, mensagens e aparelho"
deixou de ser uma
lista escrita à mão (`_outrosCaminhos`, 13 frases) e passou a ser gerada de
`Lexico.exemplo` — uma frase por intenção, na ordem de prioridade. Só o que não
é intenção (ensinar apelido) continua explícito.

## Aceite do roteiro

- **200 frases da Fase 0**: continuam em `tool/lexico_test.dart` — 217 casos,
  303 formas, 19 intenções, todas passando.
- **50 frases difíceis**: `tool/entendimento_test.dart`, com gíria, sotaque
  escrito, conjugação e palavra torta. Todas viram a intenção certa.

## Testes

- `tool/entendimento_test.dart` — 71 verificações, incluindo as 50 frases, a
  canonização, a distância, o casador de nomes, a sugestão, a correção e o
  catálogo gerado. Registrado em `tests/test_dart_core.py`.
- `test/tarefas_execucao_test.dart` — 3 casos novos: apelido corrigindo a
  ligação, apelido corrigindo o destinatário da mensagem e frase fora do léxico
  virando pergunta em vez de discar.
- `tests/test_bloco_149.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- Nada foi rodado em aparelho físico: os testes usam o Android simulado.
- **Palavra colada** não é tratada: "liga praana" continua fora do entendimento.
  Separar isso exige dicionário de nomes no reconhecedor; a frase saiu da tabela
  difícil em vez de virar regra chutada.
- **Ambiguidade real**: "escrevi no WhatsApp pra Ana" cai em `digitar`, porque
  "escreve" é verbo de digitar e não há forma de mensagem com "escrevi". O
  teste documenta o caso em vez de fingir que resolve.
- A correção lida (`lerCorrecao`) ainda não altera o fluxo da tela.
- A correção do nome só vale depois que `carregarApelidos` termina; na primeira
  frase logo após abrir o app, o mapa pode estar vazio.
