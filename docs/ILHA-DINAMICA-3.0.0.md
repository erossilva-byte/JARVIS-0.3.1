# Ilha dinâmica e ULTRON pela voz — 3.0.0

Mudança grande da 3.0.0: mais de uma função nova, por isso o primeiro número
subiu (`2.4.0` → `3.0.0`, `versionCode 300000`). Correção sobe o terceiro
número, recurso leve sobe o segundo; a regra continua em
`docs/POLITICA-VERSIONAMENTO-RELEASE.md`.

## Ilha dinâmica

- **Onde fica**: pílula nativa no topo da tela, por cima dos outros apps
  (`flutter_app/android/JarvisIlha.kt`). Precisa de “Exibir sobre outros apps”;
  sem a autorização, `mostrar` devolve `sem_permissao` e nada é desenhado.
- **Visual**: pílula de HUD do JARVIS em fundo azul-escuro translúcido:
  reator arc com anéis e arcos que giram no canto esquerdo, nome espaçado
  `J.A.R.V.I.S.`, cantos de HUD acesos e brilho azul forte na borda (resplandor
  difuso + halo). O corpo é escuro e sólido, sem efeito de vidro.
  Vira vermelha no modo ULTRON quando “Seguir a cor da persona” está ligado.
  Recolhida mostra o reator, o nome, o assunto (música ou “SISTEMA ONLINE”) e a
  hora; aberta tem cabeçalho com reator pequeno, rótulo da página, barras de
  página e fio de HUD. A tela de personalização tem uma prévia com o mesmo
  desenho (`CustomPaint`).
- **Páginas**:
  - **Música**: título e artista lidos da sessão de mídia ativa; botões de
    anterior, tocar/pausar e próxima comandam a sessão de verdade.
  - **Notificação**: app, título e texto da última notificação recebida pelo
    `JarvisNotificacaoListener`; o toque abre o app de origem pelo
    `PendingIntent` da própria notificação. A ilha abre sozinha ao receber uma
    notificação nova e volta a recolher no tempo escolhido.
  - **Relógio**: hora grande e data em português.
- **Gestos**: um toque abre (se “Abrir com um toque” estiver ligado) e fecha;
  deslizar para o lado troca de página; o toque nos controles de música não
  fecha a ilha.
- **Personalização** (17 opções, tela Núcleo flutuante › Ilha dinâmica):
  posição (centro, esquerda, direita), largura (160–360 dp), altura recolhida
  (32–64 dp), altura aberta (110–240 dp), raio (0–32 dp), opacidade do fundo
  (35–100%), espessura da borda (0–5 dp), brilho da borda (0–100%), tempo para
  recolher sozinha (2–20 s), mostrar relógio, mostrar música, mostrar
  notificações, mostrar voz, animações, pulsar com música, abrir com um toque e
  seguir a cor da persona. A tela tem prévia, botões de teste (Glitch 1,
  Glitch 2, Reparo) e Restaurar padrão.
- **Ponte**: canal `com.jarvis.nova/ilha` (`estado`, `mostrar`, `esconder`,
  `aplicarConfig`, `voz`, `glitch`, `reparo`, `abrirAjusteSobreposicao`). A
  configuração fica em `jarvis.ilha.config` (JSON) e `jarvis.ilha.ativo`; o
  nativo também guarda uma cópia em `jarvis_ilha`.
- **Voz**: o estado falado chega pelo mesmo `voz` do HUD; `JarvisHud.kt` repassa
  para `JarvisIlha.definirVoz`, então os dois mostram o mesmo estado.

## ULTRON pela voz

Núcleo puro em `flutter_app/lib/core/sequencia_ultron.dart`; cena em
`flutter_app/lib/services/ultron_cena.dart`; ligação na conversa em
`flutter_app/lib/services/voice_conversation_page.dart`.

| Fala do usuário | O que acontece |
| --- | --- |
| “a era de ULTRON comece” / “comece a era de ULTRON” | Ativa o modo ULTRON na hora pela cena da gaveta. |
| “ULTRON” (1ª vez) | Glitch vermelho nível 1 na conversa e na ilha; conta 1. |
| “ULTRON” (2ª vez) | Glitch vermelho nível 2; conta 2. |
| “ULTRON” (3ª vez) | Ativa o modo ULTRON. |
| Só 1 ou 2 menções e 12 s de silêncio | O JARVIS abre o terminal de reparo, isola os glitches e volta ao normal. |
| Outra fala depois de 1 ou 2 menções | O JARVIS retoma, abre o terminal e repara. |

- A contagem só vale no modo JARVIS. No ULTRON ativo, o nome dele é conversa
  normal.
- Frase maior que só menciona o nome (por exemplo “ULTRON é um vilão?”) conta a
  menção, mas segue para a conversa depois de criar o glitch.
- “ULTON”, “ULTROM” e outras palavras parecidas não contam: a regra exige a
  palavra `ultron` inteira, sem acento e sem diferenciar maiúsculas.
- O terminal de reparo revela 6 linhas em ordem ao longo de 4,8 s, na conversa e
  na ilha; no fim, os glitches somem e tudo volta ao normal. A persona só muda
  quando o modo é ativado de verdade.

## Limites honestos

- Nada foi compilado nem publicado nesta máquina: o APK 3.0.0 depende da esteira
  da tag `v3.0.0` (`flutter-release-apk.yml`). A antiga `build-apk.yml` citada
  no pedido foi removida na era Flutter (bloco 142).
- Nenhum teste em aparelho físico foi feito: ilha sobreposta, controles de mídia
  e notificações só se confirmam num aparelho com as permissões dadas.
- Fora do Android (testes, desktop) o canal da ilha não existe; a cena dos
  glitches e o terminal dentro da conversa continuam funcionando.
