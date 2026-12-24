# Fase 6 — Imagens na conversa (infraestrutura)

Data: 2026-12-24
Versão: 3.14.0 (314000) — fechamento da Fase 6

## O que foi feito

- **Regras puras — `core/anexo.dart`**:
  - Limites: anexo até 6 MB (`anexoTamanhoMaximo`), miniatura com lado máximo
    de 512 px (`anexoLadoMiniatura`), até 3 anexos por mensagem
    (`anexosPorMensagem`).
  - Mimes aceitos: JPEG, PNG e WebP (`mimesDeAnexo`,
    `mimeDeAnexoPermitido`, `mimePorNomeDeArquivo`).
  - `validarAnexoBytes` devolve recusa explicada (vazia, formato, tamanho em
    MB) ou `null` quando pode seguir.
  - `calcularMiniatura` mantém a proporção e cai em quadrado seguro quando a
    dimensão é inválida.
  - `nomeArquivoSeguro` (sem caminho nem caractere especial), `idLocalDeAnexo`
    (FNV-1a dos bytes + horário, sem criptografia), `textoAlternativoDeImagem`
    (sem inventar conteúdo; corta em 120 caracteres), `avisoSemConsentimento`,
    `explicacaoSemAnalise` e `imagemEmBase64`.

- **Blocos de conversa — `core/mensagem_blocos.dart`**:
  - `TipoBloco { texto, imagem, cartao }`, `OrigemImagem { anexo, galeria,
    camera, palco, gerada }`.
  - `BlocoConversa` selado em `BlocoTexto`, `BlocoImagem` e `BlocoCartao`.
    O bloco de imagem guarda só metadados e o caminho da miniatura; os bytes do
    original e os bytes de envio não entram no JSON. O cartão exige link
    seguro (`linkSeguro`).
  - `blocosParaJson`/`blocosDeJson`, `mensagemDeBlocosLegado` e
    `migrarBlocosDaMensagem`: JSON antigo (só `texto`) vira
    `[BlocoTexto(texto)]` sem alterar o mapa recebido.
  - `textoDeBlocos`, `descricaoDaImagemParaModelo`, `resumoDoCartao`,
    `conteudoParaProvedor` e `mensagensParaProvedor`: imagem só vai como
    `image_url` (data URI base64) no último turno do usuário, com permissão e
    bytes; imagens antigas e mensagens sem permissão viram texto. O provedor
    de conversa continua sendo só texto.

- **Conversa com blocos — `core/conversa.dart`**:
  - `MensagemConversa` ganhou `blocos` (opcional), `temImagem`, `temCartao`,
    `todosOsBlocos` e `textoParaHistorico`.
  - `paraJson` grava `blocos` só quando existem (mensagem simples segue
    compacta); `deJson` lê `blocos` ou cai na migração do formato antigo.
    Mensagem sem texto só é aceita quando há bloco válido.
  - `Conversa.adicionar` usa `textoParaHistorico` no título (primeiro
    `BlocoTexto`, depois legenda/cartão); `idsDeImagem` lista as miniaturas
    usadas para a limpeza de órfãs.

- **Palco no chat — `core/palco_chat.dart` e `core/palco.dart`**:
  - `ItemPalco` ganhou `miniaturaLocal` (vazio cai na miniatura da rede).
  - `cartoesDoPalco` converte itens em até 3 `BlocoCartao`, ignora item sem
    título, link inseguro ou miniatura que não seja `https`, e aceita miniaturas
    locais por campo ou mapa (`chaveMiniaturaDoPalco`).
  - `fraseDosCartoes` (singular/plural por tipo), `pedidoEntraNoChat`,
    `chaveCacheDoPalco` (tipo + consulta normalizada), `validadeCacheDoPalco`
    (24 h), `cacheDoPalcoValido`, `itemPalcoParaJson`/`itemPalcoDeJson`.

- **Serviços**:
  - `services/anexo_store.dart`: miniaturas em
    `getApplicationSupportDirectory()/conversa_anexos`, com `salvarMiniatura`,
    `lerMiniatura`, `lerArquivo`, `existe`, `apagar`, `idsNoDisco`,
    `limparOrfas`, `tamanhoTotalBytes` e `apagarTudo`. Fora do backup.
  - `services/anexo_service.dart`: `prepararAnexo` valida, decodifica com
    `package:image`, gera a miniatura (JPEG 78%, até 512 px) e os bytes de envio
    para a visão (JPEG 80%, até 1024 px, só em memória); grava a miniatura e
    devolve bloco + bytes. `removerMiniatura`, `limparOrfasDasConversas`
    (preserva as do palco, prefixo `palco-`) e `apagarMiniaturasDaConversa`.
  - `services/bloco_conversa.dart`: `BlocoImagemView` (miniatura local primeiro,
    depois rede; estados de carregamento e "Imagem indisponível"; `Semantics`
    com texto alternativo; rodapé de fonte e licença), `BlocoCartaoView`,
    `BlocosDaMensagem` e `mostrarImagemAmpliada` (diálogo, sem página nova).
  - `services/compositor_anexo.dart`: `CompositorAnexo` acima do campo de
    texto, com botões `anexo-galeria` e `anexo-camera`, prévia com miniatura e
    `anexo-remover`, limite de 3, aviso sem consentimento
    (`anexo-aviso-sem-consentimento`) e atalho para autorizar
    (`anexo-autorizar-visao`). Bytes de envio ficam em memória via `onBytes`.
  - `services/palco_service.dart`: cache por tipo+consulta em
    `jarvis.palco.cache.v1` com validade de 24 h; `buscar(..., forcar: false)`
    devolve o cache marcado (`ultimoDoCache`), cai no cache vencido quando a
    rede falha (`ultimoVencido`) e baixa as capas (https, até 1,5 MB, imagem
    válida) para o `AnexoStore` com chave `palco-…`.
  - `services/conversa_store.dart`: após `apagar`, limpa miniaturas órfãs
    (falha de disco/plugin não impede apagar a conversa).

- **Chat — `services/voice_conversation_page.dart`**:
  - Estado `_anexos`, `_bytesDeAnexo` (memória) e `_consentimentoVisao`
    (lido de `ConsentimentoVisao.ler()`).
  - `_enviar` aceita anexo sem texto e encaminha para `_enviarComAnexos` antes
    do provedor de conversa: grava a mensagem do usuário com blocos (legenda no
    texto e na imagem), persiste antes de qualquer envio, e:
    - sem consentimento: responde `avisoSemConsentimento`, sem chamar a visão;
    - com consentimento: analisa a primeira imagem via
      `VisaoService.analisar`, com pergunta igual à legenda ou descrição pedida;
      falha vira `explicacaoSemAnalise(...)`. A mensagem antiga não é reenviada.
  - `_bolha` desenha `BlocosDaMensagem` (imagens e cartões) e esconde o texto
    quando vazio.
  - Pedido do palco (`pedidoPalco`): registra a pergunta do usuário no chat,
    abre a `PalcoPage` como antes e, em paralelo, busca no `PalcoService` e
    insere uma resposta com a frase curta e até 3 cartões
    (`_inserirCartoesDoPalco`). Tocar no cartão abre o link
    (`_abrirCartao`).
  - Sem página nova: a imagem ampliada é um diálogo.

- **Testes Dart puros** (registrados em `tests/test_dart_core.py`):
  - `tool/anexo_test.dart`, `tool/mensagem_blocos_test.dart`,
    `tool/palco_chat_test.dart`.

- **Contrato**: `tests/test_fase_6.py` em `npm run test:all`, depois de
  `tests/test_fase_5.py`.

## O que ficou de fora (proposital)

- Reenvio de imagem antiga ao modelo: por regra, só o turno atual com imagem
  autorizada leva `image_url`; o histórico carrega só a descrição.
- Geração de imagem: o tipo `OrigemImagem.gerada` existe para quando a geração
  entrar, mas nada gera imagem nesta fase.
- Miniaturas no backup: ficam só no aparelho e são apagadas quando a conversa
  é apagada.

## Verificação

- Dart puro (SDK 3.14.5): `anexo_test.dart`, `mensagem_blocos_test.dart`,
  `palco_chat_test.dart`, `conversa_test.dart`, `pessoas_conversa_test.dart` e
  `palco_test.dart` passaram; a suíte `test_dart_core.py` roda os três novos.
- Python: `tests/test_fase_6.py`, `tests/test_fase_5.py`, `tests/test_fase_4.py`,
  `tests/test_bloco_117.py` e `ci/conferir_versao.py`.
- Não verificado: `flutter analyze`, `flutter test`, widget tests e build
  Android (sem Flutter/Android SDK neste ambiente).

## Riscos e limites

- Widget tests novos (compositor, bolha e fluxo de anexo) não foram criados
  nem rodados aqui; os existentes de palco no chat continuam com o mesmo
  caminho de abertura da `PalcoPage`.
- A análise de imagem usa o primeiro anexo quando há mais de uma imagem; as
  demais ficam no histórico com texto alternativo e legenda.
- Miniaturas de anexo não sobrevivem a limpeza de dados do app; a conversa
  mostra "Imagem indisponível" com o texto alternativo.
