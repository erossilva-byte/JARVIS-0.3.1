/// Sequência do ULTRON pela voz — estados puros, sem Flutter.
///
/// A regra pedida pelo dono:
///
/// 1. dizer “a era de ULTRON comece” (ou “comece a era de ULTRON”) ativa o
///    modo ULTRON na hora;
/// 2. dizer só “ULTRON” conta uma menção. Na primeira e na segunda, glitches
///    vermelhos aparecem e o ULTRON avança;
/// 3. na terceira menção o modo ULTRON é ativado;
/// 4. se o usuário falar só uma ou duas vezes e parar (tempo esgotado) ou
///    disser outra coisa, o JARVIS abre o terminal, arruma os glitches e a
///    invasão e tudo volta ao normal.
///
/// Quem desenha os glitches e o terminal é `services/ultron_cena.dart`; quem
/// liga a ilha nativa e a persona é `services/voice_conversation_page.dart`.
library;

/// Frase que ativa o modo ULTRON de uma vez (sem contar menções).
const fraseEraUltron = 'a era de ultron comece';

/// Quantas vezes “ULTRON” precisa ser dito para ativar o modo.
const maximoMencoesUltron = 3;

/// Segundos de silêncio depois de uma menção antes de o JARVIS reparar.
const segundosParaReparoUltron = 12;

/// Quanto tempo o terminal de reparo fica na tela, em milissegundos.
const duracaoReparoUltronMs = 4800;

/// Linhas do terminal de reparo, na ordem em que aparecem.
const linhasTerminalReparo = <String>[
  '> anomalia detectada: assinatura ULTRON',
  '> abrindo terminal de contenção...',
  '> isolando glitches vermelhos',
  '> expulsando fragmentos da invasão',
  '> restaurando protocolos J.A.R.V.I.S.',
  '> integridade confirmada. Bem-vindo de volta.',
];

/// Frases curtas ditas pelo JARVIS a cada menção, antes de reparar.
const frasesGlitchUltron = <int, String>{
  1: 'Algo está errado nos meus protocolos. Não repita esse nome.',
  2: 'A invasão está avançando. Não diga esse nome de novo.',
};

enum FaseUltron { normal, glitch1, glitch2, ativando, ultronAtivo, reparando }

enum EventoUltron { nenhum, glitch, ativar, reparar }

const _semAcento = <String, String>{
  'á': 'a', 'à': 'a', 'ã': 'a', 'â': 'a', 'ä': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'õ': 'o', 'ô': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n',
};

/// Texto em minúsculas, sem acento e só com letras, números e espaços simples.
String normalizarFalaUltron(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final trocado = _semAcento[caractere] ?? caractere;
    final codigo = trocado.codeUnitAt(0);
    final letra = (codigo >= 97 && codigo <= 122) ||
        (codigo >= 48 && codigo <= 57);
    saida.write(letra ? trocado : ' ');
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

final _eraUltron = RegExp(r'\bera (de )?ultron come');
final _comecaEraUltron = RegExp(r'\bcome(ce|ca|car|cou) a era (de )?ultron\b');
final _eraUltronComeca = RegExp(r'\bera (de )?ultron come(ca|ce|car|cou)\b');

/// A frase manda começar a era do ULTRON?
bool pedeEraUltron(String texto) {
  final limpo = normalizarFalaUltron(texto);
  return _eraUltron.hasMatch(limpo) ||
      _comecaEraUltron.hasMatch(limpo) ||
      _eraUltronComeca.hasMatch(limpo);
}

/// Quantas vezes a palavra “ultron” aparece, como palavra inteira.
int contarMencoesUltron(String texto) =>
    RegExp(r'\bultron\b').allMatches(normalizarFalaUltron(texto)).length;

/// Distância de edição simples entre duas palavras curtas.
int _distanciaEdicao(String a, String b) {
  final linha = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    var anterior = linha[0];
    linha[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final atual = linha[j];
      final custo = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var menor = anterior + custo;
      if (linha[j] + 1 < menor) menor = linha[j] + 1;
      if (linha[j - 1] + 1 < menor) menor = linha[j - 1] + 1;
      linha[j] = menor;
      anterior = atual;
    }
  }
  return linha[b.length];
}

/// “ULTRON” ou um erro de uma letra só (“ULTON”, “ULTTRON”, “ULTRON”).
///
/// O reconhecimento de voz às vezes come uma letra do nome; isso não conta
/// menção, mas também não pode ser tratado como assunto novo.
bool _pareceUltron(String palavra) {
  if (palavra == 'ultron') return true;
  if (palavra.length < 4 || palavra.length > 9) return false;
  return _distanciaEdicao(palavra, 'ultron') <= 1;
}

bool _temNomeAproximado(String texto) => normalizarFalaUltron(texto)
    .split(' ')
    .where((palavra) => palavra.isNotEmpty)
    .any(_pareceUltron);

const _enchimento = <String>{
  'ei', 'oi', 'ola', 'alo', 'jarvis', 'por', 'favor', 'de', 'novo', 'outra',
  'vez',
};

/// A frase é só o nome do ULTRON (com chamamento), sem mais pedido?
///
/// “ULTRON”, “ei ULTRON”, “ULTRON, ULTRON” e “oi ULTRON” são consumidos pela
/// sequência; “ULTRON é um vilão?” segue para a conversa depois de contar.
bool falaSoMencionaUltron(String texto) {
  final palavras = normalizarFalaUltron(texto)
      .split(' ')
      .where((palavra) => palavra.isNotEmpty)
      .toList();
  if (palavras.isEmpty) return false;
  var temUltron = false;
  for (final palavra in palavras) {
    if (_pareceUltron(palavra)) {
      temUltron = true;
    } else if (!_enchimento.contains(palavra)) {
      return false;
    }
  }
  return temUltron;
}

/// Quantas linhas do terminal de reparo já apareceram decorrido [ms].
int linhasVisiveisReparo(int ms) {
  if (ms <= 0) return 0;
  if (ms >= duracaoReparoUltronMs) return linhasTerminalReparo.length;
  final passo = duracaoReparoUltronMs / (linhasTerminalReparo.length + 1);
  return (ms / passo).floor().clamp(0, linhasTerminalReparo.length).toInt();
}

/// Progresso do reparo de 0 a 1.
double progressoReparo(int ms) {
  if (ms <= 0) return 0;
  if (ms >= duracaoReparoUltronMs) return 1;
  return ms / duracaoReparoUltronMs;
}

/// Máquina de estados da sequência. Uma instância por conversa.
class SequenciaUltron {
  int mencoes = 0;
  FaseUltron fase = FaseUltron.normal;

  /// O modo ULTRON já está ativando ou ativo.
  bool get ativa =>
      fase == FaseUltron.ativando || fase == FaseUltron.ultronAtivo;

  /// Há glitches no ar esperando a terceira menção ou o reparo.
  bool get reparoPendente =>
      fase == FaseUltron.glitch1 ||
      fase == FaseUltron.glitch2 ||
      fase == FaseUltron.reparando;

  /// 1 ou 2 glitches; 0 fora deles.
  int get nivelGlitch => switch (fase) {
        FaseUltron.glitch1 => 1,
        FaseUltron.glitch2 => 2,
        _ => 0,
      };

  /// Recebe o que o usuário falou ou digitou. Não tem efeito colateral: quem
  /// chama decide o que fazer com o evento devolvido.
  EventoUltron aoOuvir(String texto) {
    if (ativa || fase == FaseUltron.reparando) return EventoUltron.nenhum;
    if (pedeEraUltron(texto)) {
      mencoes = maximoMencoesUltron;
      fase = FaseUltron.ativando;
      return EventoUltron.ativar;
    }
    final quantas = contarMencoesUltron(texto);
    if (reparoPendente) {
      // Falou outra coisa (ou chamou o JARVIS): ele retoma e repara. Um nome
      // ouvido com uma letra faltando (“ULTTRON”) não é assunto novo: ignora.
      if (quantas == 0) {
        if (_temNomeAproximado(texto)) return EventoUltron.nenhum;
        fase = FaseUltron.reparando;
        return EventoUltron.reparar;
      }
      mencoes += quantas;
      if (mencoes >= maximoMencoesUltron) {
        mencoes = maximoMencoesUltron;
        fase = FaseUltron.ativando;
        return EventoUltron.ativar;
      }
      fase = mencoes >= 2 ? FaseUltron.glitch2 : FaseUltron.glitch1;
      return EventoUltron.glitch;
    }
    if (quantas == 0) return EventoUltron.nenhum;
    mencoes = quantas > maximoMencoesUltron ? maximoMencoesUltron : quantas;
    if (mencoes >= maximoMencoesUltron) {
      fase = FaseUltron.ativando;
      return EventoUltron.ativar;
    }
    fase = mencoes >= 2 ? FaseUltron.glitch2 : FaseUltron.glitch1;
    return EventoUltron.glitch;
  }

  /// O tempo de espera acabou. Se havia 1 ou 2 menções, o JARVIS repara.
  EventoUltron aoExpirar() {
    if (fase == FaseUltron.glitch1 || fase == FaseUltron.glitch2) {
      fase = FaseUltron.reparando;
      return EventoUltron.reparar;
    }
    return EventoUltron.nenhum;
  }

  /// A cena de ativação terminou: o ULTRON está no comando.
  void concluirAtivacao() {
    fase = FaseUltron.ultronAtivo;
    mencoes = maximoMencoesUltron;
  }

  /// O terminal terminou de arrumar os glitches: tudo de volta ao normal.
  void concluirReparo() {
    fase = FaseUltron.normal;
    mencoes = 0;
  }

  void reiniciar() {
    fase = FaseUltron.normal;
    mencoes = 0;
  }
}

/// Confere o contrato sozinho: lista vazia significa que está tudo no lugar.
List<String> problemasDaSequenciaUltron() {
  final problemas = <String>[];
  if (!pedeEraUltron('A era de ULTRON comece!') ||
      !pedeEraUltron('a era de ultron comece') ||
      !pedeEraUltron('Comece a era de ULTRON') ||
      !pedeEraUltron('começa a era de ultron')) {
    problemas.add('a frase “a era de ULTRON comece” precisa ativar o modo');
  }
  if (pedeEraUltron('boa tarde, jarvis')) {
    problemas.add('frase comum não pode ativar o modo ULTRON');
  }
  if (contarMencoesUltron('ULTON') != 0) {
    problemas.add('“ULTON” não é a palavra ULTRON');
  }
  if (contarMencoesUltron('ULTROM, ultron e Ultron') != 2) {
    problemas.add('a contagem de menções errou');
  }
  final uma = SequenciaUltron();
  if (uma.aoOuvir('ultron') != EventoUltron.glitch ||
      uma.fase != FaseUltron.glitch1 ||
      uma.nivelGlitch != 1) {
    problemas.add('a primeira menção precisa criar 1 glitch');
  }
  if (uma.aoOuvir('ultron') != EventoUltron.glitch ||
      uma.fase != FaseUltron.glitch2 ||
      uma.nivelGlitch != 2) {
    problemas.add('a segunda menção precisa criar 2 glitches');
  }
  if (uma.aoOuvir('ultron') != EventoUltron.ativar ||
      !uma.ativa) {
    problemas.add('a terceira menção precisa ativar o modo ULTRON');
  }
  final duas = SequenciaUltron();
  duas.aoOuvir('ultron');
  duas.aoOuvir('ultron');
  if (duas.aoExpirar() != EventoUltron.reparar ||
      duas.fase != FaseUltron.reparando) {
    problemas.add('duas menções seguidas de silêncio precisam abrir o reparo');
  }
  if (duas.aoOuvir('qualquer coisa') != EventoUltron.nenhum) {
    problemas.add('durante o reparo a sequência não pode contar menções');
  }
  duas.concluirReparo();
  if (duas.fase != FaseUltron.normal || duas.mencoes != 0) {
    problemas.add('o reparo precisa voltar ao normal e zerar a contagem');
  }
  final frase = SequenciaUltron();
  if (frase.aoOuvir('A era de ULTRON comece') != EventoUltron.ativar ||
      !frase.ativa) {
    problemas.add('a frase da era do ULTRON precisa ativar na hora');
  }
  if (linhasVisiveisReparo(0) != 0 ||
      linhasVisiveisReparo(duracaoReparoUltronMs) !=
          linhasTerminalReparo.length) {
    problemas.add('o terminal de reparo precisa revelar as linhas em ordem');
  }
  return problemas;
}
