# Fase 2 — bloco 2C: identificação entre pessoas

Data: 2026-12-23
Base: `main` com Fases 0/1, Fase 2 (2A + 2F) e 2B aplicadas, **sem commit**.

## O que foi implementado

- **`flutter_app/lib/core/pessoas.dart`**:
  - `Pessoa.vetorDeVoz` (opcional) é só uma **referência local** ao perfil de
    voz (ex.: `voz_p_123`). Não entra em `paraJson()` e `deJson()` sempre o
    descarta: exportação e backup nunca levam esse campo; ao restaurar, ele
    volta nulo.
  - `IdentificacaoEntrePessoas` e a função pura
    `identificarEntrePessoas(similaridades, limiar, margem)`: identifica quando
    a melhor similaridade atinge o limiar **e** fica pelo menos a margem acima
    da segunda. Empate, margem curta, valor inválido, mapa vazio ou limiar não
    atingido devolvem `"desconhecida"`. O limiar passa pela faixa segura de
    `RegraLocutor` (0,35–0,90).
- **`flutter_app/lib/services/pessoas_store.dart`**: vínculo local
  `pessoaId -> perfilId` em chave separada `jarvis.pessoas.voz.v1` no
  armazenamento seguro. `listar()` recoloca o `vetorDeVoz` a partir desse mapa;
  `salvar()` não persiste o campo; `apagar()` remove o vínculo. A chave **não**
  está nos prefixos de backup e não é lida pelo `backup_service`.
- **`flutter_app/lib/services/identificar_pessoas_store.dart`** (novo):
  interruptor "identificar pessoas" em `jarvis.pessoas.identificarVoz`
  (padrão **ligado**). O Android lê `flutter.jarvis.pessoas.identificarVoz`.
  Fora dos prefixos de backup.
- **`flutter_app/lib/services/pessoas_voz_service.dart`** (novo): canal
  `com.jarvis.nova/locutor` com `cadastrarPessoa`, `removerVozPessoa` e leitura
  de `pessoasComVoz` pelo `estado`. Só ids e qualidade da gravação passam por
  aqui; o vetor fica cifrado no lado Kotlin. Canal ausente devolve estado
  honesto (`disponivel: false`).
- **`flutter_app/lib/services/pessoas_voz_page.dart`** (novo): tela "Voz de
  <nome>" com consentimento explícito, 3 frases (mesma captura do 2B) e
  "Remover voz". O botão de cadastro fica bloqueado sem consentimento.
- **`flutter_app/lib/services/pessoas_page.dart`**: na ficha salva, cartão
  "Voz desta pessoa (opcional)" com "Cadastrar voz desta pessoa" e "Remover
  voz". A ficha nova (ainda sem id) não mostra o cartão.
- **`flutter_app/android/JarvisLocutor.kt`**:
  - Perfis por pessoa cifrados com a mesma chave AES-256-GCM do Keystore, em
    chaves `perfil_<pessoaId>` no arquivo nativo `jarvis_locutor` (fora do
    backup Flutter). `cadastrarPerfilPessoa`, `removerPerfilPessoa`,
    `perfisDeVoz`, `pessoasComVoz`, `temPerfilPessoa`.
  - `compararComPerfis(vetor, perfis)`: sem vetor ou sem perfis responde
    `informado = false` / `"nao_informado"`; com perfis, devolve as
    similaridades por pessoa.
  - `identificarPessoa(similaridades, limiar, margem)`: mesma regra do Dart.
  - `identificarPessoaNoDisparo(pcm, taxa)`: só roda com o locutor ligado,
    "identificar pessoas" ligado e ao menos um perfil; extrai o vetor do
    trecho de pré-roll.
  - Interruptor nativo `identificarPessoasLigado(context)`.
- **`flutter_app/android/KwsForegroundService.kt`**: no `onDetected`, a
  identificação entre pessoas roda fora da thread principal, apenas para
  disparo **compatível** com o perfil do dono. Guarda `ultimoLocutorPessoa` e
  `ultimoLocutorMargem` (vazios quando o interruptor está desligado, não há
  perfil ou a margem foi curta). O fluxo de rejeição do 2B não mudou.
- **`flutter_app/android/MainActivity.kt`**: canal do locutor ganhou
  `cadastrarPessoa` e `removerVozPessoa`; `statusMap()` passou a expor
  `locutorPessoa` e `locutorMargem`. A instância de `JarvisLocutor` do canal é
  única por engine: as frases pendentes de `capturar` sobrevivem até
  `cadastrar`/`cadastrarPessoa` (corrige também o cadastro do 2B, que criava
  uma instância nova a cada chamada).
- **`flutter_app/lib/services/kws_bridge.dart`**: `KwsStatus.locutorPessoa` e
  `locutorMargem` com padrões seguros para mapas antigos.
- **`flutter_app/lib/core/registro_ativacao.dart`**:
  `DisparoDaAtivacao.locutor` (nome, vazio quando não há) e `margem`
  (opcional), com `quemFalouTexto`. `deMapa` aceita registros antigos sem os
  campos (ficam vazios) e ignora margem inválida.
- **`flutter_app/lib/services/kws_controller.dart`**: no acordar, registra o
  disparo com `locutor`/`margem` apenas se `IdentificarPessoasStore.ativoAgora`
  estiver ligado e o Android tiver informado alguém; lê o diagnóstico sem
  bloquear o acordar. Desligado, grava sem nome e sem consultar.
- **`flutter_app/lib/services/disparos_ativacao_card.dart`**: mostra
  `quem falou: <nome> (margem x,xx)` só com o interruptor ligado e com nome no
  registro; `SwitchListTile` "Identificar pessoas: ligado/desligado" grava a
  preferência. Desligado, nenhum nome aparece, mesmo em disparos antigos.

## Testes

- **`flutter_app/tool/pessoas_voz_test.dart`** (novo, Dart puro): identificação
  com margem (perfil único, dois perfis, empate → desconhecida, margem curta,
  abaixo do limiar, mapa vazio, perfil ausente, valor inválido, limiar fora da
  faixa preso a 0,35); `vetorDeVoz` fora do JSON exportado e do saneado;
  `deJson` antigo sem o campo e importado com o campo ignorado; registro de
  disparo antigo sem locutor/margem, novo com os dois e margem inválida.
  Adicionado a `tests/test_dart_core.py`.
- **`flutter_app/test/disparos_ativacao_card_test.dart`**: novos casos de
  "quem falou" ligado, desligado escondendo o nome e alternar o interruptor
  gravando a preferência. Usa duplo de `IdentificarPessoasStore`.
- **`tests/test_fase_2.py`**: seção 2C confere o campo `vetorDeVoz` fora de
  `paraJson`, `deJson` sem voz, chave local à parte, chaves fora dos prefixos
  de backup e do `backup_service`, `identificarEntrePessoas`, métodos Kotlin,
  serviço só após disparo compatível/informado, `statusMap`, registro
  tolerante, controlador respeitando o interruptor, cartão desligado sem nome,
  botões de voz em Pessoas e o teste Dart puro.

## O que foi verificado

- `python3 tests/test_fase_2.py` (2A + 2B + 2C + 2F) e `tests/test_pessoas_privacidade.py`.
- `tests/test_dart_core.py` rodou `tool/pessoas_voz_test.dart` com Dart 3.14.5
  temporário (`dart --packages=/tmp/dartpkg/package_config.json --enable-asserts`).
- `dart format --output=none` e `dart analyze` nos arquivos Dart novos/alterados
  quando o pacote isolado permitiu (sem Flutter para widgets).

## O que NÃO foi verificado (honesto)

- Sem Flutter/Android SDK: compilação Kotlin/Java, `flutter analyze`,
  `flutter test` (inclui os novos casos de `disparos_ativacao_card_test.dart` e
  a tela de voz da pessoa) e build do APK não rodaram.
- Sem modelo em aparelho: precisão da identificação entre pessoas em voz
  brasileira e o critério de aceite ("pessoa certa na maioria, desconhecida
  com margem baixa") só podem ser medidos em aparelho. A margem de 0,08 é a
  mesma do 2B e pode precisar de ajuste com dados reais.
- O `JarvisLocutor` guarda perfis por pessoa no mesmo arquivo nativo do perfil
  do dono; perfis de pessoas não são apagados por "Esquecer minha voz" (só
  pelo botão "Remover voz" da ficha). Isso é intencional: esquecer a voz do
  dono não deve apagar as vozes das pessoas sem pedido.
