# Permissões Android e ciclo de vida — 2.4.0 (ADENDO A)

Fonte: `flutter_app/tool/prepare_android_sistema.py` e
`flutter_app/tool/prepare_android_kws.py` (o manifesto é gerado pelo preparo,
não editado à mão no APK). `SEND_SMS` e `MANAGE_EXTERNAL_STORAGE` ficam fora
de propósito e são travados pelos contratos `test_aparelho_flutter.py`,
`test_comandos_android.py`, `test_bloco_137.py` e `test_bloco_146.py`.

| Permissão | Finalidade | Como é pedida / explicada | Se negar |
|---|---|---|---|
| `INTERNET` | IA, voz externa, clima, releases | manifesta | funções locais continuam; funções de nuvem avisam erro |
| `ACCESS_NETWORK_STATE` | saber se há rede para explicar falha | manifesta | diagnóstico diz que não há rede |
| `CAMERA` | ler QR de pareamento e tirar foto para visão | só ao abrir a câmera; tela própria explica | QR pode ser digitado; visão avisa recusa |
| `READ_CONTACTS` | achar telefone/e-mail de contato pelo nome | pedida em contexto ao ligar/mensagem por nome (`acaoEsperandoContatos`) | resposta explícita “permissão de contatos negada”; número digitado continua funcionando |
| `CALL_PHONE` | ligar direto (`ACTION_CALL`) | pedida em contexto com `PEDIDO_TELEFONE`; a permissão de contatos vem antes | abre o discador com número pronto e diz que falta tocar em ligar |
| `READ_MEDIA_IMAGES` / `READ_MEDIA_VIDEO` (Android 13+) | anexar imagem/vídeo escolhido pelo usuário | seletor do sistema | escolha limitada/aviso honesto |
| `READ_EXTERNAL_STORAGE` (maxSdk 32) | mesma finalidade em Android antigo | seletor/pedido em contexto | aviso honesto |
| `RECEIVE_BOOT_COMPLETED` | religar lembrete/alarme e escuta após reiniciar | opcional nas configurações de segundo plano | só não religa sozinho |
| `SYSTEM_ALERT_WINDOW` | HUD flutuante e núcleo sobre outros apps | tela de Ajustes do Android explicada antes | app e HUD na tela interna continuam |
| `USE_BIOMETRIC` / `USE_FINGERPRINT` (maxSdk 27) | bloqueio do app com biometria | tela de bloqueio; PIN é alternativa | bloqueio pode usar PIN |
| `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` | clima e rota por permissão | em contexto ao pedir clima/rota | aviso; local digitado continua |
| `REQUEST_INSTALL_PACKAGES` | abrir o instalador da atualização baixada | tela de Ajustes aberta pelo app com explicação | APK não instala; app diz o que liberar |
| `RECORD_AUDIO` | palavra de ativação e conversa por voz | tela de voz explica antes do diálogo do sistema | escuta não liga e o app diz isso |
| `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_MICROPHONE` | manter escuta/KWS em primeiro plano | notificação permanente visível | serviço não sobe |
| `POST_NOTIFICATIONS` (Android 13+) | notificação do serviço em segundo plano e avisos | pedida em contexto | serviço avisa que falta notificação |
| `FOREGROUND_SERVICE_TYPE` | serviços KWS/escuta/notificação | declarado no manifesto gerado | Android 14+ encerra serviço sem tipo |
| `BIND_ACCESSIBILITY_SERVICE` | envio sem toque e leitura de tela | autorização manual em Acessibilidade; tela explica limites | acessibilidade mostra “não autorizado”; nada é tocado |

## Android moderno

- `minSdk = 26` (Android 8.0) no preparo KWS; `targetSdk`/`compileSdk` seguem o
  Flutter SDK usado pela esteira (Flutter 3.47+). O preparo não força um
  `targetSdk` antigo.
- Serviço em primeiro plano de microfone usa `foregroundServiceType="microphone"`
  com `RECORD_AUDIO` e `FOREGROUND_SERVICE_MICROPHONE` (Android 14+).
- Alarmes exatos (`SCHEDULE_EXACT_ALARM`) não são declarados; lembretes usam
  caminho compatível e avisam quando o sistema atrasa.
- Otimização de bateria: algumas fabricantes encerram o serviço em segundo
  plano; a tela de segundo plano orienta a desativar a otimização para o JARVIS
  e o diagnóstico mostra o estado real.
- Testes de negação: `test_bloco_146.py` (ligação sem permissão abre discador),
  `test_bloco_137.py` e `test_aparelho_flutter.py` (manifesto sem permissões
  amplas), `test_bloco_114.py`/`test_bloco_115.py` (mensagem e acessibilidade),
  além dos testes Dart de página de aparelho e permissões.
