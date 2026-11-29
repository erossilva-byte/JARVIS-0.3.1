# Relatório 144 — estado do app na 2.1.0 e o próximo bloco

**Data:** 2026-11-29 · **Versão:** 2.1.0 (versionCode 210000) · **Branch de trabalho:** `trabalho/m8`

Este relatório responde três perguntas: em que pé o app está, o que falta do roteiro e
qual é o próximo bloco na ordem que faz sentido. Ele também serve de ficha de passagem:
se outra pessoa (ou outra IA) pegar o projeto, é por aqui que ela começa.

> **Regra combinada agora:** nada vai para o GitHub até o dono mandar compilar. O trabalho
> acontece em commits locais; a publicação é um passo separado, no fim.

## 1. Onde o app está

- **37 telas** abertas por voz (contrato `JarvisMapaVoz.kt`, `TOTAL_TELAS = 37`).
- **534 testes Flutter** verdes, `flutter analyze` limpo, **143 contratos Python** verdes.
- **2.1.0 publicada**: APK arm64 assinado no Release `android-v2.1.0`, 119.158.736 bytes,
  SHA-256 `5545e57d…ef748`, registrado no `VERSAO.json`.
- Backup e restauração completos: um arquivo cifrado (AES-256-GCM + PBKDF2) com
  preferências, pessoas, tarefas/rotinas e chaves do cofre, conferido por SHA-256 antes e
  depois da escrita, com cópia do estado anterior.

### Situação dos 26 módulos do catálogo

| Estado | Quantos | Quais |
|---|---|---|
| **Pronto** | 18 | Hermes Agent, Provedores de IA, Agentes especializados, Memória semântica, Habilidades em Markdown, Voz e KWS, Visão e OCR, Arquivos, CADeSIMU e elétrica, Perfis de timbre, Gestos e modo noturno, Pessoas e contexto, Tarefas e rotinas, Segurança e privacidade, Android e dispositivos, Backup, Atualizações, Personalização |
| **Parcial** | 5 | Obsidian, Modo palco, Programação (sem execução), Avatar 3D, Pareamento Windows |
| **Ausente** | 3 | Modelos locais, Controle do Windows, ESP32 e Home Assistant |

"Parcial" aqui tem significado literal: existe caminho real de código com limite escrito
na tela, não promessa vazia.

## 2. O que falta de verdade

### Ausências grandes (nada implementado)

1. **Controle do Windows** — o celular ainda não manda nada para o computador. O pareamento
   existe (código de 6 dígitos, prova HMAC, token revogável), mas o token é **só de
   leitura**: serve para `/jarvis/status`. A rota de escrita e a lista de ações não existem.
   O próprio catálogo diz: "fica para a etapa do controle".
2. **Modelos locais (operação offline)** — o app depende de provedor na nuvem. Não há
   runtime de modelo no aparelho; o plugin de IA local é do app legado (Java) e nunca rodou.
3. **ESP32 e Home Assistant** — sem cliente HTTP/MQTT para automação residencial. Foi
   declarado **fora de escopo** na Fase 2 e continua assim.

### Fechamentos de módulos parciais (existe, falta terminar)

- **Obsidian**: ler e gravar o cofre funciona; sincronização, conflitos e backups de
  conflito têm tela própria, mas o caminho completo depende de pasta real no aparelho (SAF).
- **Modo palco**: imagem e capa de vídeo aparecem inteiras; vídeo e matéria abrem no
  navegador porque o APK não tem player nem leitor embutido.
- **Programação (sem execução)**: por decisão de projeto não há sandbox de código no app;
  a ausência é declarada e um teste impede que a promessa volte.
- **Avatar 3D**: é holograma em `CustomPaint` (anéis em perspectiva, 48 pontos orbitais),
  não malha 3D — e está escrito assim.
- **Pareamento Windows**: canal local autenticado, só leitura, sem descoberta automática
  (mDNS) e sem TLS.

### Pendências que não são módulo, mas pesam

- **Nada foi testado em aparelho físico** desde o começo: microfone, tela bloqueada, Doze,
  KWS em pt-BR (o modelo acústico é inglês), pareamento com dois aparelhos reais, SAF do
  Android, cofre com `flutter_secure_storage`.
- **PC**: o roteiro `docs/ROTEIRO-PC.md` está entregue até a Etapa 6 em código e teste; a
  Etapa 7 (instalador assinado + PC limpo) está implementada e **não aprovada**.
- **TLS no canal celular ↔ PC** não existe: o pareamento é rede local, sem certificado.

## 3. Próximo bloco recomendado: M8 — Controle do Windows

**Por que este, e não outro:** é a maior promessa em aberto que já tem o caminho andado.
Pareamento, código de 6 dígitos, prova HMAC, token revogável e protocolo `jarvis/2` já
existem; falta a direção que o dono mais sente falta — o celular agir no computador. Os
outros dois ausentes são caros e independentes: modelo local exige runtime nativo (bloco
grande, sem reaproveitar nada) e ESP32/Home Assistant foi declarado fora de escopo.

**Escopo do bloco (o que entra):**

- Rota de escrita autenticada no PC (`POST /jarvis/comando`) com **token de escopo
  separado** do token de leitura, prazo curto e revogação junto com o "esquecer".
- **Lista fechada de ações**, nada de shell livre: bloquear a tela, volume, mídia
  (play/pause/próxima), abrir um programa de uma lista escolhida no PC, e dormir/desligar
  atrás de confirmação dupla.
- **Confirmação no PC** para as ações destrutivas: um aviso com 30 segundos para aceitar,
  e o celular mostra "aguardando o computador" em vez de fingir que executou.
- **`id` de uso único** por comando (o mesmo pedido reenviado não executa duas vezes),
  limite de taxa e registro local do que foi pedido, aceito e recusado.
- Tela no celular **"Controle do Windows"**: mostra pareado ou não, os botões da lista, o
  resultado real de cada um e o motivo da recusa.
- Atualização do catálogo: "Pareamento Windows" continua parcial (descoberta/TLS), e
  "Controle do Windows" passa de ausente a pronto quando os testes fecharem.

**Critérios de aceite:**

- Contrato novo `tests/test_bloco_144.py` prendendo rota, escopos, lista de ações e recusas.
- Testes do protocolo: token de leitura recusado na rota de escrita, ação desconhecida,
  `id` repetido, comando expirado, pareamento revogado no meio.
- Teste de tela: sem pareamento a tela explica o que falta e não inventa resultado.
- `flutter analyze` limpo e suíte inteira verde.

**Limites que ficam escritos na tela:** rede local apenas (sem TLS nesta etapa), PC precisa
estar aberto, e nenhuma ação fora da lista.

## 4. Ordem dos blocos depois do M8

| Ordem | Bloco | Por quê nesta posição |
|---|---|---|
| 1º | **M8 — Controle do Windows** | Reaproveita pareamento e protocolo; entrega visível |
| 2º | **M9 — Uso real no aparelho** (rodada de campo) | Barato e pega o que nenhum teste pega: microfone, Doze, KWS pt-BR, SAF, pareamento real. Ideal logo depois de compilar o M8 |
| 3º | **M10 — Modelos locais / offline** | Bloco grande (runtime nativo, modelo, memória, bateria); melhor com o app já validado em aparelho |
| 4º | **M11 — Fechamentos dos parciais** | Obsidian em pasta real, player no palco, avatar, TLS do canal PC |
| 5º | **M12 — ESP32 e Home Assistant** | Só se o dono quiser sair do escopo atual; é o mais distante do que existe |

## 5. Ficha de passagem (para outra IA ou outra pessoa)

**O que é o app:** J.A.R.V.I.S. Nova — assistente pessoal em Flutter (Android), com app
Electron no PC e núcleo web compartilhado na raiz do repositório.

**Como rodar e conferir:**

- Flutter SDK 3.50.1; `cd flutter_app && flutter pub get && flutter analyze && flutter test`.
- Contratos: `npm run test:all` (raiz) — 143 arquivos `tests/test_*.py`/`.js`.
- Cópia de trabalho separada evita travar o repositório durante a suíte longa:
  `rsync` de `flutter_app/` para fora e rodar lá.

**Regras do projeto que não podem ser quebradas:**

- Nenhuma tela, catálogo ou indicador vale como prova; ausência de evidência é pendência.
- Módulo sem função real fica declarado **ausente** e um teste impede que a promessa volte.
- Não enfraquecer teste para passar; corrigir a causa.
- Sem `CALL_PHONE`/`SEND_SMS` no manifesto; sem push direto na `main`.
- Versão: MAIOR para ruptura, MÉDIO para bloco de funcionalidade, CORREÇÃO para defeito
  (é o esquema do dono). Bloco de funcionalidade sobe o número do meio e o `versionCode`
  em 10000.
- Cada bloco entrega contrato Python novo em `tests/`, atualização de `CHANGELOG.md`,
  `LEIA-ME.md` e `VERSAO.json`, e relatório em `docs/relatorios/`.

**Armadilhas já pagas (não repetir):**

- PBKDF2 e I/O de disco travam o relógio falso de `testWidgets`: teste de tela usa serviço
  em memória, e cifra/serviço reais têm testes próprios.
- Indicador animado + `pumpAndSettle` trava; use `pump(Duration)` com laço de espera.
- Lista lazy exige `scrollUntilVisible`, não `ensureVisible`.
- `Clipboard` precisa de import próprio; constantes com nome repetido causam shadowing.
- Publicação no remoto passa por ponte (commit feito pela esteira), porque este ambiente
  não tem credencial de push; commits que tocam `.github/workflows/` são recusados.

**Estado dos números:** 37 telas, 534 testes Flutter, 143 contratos, 26 módulos
(18 prontos · 5 parciais · 3 ausentes).
