# Acessibilidade — auditoria 2.4.0 (ADENDO G)

## O que foi revisado e ajustado

- **Zoom liberado no núcleo web**: o `viewport` de `index.html` deixou de ter
  `maximum-scale=1, user-scalable=no`; a pessoa pode ampliar a interface.
- **Movimento reduzido**: `home_screen.dart` já consulta
  `MediaQuery.disableAnimations` para reduzir animações do núcleo; HUD nativo
  tem a opção “Animações” na personalização.
- **HUD personalizável**: escala (0,8–1,5), opacidade (0,35–1) e escolha dos
  botões permitem adaptar o HUD a baixa visão e a menos estímulos.
- **Mensagens de erro em pt-BR**: ações de ligar, mensagem, música, OTA,
  permissões e backup retornam texto claro em português, sem código técnico.
- **Onboarding de permissões**: tela de Aparelho explica antes de pedir
  contatos; tela de voz e acessibilidade explicam microfone, escuta e envio sem
  toque; configurações de segundo plano explicam bateria.

## Limites honestos (não conferido em aparelho)

- Não houve teste com TalkBack, Switch Access ou fonte do sistema em 120–200%
  num aparelho físico nesta versão. O roteiro está em
  `docs/QA-APARELHO-FISICO.md`.
- Contraste foi conferido apenas por leitura dos temas (`tema.dart`/paleta);
  não houve medição com ferramenta de contraste em tela real.
- Semântica (`Semantics`) existe em pontos-chave do Flutter (cartões e botões
  com `tooltip`/label), mas uma varredura completa de todos os ícones ainda é
  recomendada antes de declarar conformidade WCAG.
- `MOTION_REDUCED` é respeitado no núcleo principal; animações nativas do HUD
  podem continuar em aparelhos que ignoram a configuração global.
