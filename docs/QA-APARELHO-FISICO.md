# Checklist de QA em aparelho físico — 2.4.0 (ADENDO E)

Nada abaixo foi executado em aparelho físico nesta versão. Este roteiro é para
rodar antes de declarar a 2.4.0 aprovada em uso real. Anote aparelho, Android e
versão do app em cada rodada.

## Instalação e atualização (ADENDO B)

- [ ] Instalar o APK 2.4.0 assinado pela esteira sobre a 2.3.2: dados mantidos.
- [ ] OTA normal: “Verificar atualização” → baixar → instalar abre o Android e
      mantém dados.
- [ ] OTA com APK adulterado (assinar com outra chave ou trocar `versionCode`
      para menor): baixa recusa, APK é apagado e a mensagem explica o motivo.
- [ ] Sem permissão de instalar por esta origem: app abre Ajustes e explica.
- [ ] Modo avião: verificação de atualização falha com mensagem clara.

## Permissões (ADENDO A)

- [ ] Primeiro “liga para <contato>”: pede contatos com contexto; negar mostra
      “permissão de contatos negada” e não liga; permitir continua a ligação.
- [ ] Primeira ligação: pede telefone; permitir liga; negar abre o discador e
      diz que falta tocar em ligar.
- [ ] “Não perguntar de novo” nas permissões de contatos/telefone: app diz para
      liberar em Ajustes e não finge a ação.
- [ ] Microfone negado: escuta não liga e a tela mostra o motivo.
- [ ] Notificação (Android 13+) negada: serviço informa que falta permissão.
- [ ] Acessibilidade desligada: envio assistido mostra “serviço de
      acessibilidade não está autorizado” e não toca em Enviar.

## Ações reais (Etapa 3)

- [ ] Ligar por nome e por número: chamada realmente sai e a frase confirma
      pela tela do telefone.
- [ ] Mensagem WhatsApp por número: texto exato aparece, Enviar é tocado e a
      resposta só diz “enviada” com confirmação na tela.
- [ ] Mensagem WhatsApp por nome sem contato salvo: aviso honesto, sem abrir
      conversa vazia.
- [ ] Mensagem com Autopilot em “Perguntar”: pedido direto ainda toca em
      Enviar; outros toques genéricos respeitam o Autopilot.
- [ ] SMS: abre conversa pronta, toca em Enviar pela acessibilidade; sem
      acessibilidade avisa o que falta.
- [ ] “Toca <música>”: Spotify toca ou diz exatamente o que houve (sem sessão,
      título diferente etc.).
- [ ] “Pausa a música” / “continua”: confirma o estado real da sessão.

## ULTRON e HUD (Etapas 1 e 2)

- [ ] Palavra “Jarvis” ativa JARVIS; “Ultron” ativa ULTRON quando é o modo
      ativo; animação de destruição e de retorno aparece.
- [ ] Voz do ULTRON com 3ª chave/ID configurados; sem chave, aviso honesto.
- [ ] HUD sobre outros apps: 13 botões, arrastar, posição, escala, opacidade,
      hora, animações e estado de voz; configuração persiste ao reiniciar.
- [ ] Lanterna pelo HUD liga/desliga de verdade.

## Privacidade e pareamento (ADENDO D/F)

- [ ] “Apagar todos os dados” pede confirmação, limpa dados e mostra contagem;
      backup copiado para fora não é apagado.
- [ ] Exportar backup: arquivo cifrado; senha errada não abre.
- [ ] Pareamento: 10 códigos errados bloqueiam o IP por 15 minutos; outro IP
      não é afetado; auditoria local registra eventos sem token.
- [ ] “Esquecer o PC” revoga o token na hora.

## PC (ADENDO C)

- [ ] `npm start` no PC abre com sandbox do Chromium ligado.
- [ ] Link externo `file://` ou esquema desconhecido é recusado; `https`,
      `mailto`, `tel` abrem no sistema.
- [ ] Navegação dentro da janela é bloqueada; CSP sem `<object>`/`<base>`
      externos.

## Desempenho e acessibilidade (ADENDO E/G)

- [ ] Medir tempo de abertura (frio e quente), memória em repouso, consumo de
      bateria/rede do KWS em 10 minutos e tamanho do APK/App Bundle.
- [ ] TalkBack lê os botões principais, HUD e Backup; tamanho de fonte grande
      não corta texto; contraste legível; movimento reduzido respeitado.
- [ ] Mensagens de erro em pt-BR e onboarding explicando permissões e limites.
