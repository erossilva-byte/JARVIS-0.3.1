# Bloco 166 — Fase 7: roteador de entrada de áudio

Data: 2026-12-10. Sem bump de versão: o CHANGELOG só ganha seção antes da publicação.

## O que faltava na Fase 7

A tabela da fase pede o `AudioInputRouter` do ULTRON: escolher de onde o
assistente ouve — microfone do aparelho, fone com fio ou Bluetooth. O JARVIS
usava sempre o microfone padrão do sistema, mesmo com fone conectado, e não
mostrava quais entradas existiam.

## O que este bloco entrega

- **Regras no núcleo** (`core/entrada_audio.dart`):
  - **automático** — Bluetooth, depois fone com fio, depois o microfone do
    aparelho; o aparelho é o último recurso;
  - **escolha explícita** — só vale se a entrada existe agora; o acessório
    desconectou, o automático assume, em vez de o assistente ficar surdo;
  - **lista** — sem repetir tipo e sem aceitar item inválido; USB conta como
    fone com fio;
  - **resumo** — “ouvindo pelo bluetooth · 2 entrada(s) · automático”, com
    aviso quando a escolha perdeu a entrada.
- **Android** (`android/JarvisEntradaAudio.kt`): lê as entradas de captura com
  `AudioManager.getDevices`, sem repetir tipo, e grava a escolha em
  `flutter.jarvis.entrada.audio`, a mesma preferência que o detector lê.
- **Detector** (`JarvisKwsEngine.java`): `preferirEntrada` guarda o nome e
  `aplicarEntradaPreferida` chama `AudioRecord.setPreferredDevice` na captura.
  Sem o dispositivo, ou se o Android recusar, a captura continua no microfone
  padrão e o serviço diz isso no diagnóstico.
- **Serviço** (`KwsForegroundService.kt`): passa a escolha para o motor antes
  de abrir o microfone.
- **Canal** (`MainActivity.kt`): métodos `entradaAudio` (lista e escolha) e
  `escolherEntrada` (grava e religa o detector quando ele está ouvindo).
- **Ponte e tela** (`services/entrada_audio_service.dart`,
  `services/entrada_audio_card.dart`): cartão na tela de ativação com
  “Automático” e as entradas presentes, resumo do que está em uso e aviso
  quando o Android não informa nada.

## Testes

- `tool/entrada_audio_test.dart` — 44 verificações: nomes, leitura da lista sem
  repetição, automático nas três situações, escolha que vence e escolha que cai
  para o automático, resumo, opções e mapa inválido. Registrado em
  `tests/test_dart_core.py`.
- `test/entrada_audio_card_test.dart` — 5 testes de widget com ponte de
  mentira: automático marcado, escolha do aparelho, escolha que sumiu, lista
  vazia e ponte indisponível.
- `tests/test_bloco_166.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada compilado nesta sessão.** O Kotlin e o Java foram escritos e presos
  pelo contrato, mas não há Android SDK aqui: `JarvisEntradaAudio.kt`,
  `MainActivity.kt`, `KwsForegroundService.kt` e `JarvisKwsEngine.java` não
  passaram por compilador nem por aparelho.
- **A troca vale para a captura do detector**, não para o reconhecedor de
  comandos: cada `AudioRecord` escolhe o seu microfone e o reconhecedor offline
  do Android não aceita escolha. Fone com Bluetooth pode, por isso, não ser
  usado no comando falado.
- **USB e fone com fio contam como a mesma entrada** (“fone”). Separar os dois
  exigiria outro item na tela e não muda o que o detector pede.
- **A escolha é uma preferência, não uma garantia.** O Android pode recusar o
  dispositivo; nesse caso o microfone padrão continua e o diagnóstico avisa.
- **Nada medido com fone real.** Não há prova de que o áudio passou a vir do
  Bluetooth em aparelho nenhum.
