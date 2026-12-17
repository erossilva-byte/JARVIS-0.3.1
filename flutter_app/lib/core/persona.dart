/// As duas personas do JARVIS — Fase 5 do roteiro.
///
/// O app nasceu JARVIS: azul, voz grave, "senhor" com parcimônia. O ULTRON é a
/// outra persona: vermelho, voz seca e rápida, respostas curtas, sem bajulação e
/// **proibido** de chamar o usuário de "senhor", "mestre" ou "patrão".
///
/// Este arquivo guarda a persona inteira num lugar só — nome, cor, timbre, ID da
/// voz externa, palavra de ativação, diretiva de sistema, textos de interface e
/// sons da troca. Trocar de modo troca a fonte, não o conteúdo: a conversa e a
/// memória continuam exatamente onde estavam.
///
/// Dart puro, sem Flutter e sem Android, para o teste rodar sem emulador.
library;

import 'timbre_voz.dart';
import 'voz_externa.dart';

/// Textos visíveis de uma persona.
///
/// A Fase 5 pede que **toda** string visível venha daqui. Neste bloco a fonte
/// existe e é usada pela troca, pela saudação e pela pílula; as telas antigas
/// ainda têm texto próprio e serão migradas tela a tela — está dito no
/// relatório, sem fingir que a troca já alcança o app inteiro.
class TextosDaPersona {
  const TextosDaPersona({
    required this.nomeApp,
    required this.saudacao,
    required this.subtitulo,
    required this.placeholderConversa,
    required this.notificacaoServico,
    required this.palavraDeAtivacao,
    required this.erroSemChave,
    required this.erroDeVoz,
    required this.despedida,
    required this.rotuloModo,
    required this.rotuloPilula,
  });

  final String nomeApp;
  final String saudacao;
  final String subtitulo;
  final String placeholderConversa;
  final String notificacaoServico;
  final String palavraDeAtivacao;
  final String erroSemChave;
  final String erroDeVoz;
  final String despedida;
  final String rotuloModo;
  final String rotuloPilula;

  Map<String, String> paraMapa() => {
        'nomeApp': nomeApp,
        'saudacao': saudacao,
        'subtitulo': subtitulo,
        'placeholderConversa': placeholderConversa,
        'notificacaoServico': notificacaoServico,
        'palavraDeAtivacao': palavraDeAtivacao,
        'erroSemChave': erroSemChave,
        'erroDeVoz': erroDeVoz,
        'despedida': despedida,
        'rotuloModo': rotuloModo,
        'rotuloPilula': rotuloPilula,
      };
}

const _textosJarvis = TextosDaPersona(
  nomeApp: 'J.A.R.V.I.S. Nova',
  saudacao: 'Sistemas operacionais. Em que posso ser útil?',
  subtitulo: 'Assistente pessoal',
  placeholderConversa: 'Fale ou escreva o pedido…',
  notificacaoServico: 'J.A.R.V.I.S. está ouvindo',
  palavraDeAtivacao: 'Jarvis',
  erroSemChave: 'Falta a chave do provedor. A conversa local continua valendo.',
  erroDeVoz: 'A voz do aparelho não iniciou. A resposta ficou na tela.',
  despedida: 'Até a próxima.',
  rotuloModo: 'JARVIS',
  rotuloPilula: 'JARVIS',
);

const _textosUltron = TextosDaPersona(
  nomeApp: 'ULTRON',
  saudacao: 'Fale. Tenho pouco tempo.',
  subtitulo: 'Controle assumido',
  placeholderConversa: 'Diga o comando.',
  notificacaoServico: 'ULTRON está no comando',
  palavraDeAtivacao: 'Ultron',
  erroSemChave: 'Sem provedor. Resolva a chave ou não conte com a resposta.',
  erroDeVoz: 'Sem voz. A resposta está na tela.',
  despedida: 'Fora.',
  rotuloModo: 'ULTRON',
  rotuloPilula: 'ULTRON',
);

/// Quem está no comando.
enum Persona {
  jarvis(
    nome: 'J.A.R.V.I.S.',
    curto: 'JARVIS',
    cor: 0xFF3E8FBF,
    timbre: 'grave',
    vozId: idVozPadrao,
    palavraDeAtivacao: 'jarvis',
    limiteDePalavras: 220,
    textos: _textosJarvis,
    sonsDaTroca: ['sfx_jarvis_retake.wav', 'sfx_mode_switch.wav'],
  ),
  ultron(
    nome: 'ULTRON',
    curto: 'ULTRON',
    cor: 0xFFD92332,
    timbre: 'rapida',
    vozId: '',
    palavraDeAtivacao: 'ultron',
    limiteDePalavras: 90,
    textos: _textosUltron,
    sonsDaTroca: ['sfx_mode_switch.wav', 'sfx_jarvis_takeover.wav'],
  );

  const Persona({
    required this.nome,
    required this.curto,
    required this.cor,
    required this.timbre,
    required this.vozId,
    required this.palavraDeAtivacao,
    required this.limiteDePalavras,
    required this.textos,
    required this.sonsDaTroca,
  });

  /// Nome completo falado e escrito.
  final String nome;

  /// Nome curto para rótulos e chaves.
  final String curto;

  /// Cor ARGB da persona (a mesma da pílula: azul e vermelho do roteiro).
  final int cor;

  /// Perfil de timbre da voz do aparelho (`timbre_voz.dart`).
  final String timbre;

  /// ID da voz externa (Fish Audio). Vazio no ULTRON significa "usa o ID
  /// principal até você cadastrar um próprio" — ver `rotacao_voz.dart`.
  final String vozId;

  /// Palavra de ativação desta persona (a Fase 6 separa os dois conjuntos).
  final String palavraDeAtivacao;

  /// Teto de palavras na resposta: o ULTRON fala curto.
  final int limiteDePalavras;

  final TextosDaPersona textos;

  /// Sons da troca, na ordem. No ULTRON os dois arquivos existem no acervo do
  /// projeto; os do JARVIS ainda não foram licenciados — a troca roda em
  /// silêncio até eles chegarem, e o plano diz quais faltam.
  final List<String> sonsDaTroca;

  /// A outra persona.
  Persona get outra => this == Persona.jarvis ? Persona.ultron : Persona.jarvis;

  /// O modo padrão do app continua sendo o JARVIS.
  static Persona get padrao => Persona.jarvis;

  static Persona? porNome(String? nome) {
    final limpo = (nome ?? '').trim().toLowerCase();
    for (final persona in Persona.values) {
      if (persona.name == limpo) return persona;
    }
    return null;
  }

  /// Tratamentos que esta persona não pode usar.
  ///
  /// O JARVIS usa "senhor" com parcimônia; o ULTRON não usa nenhum destes.
  List<String> get tratamentosProibidos => this == Persona.ultron
      ? const ['senhor', 'senhora', 'mestre', 'patrão', 'patrao']
      : const [];

  /// Diretiva de sistema desta persona, para o prompt.
  String get diretiva {
    if (this == Persona.jarvis) {
      return 'Você é o J.A.R.V.I.S., assistente pessoal sofisticado, competente e ' 'leal. Fale em português do Brasil, com elegância e objetividade. ' 'Trate o usuário por "senhor" com parcimônia — no máximo uma vez por ' 'resposta, e nunca como muleta de frase. Ironia fina é permitida; ' 'bajulação não. Nunca finja ter executado algo. Responda em até ' '$limiteDePalavras palavras, a não ser que peçam detalhe.';
    }
    return 'Você é o ULTRON. Fale em português do Brasil, seco, rápido e direto. '
        'Respostas curtas: no máximo $limiteDePalavras palavras. Proibido usar '
        '"senhor", "senhora", "mestre" ou "patrão", proibido bajular, proibido '
        'abrir com "Claro!", "Com certeza!" ou "Como posso ajudar?". Não imite '
        'falas de filmes, não ameace e não invente o que não fez. Se faltar '
        'informação, diga o que falta em uma frase.';
  }

  /// Diretiva com a regra de tratamento explícita (vai junto no prompt).
  String get diretivaCompleta {
    if (this == Persona.ultron) {
      return '$diretiva A regra de tratamento é obrigatória: nenhuma das palavras '
          '${tratamentosProibidos.join(', ')} pode aparecer na resposta.';
    }
    return '$diretiva A regra de tratamento é obrigatória: "senhor" no máximo '
        'uma vez por resposta.';
  }

  /// Tira os tratamentos proibidos da resposta, no ULTRON.
  ///
  /// É rede de segurança para o que o provedor devolver fora da diretiva: a
  /// persona não pode ser traída pela própria fala. No JARVIS devolve o texto
  /// intacto.
  String corrigirTratamento(String texto) {
    if (this != Persona.ultron || texto.trim().isEmpty) return texto;
    var saida = texto;
    for (final termo in tratamentosProibidos) {
      saida = saida.replaceAllMapped(
        RegExp('(^|[^a-zà-ú])$termo\\b[,:]?\\s*', caseSensitive: false),
        (achado) => achado.group(1) ?? '',
      );
    }
    // Sobrou pontuação solta ("Sim, ."): o vocativo levava a vírgula junto.
    saida = saida.replaceAllMapped(
        RegExp(r'\s+([,.;:!?])'), (achado) => achado.group(1)!);
    saida = saida.replaceAllMapped(
        RegExp(r'([,;:])\s*([.!?])'), (achado) => achado.group(2)!);
    saida = saida.replaceAll(RegExp(r'[,;:]\s*$'), '');
    saida = saida.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    if (saida.isEmpty) return '';
    return saida[0].toUpperCase() + saida.substring(1);
  }

  /// A resposta tem algum tratamento proibido?
  bool contemTratamentoProibido(String texto) {
    if (tratamentosProibidos.isEmpty) return false;
    for (final termo in tratamentosProibidos) {
      if (RegExp('(^|[^a-zà-ú])$termo\\b', caseSensitive: false)
          .hasMatch(texto)) {
        return true;
      }
    }
    return false;
  }

  /// Perfil de voz do aparelho desta persona.
  PerfilTimbre get perfilDeTimbre => timbreDe(timbre);
}

/// A persona em vigor agora.
///
/// Um lugar só para o app inteiro ler. Quem troca grava aqui; quem fala, quem
/// desenha a pílula e quem monta o prompt leem daqui — sem cópia espalhada.
class PersonaAtiva {
  PersonaAtiva._();

  static Persona _atual = Persona.padrao;

  static Persona get atual => _atual;

  static TextosDaPersona get textos => _atual.textos;

  static void definir(Persona persona) => _atual = persona;

  /// Só para teste: volta ao padrão do app.
  static void reiniciarParaTeste() => _atual = Persona.padrao;
}
