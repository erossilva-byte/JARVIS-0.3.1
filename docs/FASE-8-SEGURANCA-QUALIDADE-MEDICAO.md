# Fase 8 — Segurança, qualidade e medição

Versão: 3.14.0 (314000) — Fase 8 em andamento; a versão só sobe no fechamento

## Objetivo

Dar confiança para uso diário: filtro de injeção de prompt, confirmação para
ações de risco, revisão de privacidade, avaliação de rotas/ferramentas e painel
de diagnóstico com resultados de testes em aparelho.

## O que entrou

- **`core/seguranca_qualidade_medicao.dart`** (puro), com cópias sob nomes
  equivalentes:
  - `RiscoAcao` (baixo, médio, alto, crítico) e `requerConfirmacao`;
  - `FiltroInjecaoPrompt` com `padroesInjecaoPrompt`, `analisar` e `bloqueia`;
  - `GuardaSsrf` com `urlSegura`;
  - `LimitadorTaxa` por chave e janela;
  - `AuditoriaAgente` e `RegistroAuditoria`;
  - `CapacidadeAgente` e `GuardrailAgente`;
  - `RevisaoPrivacidade` com `saidaPermitida` e `dadosQueNuncaSaiem`;
  - `PainelDiagnostico`, `MedicaoApp` e `ResultadoTesteAparelho`;
  - `AvaliadorRotasFerramentas` com `ResultadoAvaliacao`;
  - `testesAparelhoEsperados` (microfone, voz, gmail, acessibilidade, camera,
    notificacao).
- **`services/seguranca_qualidade_service.dart`** (e cópias): entrada segura,
  URL segura, limite de taxa, auditoria, painel e privacidade.
- **Testes**: `tool/seguranca_qualidade_medicao_test.dart` (puro) e cópias,
  registrado em `tests/test_dart_core.py`.
- **Docs**: esta seção e relatório `2026-12-24_fase-8.md`.

## Limites da Fase 8

- Sem aparelho físico: nenhum teste de microfone, voz, Gmail, acessibilidade,
  câmera ou notificação foi executado.
- Sem Flutter/Android SDK: `flutter analyze`, `flutter test` e build não
  rodaram.
- O filtro de injeção é heurístico; não substitui revisão humana de ações
  de risco.
- A detecção de atributo sensível depende do modelo obedecer ao prompt.

## O que ficou para o fechamento da Fase 8

- Executar o conjunto de testes em aparelho e registrar os resultados no
  `PainelDiagnostico`.
- Medir latência, falsos disparos e consumo quando houver aparelho.
- Atualizar versão e CHANGELOG no fechamento da Fase 8.