# Bloco 153 — correção da palavra de ativação

Data: 2026-12-18 · Versão: 2.3.2+230002 · Branch: `v2.3.0`

## 1. Pedido

Encontrar problemas na palavra de ativação e corrigi-los, no mesmo padrão das
versões anteriores, com contrato, CHANGELOG, LEIA-ME e registro de build.

## 2. Problemas encontrados

| Problema | Efeito |
|---|---|
| As frases do ULTRON usavam o token `▁UL`, que não existe no `tokens.txt` do modelo | o motor descartava as linhas e “Ultron” nunca acordava o detector |
| O serviço Android lia só `flutter.jarvis.hotword.linhas` | mesmo com frases válidas, as escolhas do ULTRON não chegavam ao detector |
| A tela “Voz e palavra de ativação” sempre mostrava a tabela do JARVIS | não havia como escolher as frases do ULTRON, e a última ativação aparecia como “UL T R O N” |
| “Calibrar falando” começava mesmo com detector indisponível ou sem iniciar | três falhas seguidas e a sugestão mandava subir a sensibilidade, conselho errado |
| O motor cortava frases extras em 12 enquanto Dart e serviço dizem 16 | duas configurações válidas ficavam de fora no caminho antigo |
| Seleção vazia ou inválida não restaurava o `keywords.txt` dos assets | o arquivo de uma seleção anterior continuava valendo em `filesDir` |
| `_fail` no controlador criava um estado com os padrões | um erro passageiro mostrava sensibilidade 75 e 0 frases |

## 3. O que foi feito

- `lib/core/hotword_ultron.dart`: tokens válidos (`▁ UL T R O N`, `▁E I ▁ UL T R O N`,
  `▁O LA ▁ UL T R O N`), `nomeAmigavel` confere a tabela do ULTRON e cai na do JARVIS.
- `KwsForegroundService.kt`: lê `flutter.jarvis.persona.ativa`, escolhe
  `flutter.jarvis.hotword.linhas.ultron` no ULTRON, com reserva na chave do JARVIS.
- `lib/services/hotword_store.dart` e `persona_store.dart`: `garantirGravado`
  grava as linhas da persona quando ainda não existem.
- `lib/services/kws_settings_page.dart`: tabela, título e nome legível seguem a
  persona ativa; acompanha a troca de persona; calibração recusa iniciar sem
  detector e pede “Jarvis” ou “Ultron”.
- `lib/home_screen.dart`: trocar a persona grava as frases e religa o detector.
- `JarvisKwsEngine.java`: teto 16 igual ao Dart (`LIMITE_FRASES`) e
  `restaurarPalavrasChaveDosAssets` na seleção vazia/inválida.
- `lib/services/kws_controller.dart`: `_fail` preserva sensibilidade, limiar,
  contagem de frases e estado do comando.
- `lib/core/calibracao_ativacao.dart`: palavra da calibração configurável.

## 4. Evidência

| Verificação | Resultado |
|---|---|
| `python3 tests/test_bloco_153.py` | contrato aprovado |
| `flutter analyze` | sem problemas |
| `flutter test` | suíte Flutter verde (inclui testes novos de ULTRON, loja, tela e controlador) |
| `npm run test:all` | EXIT=0 |

## 5. O que muda na ativação por voz

- No modo ULTRON, “Ultron” e as frases de tratamento passam a ser aplicadas de
  verdade, e a tela mostra “Ultron”, “Ei Ultron” em vez da linha de tokens.
- A calibração só começa com detector disponível e já iniciado; o motivo real
  aparece quando não começa.
- Nenhuma frase extra é cortada em 12 quando o limite declarado é 16, e a
  seleção inválida volta ao conjunto de fábrica.

## 6. Não verificado

- Nada foi compilado nem executado em aparelho físico nesta sessão.
- A taxa de acerto de “Ultron” dita em português e o comportamento do detector
  com a sensibilidade escolhida continuam dependendo do aparelho e da voz.
- O modelo KWS continua sendo treinado em inglês; os tokens são uma
  aproximação acústica, não um modelo em português.
