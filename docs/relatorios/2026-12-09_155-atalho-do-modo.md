# Bloco 155 — Fase 5: atalho do sistema para trocar o modo

Data: 2026-12-09. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## Onde a Fase 5 estava

Os blocos 151–154 entregaram persona, rotação de chaves, takeovers, humor,
botão da pílula e a pílula viva. Faltava, do item 8.5 do roteiro, o **atalho do
sistema**: a lista de atalhos do ícone não tinha "trocar o modo". O tile de
configurações rápidas continua pendente e está dito no limite.

## O que este bloco entrega

- **`core/atalho_modo.dart`** — dados do atalho: `jarvis_modo` no Android, ação
  `com.jarvis.nova.ACAO_MODO`, pedido `trocarModoAtalho` no app. Os rótulos
  dizem o destino e a promessa: "Alterna entre JARVIS e ULTRON sem apagar a
  conversa".
- **Origem própria** — `TrocaPelaIlha.origemDe` separa `trocarModo` (pílula) de
  `trocarModoAtalho` (atalho). O histórico passa a dizer de onde veio a troca.
- **Serviço** — `TrocaPelaIlhaService` aceita os dois ids e recebe o atalho pela
  intenção do Android (`SistemaAndroid.intencoes`). O caminho depois disso é o
  mesmo: `TakeoverPage`, `concluir()` e gravação da persona.
- **Android** — `MainActivity` traduz `ACAO_MODO` para `trocarModoAtalho`;
  `shortcuts.xml` ganha o quarto atalho; as strings do atalho estão em
  `jarvis_sistema.xml`; o preparador do manifesto declara a ação e confere
  quatro atalhos.

## Testes

- `tool/atalho_modo_test.dart` — 29 verificações em Dart puro: ids, ação
  Android, reconhecimento, recusa dos outros ids, separação entre atalho e
  pílula, rótulos, plano com origem "atalho" e as duas linhas de takeover.
- `test/atalho_modo_service_test.dart` — 3 testes: o atalho abre o takeover com
  origem própria e grava a persona ao pular; no ULTRON volta ao JARVIS; atalho e
  pílula pedem a mesma troca com origens diferentes.
- `tests/test_bloco_155.py` — este contrato, em `npm run test:all`.
- `tests/test_sistema_android.py` — passa a conferir a ação e o atalho novos.

## Limites, ditos sem enfeite

- **Nada rodado em aparelho físico.** O caminho Kotlin/XML foi conferido por
  contrato e pelo teste de integração que monta o runner, não compilado nem
  tocado num telefone. O atalho real precisa de conferência no aparelho.
- **O tile de configurações rápidas não existe.** O roteiro lista atalho **e**
  tile; este bloco entrega o atalho, que usa o caminho de intenção que já
  existia. O tile precisa de um `TileService` novo e de entrada no manifesto.
- **Sem o app aberto o atalho abre o app.** O atalho do Android é um intent: ele
  abre a tela e desenha o takeover. Não há troca só na pílula por esse caminho.
- **Os sons do JARVIS continuam ausentes**, como nos blocos anteriores.
