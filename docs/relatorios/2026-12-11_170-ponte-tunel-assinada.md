# Bloco 170 — Fase 7: ponte de túnel com HMAC por comando

Data: 2026-12-11. Sem bump de versão: o CHANGELOG só ganha seção antes da publicação.

## O que faltava na Fase 7

A última linha da tabela pedia a **ponte LAN/Tailscale com HMAC**. O JARVIS já
tinha pareamento celular↔PC na rede local: HTTPS, prova HMAC no pareamento,
token por pedido e lista fechada de ações. Faltavam duas coisas:

1. o Tailscale usa a faixa **100.64.0.0/10** e nomes `*.ts.net`, e o app
   recusava os dois como “fora da rede local”;
2. o token autenticava o pedido, mas o corpo não era assinado — quem estivesse
   no caminho podia trocar a ação depois do token.

## O que este bloco entrega

- **Núcleo da ponte** (`core/ponte_remota.dart`):
  - classifica o host em rede local, túnel (CGNAT e MagicDNS) ou recusado;
  - aceita o túnel só com a opção ligada;
  - deriva a chave do token com HMAC e um rótulo fixo — a chave não é o token;
  - assina id, hora, ação e tela numa mensagem canônica `jarvis/3`;
  - confere a assinatura em tempo constante e recusa com 401 quando falta;
  - anuncia `jarvis/3` com o recurso `ponte`;
  - exige o protocolo 3 no comando do túnel; na LAN o protocolo 2 continua.
- **Protocolo** (`core/comando_remoto.dart`): `validarComando` aceita o
  protocolo esperado e a leitura de negociação reconhece `jarvis/3`.
- **Servidor** (`services/pareamento_service.dart`): o campo `permitirTunel`
  abre a faixa do túnel; nesse caminho o comando passa por
  `validarComandoNaPonte` com a chave derivada do token. Sem o interruptor, a
  resposta continua 403.
- **Tela do pareamento** (`services/ponte_remota_card.dart`,
  `pareamento_page.dart`): interruptor com o que muda, como a assinatura
  funciona e o limite do PC. Preferência em `jarvis.ponte.tunel`.

## Testes

- `tool/ponte_remota_test.dart` — 49 verificações (duas são os vetores fixos do bloco 171): limites da faixa CGNAT,
  MagicDNS, domínio parecido, regras de aceitação, chave, mensagem canônica,
  assinatura íntegra e adulterada, recusas 401 e negociação.
- `test/ponte_remota_card_test.dart` — 4 testes de widget: desligada, ligar com
  aviso à tela, desligar e o limite do PC.
- `tests/test_bloco_170.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **O PC ainda fala `jarvis/2` e não assina.** O celular aceita a conexão do
  túnel, mas recusa o comando até o PC mandar `jarvis/3` com assinatura. A
  ponte está pronta do lado do celular; do lado do PC, não.
- **Nada testado com Tailscale de verdade.** Sem túnel real, a faixa CGNAT foi
  testada só por regra. Não há prova de que um celular em outra rede alcançou
  este servidor.
- **O servidor escuta em IPv4.** Um Tailscale só IPv6 não é coberto.
- **O interruptor não cria o túnel.** Instalar Tailscale, entrar na rede e
  descobrir o endereço continuam sendo passos de fora do app.
- **O comando segue a lista fechada.** Assinatura válida não libera ação nova;
  a lista continua a mesma, com teste para cada ação.
