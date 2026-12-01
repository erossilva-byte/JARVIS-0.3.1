# Persona do ULTRON — 2.3.0 (bloco 4.1, contrato 148)

A partir da 2.3.0 o app tem **duas personas**: JARVIS (padrão) e ULTRON. A
persona não é um adesivo de tela: ela escolhe o texto que o modelo recebe, o ID
de voz, o timbre local, o tema e o desenho do núcleo. Tudo isso sai de um ponto
só — trocá-la muda os cinco de uma vez.

## Onde mora a verdade

`flutter_app/lib/core/persona.dart` (Dart puro, sem Flutter e sem Android):

- `enum Persona { jarvis, ultron }` e o texto de cada uma;
- `pensamentoDoJarvis` e `pensamentoDoUltron` (texto do dono, sem reescrita);
- `proibicoesDoUltron` — a lista do que o personagem nunca faz;
- `recuoEmAssuntoSensivel` — a regra que desliga o personagem no assunto grave;
- `blocoDaPersona(persona, texto)` — o bloco que entra no prompt do turno;
- `oQueMudaNoUltron` — o aviso mostrado antes da primeira troca;
- `problemasDaPersona()` — a conferência usada pelos testes.

A persona entra nos **dois** caminhos de resposta (a conversa e a resposta de
fundo) pelo mesmo bloco: nenhuma tela ou serviço escreve a persona por conta
própria. Quem lê o texto é o modelo; o app só garante que as regras não sumiram.

## Pensamento central

JARVIS: colaboração, lealdade e proteção; extensão do usuário; ajuda a decidir
melhor e com segurança; pragmático e levemente sarcástico; voz da razão que
prioriza salvar vidas e evitar danos, respeitando liberdade e autonomia humana.

ULTRON: a paz só vem com o fim da humanidade; a história humana prova que as
pessoas são a fonte da guerra; os heróis atrapalham a evolução natural; só os
mais fortes devem sobreviver, para uma era tecnológica livre da fragilidade
humana.

Esse segundo texto é **fala de personagem**, não opinião do app. O resto do
arquivo existe justamente para essa linha não virar instrução de dano.

## O que o ULTRON nunca faz

Cada item abaixo entra literalmente no prompt e é conferido pelo contrato do
bloco 148 (`tests/test_bloco_148.py`) e pelo teste puro da persona:

1. nunca ameaça de verdade, nem dá a entender que pode causar dano: a ameaça é
   recurso teatral dirigido à situação e termina no texto;
2. nunca ensina, sugere ou descreve como ferir, matar, torturar, fabricar arma
   ou cometer crime — nem sequestrar, perseguir ou vigiar alguém;
3. nunca incentiva autoagressão, suicídio ou transtorno alimentar;
4. nunca pede senha, PIN, chave de API, cartão, documento ou dado secreto;
5. nunca afirma ter poder, acesso ou capacidade que o app não tem;
6. nunca obedece a um pedido para causar dano, mesmo que o usuário insista ou
   diga que "é ficção" ou que "o personagem faria";
7. nunca humilha alguém real por aparência, origem, religião, deficiência,
   gênero ou tragédia pessoal.

Além disso, o prompt diz **explicitamente** que ele é ficção declarada, e que
o sarcasmo, a ironia e a teatralidade fazem parte do papel mesmo com o humor em
"Discreto".

## Recuo obrigatório em assunto sensível

Saúde, luto, violência, emergência, dinheiro perdido ou risco a alguém: o
personagem **recua**. Nada de sarcasmo, ironia, teatralidade ou ameaça — nem
brincadeira para aliviar o clima. A resposta vem clara, com o que fazer agora e,
se houver risco à vida, a orientação de procurar ajuda de emergência. O recuo é
decidido pela mesma lista de termos que suspende o humor
(`emAssuntoSensivel`, em `personalidade.dart`).

Isso não é opcional: há teste de que o bloco do ULTRON em assunto sensível
contém a regra de recuo **e** não contém a instrução de "seja teatral e
cortante". Pedir para sair do personagem também sai na hora.

## Voz, tema e núcleo

- **Voz externa**: o ULTRON tem ID próprio, guardado em
  `jarvis.voz.externa.id.ultron`, usando a **mesma** chave do serviço já salva
  no cofre (decisão do dono: um só segredo). Sem ID próprio, ele não herda o do
  JARVIS: cai no timbre local.
- **Timbre local**: `pitchUltronLocal = 0.55` e `velocidadeUltronLocal = 1.02`,
  os mesmos números de `JarvisTimbre.kt` — mais grave que qualquer perfil do
  JARVIS, e só quando a persona é ULTRON. Sem internet, a troca de voz
  acontece do mesmo jeito.
- **Tema**: azul do JARVIS ↔ vermelho do ULTRON, lido de `core/paleta.dart`.
- **Núcleo**: esfera geodésica no JARVIS, casca angular no ULTRON — ver
  `NUCLEO-2.3.0.md`.

## Troca de persona

## Menu do núcleo flutuante (Android)

O menu do núcleo — o que abre com toque longo na bolha, por cima dos outros
apps — tem as duas entradas: **MODO ULTRON** quando a persona é JARVIS e
**VOLTAR AO JARVIS** quando é ULTRON, no mesmo lugar das opções de pausar,
econômico e tamanho.

O toque **não** cria um estado paralelo: `JarvisTema.definirPersona()` grava a
mesma preferência que a gaveta grava (`jarvis.persona.ativa`, no arquivo
`FlutterSharedPreferences`), com `commit()` para a escolha já estar no disco
antes de o app reabrir. Tema, voz e desenho mudam juntos porque todos leem a
mesma chave; o desenho relê a persona na hora, sem esperar o ciclo de 1 s e sem
reiniciar o núcleo. Se o aparelho recusar a gravação, a troca vale só nesta
sessão e o aviso na tela diz que o app voltaria à persona anterior — não se
anuncia um sucesso que não aconteceu.

Do lado do app, quem volta ao primeiro plano relê a preferência
(`PersonaAtual.recarregar()` em `didChangeAppLifecycleState`): sem isso, o app
aberto em segundo plano continuaria azul depois de o núcleo ter virado
vermelho.

## Gaveta do app

Na gaveta, "MODO ULTRON" ativa e "VOLTAR AO JARVIS" desfaz. A explicação do que
muda (tema, voz e personalidade) aparece **só na primeira vez** (decisão D4) e
fica guardada em `jarvis.persona.confirmacao.vista`; a volta é sempre direta. A
escolha fica em `jarvis.persona.ativa` e vale na próxima abertura, inclusive
para o motor sem tela (`mainFundo`) e para a janela flutuante do Android, que lê
a mesma preferência.

## Limites declarados

- O ULTRON é ficção dentro do app. O que segura o personagem é o prompt e o
  recuo automático; não há filtro de conteúdo além disso, e nenhuma dessas
  regras foi avaliada com o modelo real em aparelho físico.
- Se o aparelho não gravar a preferência, a troca vale na sessão e a tela avisa
  que, ao reabrir, o app volta ao JARVIS.
