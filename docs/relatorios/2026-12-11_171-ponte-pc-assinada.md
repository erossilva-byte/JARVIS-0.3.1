# Bloco 171 — Fase 7: o PC fala a ponte assinada

Data: 2026-12-11. Sem bump de versão: o CHANGELOG só ganha seção antes da publicação.

## O que faltava

O bloco 170 deixou a ponte pronta só do lado do celular: ele aceita a faixa do
Tailscale e exige assinatura, mas o PC continuava em `jarvis/2`, sem assinar.
Na prática, o túnel conectava e o comando era recusado com 401. Faltava o outro
lado.

## O que este bloco entrega (`platforms/desktop/pareamento.js`)

- **Endereço do túnel:** `enderecoDeTunel` reconhece 100.64.0.0/10 e nomes
  `*.ts.net`. `enderecoAceitoNaPonte` libera a LAN sempre e o túnel só com a
  opção ligada.
- **Opção na criação:** `criarPareamento({ permitirTunel: true })`. Desligada, o
  PC continua recusando o túnel antes de qualquer rede, inclusive para um
  registro já gravado.
- **Negociação:** o PC lê `jarvis/3`, aceita comando nesse protocolo e reconhece
  o recurso `ponte` (`aceitaPonte`).
- **Assinatura:** `chaveDaPonte`, `mensagemAssinada` e `assinarComando` usam a
  mesma derivação e a mesma mensagem canônica do celular. O comando pelo túnel
  sai em `jarvis/3` com o campo `assinatura`; na LAN, sai em `jarvis/2` sem
  assinatura, como antes.
- **Token preservado:** a assinatura não substitui a autenticação; o
  `Bearer` continua no cabeçalho.

## Testes

- `platforms/desktop/ponte_teste.js` — 30 verificações em Node puro: limites da
  faixa, MagicDNS, aceitação, negociação, vetor fixo de chave e assinatura,
  comando assinado pelo túnel, protocolo 2 na LAN e recusa sem a ponte.
- `flutter_app/tool/ponte_remota_test.dart` — ganhou os dois vetores fixos, para
  o Dart e o Node não divergirem sem alguém ver.
- `tests/test_bloco_171.py` — confere o código, os vetores nos dois testes e
  **roda o teste Node**; falha se Node não existir.

## Limites, ditos sem enfeite

- **Nada testado com Tailscale real.** O caminho do túnel foi provado com
  endereço de mentira e transporte injetado. Nenhum pacote saiu pela rede.
- **A assinatura cobre o corpo, não a resposta.** Um comando assinado não prova
  que a resposta veio do celular; para isso continua valendo a impressão do
  certificado presa no pareamento.
- **Sem relógio compartilhado, ainda.** O celular recusa comando com mais de
  30 s ou muito no futuro; um PC com relógio torto falha na ponte. Não há
  ajuste nem aviso disto na tela.
- **A ponte é uma opção do processo do PC.** Não há interruptor na interface do
  PC neste bloco; quem cria o pareamento é que passa `permitirTunel`.
- **O teste Node não cobre a tela do PC.** Nenhum clique foi feito no app
  Electron; o módulo foi exercitado direto.
- **IPv6 continua fora.** Só IPv4 e os nomes `*.ts.net`.
