# Bloco 178 — Encerrar a ligação por voz (2026-12-13)

Item 4.2 do roteiro, parte que faltava: “encerrar por voz”.

Antes deste bloco, o léxico único (bloco 146) já reconhecia “desliga a
ligação”, “encerra a chamada”, “corta a ligação” e outras formas. Mas **nenhum
executor consumia essa intenção**: a frase não pedia nada ao Android e caía na
conversa normal, como se o Jarvis não tivesse entendido.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| leitura do pedido | núcleo | usa o léxico único; aceita 14 formas; recusa wifi, dados, bluetooth, rede e hotspots | `interpretarEncerrarLigacao` |
| plano | núcleo | preparar → conferir chamada → abrir → verificar efeito → relatar | `PlanoDeExecucao.encerrarLigacao` |
| ponte | serviço | `encerrarLigacao()` no canal do aparelho | `AparelhoService` |
| conversa | serviço | portão tático e máquina de estados antes de pedir ao Android | `TarefasDaVoz` |
| conferência | Android | sem chamada ativa, nada é encerrado e a resposta diz isso | `JarvisAparelho.encerrarLigacao` |
| encerramento | Android | `TelecomManager.endCall()` no Android 9+ | `JarvisAparelho.encerrarLigacao` |
| confirmação | Android | acompanha `isInCall` por até 5 s; só responde `ok` quando caiu | `verificarChamadaEncerrada` |
| permissão | manifesto | `ANSWER_PHONE_CALLS`, pedida na hora | `patch_manifest.py`, `PEDIDO_ENCERRAR = 48207` |
| testes | Dart puro | 34 verificações: formas, recusas e alvos que não são chamada | `tool/encerrar_ligacao_test.dart` |
| testes da conversa | unit | 3 novos: caminho completo, sem chamada ativa e lanterna | `test/tarefas_execucao_test.dart` |

## Regras que ficaram

- **O léxico decide, não uma regex nova.** As formas vêm de
  `Lexico.verbos[Intencao.encerrarLigacao]`; a lista de sinônimos continua em um
  lugar só.
- **“Desliga a ligação do wifi” não derruba chamada.** O alvo que sobra depois
  do verbo é conferido: wifi, internet, dados, bluetooth, rede, hotspot,
  roteador e modem recusam.
- **Sem chamada ativa, nada é feito.** O Android confere `isInCall` antes de
  pedir permissão ou chamar `endCall()`.
- **O sucesso depende do efeito.** O Jarvis só diz “Ligação encerrada” quando
  o `isInCall` vira falso em até 5 s. Sem isso, a resposta diz que ainda há
  chamada e manda usar o botão vermelho.
- **“Para a música” continua sendo pausar.** O encerramento é conferido antes
  da música, mas só casa as formas de chamada.

## Limites (o que este bloco não faz)

- **Nada foi testado em aparelho.** O Kotlin não compila neste ambiente; a
  esteira de APK e um celular real é que mostram a chamada caindo.
- **Android 9 ou mais novo.** Antes do Android 9 não existe API pública para
  encerrar chamada. A resposta diz isso e manda usar o botão vermelho; o Jarvis
  não finge que encerrou.
- **A permissão é pedida na hora.** Sem `ANSWER_PHONE_CALLS`, o Android abre o
  popup; se a pessoa negar, a chamada continua e o Jarvis diz o motivo.
- **Chamadas de VoIP.** `TelecomManager` cobre a chamada do discador do sistema;
  chamadas dentro do WhatsApp e de apps parecidos podem não aparecer como
  chamada ativa. Este bloco não usa o botão de desligar por acessibilidade.
- **`isInCall` falso não prova qual chamada caiu.** Se houver mais de uma
  chamada (espera, conferência), o Android informa apenas que saiu da chamada.

## Registro obrigatório (item 11)

| # | Função | Antes | Agora | Arquivos | Teste | Evidência em aparelho |
|---|---|---|---|---|---|---|
| 178 | encerrar a ligação por voz | léxico reconhecia, ninguém executava | pede ao Android, confere `isInCall` e relata só o que viu | `core/encerrar_ligacao.dart`, `core/execucao.dart`, `services/aparelho_service.dart`, `services/tarefas_da_voz.dart`, `android/JarvisAparelho.kt`, `patch_manifest.py` | `tool/encerrar_ligacao_test.dart`, `test/tarefas_execucao_test.dart` | não |
