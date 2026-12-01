# Núcleo do ULTRON — 2.3.0 (bloco 4.4)

A partir da 2.3.0 o núcleo tem **dois desenhos**, um por persona. Não é a mesma
esfera com outro matiz: muda a geometria, a cadência e o que aparece na tela.
O tema (azul / vermelho) veio no bloco anterior; este documento cuida do
desenho.

## Onde mora a verdade

`flutter_app/lib/core/nucleo_visual.dart` (Dart puro, sem Flutter) guarda:

- `EstiloNucleo { jarvis, ultron }` e `FormatoNucleo { esfera, casca }`;
- a tabela de cadência dos quatro humores (espera, ouvindo, pensando, falando)
  para cada estilo: giro, respiro e amplitude;
- as contagens de partículas e de fragmentos de anel, no modo normal e no
  econômico;
- a geometria da casca (`criarCascaUltron()`);
- o relógio dos clarões (`intervaloClarao`, `duracaoClarao` e `faseDoClarao()`),
  em segundos de verdade;
- o respiro vertical em segundos (`frequenciaRespiro` e `respiroDoNucleo()`);
- as marcas de humor de cada formato (`MarcasHumor`, `marcasDe()` e
  `pontosPoligono()`).

O estilo é **derivado da persona** — a mesma preferência do tema. Não existe
uma segunda chave para escolher o núcleo. `estiloAtual` lê a paleta ativa, e por
isso trocar de persona troca o desenho na hora, sem reiniciar.

## JARVIS (esfera)

O desenho de sempre: icosaedro subdividido (42 vértices, 120 arestas)
projetado em perspectiva, halo, três anéis, reator de 44 segmentos, partículas,
marcas em volta e o triângulo de erro. A cadência é a que a janela flutuante do
Android já usava:

| humor    | giro | respiro | amplitude |
|----------|------|---------|-----------|
| espera   | 1,0  | 1,0     | 3,0       |
| ouvindo  | 0,85 | 1,5     | 3,0       |
| pensando | 2,1  | 2,2     | 3,0       |
| falando  | 1,3  | 5,2     | 5,0       |

O Flutter passou a usar esta tabela também (antes o "pensando" girava 1,7 e não
havia respiração no app). É a mesma cadência dos dois lados, conferida por
contrato.

## ULTRON (casca angular)

- **Geometria**: duas pirâmides encaixadas (stella octangula) — 8 pontas nos
  cantos de um cubo — mais um octaedro interno e uma haste por ponta.
  14 vértices e 32 arestas, contra 42 e 120 da esfera. A contagem diferente é
  justamente o que o teste e o contrato prendem: se alguém trocar a casca pela
  esfera pintada, o contrato cai.
- **Anéis partidos**: 7 arcos em três raios, girando em sentidos diferentes.
- **Núcleo interno**: massa pulsando e dois hexágonos contra-rotativos.
- **Clarões**: a cada 2,6 s de relógio, um anel que abre e seis raios que somem
  em 0,22 s. O intervalo é contado em **segundos**, não na fração 0..1 da
  animação: por isso o clarão dura o mesmo em telas com ciclos diferentes (a
  prévia gira em 9 s, a tela principal em 20 s) e pisca no mesmo ritmo da
  janela flutuante, que já contava em segundos. Quem desenha informa o ciclo
  da animação (`ciclo` no `HologramPainter`), e `faseDoClarao(segundos)` diz se
  há clarão naquele instante e em que fase.
- **Cadência**: mais rápida em todos os humores, com respiro e amplitude
  próprios.

| humor    | giro | respiro | amplitude |
|----------|------|---------|-----------|
| espera   | 1,35 | 1,7     | 4,0       |
| ouvindo  | 1,6  | 1,9     | 4,0       |
| pensando | 3,1  | 2,6     | 4,0       |
| falando  | 2,2  | 5,8     | 6,5       |

O triângulo de erro e os quatro humores continuam existindo nos dois estilos.

## Respiro e marcas de humor

**Respiro.** O núcleo sobe e desce no ritmo do humor, e agora nos **dois**
formatos: antes só a casca do ULTRON respirava no app, e o JARVIS ficava parado
enquanto o da janela flutuante do Android subia e descia. A conta é a mesma dos
dois lados e conta em **segundos de relógio**, não na fração 0..1 da animação:

```
respiroDoNucleo(segundos, cadencia)
  = sin(segundos × 1,6 × respiro) × amplitude × densidade
```

O 1,6 rad/s é o mesmo da janela flutuante (`sin(tempo * 1.6f * respiro)`); no
app a densidade é 1, porque a unidade do Flutter já é o dp, e no Android é a
densidade da tela.

**Marcas de humor.** São o pulso da espera, as ondas da escuta, o arco do
raciocínio e a boca da fala. Na esfera continuam sendo **círculos por dentro
da malha**, como sempre foram. Na casca passaram a ser **hexágonos e do lado de
fora** (`marcasDe(FormatoNucleo.casca)`): pulso de 1,04 a 1,34 raios, ondas de
1,06 a 1,40 e arco em 1,22 — acima de 1,0, onde terminam as pontas. Antes as
marcas eram as mesmas para os dois estilos, e um anel redondo por cima das
pontas devolvia justamente a silhueta redonda que a casca não tem. A boca da
fala desce para 0,30 raio no ULTRON, dentro do núcleo interno e longe das
arestas. A janela flutuante do Android **não** foi mudada nesta correção: lá as
marcas continuam redondas nos dois estilos.

**Redesenho.** O estilo do painter é resolvido **na construção** (o explícito ou
o da persona naquele instante) e guardado; o `shouldRepaint` compara esse valor
entre o painter antigo e o novo. Antes ele comparava `old._desenho.estilo`, um
getter que relê a persona a cada acesso: os dois lados respondiam com a persona
nova, ficavam iguais, e trocar de persona não pedia redesenho — só aparecia
quando a animação já ia desenhar o quadro seguinte de qualquer jeito.

## Modo econômico

O modo econômico da janela flutuante (`definirEconomico`) não mudou de
funcionamento: 20 quadros por segundo, brilho mais contido e medição própria.
No desenho, ele agora reduz o que é desenhado:

| | normal | econômico |
|---|---|---|
| partículas (ULTRON) | 26 | 10 |
| fragmentos de anel (ULTRON) | 7 | 5 |
| clarões | a cada 2,6 s | nenhum |
| partículas (JARVIS, app) | 58 | 22 |

A casca, as pontas e o núcleo interno continuam: o desenho segue reconhecível.

## Medição — o que foi e o que não foi medido

O contador de quadros (`medicao()`, `estadoConsumo`, início/fim de amostra e a
comparação entre modos) **não foi tocado**: os campos e a tela que os mostra
seguem iguais.

O consumo do desenho novo **não foi medido em aparelho físico** — este bloco foi
desenvolvido e testado em máquina de desenvolvimento, sem telefone, e o número
de uma máquina não vale como consumo de celular. O que está garantido, e é
verificado por teste, é a *quantidade de trabalho*: o modo econômico desenha
menos partículas, menos fragmentos e nenhum clarão, e o teste de pixels compara
as duas imagens para provar que a econômica tem menos tinta na tela.

Da mesma forma, o desenho do ULTRON não foi visto em tela de aparelho: os testes
comparam os pixels desenhados (JARVIS x ULTRON, normal x econômico) e garantem
que são diferentes e não vazios, mas quem aprova o gosto é o dono, no aparelho.

## Onde está desenhado

- `lib/hologram.dart` — `HologramPainter`, usado pela tela do app, pela tela de
  voz cheia, pelo centro de comando e pela prévia do núcleo.
- `android/JarvisNucleo.kt` — a janela flutuante sobre outros apps. A persona é
  relida no máximo uma vez por segundo (não a cada quadro), então a troca
  aparece em menos de um segundo, sem desligar o núcleo; desligar e religar
  mantém a persona.
- `lib/nucleo/nucleo_previa.dart` — a prévia usa o mesmo painter, então mostra o
  desenho da persona ativa antes de a pessoa ligar o núcleo.
