# Bloco 155 — quarentena de provedores

**Data:** 2026-12-18 · **Versão:** 2.4.0 (versionCode 240000) · **Pacote:** `com.jarvis.nova`

Este bloco segue a prioridade 2 do roteiro em `docs/MISSAO-MASTER-1.42.1.md`
(ladder de provedores com quarentena) e a regra que o app legado já usava em
`app.js` (`pausas` por provedor). No Flutter, uma falha do Groq fazia a mesma
pergunta falhar mesmo com outro provedor configurado.

## O que entrou

- **Regra pura** em `flutter_app/lib/core/roteador_provedores.dart`:
  `QuarentenaDeProvedores` guarda até quando cada provedor está em pausa, o
  motivo e as falhas seguidas. Pausas: 401/403 = 30 min; 429 = 10 min (45 s no
  Zero-Key); 5xx = 3 min (45 s no Zero-Key); tempo esgotado ou falha de conexão
  = 1 min. 400 e 404 não geram pausa. Um sucesso ou a troca/remoção da chave
  limpam a pausa.
- **Ordem de tentativa**: provedores saudáveis primeiro na prioridade oficial;
  os que estão em pausa vão para o fim, do que sai mais cedo para o que sai
  mais tarde. Se todos estiverem em pausa, a fila continua com todos — o app
  ainda tenta responder em vez de desistir.
- **Serviço** (`provider_service.dart`): `providersParaTentar`,
  `firstConfiguredProvider` com quarentena, `completeComFallback` e anotações
  de falha/sucesso em `complete`, `streamComplete` e `testConnection`.
  `completeComFallback` devolve qual provedor respondeu; quando todos falham, a
  mensagem lista o motivo de cada um.
- **Quem usa**: voz em segundo plano (`PonteIaFundo`), resumo tático
  (`ResumoIaService`), Hermes Agent (`HermesPage`) e o streaming da conversa
  passam para o próximo provedor configurado na mesma pergunta.
- **Tela de Provedores**: explica a pausa temporária e mostra, no cartão do
  provedor, “Em pausa por &lt;motivo&gt; · volta a ser tentado em N min”.
- **Contrato e testes**: `tests/test_bloco_155.py` e
  `flutter_app/test/quarentena_provedores_test.dart` (regra pura, fallback na
  mesma pergunta, retorno após o fim da pausa, troca de chave, falha de todos,
  `testConnection` 429 e sucesso).

## Limites honestos

- A pausa vive na instância de `ProviderService` (memória): reiniciar o app
  limpa a pausa; a próxima falha coloca o provedor em pausa de novo.
- Nada foi medido em aparelho físico. Quem já falhou na mesma chamada de
  streaming depois de receber o primeiro token continua vendo o erro, porque
  trocar de provedor ali duplicaria a resposta na tela.
- A versão e o `versionCode` não mudam: continua 2.4.0 / 240000.

## Verificação executada

- `flutter analyze`: sem problemas.
- `flutter test`: suíte inteira verde.
- `npm run test:all`: contratos Python e Node verdes, incluindo
  `tests/test_bloco_155.py`.
