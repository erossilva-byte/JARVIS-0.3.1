# Bloco 147 — máquina de estados de execução única (Fase 1)

Data: 2026-12-08. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O problema

Cada ação no aparelho tinha o próprio caminho e a própria ideia de "deu certo".
A ligação pedia ao Android e repetia a resposta; a mensagem escolhia entre
notificação e acessibilidade, abria a conversa e conferia o texto no Kotlin.
Quando algo parava no meio, a fala dizia o que o Android respondeu — mas nada
registrava **em que etapa** parou, e não havia uma regra única que impedisse
dizer "enviado" sem o efeito confirmado.

O roteiro pede a Fase 1: uma máquina de estados de execução única, começando
por ligação e mensagem, com testes e contratos.

## O que entrou

### `lib/core/execucao.dart` (Dart puro)

- `enum Etapa` com as sete etapas na ordem do roteiro: `preparar`, `acharAlvo`,
  `abrir`, `conferir`, `tocar`, `verificarEfeito`, `relatar`.
- `PassoDaExecucao` — etapa + frase do que ela faz *naquela* ação.
- `PlanoDeExecucao` — a ordem decidida antes de executar, com as descrições:
  - `PlanoDeExecucao.ligacao(destino, procurarContato)`:
    preparar → achar alvo → abrir → verificar efeito → relatar.
    Não existe etapa de toque: quem disca e completa é o Android. Quando o
    destino já é um número, a etapa de procura some em vez de mentir.
  - `PlanoDeExecucao.mensagem(destino, app, porNotificacao)`:
    notificação = preparar → achar alvo → conferir → tocar → verificar efeito
    → relatar (sem abrir o app); conversa = preparar → abrir → achar alvo →
    conferir → tocar → verificar efeito → relatar.
- `Execucao` — o caminho percorrido:
  - `concluir()` só aceita **a próxima** etapa; pular devolve `false` e não
    muda o caminho;
  - `falharEm(motivo)` registra o motivo na etapa atual e para;
  - `efeitoVerificado` e `podeRelatarSucesso` — a regra honesta: sucesso só
    depois de `verificarEfeito` **e** `relatar`, sem falha;
  - `caminho`/`resumo` — texto curto para o histórico, com o ponto de parada
    (`tocar (parou)`).

### `lib/services/tarefas_da_voz.dart`

- `ResultadoTarefa` ganhou `caminho` (opcional, vazio nas tarefas que não
  passam pela máquina), sem mudar nenhuma fala atual.
- O `_rodar` recebe a `Execucao`, cumpre `preparar` antes de chamar o Android e
  registra o desfecho por `_registrarEfeito`.
- Ligação: plano de ligação (sem toque), falha registrada no ponto real.
- Mensagem: plano escolhido pelo canal de entrega (notificação ou conversa).
- `_pendenciaDoResultado` trata o caso que antes passava batido: o app abriu a
  conversa e não enviou (`detalhes['enviado'] == false`). O resultado continua
  sendo o que o Android disse, mas o caminho **não** cumpre `tocar` nem
  `verificarEfeito` — ele para com o motivo, em vez de anunciar envio.

## Testes

- `tool/execucao_test.dart` — Dart puro, 65 verificações: ordem das sete
  etapas, planos de ligação e de mensagem, recusa de pulo, falha no meio,
  sucesso só com efeito + relato. Registrado em `tests/test_dart_core.py`.
- `test/tarefas_execucao_test.dart` — sem canal Android, com um
  `AparelhoService` falso: ligação completa, ligação recusada, mensagem
  enviada, conversa aberta sem envio (para antes do toque) e mensagem recusada.
- `tests/test_bloco_147.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- Nada foi rodado em aparelho físico: os caminhos foram verificados com o
  Android simulado (canal falso e testes puros).
- A etapa `tocar` da mensagem é marcada quando o Android confirma o toque em
  Enviar; quando ele não confirma, a etapa fica de fora.
- Fase 1 começou por ligação e mensagem, como o roteiro pede. Música, rota e
  abertura de app ainda não passam pela máquina.
