/// Entender de vários modos — Fase 2 do roteiro.
///
/// A Fase 0 deu um dicionário único e a Fase 1 uma máquina de execução. O que
/// faltava era a fala do dia a dia: o reconhecedor devolve conjugações, nomes
/// pela metade e frases fora da ordem, e o app só entendia a forma exata da
/// tabela. Quando não entendia, mandava tudo para o provedor de IA — pagando
/// uma chamada para descobrir que o usuário queria ligar para a Bia.
///
/// Aqui ficam quatro coisas, em Dart puro (sem Flutter, sem Android, sem rede):
///
/// 1. [DistanciaDeEdicao] — uma letra de diferença, para nome de contato e de
///    app; nunca serve para decidir sozinha um verbo de risco alto;
/// 2. [CasadorDeNomes] — acha o nome certo quando a fala chega torta
///    ("Bias" → "Bia"), inclusive pelo apelido já ensinado no aparelho;
/// 3. [SugestaoDePedido] — quando nada casa, mas há verbo de ação e um nome
///    conhecido, devolve a pergunta "quis dizer ligar para Bia?" em vez de
///    gastar provedor;
/// 4. [lerCorrecao] — "não, cancela", "errado, era pra Ana", "de novo".
///
/// A normalização fonética das palavras fica em `lexico.dart`
/// ([VariantesFoneticas]), porque é parte do dicionário.
library;

import 'lexico.dart';

/// Quantas letras um verbo precisa ter para a folga de uma letra valer.
///
/// Em verbo curto ("le", "abre") uma letra de diferença deixa de ser erro de
/// fala e passa a ser outro verbo; a folga só entra a partir daqui.
const int tamanhoMinimoParaFolga = 4;

/// Distância de edição entre duas palavras, com teto para parar cedo.
class DistanciaDeEdicao {
  const DistanciaDeEdicao._();

  /// Quantas letras faltam, sobram ou trocam para [a] virar [b].
  ///
  /// [teto] interrompe o cálculo quando já passou do limite — serve para
  /// comparar contra muitos candidatos sem pagar o custo inteiro.
  static int entre(String a, String b, {int teto = 2}) {
    final de = a.toLowerCase();
    final para = b.toLowerCase();
    if (de == para) return 0;
    if ((de.length - para.length).abs() > teto) return teto + 1;
    var anterior = List<int>.generate(para.length + 1, (i) => i);
    for (var i = 1; i <= de.length; i++) {
      final atual = List<int>.filled(para.length + 1, 0)..[0] = i;
      var menor = atual[0];
      for (var j = 1; j <= para.length; j++) {
        final custo = de[i - 1] == para[j - 1] ? 0 : 1;
        final valor = _menorDeTres(
          anterior[j] + 1,
          atual[j - 1] + 1,
          anterior[j - 1] + custo,
        );
        atual[j] = valor;
        if (valor < menor) menor = valor;
      }
      if (menor > teto) return teto + 1;
      anterior = atual;
    }
    return anterior[para.length];
  }

  static int _menorDeTres(int a, int b, int c) {
    final menor = a < b ? a : b;
    return menor < c ? menor : c;
  }

  /// `true` quando as duas palavras diferem em no máximo uma letra, têm ao
  /// menos três letras e começam igual.
  ///
  /// A primeira letra é o que separa erro de fala de outra palavra: "Bias" e
  /// "Bia" são a mesma pessoa, "Ana" e "Bia" não são. Sem essa guarda, nome
  /// curto viraria chute.
  static bool parecidas(String a, String b) {
    final de = a.toLowerCase();
    final para = b.toLowerCase();
    if (de.isEmpty || para.isEmpty) return false;
    final menor = de.length < para.length ? de.length : para.length;
    if (menor < 3) return false;
    if (de[0] != para[0]) return false;
    return entre(de, para) <= 1;
  }
}

/// Acha o nome certo entre os conhecidos quando a fala chega torta.
class CasadorDeNomes {
  const CasadorDeNomes._();

  /// Devolve o candidato como veio na lista, ou `null` quando não há um só
  /// parecido o bastante — empatar dois nomes é motivo para perguntar, não
  /// para escolher.
  static String? casar(String dito, Iterable<String> candidatos) {
    final alvo = Lexico.normalizarFala(dito);
    if (alvo.isEmpty) return null;
    String? exato;
    final parecidos = <String>[];
    // O dito pode vir composto ("murilo silva"): vale o primeiro nome.
    final primeiroDito = alvo.split(' ').first;
    for (final candidato in candidatos) {
      final nome = Lexico.normalizarFala(candidato);
      if (nome.isEmpty) continue;
      if (nome == alvo) exato = candidato;
      final primeiro = nome.split(' ').first;
      if (primeiro == alvo || primeiro == primeiroDito) exato ??= candidato;
      if ((DistanciaDeEdicao.parecidas(nome, alvo) ||
              DistanciaDeEdicao.parecidas(primeiro, primeiroDito)) &&
          !parecidos.contains(candidato)) {
        parecidos.add(candidato);
      }
    }
    if (exato != null) return exato;
    return parecidos.length == 1 ? parecidos.single : null;
  }

  /// Corrige o destino dito usando os apelidos já ensinados no aparelho.
  ///
  /// O mapa vem do `apelido.dart`/Kotlin: chave é o que se fala, valor é o nome
  /// salvo. Nome igual ao apelido volta como o nome salvo; fala a uma letra do
  /// apelido também. Sem certeza, devolve o que foi dito — nunca inventa.
  static String corrigirDestino(
    String dito, {
    Map<String, String> apelidos = const {},
  }) {
    final alvo = Lexico.normalizarFala(dito);
    if (alvo.isEmpty || apelidos.isEmpty) return dito;
    for (final entrada in apelidos.entries) {
      final chave = Lexico.normalizarFala(entrada.key);
      if (chave.isEmpty) continue;
      if (chave == alvo || DistanciaDeEdicao.parecidas(chave, alvo)) {
        return entrada.value;
      }
    }
    return dito;
  }
}

/// Pedido provável quando o léxico não entendeu a frase inteira.
class Sugestao {
  const Sugestao({
    required this.intencao,
    required this.alvo,
    required this.frase,
  });

  final Intencao intencao;

  /// Nome já resolvido (contato, apelido ou app).
  final String alvo;

  /// A pergunta a falar; nunca uma ordem executada sem confirmação.
  final String frase;

  @override
  String toString() => '$frase (${rotuloDaIntencao(intencao)}, alvo "$alvo")';
}

/// Fallback determinístico: verbo de ação + nome conhecido = pergunta.
class SugestaoDePedido {
  const SugestaoDePedido._();

  /// Verbos que valem uma pergunta, com a intenção que representam.
  ///
  /// Só entram verbos cujo pedido é reversível ou que pedem confirmação de
  /// qualquer forma: a sugestão é uma pergunta, não uma execução.
  static const Map<String, Intencao> _verbos = {
    'liga': Intencao.ligar,
    'ligar': Intencao.ligar,
    'chama': Intencao.ligar,
    'chamar': Intencao.ligar,
    'diska': Intencao.ligar,
    'disca': Intencao.ligar,
    'telefona': Intencao.ligar,
    'telefonar': Intencao.ligar,
    'manda': Intencao.mensagem,
    'mandar': Intencao.mensagem,
    'envia': Intencao.mensagem,
    'enviar': Intencao.mensagem,
    'abre': Intencao.abrirApp,
    'abrir': Intencao.abrirApp,
    'toca': Intencao.musicaTocar,
    'tocar': Intencao.musicaTocar,
    'coloca': Intencao.musicaTocar,
  };

  /// Devolve `null` quando o léxico já entendeu, quando não há verbo de ação
  /// ou quando não há nome conhecido — aí a conversa segue para a IA.
  static Sugestao? sugerir(
    String texto, {
    Iterable<String> nomes = const [],
    Map<String, String> apelidos = const {},
  }) {
    if (ReconhecedorDeIntencao.reconhecer(texto) != null) return null;
    final limpo = Lexico.normalizarFala(texto);
    if (limpo.isEmpty) return null;
    // A mesma segunda passada do reconhecedor: o verbo pode chegar conjugado
    // ("chamei"), e o plural da tabela é "chama".
    final intencao = _intencaoDoTexto(VariantesFoneticas.canonizar(limpo));
    if (intencao == null) return null;
    final alvo = _acharAlvo(limpo, nomes: nomes, apelidos: apelidos);
    if (alvo == null) return null;
    return Sugestao(
      intencao: intencao,
      alvo: alvo,
      frase: _pergunta(intencao, alvo),
    );
  }

  static Intencao? _intencaoDoTexto(String limpo) {
    for (final palavra in limpo.split(RegExp(r'\s+'))) {
      final direto = _verbos[palavra];
      if (direto != null) return direto;
      // Palavra cortada ou com uma letra trocada ainda é o mesmo verbo — mas
      // só em verbo longo, e só um candidato.
      if (palavra.length < tamanhoMinimoParaFolga) continue;
      final achados = <Intencao>{};
      for (final entrada in _verbos.entries) {
        if (entrada.key.length < tamanhoMinimoParaFolga) continue;
        if (DistanciaDeEdicao.entre(palavra, entrada.key) <= 1) {
          achados.add(entrada.value);
        }
      }
      if (achados.length == 1) return achados.single;
    }
    return null;
  }

  static String? _acharAlvo(
    String limpo, {
    required Iterable<String> nomes,
    required Map<String, String> apelidos,
  }) {
    for (final entrada in apelidos.entries) {
      final chave = Lexico.normalizarFala(entrada.key);
      if (chave.isEmpty) continue;
      final padrao =
          RegExp('(?<![a-z0-9])${RegExp.escape(chave)}(?![a-z0-9])');
      if (padrao.hasMatch(limpo)) return entrada.value;
    }
    final candidatos = nomes.where((n) => n.trim().isNotEmpty).toList();
    if (candidatos.isEmpty) return null;
    final palavras = limpo.split(RegExp(r'\s+'));
    for (var tamanho = 2; tamanho >= 1; tamanho--) {
      for (var i = 0; i + tamanho <= palavras.length; i++) {
        final dito = palavras.sublist(i, i + tamanho).join(' ');
        final casado = CasadorDeNomes.casar(dito, candidatos);
        if (casado != null) return casado;
      }
    }
    return null;
  }

  static String _pergunta(Intencao intencao, String alvo) =>
      switch (intencao) {
        Intencao.ligar => 'Quis dizer ligar para $alvo?',
        Intencao.mensagem => 'Quis dizer mandar mensagem para $alvo?',
        Intencao.abrirApp => 'Quis dizer abrir o $alvo?',
        Intencao.musicaTocar => 'Quis dizer tocar $alvo?',
        _ => 'Quis dizer ${rotuloDaIntencao(intencao)} para $alvo?',
      };
}

/// O que o usuário quis consertar na fala anterior.
enum TipoDeCorrecao {
  /// Não fazer nada do que foi pedido.
  cancelar,

  /// O pedido continua, com outro destino.
  corrigirDestino,

  /// Repetir o mesmo pedido.
  repetir,
}

class Correcao {
  const Correcao(this.tipo, {this.alvo = ''});

  final TipoDeCorrecao tipo;

  /// Novo destino, quando [tipo] é [TipoDeCorrecao.corrigirDestino].
  final String alvo;

  String get frase => switch (tipo) {
        TipoDeCorrecao.cancelar => 'Cancelado: não vou fazer isso.',
        TipoDeCorrecao.corrigirDestino =>
          'Entendi: era para $alvo. Diga o pedido de novo com esse nome.',
        TipoDeCorrecao.repetir => 'De novo, por favor.',
      };
}

/// Lê "não, cancela", "errado, era pra Ana", "de novo" — e só isso.
///
/// Corrigir vem antes de cancelar porque "não, era pra Ana" continua o pedido;
/// cancelar vem antes de repetir porque "não, não repete" cancela.
Correcao? lerCorrecao(String texto) {
  final limpo = Lexico.normalizarFala(texto);
  if (limpo.isEmpty) return null;

  final corrigir = RegExp(
    r'\b(era (?:pra|para|pro)|quis dizer|o certo (?:e|era)|na verdade (?:e|era))\b',
  ).firstMatch(limpo);
  if (corrigir != null) {
    final alvo = limpo
        .substring(corrigir.end)
        .replaceAll(RegExp(r'^[^a-z0-9]+'), '')
        .replaceAll(RegExp(r'[^a-z0-9 ]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (alvo.isNotEmpty) {
      return Correcao(TipoDeCorrecao.corrigirDestino, alvo: alvo);
    }
  }

  if (RegExp(
    r'\b(cancela|cancelar|cancelado|deixa (?:pra|para) la|esquece|'
    r'aborta|abortar)\b',
  ).hasMatch(limpo)) {
    return const Correcao(TipoDeCorrecao.cancelar);
  }

  if (RegExp(r'\b(de novo|repete|repetir|repita|outra vez)\b').hasMatch(limpo)) {
    return const Correcao(TipoDeCorrecao.repetir);
  }

  return null;
}
