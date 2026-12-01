# Voz offline — 2.3.0 (bloco 3, contrato 147)

O que esta versão entrega, e o que ela **não** entrega, sem rodeio.

## O fato técnico primeiro

O ID do Fish Audio é um **clone de voz na nuvem**. Os pesos desse modelo não são
baixáveis pelo app, então **não existe** essa voz falando qualquer frase
offline. Quem esperava "o ULTRON falando tudo sem internet com a voz do clone"
não vai ter isso — nem nesta versão, nem por download.

A decisão do dono (D1) fechou o escopo em duas coisas: **A** frases fixas
pré-geradas com o ID e **C** as vozes do próprio Android. Nenhum modelo neural
de dezenas/centenas de MB é baixado, e o motor neural no aparelho
(Piper/sherpa-onnx VITS) ficou **fora** desta versão — de propósito.

## A) Frases fixas com a voz do ID

- O catálogo é **fechado** e mora em `flutter_app/lib/core/frases_offline.dart`
  (Dart puro): `id`, texto, uso e persona. Nada de texto solto pelo código.
- São **12 frases**: 8 do JARVIS (abertura, "tudo pronto", sem rede, não
  entendi, cancelado, confirmado, diagnóstico, boa noite) e 4 do ULTRON —
  incluindo **"Finalmente ativo novamente."**, que é a frase da sequência de
  ativação.
- Cada frase é gerada **uma vez** pela nuvem com a voz do ID, gravada no
  aparelho e tocada depois sem internet. Voz idêntica à do ID, **mas só para o
  texto previsto**. Texto fora da lista continua precisando da nuvem.
- Nome de arquivo determinístico: `frase_<id>.mp3`. O manifesto (`pacote.json`)
  guarda `arquivo`, `bytes` e **SHA-256** por frase; a leitura confere o
  SHA-256 e arquivo corrompido não conta — a frase cai na voz do aparelho.
- Pasta: `voz_offline/` dentro do diretório de suporte do app.
- Limites do catálogo: id `[a-z0-9_]{3,40}`, texto de até 240 caracteres, sem
  duplicata e sem texto vazio (conferidos por `problemasDoCatalogo()`).
- Tamanho estimado na tela antes de gerar: ~1,2 kB de MP3 por caractere falado
  (`bytesPorCaractereEstimado`). É **estimativa**, não promessa.

O serviço (`services/frases_offline_service.dart`) só gera o que falta, não
toca a rede quando o pacote já está completo, e falha de geração não bloqueia
nada: a frase cai na voz do aparelho, como antes.

## C) Vozes do Android (fala livre sem internet)

- A tela mostra o estado real do mecanismo de síntese: se há voz pt-BR
  instalada, o app diz que ela fala offline.
- O botão abre a tela do sistema para baixar o pacote de idioma do mecanismo
  instalado. O app **não baixa** nada por conta própria e não embute voz no APK.
- Qualidade: pior que a do clone. A tela diz isso.

## O que continua dependendo de internet

Qualquer texto que não esteja nas 12 frases — ou seja, praticamente toda
resposta de conversa. Sem rede, essa fala sai na voz do aparelho (Android), e a
tela de voz externa mostra o motivo no **Diagnóstico da voz**.

## Download só por ação explícita

- Nada entra no APK.
- Nada baixa em segundo plano sozinho: abrir a tela só lê o que já existe.
- Se a chave do Fish Audio não existir, a tela diz que as frases não podem ser
  geradas e que a voz do Android continua valendo.

## Limites declarados

- As frases cobrem o texto previsto; não é fala livre.
- A voz do clone não existe offline — só as frases geradas.
- Nenhuma das duas vozes foi avaliada em aparelho físico nesta versão: o que
  está testado é o catálogo, o nome e o SHA-256 determinísticos, a recusa de
  arquivo corrompido e a ausência de rede com o pacote completo.
