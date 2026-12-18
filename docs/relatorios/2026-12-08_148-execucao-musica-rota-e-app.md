# Bloco 148 — máquina de estados em música, rota e abertura de app

Data: 2026-12-08. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que continuou da Fase 1

O bloco 147 criou a máquina de estados de execução única e a ligou em ligação e
mensagem. Faltavam as outras três ações que a voz já fazia por conta própria.

## Música

- Plano novo em `core/execucao.dart`: preparar → achar o alvo → abrir →
  verificar o efeito → relatar. Sem etapa de toque: quem muda o player é o
  Android (tecla de mídia ou intent do app), não um botão do JARVIS.
- **"O que está tocando"** tem plano próprio: `soLeitura: true` troca o
  caminho por preparar → conferir → verificar o efeito → relatar. Nada é
  mandado ao player, então não existe etapa de abrir.
- O efeito que se confirma é o player **aceitar** a ação. Dizer que a música
  parou seria afirmar mais do que se viu — a descrição do passo diz exatamente
  isso.
- "Enfileirar" continua recusado antes de tocar em qualquer coisa, agora com o
  caminho `preparar (parou)` e o motivo.
- Os dois caminhos que tocam música passam pela máquina: o interpretador de
  mídia (`_midia`) e os controles do Spotify (`interpretarSpotify`).

## Rota

- Plano: preparar → achar o alvo (resolver o destino, inclusive CEP) → abrir (o
  app de navegação na rota) → verificar o efeito (o app aceitou) → relatar.
- Sem toque: o Waze ou o Maps assumem a navegação depois de receber o destino.

## Abertura de app

Dois caminhos existiam, e os dois passaram a contar o caminho:

1. **Comando simples** (`ExecutorComandosAndroid`, "abre o whatsapp"): o
   resultado ganhou `caminho`. O código do erro do Android decide a etapa da
   falha — `app_nao_encontrado`/`sem_app` para em achar o alvo; recusa ao abrir
   para em abrir; sem a ponte nativa, para em achar o alvo, porque nada foi
   procurado.
2. **Abrir já na tela** (`AbrirAppComAcao`, "abre o WhatsApp na conversa da
   Ana"): o resultado também ganhou `caminho`, com o mesmo plano de cinco
   etapas.

## Testes

- `tool/execucao_test.dart`: 80 verificações (eram 65) — planos de música,
  leitura, rota e abertura, mais `concluirTudo`.
- `test/tarefas_execucao_test.dart`: 12 testes — o que está tocando, playlist,
  enfileirar recusado, rota, abrir app na conversa e abrir app recusado.
- `test/comandos_execucao_test.dart` (novo): 6 testes de abertura por comando —
  sucesso, nome ambíguo, app não instalado, recusa ao abrir, sem ponte e
  comando que não é abertura (caminho vazio, sem invenção).
- `tests/test_bloco_148.py`: este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- Nada foi rodado em aparelho físico: os caminhos foram verificados com a ponte
  Android simulada e testes Dart puros.
- Música confirma que o player aceitou a ação, não que a faixa mudou de fato.
- Abertura de app só confirma o que o Android responde; a tela do app não é
  lida.
- Lanterna, volume, alarme e localização continuam fora da máquina: são
  leituras ou interruptores de uma chamada só, sem alvo nem efeito a conferir
  em etapas.
