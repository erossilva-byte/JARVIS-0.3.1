# Bloco 183 — Motor de voz preferido e aviso honesto do motor (2026-12-15)

Fase 3 do roteiro: “Troca de motor no aparelho: escolher explicitamente a voz
pt-BR e nunca cair no motor do Google sem avisar (o ULTRON proíbe Google por
padrão; o JARVIS pode oferecer ‘motor preferido’ nas Ajustes).”

Antes deste bloco, o `JarvisVoz` sempre abria o `TextToSpeech` no motor padrão
do aparelho (quase sempre o do Google), sem preferência, sem lista de motores e
sem aviso. Se o motor escolhido não tinha pt-BR, a síntese caía no idioma
padrão sem dizer nada. E o preparador do APK copiava os `.kt` por lista fixa:
`JarvisEntradaAudio.kt`, `JarvisInicioDeRota.kt` e `JarvisFaixaSemToque.kt`
tinham ficado de fora — um defeito real de build achado ao acrescentar
`JarvisMotorDeVoz.kt`.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Google ou não | núcleo | pacote `com.google.android.tts` ou pacote/rótulo com Google + tts/speech/voz | `motorEhGoogle` |
| leitura dos motores | núcleo | lê `motores` do status do Android, sem pacote repetido nem vazio; `portugues` pode ser verdadeiro, falso ou desconhecido | `MotorDeVoz.deMapa`, `MotorDeVoz.listaDeMapas` |
| escolha | núcleo | preferido instalado → motor em uso → primeiro não-Google → primeiro; preferido ausente é marcado | `escolherMotor` |
| modo ULTRON | núcleo | com `evitarGoogle`, troca o Google por outro instalado e marca `evitouGoogle`; se só há Google, fica e avisa | `escolherMotor` |
| avisos | núcleo | Google sem escolha do usuário (frase do JARVIS ou do ULTRON), preferido não instalado, motor sem pt-BR, nenhum motor instalado | `avisoDoMotor` |
| resumo | núcleo | nome do motor e, só quando o Android confirmou, a voz em português do Brasil | `resumoDoMotor` |
| preferência no aparelho | Android | grava o pacote do motor preferido em `jarvis_voz/motor`; vazio é o padrão | `JarvisMotorDeVoz` |
| lista de motores | Android | lê os serviços `INTENT_ACTION_TTS_SERVICE` e marca `portugues` só no motor em uso | `JarvisMotorDeVoz.instalados` |
| troca de motor | Android | fecha o `TextToSpeech`, reabre no pacote escolhido e reinicia o idioma | `JarvisVoz.definirMotor` |
| fallback honesto | Android | se o preferido não inicia, volta ao padrão e preenche `avisoMotor`; não fica mudo sem motivo | `JarvisVoz.onInit` |
| status completo | Android | devolve `motorPreferido`, `motorEmUso`, `motorGoogle`, `temPortugues`, `avisoMotor` e `motores`; `engine` continua | `JarvisVoz.status` |
| canal | Android | método `definirMotor` no canal `com.jarvis.nova/voz` | `MainActivity` |
| ponte Dart | serviço | `definirMotor(pacote)` com `MotorIndisponivel` e `motorDeVoz()` lendo o status | `VozJarvis` |
| tela | tela | cartão “MOTOR DE VOZ” com resumo, aviso, “Padrão do aparelho” e os motores instalados | `TimbrePage` |
| preparador do APK | build | agora copia `JarvisEntradaAudio.kt`, `JarvisInicioDeRota.kt`, `JarvisFaixaSemToque.kt` e `JarvisMotorDeVoz.kt` | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 66 verificações: Google, leitura, escolha, ULTRON, avisos e resumo | `tool/motor_de_voz_test.dart` |
| testes da tela | widget | 2 novos: aviso do Google com lista de motores e escolha de motor gravada | `test/timbre_page_test.dart` |

## Regras que ficaram

- **Preferido manda, mas só se existe.** Se o pacote gravado não está na lista
  do Android, a escolha cai no motor em uso e `avisoDoMotor` diz que o
  preferido não está instalado.
- **O Google nunca entra calado.** Sem escolha explícita do usuário, o motor do
  Google gera aviso na tela. Com o Google escolhido de propósito nas Ajustes, o
  aviso não aparece — foi decisão de quem usa.
- **O ULTRON evita o Google quando pode.** `evitarGoogle: true` troca o Google
  pelo primeiro motor não-Google instalado, mesmo que o Google esteja como
  preferido. Se só o Google existe, ele fica e o aviso diz que o ULTRON está
  falando pelo Google, que ele evita por padrão.
- **Português só é afirmado quando o Android confirmou.** O Android só consulta
  o idioma do motor em uso; os outros motores ficam com `portugues` nulo e não
  recebem aviso de falta.
- **Preferido que não inicia tem volta e aviso.** O `TextToSpeech` do pacote
  gravado falha, o `onInit` volta ao padrão do aparelho e guarda “O motor
  preferido não iniciou; usei o padrão do aparelho.”.
- **O status antigo não mudou de forma.** `engine` agora é o motor em uso (o
  pacote escolhido ou o padrão do aparelho) e as chaves `available`, `ready`,
  `voice`, `error`, `timbre` e `foco` continuam iguais.

## Limites (o que este bloco não faz)

- **Nada foi testado em aparelho.** O Kotlin não compila neste ambiente; a
  esteira de APK e um celular real é que mostram a troca de motor e o aviso.
- **O preparador ainda usa lista explícita.** Cada arquivo novo precisa da sua
  linha; o contrato 183 confere que todo `.kt` de `flutter_app/android` está
  copiado, então esquecer a linha quebra o teste, mas não é automático.
- **O aviso de pt-BR só vale para o motor em uso.** Para os outros, o Android
  não responde sem inicializar cada um; trocar para um motor sem pt-BR mostra o
  aviso só depois que ele inicia.
- **O modo ULTRON não está ligado na tela.** `avisoDoMotor(..., ultron: true)`
  e `evitarGoogle` existem no núcleo; a tela de timbre usa a regra do JARVIS
  (`ultron: false`, sem `evitarGoogle`). Ligar a escolha da tela ao modo ativo
  fica para outro bloco.
- **A voz externa (Fish Audio) não passa por este caminho.** O motor de voz é o
  sintetizador local do Android; quando a voz externa fala, o TTS local já é
  calado.
- **Sem motor nenhum.** Se o aparelho não tem síntese instalada, a tela diz
  “Nenhum motor de voz instalado foi informado.” e o erro de síntese continua
  como antes.
- **O preparador não foi executado aqui.** O conserto da lista foi conferido
  pelo contrato (todo `.kt` presente no script) e pela pré-checagem, não por um
  build de APK.

## Registro obrigatório (item 11)

| # | Função | Antes | Agora | Arquivos | Teste | Evidência em aparelho |
|---|---|---|---|---|---|---|
| 183 | motor de voz preferido e aviso do motor | sempre o motor padrão, sem preferência e sem aviso; 3 `.kt` fora do preparador do APK | preferência gravada, troca real do `TextToSpeech`, fallback com aviso, ULTRON evita o Google e os `.kt` faltantes entraram no preparador | `core/motor_de_voz.dart`, `services/voz_jarvis.dart`, `services/timbre_page.dart`, `android/JarvisMotorDeVoz.kt`, `android/JarvisVoz.kt`, `android/MainActivity.kt`, `tool/prepare_android_sistema.py` | `tool/motor_de_voz_test.dart`, `test/timbre_page_test.dart` | não |
