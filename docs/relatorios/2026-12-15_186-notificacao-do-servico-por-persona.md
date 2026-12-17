# Bloco 186 — A notificação do serviço fala a persona em vigor (2026-12-15)

Fase 5.3 do roteiro: “trocar de modo troca tudo — abas, títulos, rótulos do
catálogo, notificação do serviço em segundo plano, a pílula do topo”.

O `TextosDaPersona` já existia no núcleo, mas o serviço em segundo plano não o
usava: a notificação fixa dizia “J.A.R.V.I.S. Nova” e os avisos de alta
prioridade diziam “JARVIS ativo” mesmo com o ULTRON no comando. O serviço já
sabia ler a persona (`modoAtual`), então o defeito era só de texto.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| textos por persona | núcleo | nome do app, título ativo, notificação de escuta, pedido, “não entendi”, confirmação de toque, ação na tela e abertura de tela | `TextosDoServico` |
| escolha do modo | núcleo | `doModo('ultron')` devolve os textos secos; vazio ou desconhecido cai no JARVIS | `TextosDoServico.doModo` |
| abertura com alvo | núcleo | `abrindo('a visão')` → “Abrindo a visão…”; alvo vazio → “Abrindo…” | `TextosDoServico.abrindo` |
| mapa para contrato | núcleo | `paraMapa()` com as oito chaves que o Android repete | `TextosDoServico.paraMapa` |
| leitura da persona | Android | lê `flutter.jarvis.persona.modo`; `ehUltron` decide | `JarvisTextosDoModo` |
| frases no Android | Android | mesmas frases do núcleo, com o ULTRON curto e sem “por favor” | `JarvisTextosDoModo` |
| notificação fixa | Android | título `nomeApp` e texto `ouvindo` seguem o modo | `KwsForegroundService.buildNotification`, `ouvirComandoFundo` |
| avisos de alta prioridade | Android | título `tituloAtivo` em todos os avisos; corpo `pedido`, `naoEntendi`, `confirmarToque`, `agindoNaTela` e `abrindo` | `KwsForegroundService.avisarAtivo` |
| preparador do APK | build | copia `JarvisTextosDoModo.kt` | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 49 verificações: frases do JARVIS e do ULTRON, ausência de menção cruzada, modo desconhecido, alvo vazio e chaves do mapa | `tool/textos_do_servico_test.dart` |

## Verificações

- `dart run --enable-asserts tool/textos_do_servico_test.dart`: 49 verificações, 0 falhas.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: 796 testes OK.
- Contratos 186, 185, 184, 183, 146, timbre, preflitos Android e interface,
  `test_ci_flutter` OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Kotlin não compila neste ambiente; a esteira de APK não rodou.
- Os canais de notificação (`jarvis_kws_local` e `jarvis_ativo_aviso`) mantêm o
  nome criado na primeira instalação: o Android não renomeia canal existente.
  O conteúdo da notificação muda; o nome do canal, não.
- Mensagens de erro longas do serviço (permissão, reconhecedor ausente)
  continuam em texto neutro; este bloco cobriu a notificação e os avisos.
- A pílula do topo já recebe a persona pelo retrato; nada mudou nela.
- Nada foi commitado.
