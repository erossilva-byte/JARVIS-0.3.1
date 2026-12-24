# Fechamento da Fase 10 — Estudo CADeSIMU (3.15.0)

Data: 2026-12-24
Versão: 3.15.0 (versionCode 315000)
Status do build: pendente (nenhum APK 3.15.0 compilado)

## O que foi fechado

- Versão alinhada em 3.15.0 / 315000.
- Fase 10 fechada como estudo concluído: nada do app foi alterado para ler ou gerar `.cad`.
- `docs/FASE-10-ESTUDO.md` documenta o estudo, a decisão de escopo (importação somente
  leitura viável; exportação condicionada a tabela de pinos validada e teste no
  CADeSIMU oficial) e os próximos gates.

## Verificações executadas

- `ci/conferir_versao.py`: OK — 3.15.0 (versionCode 315000).

## Não verificado (limites honestos)

- Sem teste no CADeSIMU oficial (Windows/Wine); geração de `.cad` não foi provada.
- Build 3.15.0 fica `pendente`.
