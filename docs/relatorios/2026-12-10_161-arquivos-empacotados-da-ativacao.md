# Bloco 161 — Fase 6: arquivos empacotados da ativação

Data: 2026-12-10. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que faltava na Fase 6

O roteiro pede os conjuntos como **arquivos empacotados**, não como tabelas
dentro do código. Até o bloco 160 as linhas viviam em constantes Dart e o
Android caía para o conjunto fixo quando a preferência estava vazia. Com isto,
editar o conjunto exigia mexer no código, e a tela avisava "caiu para o JARVIS"
mesmo com as linhas do ULTRON já no APK.

Resta na fase o teste de 50 falas em aparelho real.

## O que este bloco entrega

- **Dois arquivos no APK**:
  - `assets/hotwords/keywords_jarvis.txt` — 11 linhas, as de fábrica;
  - `assets/hotwords/keywords_ultron.txt` — 3 linhas (`▁ UL T RO N`,
    `▁ U T RO N`, `▁ AL T RO N`).
  - Cabeçalho com `#`, uma frase tokenizada por linha. Registrados no
    `pubspec.yaml` em `assets/hotwords/`.
- **Formato no núcleo** (`core/conjunto_empacotado.dart`): caminhos, leitura do
  texto (ignora comentário e vazio, junta espaços repetidos, descarta repetidas,
  para em 16 linhas), `valido` e `excedeLimite`.
- **Leitor** (`services/conjuntos_empacotados.dart`): lê pelo `rootBundle`, com
  cache. Asset faltando devolve lista vazia, sem exceção.
- **Serviço de modo**: `gravar` usa as linhas do arquivo; sem arquivo, cai para
  o conjunto fixo do núcleo. `conjuntoUltronGravado` conta o arquivo do APK como
  conjunto presente — o aviso de queda some quando o asset existe de verdade.
- **Android**: `linhasDoModo` lê `flutter_assets/assets/hotwords/...` quando a
  preferência está vazia; `linhasJarvisArmadas` faz o mesmo para o JARVIS. Se o
  asset faltar, o motor segue com o `keywords.txt` do modelo, como antes.
- **Limite de 16 linhas** respeitado nos dois lados, igual ao do motor.

## Testes

- `tool/conjunto_empacotado_test.dart` — 20 verificações de caminho, comentário,
  repetida, limite, validade e descrição. Registrado em
  `tests/test_dart_core.py`.
- `test/conjuntos_empacotados_test.dart` — 6 testes de leitura, cache, arquivo
  ausente e arquivo só com comentário.
- `test/hotword_modo_service_test.dart` — 4 testes novos: gravação com arquivo,
  queda para o núcleo, ULTRON presente pelo APK e ausente sem nada.
- `tests/test_bloco_161.py` — este contrato; confere também que **cada token**
  dos dois arquivos existe no `tokens.txt` do modelo.

## Limites, ditos sem enfeite

- **Nada rodou em aparelho físico.** A leitura do `rootBundle` foi testada com
  leitor injetado; o `assets.open` do Android não foi executado. Se o caminho
  `flutter_assets` mudar numa versão do Flutter, o Android volta ao conjunto fixo
  do motor e o contrato não percebe.
- **Os arquivos não substituem o `keywords.txt` do modelo.** Eles alimentam o
  motor pelo conjunto em memória; o arquivo do sherpa-onnx continua no pacote
  de runtime baixado.
- **Editar o arquivo ainda pede nova gravação.** A tela grava as linhas no
  modo; trocar o asset sem trocar de modo não regrava sozinho.
- **Nada mudou no teste de 50 falas.** A fase continua sem medição real de
  acerto por voz.
