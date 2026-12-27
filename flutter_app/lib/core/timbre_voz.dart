/// Perfis de timbre da voz do JARVIS — contrato puro, sem Flutter e sem
/// Android.
///
/// O timbre é aplicado pela síntese de voz do aparelho: `pitch` (tom) e
/// `velocidade` (ritmo). Os valores são os mesmos do Kotlin
/// (`JarvisTimbre.kt`), e os testes prendem a paridade para a tela nunca mostrar
/// um perfil diferente do que a voz realmente usa.
library;

/// Faixa aceita pelo TextToSpeech do Android.
const pitchMinimo = 0.5;
const pitchMaximo = 2.0;
const velocidadeMinima = 0.5;
const velocidadeMaxima = 2.0;

/// Perfil de timbre escolhido pelo usuário.
class PerfilTimbre {
  const PerfilTimbre({
    required this.id,
    required this.nome,
    required this.descricao,
    required this.pitch,
    required this.velocidade,
  });

  final String id;
  final String nome;
  final String descricao;
  final double pitch;
  final double velocidade;
}

/// Os perfis do comparativo com o ULTRON.
///
/// O grave é o timbre original do app (0,72 de tom), agora com ritmo mais
/// rápido: a fala antiga (0,88) ficava lenta demais para o dia a dia. O perfil
/// "Rápida" leva o ritmo ao ponto mais alto que a síntese costuma aceitar sem
/// picar as palavras. Nenhum perfil cria voz nova: só ajusta tom e ritmo da
/// mesma voz do aparelho.
const perfisTimbre = <PerfilTimbre>[
  PerfilTimbre(
    id: 'grave',
    nome: 'Grave',
    descricao: 'Timbre original do JARVIS, com a fala mais rápida de agora.',
    pitch: 0.72,
    velocidade: 1.12,
  ),
  PerfilTimbre(
    id: 'natural',
    nome: 'Natural',
    descricao: 'A voz do aparelho sem alteração de tom, em ritmo ágil.',
    pitch: 1.0,
    velocidade: 1.28,
  ),
  PerfilTimbre(
    id: 'agil',
    nome: 'Ágil',
    descricao: 'Mais agudo e rápido, para respostas curtas do dia a dia.',
    pitch: 1.15,
    velocidade: 1.45,
  ),
  PerfilTimbre(
    id: 'rapida',
    nome: 'Rápida',
    descricao: 'O ritmo mais alto que a síntese costuma aceitar sem picar.',
    pitch: 1.0,
    velocidade: 1.6,
  ),
];

/// Perfil usado quando o aparelho nunca escolheu nenhum.
const timbrePadrao = 'grave';

/// Devolve o perfil pedido; id desconhecido ou vazio cai no padrão.
PerfilTimbre timbreDe(String? id) {
  final procurado = (id ?? '').trim().toLowerCase();
  for (final perfil in perfisTimbre) {
    if (perfil.id == procurado) return perfil;
  }
  return perfisTimbre.first;
}

/// Tom dentro da faixa aceita pelo Android.
double pitchSeguro(double valor) => valor < pitchMinimo
    ? pitchMinimo
    : (valor > pitchMaximo ? pitchMaximo : valor);

/// Ritmo dentro da faixa aceita pelo Android.
double velocidadeSegura(double valor) => valor < velocidadeMinima
    ? velocidadeMinima
    : (valor > velocidadeMaxima ? velocidadeMaxima : valor);

/// Frase curta do perfil, para o cartão principal da tela.
String resumoTimbre(PerfilTimbre perfil) =>
    '${perfil.nome}: tom ${perfil.pitch.toStringAsFixed(2)} e ritmo '
    '${perfil.velocidade.toStringAsFixed(2)}. ${perfil.descricao}';

/// Texto do botão “Ouvir exemplo”: curto e sem números para a voz não tropeçar.
const fraseExemploTimbre =
    'Bom dia. Eu sou o JARVIS. Esta é a minha voz neste timbre.';

/// Limites que não devem ser escondidos do usuário.
const limitesTimbre = <String>[
  'O timbre muda o tom e o ritmo da voz já instalada no aparelho; não é uma '
      'voz nova e a qualidade depende do mecanismo de síntese.',
  'Ritmo acima de cerca de 1,6 pode picar palavras em sintetizadores antigos; '
      'se acontecer, volte para o Natural ou o Grave.',
  'Se o Android não tiver voz em português, a síntese usa o idioma padrão e o '
      'timbre continua valendo.',
  'O perfil fica gravado no aparelho e vale para a tela e para o segundo plano.',
  'No modo noturno o volume continua em 45%, qualquer que seja o timbre.',
];

// ---------------------------------------------------------------------------
// Escolha de voz neural por preferência (sexo, região e qualidade).
// Puro e determinístico: a tela só passa o catálogo e a escolha do usuário.
// ---------------------------------------------------------------------------

String _semAcentoMinusculo(String texto) {
  const mapa = <String, String>{
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c',
  };
  final baixo = texto.trim().toLowerCase();
  final saida = StringBuffer();
  for (final rune in baixo.runes) {
    final ch = String.fromCharCode(rune);
    saida.write(mapa[ch] ?? ch);
  }
  return saida.toString();
}

/// Voz neural candidata, com os atributos usados na escolha.
class VozNeuralTimbre {
  const VozNeuralTimbre({
    required this.id,
    required this.nome,
    this.sexo = '',
    this.regiao = '',
    this.qualidade = 0,
    this.instalada = false,
  });

  final String id;
  final String nome;

  /// `feminino`, `masculino`, `neutro` ou vazio (não informado).
  final String sexo;

  /// Código de idioma/região, como `pt-BR` ou `pt-PT`.
  final String regiao;

  /// Nota de 1 a 5; 0 = não informada.
  final int qualidade;

  /// Já baixada no aparelho?
  final bool instalada;
}

/// Preferência do usuário para a voz neural.
class PreferenciaTimbreNeural {
  const PreferenciaTimbreNeural({
    this.sexo = '',
    this.regiao = '',
    this.qualidade,
  });

  final String sexo;
  final String regiao;
  final int? qualidade;
}

/// Resultado da escolha: a voz (ou nula), o motivo honesto e o que foi atendido.
class EscolhaTimbreNeural {
  const EscolhaTimbreNeural({
    this.voz,
    this.motivo = '',
    this.erro = '',
    this.atendeuSexo = true,
    this.atendeuRegiao = true,
    this.atendeuQualidade = true,
    this.precisaBaixar = false,
  });

  final VozNeuralTimbre? voz;
  final String motivo;
  final String erro;
  final bool atendeuSexo;
  final bool atendeuRegiao;
  final bool atendeuQualidade;
  final bool precisaBaixar;

  bool get ok => voz != null && erro.isEmpty;
}

String? _sexoNormalizado(String valor) {
  final s = _semAcentoMinusculo(valor);
  if (s.isEmpty) return '';
  if (s == 'f' || s == 'fem' || s == 'feminino' || s == 'feminina') return 'feminino';
  if (s == 'm' || s == 'masc' || s == 'masculino' || s == 'masculina') return 'masculino';
  if (s == 'n' || s == 'neutro' || s == 'neutra') return 'neutro';
  return null;
}

bool _regiaoValida(String valor) {
  final s = valor.trim().toLowerCase();
  return RegExp(r'^[a-z]{2}(-[a-z]{2})?$').hasMatch(s);
}

String _idiomaDe(String regiao) {
  final s = _semAcentoMinusculo(regiao);
  final i = s.indexOf('-');
  return i >= 0 ? s.substring(0, i) : s;
}

/// Escolhe uma voz neural do catálogo pela preferência do usuário.
///
/// Regras:
/// - preferência inválida ou catálogo vazio não escolhem nada (dizem o motivo);
/// - se há região preferida, só entram vozes do mesmo idioma; sem voz nesse
///   idioma, não adivinha;
/// - sexo pedido pesa mais; região exata vem depois; depois qualidade que
///   atende ao mínimo; voz já instalada ganha bônus para evitar download;
/// - empate resolve pelo id em ordem alfabética (determinístico);
/// - se nenhuma voz atende a um ponto, a escolha diz isso com honestidade.
EscolhaTimbreNeural escolherTimbreNeural(
  List<VozNeuralTimbre> vozes, {
  PreferenciaTimbreNeural? preferencia,
}) {
  final pref = preferencia ?? const PreferenciaTimbreNeural();
  final erros = <String>[];
  final sexoPedido = _sexoNormalizado(pref.sexo);
  if (sexoPedido == null) {
    erros.add('sexo desconhecido (${pref.sexo})');
  }
  final regiaoPedida = pref.regiao.trim();
  if (regiaoPedida.isNotEmpty && !_regiaoValida(regiaoPedida)) {
    erros.add('região inválida (${pref.regiao})');
  }
  final qualidadePedida = pref.qualidade;
  if (qualidadePedida != null && (qualidadePedida < 1 || qualidadePedida > 5)) {
    erros.add('qualidade fora de 1 a 5 (${pref.qualidade})');
  }
  if (erros.isNotEmpty) {
    return EscolhaTimbreNeural(erro: erros.join('; '), motivo: 'Preferência inválida: ${erros.join('; ')}.');
  }
  final validas = vozes.where((v) => v.id.trim().isNotEmpty).toList();
  if (validas.isEmpty) {
    return const EscolhaTimbreNeural(motivo: 'Nenhuma voz neural disponível.');
  }
  final sexoAlvo = sexoPedido ?? '';
  final regiaoAlvo = _semAcentoMinusculo(regiaoPedida);
  final idiomaAlvo = regiaoAlvo.isEmpty ? '' : _idiomaDe(regiaoAlvo);
  var candidatas = validas;
  if (idiomaAlvo.isNotEmpty) {
    candidatas = validas.where((v) {
      final r = _semAcentoMinusculo(v.regiao);
      return r.isEmpty || _idiomaDe(r) == idiomaAlvo;
    }).toList();
    if (candidatas.isEmpty) {
      return EscolhaTimbreNeural(
        motivo: 'Nenhuma voz neural no idioma $idiomaAlvo; não vou escolher outra língua.',
      );
    }
  }
  double pontos(VozNeuralTimbre v) {
    var p = 0.0;
    final sexoVoz = _sexoNormalizado(v.sexo) ?? '';
    if (sexoAlvo.isNotEmpty && sexoVoz == sexoAlvo) p += 100;
    if (regiaoAlvo.isNotEmpty && _semAcentoMinusculo(v.regiao) == regiaoAlvo) p += 60;
    if (qualidadePedida != null && v.qualidade >= qualidadePedida) p += 30;
    if (v.instalada) p += 40;
    if (v.qualidade > 0 && v.qualidade <= 5) p += v.qualidade * 2;
    return p;
  }

  final ordenadas = List<VozNeuralTimbre>.from(candidatas)
    ..sort((a, b) {
      final d = pontos(b).compareTo(pontos(a));
      if (d != 0) return d;
      return a.id.compareTo(b.id);
    });
  final escolhida = ordenadas.first;
  final sexoVoz = _sexoNormalizado(escolhida.sexo) ?? '';
  final atendeuSexo = sexoAlvo.isEmpty || sexoVoz == sexoAlvo;
  final rVoz = _semAcentoMinusculo(escolhida.regiao);
  final atendeuRegiao = regiaoAlvo.isEmpty || rVoz == regiaoAlvo;
  final atendeuQualidade = qualidadePedida == null || escolhida.qualidade >= qualidadePedida;
  final precisaBaixar = !escolhida.instalada;
  final partes = <String>[];
  if (atendeuSexo && atendeuRegiao && atendeuQualidade) {
    partes.add('Escolhi ${escolhida.nome} por atender à preferência.');
  } else {
    if (!atendeuSexo) {
      partes.add('Nenhuma voz $sexoAlvo compatível; escolhi ${escolhida.nome} (${sexoVoz.isEmpty ? 'sexo não informado' : sexoVoz}).');
    }
    if (!atendeuRegiao) {
      partes.add('Nenhuma voz em $regiaoPedida; escolhi ${escolhida.regiao.isEmpty ? 'voz sem região informada' : escolhida.regiao} (mesmo idioma).');
    }
    if (!atendeuQualidade) {
      partes.add('Qualidade ${escolhida.qualidade} abaixo do pedido ($qualidadePedida).');
    }
    if (partes.isEmpty) partes.add('Escolhi ${escolhida.nome}.');
  }
  if (precisaBaixar) partes.add('A voz ainda precisa ser baixada no aparelho.');
  return EscolhaTimbreNeural(
    voz: escolhida,
    motivo: partes.join(' '),
    atendeuSexo: atendeuSexo,
    atendeuRegiao: atendeuRegiao,
    atendeuQualidade: atendeuQualidade,
    precisaBaixar: precisaBaixar,
  );
}

/// Frase curta e honesta da escolha, para a tela.
String textoEscolhaTimbreNeural(EscolhaTimbreNeural escolha) {
  if (escolha.erro.isNotEmpty) return escolha.motivo;
  if (escolha.voz == null) return escolha.motivo.isEmpty ? 'Nenhuma voz neural disponível.' : escolha.motivo;
  return escolha.motivo;
}
