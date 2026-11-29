# Relatório 146 — M9: TLS no pareamento e descoberta na rede local

**Data:** 2026-11-29 · **Branch:** `trabalho/m9` (commit local, sem push) · **Versão:** 2.1.0 até a publicação

## O que foi entregue

O canal celular ↔ PC deixou de ser HTTP puro. Agora **os dois lados têm certificado próprio** e cada
um confere a impressão (SHA-256) do certificado do outro antes de mandar qualquer segredo:

- **Pareamento**: o celular serve HTTPS; o PC conecta, lê a impressão do certificado no handshake
  TLS, prende essa impressão no pareamento e passa a recusar qualquer outro certificado naquele
  endereço. O PC também entrega a impressão do **seu** certificado junto da credencial de controle.
- **Controle do PC**: o servidor de controle na porta 47601 agora é HTTPS; o celular prende a
  impressão que recebeu no pareamento e recusa o handshake quando é outra. Sem impressão (pareamento
  anterior a este bloco) o controle **não abre** — a tela pede pareamento novo em vez de mandar
  “desligar” para quem não se sabe quem é.
- **Descoberta automática**: enquanto o pareamento está aberto, o celular manda um anúncio UDP em
  broadcast (porta 47602, a cada 2 s) com nome, porta, versão e impressão. O PC escuta, mostra os
  celulares encontrados e preenche o IP com um toque. O anúncio não autentica nada: quem manda no
  canal é o certificado.
- **Módulo fechado**: “Pareamento Windows” passou de **parcial** para **pronto** no catálogo, com o
  texto do que existe e do que não existe.

### Código curto do canal

As duas telas mostram o mesmo código de 6 caracteres derivado da impressão do certificado do celular
(ex.: `3ED-0CD`). É a conferência visual do pareamento: se o código do PC for diferente do que está
no celular, não é o mesmo aparelho.

## Proteções e o que elas valem

- **HTTP puro não existe mais** no pareamento nem no controle: os dois servidores só sobem com
  certificado, e os dois clientes só falam HTTPS.
- **Impressão presa** nos dois sentidos; conexão TLS não é reaproveitada entre pedidos (senão a
  impressão de uma sessão poderia “valer” para outra).
- **Nada de autoridade certificadora**: o certificado é autoassinado. A confiança vem do pareamento
  (código de 6 dígitos + presença física) e da comparação do código curto.
- **Primeiro pareamento é confiança no primeiro contato**: quem estiver ativo na mesma rede no
  exato momento do primeiro pareamento poderia se passar pelo celular. Depois disso, a impressão
  presa fecha a porta. Isso está escrito na tela e no relatório — não é TLS “de banco”.
- **Descoberta é conveniência, não segurança**: um anúncio forjado só aparece na lista e falha ao
  conectar. Se a rede bloquear broadcast, digitar o IP continua funcionando.

## Arquivos

**Celular (Flutter):**

- `lib/core/certificado.dart` — geração do certificado (RSA-2048, curva não funcionou: o BoringSSL
  do Dart recusa o certificado EC do `basic_utils`), impressão, código curto e comparação.
- `lib/core/anuncio.dart` — formato do anúncio e validação (Dart puro).
- `lib/services/certificado_store.dart` — certificado gravado na pasta do app (gerado uma vez).
- `lib/services/descoberta_service.dart` — anúncio UDP em broadcast enquanto a oferta está aberta.
- `lib/services/pareamento_service.dart` — servidor **HTTPS** (`bindSecure`), impressão no `/info` e
  no pareamento.
- `lib/core/controle_pc.dart` — credencial de controle agora exige a impressão do certificado.
- `lib/services/controle_pc_service.dart` — cliente HTTPS com impressão presa e mensagem própria
  quando o certificado muda.
- `lib/services/pareamento_page.dart` — código curto na tela, anúncio na rede, textos do canal.
- `lib/core/estado_modulos.dart` + `tool/estado_modulos_test.dart` — módulo pronto (20 prontos,
  4 parciais, 2 ausentes).
- `pubspec.yaml` — dependência `basic_utils` (Dart puro, usada só para gerar o certificado).

**PC (Electron/Node, sem dependência nova):**

- `platforms/desktop/certificado.js` — monta o X.509 v3 autoassinado à mão (DER) e assina com
  RSA-2048; persiste em `canal-pc.json`; impressão e código curto.
- `platforms/desktop/pareamento.js` — cliente HTTPS, impressão presa, credencial de controle com o
  certificado do PC, erros `certificado-mudou` e `canal`.
- `platforms/desktop/controle.js` — servidor HTTPS quando recebe o certificado.
- `platforms/desktop/descoberta.js` — radar UDP, validação, validade de 20 s.
- `platforms/desktop/main.js` — certificado do PC no `userData`, TLS no servidor de controle,
  `pareamento_descoberta` na ponte e radar ligado na abertura.
- `pareamento.js`, `app.js`, `index.html` — lista de celulares achados na tela “Status do celular”
  e resumo do canal no texto de pareado.

**Testes:** `tests/test_certificado_pc.js`, `tests/test_descoberta_pc.js`, contrato
`tests/test_bloco_145.py`; `tests/test_pareamento_pc.js` e `tests/test_comando_remoto.js` passaram a
usar celular falso HTTPS; Flutter: `test/certificado_test.dart`, `test/anuncio_test.dart`,
`test/controle_pc_tls_test.dart` (canal real com impressão certa e errada), e os testes antigos de
pareamento/controle ajustados ao HTTPS.

## Verificação feita

- `flutter analyze` limpo.
- Suíte Flutter inteira: **576 testes verdes** (9 novos: certificado, anúncio e canal HTTPS).
- `node tests/test_certificado_pc.js`: **ok** — DER lido pelo próprio Node, SAN, impressão, TLS
  real, recusa sem confiança e persistência.
- `node tests/test_descoberta_pc.js`: **ok** — validação, radar em porta livre, descarte de anúncio
  torto e validade.
- `node tests/test_pareamento_pc.js`, `test_comando_remoto.js`, `test_controle_pc.js`: **ok**.
- `tests/test_bloco_145.py`: **ok**.
- `tests/test_dart_core.py`: **ok** (inclui `pareamento_rede_test.dart` e
  `comando_remoto_test.dart`, agora em HTTPS, e o estado dos módulos: 20 prontos, 4 parciais,
  2 ausentes).
- `tests/test_flutter_ui.py` (analyze + suíte pelo contrato), `test_ci_flutter`,
  `test_sistema_android`, `test_saf_memoria`, `test_bloco_117/124/132/142/143/144` e
  `test_v1_38_1`: **todos ok**. O contrato 144 deixou de exigir a frase “Sem TLS” (o limite foi
  resolvido neste bloco) e passou a exigir que a tela fale do certificado.
- Teste de interoperação feito nesta sessão: servidor TLS do Dart aceito pelo Node com a mesma
  impressão, e cliente TLS do Dart aceitando/recusando o certificado do Node pela impressão.

## Limites, escritos na tela

- Sem autoridade certificadora: certificado autoassinado e confiança no primeiro pareamento.
- Descoberta por **broadcast UDP**, não mDNS. Redes que bloqueiam broadcast (Wi-Fi de hotel,
  algumas redes corporativas) não mostram a lista; digitar o IP continua valendo.
- O celular **não** descobre o PC: quem digita o endereço é o PC, então a descoberta foi feita do
  lado dele.
- Nada foi executado em celular nem em PC reais. O handshake, as recusas e a descoberta estão presos
  por teste em loopback, não em rede física.
- A versão continua 2.1.0: bump para 2.2.0 e CHANGELOG ficam para o passo de publicação.

## Para outra IA continuar

- O certificado do celular é gerado com **RSA-2048**: certificado EC do `basic_utils` quebra o
  `SecurityContext` do Dart (`CANNOT_PARSE_LEAF_CERT`), e a extensão `keyUsage` da mesma biblioteca
  também é recusada. Não “simplifique” de volta sem testar o handshake Dart → Dart.
- O PC monta o DER à mão em `certificado.js`; qualquer extensão nova precisa passar por
  `node tests/test_certificado_pc.js` (que lê o certificado com `crypto.X509Certificate`).
- A impressão **tem** que ser lida do socket da resposta (ou do `secureConnect`), com `agent: false`:
  conexão TLS reaproveitada não dispara `secureConnect` de novo.
- A lista fechada de ações continua em dois lugares (`controle_pc.dart` e `controle.js`), presa pelo
  contrato 144. O contrato 145 prende TLS, impressões e a descoberta espelhada.
- Próximo passo natural: rodada de campo com o APK compilado (M10) e, depois, descoberta também do
  lado do celular se o dono quiser não digitar nada.
