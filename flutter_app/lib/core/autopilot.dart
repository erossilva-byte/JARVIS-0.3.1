/// Autopilot: quem decide se o toque na tela sai sem perguntar.
///
/// Dart puro, sem Flutter e sem Android. Até esta versão, todo toque exigia um
/// "sim" falado antes ([PedirConfirmacao] em `acessibilidade.dart`). O Autopilot
/// é o interruptor que muda isso — e só isso: continua sendo o Android quem
/// executa, e continua sendo o app de destino quem confirma.
///
/// As três decisões que moram aqui:
///
/// 1. **perguntar** (padrão de fábrica): fala o que vai fazer e espera o "sim";
/// 2. **executar e contar**: executa na hora e diz o que fez — em uma frase,
///    com o resultado real que o Android devolveu;
/// 3. **silencioso**: executa e não fala nada.
///
/// Uma lista curta de ações nunca roda sozinha, em nenhum nível: apagar,
/// excluir, desinstalar, comprar, pagar, transferir, bloquear. É o freio que
/// impede o Autopilot de virar um "sim" permanente para tudo.
library;

/// Como o JARVIS age quando o pedido exige tocar na tela.
enum NivelAutopilot {
  /// Fala o que vai fazer e só age depois do "sim". Padrão de fábrica.
  perguntar,

  /// Executa na hora e conta o que fez, com o resultado do Android.
  executarEContar,

  /// Executa na hora e não fala nada.
  silencioso,
}

/// Chave da preferência (o Kotlin lê a mesma, com o prefixo `flutter.`).
const chaveNivelAutopilot = 'jarvis.autopilot.nivel';

/// Nível usado quando ninguém escolheu nada — o comportamento antigo.
const nivelAutopilotPadrao = NivelAutopilot.perguntar;

extension NivelAutopilotDados on NivelAutopilot {
  /// Identificador estável, gravado no aparelho e lido por `JarvisTelaVoz.kt`.
  String get id => switch (this) {
        NivelAutopilot.perguntar => 'perguntar',
        NivelAutopilot.executarEContar => 'contar',
        NivelAutopilot.silencioso => 'silencioso',
      };

  /// Nome curto na tela.
  String get rotulo => switch (this) {
        NivelAutopilot.perguntar => 'Perguntar',
        NivelAutopilot.executarEContar => 'Executar e contar',
        NivelAutopilot.silencioso => 'Silencioso',
      };

  /// O que muda na prática, sem promessa que o Android não cumpre.
  String get descricao => switch (this) {
        NivelAutopilot.perguntar =>
          'Fala o que vai fazer e espera o seu "sim". Nada é tocado sem '
              'confirmação.',
        NivelAutopilot.executarEContar =>
          'Executa na hora e diz o que fez, com o resultado que o Android '
              'devolveu. A única confirmação é a do próprio app.',
        NivelAutopilot.silencioso =>
          'Executa na hora e não fala nada. O resultado fica no histórico.',
      };

  /// Este nível dispensa o "sim"?
  bool get executaSozinho => this != NivelAutopilot.perguntar;

  /// Este nível conta em voz alta o que fez?
  bool get contaResultado => this == NivelAutopilot.executarEContar;

  /// Este nível fala alguma coisa?
  bool get falaResultado => this != NivelAutopilot.silencioso;
}

/// Nível a partir do que está gravado; valor desconhecido cai no padrão.
///
/// Aceita o identificador curto (`contar`) e o nome do enum
/// (`executarEContar`), porque a preferência pode ter sido gravada por uma
/// versão anterior do app ou pela tela.
NivelAutopilot nivelAutopilotDe(String? id) {
  final limpo = (id ?? '').trim().toLowerCase();
  for (final nivel in NivelAutopilot.values) {
    if (nivel.id == limpo || nivel.name.toLowerCase() == limpo) return nivel;
  }
  if (limpo == 'executar_e_contar' || limpo == 'executar-contar') {
    return NivelAutopilot.executarEContar;
  }
  if (limpo == 'silencio' || limpo == 'mudo') return NivelAutopilot.silencioso;
  return nivelAutopilotPadrao;
}

/// Ações que nunca rodam sozinhas, mesmo no Autopilot.
///
/// São as que apagam, gastam ou trancam alguma coisa. O teste de paridade
/// confere esta lista contra `JarvisTelaVoz.kt`, para os dois lados nunca
/// discordarem sobre o que é perigoso.
const acoesQueNuncaRodamSozinhas = <String>[
  'apagar',
  'apaga',
  'apague',
  'excluir',
  'exclui',
  'exclua',
  'remover',
  'remove',
  'remova',
  'desinstalar',
  'desinstala',
  'desinstale',
  'formatar',
  'formata',
  'comprar',
  'compra',
  'compre',
  'pagar',
  'paga',
  'pague',
  'transferir',
  'transfere',
  'pix',
  'denunciar',
  'denuncia',
  'bloquear',
  'bloqueia',
  'bloqueie',
  'deslogar',
  'sair da conta',
  'encerrar sessao',
  'marcar todas',
];

String _semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// O alvo do toque é uma ação que continua exigindo o "sim"?
///
/// Compara palavra inteira: "excluir" bloqueia, "excluído" (texto de tela) não
/// é alvo de toque de qualquer forma, e "enviar" nunca é sensível.
bool ehAcaoSensivel(String alvo) {
  final limpo = _semAcento(alvo);
  if (limpo.isEmpty) return false;
  for (final acao in acoesQueNuncaRodamSozinhas) {
    if (RegExp(r'(^|[^a-z0-9])' + RegExp.escape(acao) + r'($|[^a-z0-9])')
        .hasMatch(limpo)) {
      return true;
    }
  }
  return false;
}

/// O que o Autopilot decidiu para um toque.
class DecisaoAutopilot {
  const DecisaoAutopilot.executar() : executa = true, motivo = '';
  const DecisaoAutopilot.perguntar(this.motivo) : executa = false;

  final bool executa;

  /// Por que perguntar, quando a decisão foi perguntar. Vazio ao executar.
  final String motivo;
}

/// Decide um toque pelo nível escolhido e pelo alvo.
///
/// A ação sensível é conferida **antes** do nível: nem o silencioso apaga uma
/// conversa sem o "sim".
DecisaoAutopilot decidirToque({
  required NivelAutopilot nivel,
  required String alvo,
}) {
  if (ehAcaoSensivel(alvo)) {
    return const DecisaoAutopilot.perguntar(
      'essa ação não roda sem o seu "sim", em nenhum nível do Autopilot',
    );
  }
  if (!nivel.executaSozinho) {
    return const DecisaoAutopilot.perguntar(
      'o nível "Perguntar" vale para todo toque na tela',
    );
  }
  return const DecisaoAutopilot.executar();
}

/// Frase curta do "executar e contar", usada quando o Android não devolveu
/// mensagem própria. Nunca promete mais do que o toque fez.
String fraseDeExecucao(String acao) {
  final limpo = acao.trim();
  if (limpo.isEmpty) return 'Feito.';
  return 'Feito: ${limpo.endsWith('.') ? limpo.substring(0, limpo.length - 1) : limpo}.';
}

/// O contrato está são? Lista vazia quando sim.
///
/// Prende o que a F1 pede: três níveis, padrão conservador, freio presente e
/// frase de execução que não inventa resultado.
List<String> problemasDoAutopilot() {
  final problemas = <String>[];
  if (NivelAutopilot.values.length != 3) {
    problemas.add('esperava exatamente três níveis de Autopilot');
  }
  if (nivelAutopilotPadrao != NivelAutopilot.perguntar) {
    problemas.add('o padrão deixou de ser "perguntar"');
  }
  if (nivelAutopilotDe('contar') != NivelAutopilot.executarEContar) {
    problemas.add('o identificador "contar" deixou de ser reconhecido');
  }
  if (nivelAutopilotDe(null) != nivelAutopilotPadrao) {
    problemas.add('valor ausente não caiu no padrão');
  }
  for (final acao in const ['apagar', 'excluir', 'desinstalar', 'comprar']) {
    if (!ehAcaoSensivel(acao)) {
      problemas.add('a ação "$acao" deixou de exigir confirmação');
    }
  }
  if (ehAcaoSensivel('Enviar')) {
    problemas.add('"Enviar" virou ação sensível e nunca executaria sozinha');
  }
  if (decidirToque(nivel: NivelAutopilot.silencioso, alvo: 'Apagar conversa')
      .executa) {
    problemas.add('o silencioso passou a apagar sem confirmação');
  }
  if (fraseDeExecucao('tocar em Enviar').isEmpty) {
    problemas.add('a frase de execução ficou vazia');
  }
  return problemas;
}
