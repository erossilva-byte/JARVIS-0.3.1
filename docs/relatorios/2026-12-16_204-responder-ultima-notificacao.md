# Bloco 204 — Responder a última notificação pela pílula e pela voz (2026-12-16)

Fase 4 do roteiro: a sugestão extra **“responder última notificação (abre
RemoteInput)”** ganha um botão “Responder” no painel da pílula e uma frase de
voz que executa a resposta direta pela notificação, sem abrir o aplicativo.

O RemoteInput já existia no `JarvisNotificacaoListener` (responde pela chave ou
pela notificação respondível mais recente quando a chave vem vazia) e a tela do
aparelho já tinha o diálogo de resposta. Faltavam o executor da frase que o
léxico já reconhecia (`Intencao.responderNotificacao`: “responde a última”) e o
controle na pílula.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| pedido | núcleo | `interpretarRespostaNotificacao` reconhece “responde a última”, “responde a notificação…”, “responde a mensagem”, “responde ela”; lê o app citado (pacote), separa o texto depois de “dizendo que”/“falando que”/“que”/“:” e devolve pedido vazio quando falta o texto; pergunta e frases sem o verbo responder ficam de fora | `core/responder_notificacao.dart` |
| relatos | núcleo | `faltaTextoParaResponder`, `semNotificacaoParaResponder`, `falhaAoLerNotificacoes` e `relatoDaRespostaNaPilula` (nomeia o app quando há notificação respondível) | `core/responder_notificacao.dart` |
| voz | serviço | `TarefasDaVoz` executa o pedido antes de `interpretarMensagem`, respeita `PortaoTatico.daMensagem()`, envia `responderNotificacao` com chave vazia e pacote do app citado, e devolve a resposta do Android sem inventar sucesso | `services/tarefas_da_voz.dart` |
| pílula | núcleo | id `responderUltima` vira `TipoDeAcaoDaPilula.responderUltima` | `core/acoes_da_pilula.dart` |
| execução | serviço | `AcoesDaPilulaService._responderUltima` lê as notificações (injetor `lerNotificacoes`), procura `notificacaoParaResponder`, fala o relato honesto e informa `ok` só quando há notificação respondível | `services/acoes_da_pilula_service.dart` |
| Android | Android | botão “Responder” no painel expandido, depois dos atalhos e antes de “Trocar timbre”; abre o aparelho com `abrirTelaDoJarvis("aparelho")` e envia `responderUltima` | `android/JarvisIlha.kt` |
| testes | Dart puro | novo `tool/responder_notificacao_test.dart` | `tool/responder_notificacao_test.dart` |
| testes | Flutter | novo `test/responder_notificacao_test.dart`: 5 testes da voz e 3 do botão da pílula | `test/responder_notificacao_test.dart` |

## Verificações

- `dart run --enable-asserts tool/responder_notificacao_test.dart`: OK.
- `flutter test test/responder_notificacao_test.dart test/acoes_da_pilula_service_test.dart test/tarefas_execucao_test.dart`: OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: OK (resultado no fechamento deste bloco).
- `python3 tests/test_dart_core.py`: OK.
- Contratos 204, 203, 202, 201 e vizinhos: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico; o Kotlin (`JarvisIlha`) não compila neste
  ambiente. O botão “Responder” foi conferido por contrato e teste puro.
- O botão abre a página do aparelho, onde o diálogo de resposta já envia pelo
  RemoteInput; ele não digita nem envia resposta direto da sobreposição. A frase
  de voz (“responde a última dizendo que…”) é o caminho que envia sem abrir o
  app.
- Sem texto na frase, nada é enviado: a resposta pede o texto. A escolha da
  notificação é a do listener (a última respondível do pacote citado, ou de
  qualquer app).
- Nada foi commitado.
