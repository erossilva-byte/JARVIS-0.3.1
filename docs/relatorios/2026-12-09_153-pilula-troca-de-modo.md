# Bloco 153 — Fase 5: botão de modo da pílula do topo

Data: 2026-12-09. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que faltava

A pílula já mostrava a cor do modo (azul no JARVIS, vermelho no ULTRON), mas não
deixava trocar. A troca só acontecia pela voz ou pela conversa. Este bloco liga o
topo ao **mesmo takeover**: um botão no cabeçalho da pílula chama a tela, e a
persona muda no fim — ou na hora, se a pessoa pular.

## O que este bloco entrega

- **`core/troca_ilha.dart`** — o toque `trocarModo` em Dart puro: reconhece o id,
  aponta para a outra persona, monta o plano com `OrigemDaTroca.pilula` e diz o
  rótulo do botão (**o destino**: "ULTRON" no JARVIS, "JARVIS" no ULTRON).
- **`services/troca_ilha_service.dart`** — recebe o toque, abre a mesma
  `TakeoverPage` da voz, aplica a persona com `TrocaDePersona.concluir()` e grava
  a escolha. Sem navegador pronto, **nada muda** e nada é gravado: melhor não
  trocar do que trocar pela metade.
- **`main.dart`** — `TrocaPelaIlhaService.ligar()` escuta o canal da pílula uma
  vez. Outros toques (lanterna, música, silêncio, falar) continuam fora daqui.
- **`PersonaService`** — a chave `jarvis.persona.modo` agora vem de
  `TrocaPelaIlha.chaveDaPersona`, num lugar só. Se as duas divergirem, o app
  abriria na persona errada depois de um toque no topo.
- **`JarvisIlha.kt`** — botão `botaoModo` no cabeçalho, ao lado da bateria, com
  a cor do modo. O toque:
  1. troca o modo e a cor da pílula na hora — quem toca vê a resposta sem abrir
     o app;
  2. troca o rótulo para o próximo destino;
  3. grava a persona em `FlutterSharedPreferences`
     (`flutter.jarvis.persona.modo`), a mesma preferência que o app lê ao abrir;
  4. avisa o Flutter com `trocarModo` para desenhar o takeover completo, quando o
     motor está anexado.

  A pílula também passou a ler `modo` no retrato, para o rótulo e a borda
  seguirem a persona em vigor.

## Testes

- `tool/troca_ilha_test.dart` — verificações em Dart puro: id do toque, destino
  nas duas direções, rótulo do botão, plano com origem "pílula", linha falada,
  duração, cores do modo e a chave de preferência.
- `test/troca_ilha_service_test.dart` — 5 testes de widget: o toque abre o
  takeover e só aplica ao pular (e grava `ultron`), o fim automático também
  grava, outro toque da pílula não abre nada, no ULTRON o toque volta ao JARVIS,
  e sem navegador nada muda nem é gravado.
- `tests/test_bloco_153.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada rodado em aparelho físico.** O Kotlin foi conferido por contrato e
  pré-checagem de texto, não compilado nem tocado num telefone. O toque real e a
  janela da pílula você precisa conferir no aparelho.
- **Sem o app aberto, a troca é só da pílula e da preferência.** O takeover com
  animação é uma tela do Flutter; sem motor anexado ele não desenha. Da próxima
  vez que o app abrir, a persona escolhida vale.
- **Nada inicia a pílula neste bloco.** O Flutter ainda não mantém um retrato
  vivo nem chama `iniciar`/`atualizar`; a pílula é dirigida pelo caminho que já
  existia. Ligar esse ciclo é trabalho do próximo bloco.
- **Escrever a preferência direto pelo Android depende do nome do arquivo**
  (`FlutterSharedPreferences`). Se o pacote de preferências mudar de nome, o
  toque continua trocando a pílula, mas o app não lembra da escolha.
