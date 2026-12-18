# Bloco 191 — As telas restantes falam a persona (2026-12-15)

Fase 5.3 do roteiro: “toda string visível vem de `Persona.textos` … trocar de
modo troca **tudo**”.

Os blocos 186 a 190 cobriram a notificação do serviço, a conversa, a tela
inicial, o menu lateral, módulos, bloqueio, visita, acessibilidade e tarefas.
Sobravam ~90 frases visíveis com “JARVIS” ou “J.A.R.V.I.S.” fixo espalhadas por
telas de ajustes, cartões e mensagens do núcleo (PIN, pareamento, voz externa,
tutorial, permissões, programação, mapa da voz, gestos, etc.).

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| texto vivo | núcleo | `comPersona(texto)` troca “JARVIS” e “J.A.R.V.I.S.” pela persona em vigor; texto vazio passa direto | `core/texto_vivo.dart` |
| nomes protegidos | núcleo | “JARVIS Nova”, “J.A.R.V.I.S. Nova”, “JARVIS-Nova”, “JARVIS no celular” e “JARVIS do PC” nunca mudam | `comPersona` |
| telas e mensagens | Flutter | 42 arquivos passaram a envolver o texto visível em `comPersona(...)`; ~90 ocorrências | `lib/services/`, `lib/core/`, `home_screen.dart`, `nucleo_page.dart` |
| listas e frases fixas | núcleo | `limites`, `limitesSegundoPlano`, `limitesGestos`, `permissoesDoApp`, `limitesDeAcao`, `perfisTimbre`, `fraseExemploTimbre`, `boasVindasVisita`, `explicacaoContatos` e `negadoContatos` viraram getters para ler a persona na hora | `discreicao.dart`, `fundo.dart`, `gestos.dart`, `tutorial.dart`, `timbre_voz.dart`, `modo_visita.dart`, `permissao_contatos.dart` |
| fora do alcance | vários | prompts de sistema, User-Agent, nomes dos conjuntos de ativação e metadados de backup/certificado continuam fixos de propósito | `personalidade.dart`, `pergunta_livre.dart`, `palco_service.dart`, `hotword_por_modo.dart`, `backup*.dart` |
| testes | Dart puro | 16 verificações: JARVIS igual, ULTRON trocando, nomes protegidos, mistura e volta | `tool/texto_vivo_test.dart` |

## Verificações

- `dart run --enable-asserts tool/texto_vivo_test.dart`: 16 verificações, 0 falhas.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: 796 testes OK.
- Contratos 191, 190, 189, 188, 186, 146, timbre, personalidade Flutter,
  preflitos Android e interface, `test_ci_flutter` OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- O texto é trocado na hora de montar a tela; um aviso ou snackbar já aberto
  antes da troca de persona não se reescreve.
- O prompt do modo de visita e os prompts de sistema continuam citando o
  JARVIS; não são texto visível ao usuário.
- Alguns construtores `const` de widgets e listas deixaram de ser `const`
  para aceitar o texto vivo; isso não muda o desenho.
- Os sons e demais itens da Fase 5.4 estão no bloco 190; nada aqui mexe neles.
- Nada foi commitado.
