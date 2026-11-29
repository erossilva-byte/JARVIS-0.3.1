# Relatório 145 — M8: controle do Windows pelo celular

**Data:** 2026-11-29 · **Branch:** `trabalho/m8` (commit local, sem push) · **Versão:** 2.1.0
até a publicação

## O que foi entregue

O celular passou a **pedir ações ao computador**, pela direção que faltava: até o bloco 143 o
pareamento só deixava o PC ler o status do celular. Agora o PC entrega, no próprio pareamento,
uma credencial de controle; o celular guarda essa credencial no aparelho e manda pedidos para
`POST /jarvis/controle` na porta 47601.

### Lista fechada (nada além disso é aceito)

| Ação | Argumentos | Confirmação no PC |
|---|---|---|
| `midia` | tocar, pausar, próxima, anterior | não |
| `volume` | aumentar, diminuir, mudo | não |
| `abrir_programa` | navegador, explorador, calculadora | não |
| `bloquear_tela` | — | não |
| `dormir` | — | **sim** |
| `desligar` | — | **sim** |

Ação ou argumento fora da tabela é recusado **antes da rede** no celular e recusado de novo no
PC. Não existe caminho livre, nome de programa digitado nem shell.

### Como uma ação perigosa funciona

1. O celular mostra o aviso e só então manda o pedido.
2. O PC responde `202` e mostra uma janela: “O celular pediu para desligar este PC”.
3. O celular consulta o estado e diz **“aguardando o computador”** — não diz que fez.
4. Sem resposta em 30 s, o pedido vence e nada acontece; recusado, a ação não executa.

## Proteções

- **Token separado** do token de leitura, gerado a cada pareamento e revogado junto com ele.
- **Prazo de 60 s** por pedido e **`id` de uso único** por 5 min: reenviar não repete a ação.
- **Ritmo**: no máximo 20 pedidos por minuto e 1 por segundo.
- **Só rede local**: endereço de origem fora da LAN recebe 403 antes de qualquer rota.
- **Registro local** no PC (`controle-auditoria.log`) com o que foi pedido, aceito, recusado ou
  expirado.
- **Pareamento agora persiste** no celular (`jarvis.pareamento.v1`): antes o registro vivia só na
  memória da tela e sumia ao fechá-la. `pareamento_store.dart` ficou Dart puro (interface
  `ArmazenamentoDePareamento`) e o `SharedPreferences` mora só em `pareamento_store_prefs.dart`,
  para o teste do protocolo continuar rodando com `dart run`, sem Flutter.

## Arquivos

**Celular (Flutter):**
- `lib/core/controle_pc.dart` — lista fechada, credencial, envelope, leitura das respostas.
- `lib/services/controle_pc_service.dart` — HTTP com prazo, envio e acompanhamento da confirmação.
- `lib/services/controle_pc_page.dart` — tela (ações, aviso das perigosas, resultado e limites).
- `lib/services/pareamento_store.dart` — pareamento gravado entre aberturas (Dart puro).
- `lib/services/pareamento_store_prefs.dart` — adaptador do `SharedPreferences`.
- `lib/core/pareamento.dart`, `pareamento_service.dart`, `pareamento_page.dart` — credencial de
  controle no pareamento e persistência.
- `lib/core/estado_modulos.dart`, `pages.dart`, `core/pedido_abrir.dart`, `services/abrir_tela.dart`,
  `android/JarvisAbrirTela.kt`, `android/JarvisMapaVoz.kt` (38 telas por voz).

**PC (Electron/Node):**
- `platforms/desktop/controle.js` — servidor, validação, confirmação, ritmo e auditoria.
- `platforms/desktop/pareamento.js` — entrega a credencial no pareamento.
- `platforms/desktop/main.js` — executor real por sistema, janela de confirmação e início do
  servidor.

**Testes:** `test/controle_pc_test.dart` (11), `test/controle_pc_service_test.dart` (7),
`test/controle_pc_page_test.dart` (6), `test/pareamento_controle_test.dart` (5),
`tests/test_controle_pc.js` e o contrato `tests/test_bloco_144.py`.

## Verificação feita

- `flutter analyze` limpo e **suíte Flutter inteira verde** (pelo contrato `tests/test_flutter_ui.py`).
- Testes novos do Flutter: **33 verdes** (núcleo, serviço, tela e pareamento).
- `node tests/test_controle_pc.js`: **ok** — lista fechada, token, prazo, repetição, ritmo,
  confirmação aceita/recusada e consulta de estado.
- Testes antigos do canal (`test_comando_remoto.js`, `test_pareamento_pc.js`): continuam verdes.
- `tests/test_dart_core.py`: **ok** — os 59 arquivos puros, inclusive `comando_remoto_test.dart`
  e `estado_modulos_test.dart` (26 módulos: 19 prontos, 5 parciais, 2 ausentes).
- Contratos `test_bloco_117/124/132/142/143/144`, `test_ci_flutter`, `test_sistema_android`,
  `test_saf_memoria` e `test_v1_38_1`: **todos ok**.

## Limites, escritos na tela

- Sem TLS: é rede local de confiança, como o pareamento.
- O PC precisa estar ligado, com o JARVIS aberto e na mesma rede; o servidor de controle não
  funciona com o app fechado.
- **Nada disso foi executado em PC real nem em celular real.** O executor por sistema
  (`powershell`, `osascript`, `xdg-open`, `systemctl`…) é o único ponto que só o uso prova; o
  servidor, as recusas e a confirmação estão presos por teste com executor injetado.
- No Windows, mídia e volume são enviados como teclas de mídia via PowerShell — se o programa em
  foco não responder a essas teclas, a ação não tem efeito e o PC dirá que executou o envio.
- A versão continua 2.1.0: o bump para 2.2.0 e a seção do CHANGELOG ficam para o passo de
  publicação, quando o dono mandar compilar.

## Para outra IA continuar

- Rode `node tests/test_controle_pc.js` antes de mexer no protocolo; ele compara a lista com o
  celular pelo contrato `tests/test_bloco_144.py`.
- A lista fechada tem **dois lugares**: `core/controle_pc.dart` e `platforms/desktop/controle.js`.
  Ação nova entra nos dois, no contrato, e ganha teste.
- Ação perigosa é a que está em `ACOES_PERIGOSAS`/`perigosa: true`; o fluxo 202 + consulta é o
  mesmo para qualquer uma que entrar depois.
- Próximo passo natural: TLS no canal (hoje é HTTP puro na LAN) e testar em PC real.
- O armazenamento do pareamento tem duas metades: a interface pura em `pareamento_store.dart` e o
  `SharedPreferences` em `pareamento_store_prefs.dart`. Não importe o adaptador de dentro do
  serviço, ou o teste puro (`dart run tool/comando_remoto_test.dart`) volta a quebrar.
