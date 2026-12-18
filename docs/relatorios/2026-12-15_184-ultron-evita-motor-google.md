# Bloco 184 — O ULTRON evita o motor do Google no aparelho (2026-12-15)

Fase 3 + Fase 5 do roteiro: “o ULTRON proíbe Google por padrão” e a persona em
vigor vale no aparelho inteiro.

No bloco 183 o núcleo já sabia evitar o Google (`evitarGoogle`), mas ninguém
ligava isso à persona: a tela de timbre usava sempre a regra do JARVIS, o
Android abria o `TextToSpeech` no motor preferido (ou no padrão, quase sempre
o Google) e trocar de persona não reavaliava o motor. Ficava também um furo no
aviso: no ULTRON, se o próprio usuário tinha escolhido o Google e era o único
motor instalado, `avisoDoMotor` ficava vazio.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| persona no aparelho | Android | lê `flutter.jarvis.persona.modo` das preferências do Flutter (`ultron`/`jarvis`) | `JarvisMotorDeVoz.persona`, `ehUltron` |
| motor padrão do sistema | Android | lê `Settings.Secure.TTS_DEFAULT_SYNTH` para saber qual motor o aparelho usaria | `JarvisMotorDeVoz.padraoDoSistema` |
| escolha pelo modo | Android | preferido instalado → padrão do sistema; no ULTRON, se o escolhido é do Google, pega o primeiro não-Google instalado; vazio é o padrão | `JarvisMotorDeVoz.escolher` |
| motor escolhido x preferido | Android | `motorEscolhido` é o pacote pedido ao `TextToSpeech` agora; `motorPreferido` é o que o usuário gravou | `JarvisVoz` |
| troca de motor | Android | `definirMotor` grava a preferência e reabre no pacote resultante de `escolher` | `JarvisVoz.definirMotor`, `reabrirMotor` |
| fallback honesto | Android | se o pacote escolhido não inicia, volta ao padrão com aviso (“motor preferido” quando há preferência; “motor escolhido” quando veio do modo) | `JarvisVoz.onInit` |
| troca de persona | Android | `aplicarPersona()` só reinicia o `TextToSpeech` se o pacote pedido mudou; devolve `true` quando trocou | `JarvisVoz.aplicarPersona`, canal `aplicarPersona` |
| status | Android | acrescenta `motorEscolhido` e `modoUltron`; as chaves antigas continuam | `JarvisVoz.status` |
| ponte Dart | serviço | `aplicarPersona()` chama o canal e devolve `false` fora do Android | `VozJarvis` |
| troca gravada | serviço | `PersonaService.gravar` reavalia o motor depois de gravar a persona | `PersonaService.gravar` |
| troca pela pílula | serviço | `PilulaService._sincronizarPersona` reavalia o motor quando a persona muda pelo topo | `PilulaService` |
| tela de timbre | tela | lê `PersonaAtiva`: no ULTRON passa `evitarGoogle: true` e `ultron: true`; mostra “Modo ULTRON em vigor: o motor do Google é evitado quando há outro instalado.” | `TimbrePage` |
| aviso honesto no ULTRON | núcleo | Google preferido no ULTRON agora também recebe aviso; fora do ULTRON, a escolha de propósito continua sem aviso | `avisoDoMotor` |
| testes | Dart puro | 73 verificações (7 novas: Google preferido só no ULTRON, troca pelo outro instalado, sem preferido, `evitouGoogle`) | `tool/motor_de_voz_test.dart` |
| testes da tela | widget | 1 novo: ULTRON evita o Google, troca pelo Pico e mostra o aviso do modo | `test/timbre_page_test.dart` |

## Verificações

- `dart run --enable-asserts tool/motor_de_voz_test.dart`: 73 verificações, 0 falhas.
- `flutter analyze --no-pub`: limpo.
- `flutter test --no-pub test/timbre_page_test.dart`: 8 testes OK.
- Suíte Flutter completa: 796 testes OK.
- Contratos 184, 183, 146, timbre, personalidade Flutter, preflights Android e
  interface, `test_ci_flutter` OK.
- CHANGELOG intacto (`## 2.2.0`).

## Ajustes em contratos antigos

- `tests/test_bloco_183.py`: marcas do `JarvisVoz.kt` e da tela que mudaram de
  forma (`motorPreferido` → `motorEscolhido`, `avisoMotor = if (...)`, linha
  única de `TextToSpeech` virou `reabrirMotor`). Mesmo peso, mais marcas.
- `tests/test_personalidade_flutter.py`: a marca `personalidade: estilo.prompt`
  falhava desde que a persona entrou antes do estilo (texto quebrado em várias
  linhas); agora confere `personalidade:` e `'${estilo.prompt}',`.

## Limites

- Kotlin não compila neste ambiente; a esteira de APK não rodou.
- `Settings.Secure.TTS_DEFAULT_SYNTH` foi lido de documentação, não testado em
  aparelho; se o sistema devolver vazio, `escolher` devolve vazio e o
  `TextToSpeech` usa o padrão (o aviso do Google no ULTRON continua valendo
  pelo status).
- A tela de timbre lê `PersonaAtiva` ao abrir; se a persona mudar com a tela
  aberta, a lista só se atualiza na próxima abertura.
- `escolher` no Android lê a lista de motores instalados a cada chamada; sem
  permissão de consulta de serviços, cai no padrão do sistema.
- Nada foi commitado.
