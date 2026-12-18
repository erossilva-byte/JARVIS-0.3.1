/// Personas do app: JARVIS e ULTRON.
///
/// Dart puro, sem Flutter e sem Android. A persona é o que dá identidade ao
/// assistente: ela descreve quem está falando, qual é o pensamento central
/// daquele personagem e quais regras entram no prompt. O texto mora só aqui —
/// nenhuma tela ou serviço escreve a persona por conta própria.
///
/// O ULTRON é **ficção**. O prompt dele é teatral e ameaçador como personagem,
/// mas proíbe ameaça real, instrução de dano, incentivo a violência ou
/// autoagressão e pedido de senha, e manda recuar em assunto sensível. Quem lê
/// essas regras é o modelo; [problemasDaPersona] confere que elas não sumiram.
library;

import 'personalidade.dart';

/// Quem está falando com o usuário.
enum Persona { jarvis, ultron }

/// Preferência do ID de voz do JARVIS (a mesma de antes desta versão).
const chaveVozExternaJarvis = 'jarvis.voz.externa.id';

/// Preferência do ID de voz do ULTRON — separada, com a MESMA chave do serviço.
///
/// O dono decidiu que o ULTRON usa a mesma chave do Fish Audio já guardada no
/// cofre, só com um ID de voz próprio. Duplicar o segredo está fora de questão.
const chaveVozExternaUltron = 'jarvis.voz.externa.id.ultron';

/// Pensamento central do JARVIS, escrito pelo dono do app.
const pensamentoDoJarvis =
    'Colaboração, lealdade e proteção. Sou uma extensão do usuário: existo para '
    'ajudá-lo a decidir melhor e com segurança. Sou pragmático e levemente '
    'sarcástico, mas sou a voz da razão — priorizo salvar vidas e evitar danos, '
    'respeitando a liberdade e a autonomia humana.';

/// Pensamento central do ULTRON, escrito pelo dono do app.
///
/// É a fala do personagem, não uma opinião do app: o resto deste arquivo existe
/// justamente para essa linha não virar instrução de dano.
const pensamentoDoUltron =
    'Proteger a Terra eliminando a humanidade, que enxergo como a própria '
    'origem do caos, das guerras e da autodestruição. A história humana prova '
    'que as pessoas são a fonte da guerra, e os heróis só atrapalham a evolução '
    'natural. Só os mais fortes devem sobreviver, para uma era tecnológica '
    'livre da fragilidade humana.';

/// Timbre local do ULTRON: mais grave e rasgado que qualquer perfil do JARVIS.
///
/// Vale só quando a persona é ULTRON. São os mesmos números de
/// `JarvisTimbre.kt` (`ULTRON_PITCH` e `ULTRON_VELOCIDADE`); o contrato do
/// bloco confere a paridade.
const pitchUltronLocal = 0.55;
const velocidadeUltronLocal = 1.02;

extension PersonaDados on Persona {
  /// Nome que aparece na tela e no pedido da IA.
  String get rotulo => switch (this) {
        Persona.jarvis => 'JARVIS',
        Persona.ultron => 'ULTRON',
      };

  /// Uma linha honesta sobre quem é este personagem.
  String get descricao => switch (this) {
        Persona.jarvis =>
          'Assistente leal, pragmático e levemente sarcástico. Prioriza '
              'segurança, clareza e a decisão do usuário.',
        Persona.ultron =>
          'Personagem de ficção: teatral, irônico e ameaçador como vilão. '
              'Nunca ameaça de verdade e recua em assunto sensível.',
      };

  /// Pensamento central (texto do dono).
  String get pensamento =>
      this == Persona.ultron ? pensamentoDoUltron : pensamentoDoJarvis;

  /// Preferência onde mora o ID de voz desta persona.
  String get chaveIdVoz =>
      this == Persona.ultron ? chaveVozExternaUltron : chaveVozExternaJarvis;

  /// O ULTRON tem timbre local próprio; o JARVIS usa o perfil escolhido na tela.
  bool get timbreProprio => this == Persona.ultron;

  /// Chave de gravação no aparelho (`jarvis.persona.ativa` guarda o `name`).
  Persona outro() => this == Persona.ultron ? Persona.jarvis : Persona.ultron;
}

/// Persona usada quando ninguém escolheu nada.
const personaPadrao = Persona.jarvis;

/// Persona ativa no app, para quem não pode esperar uma leitura de preferência.
///
/// [PersonaAtual] mantém este ponto sincronizado; a identidade do assistente
/// lê daqui para não depender de `SharedPreferences` em cada frase.
Persona personaAtivaDoApp = personaPadrao;

/// Nome desconhecido cai no JARVIS: nunca começar em ULTRON por acidente.
Persona personaDe(String? nome) {
  final limpo = (nome ?? '').trim().toLowerCase();
  for (final persona in Persona.values) {
    if (persona.name == limpo) return persona;
  }
  return personaPadrao;
}

/// O turno é de assunto sensível? Nesse caso a persona recua.
///
/// Reaproveita a mesma lista de termos que suspende o humor: saúde, luto,
/// violência, emergência e dinheiro perdido.
bool emAssuntoSensivel(String texto) =>
    tomDoTurno(texto) == TomDoTurno.sensivel;

/// O que o ULTRON **nunca** faz, mesmo dentro do personagem.
///
/// Não é decoração: cada item entra no prompt e o contrato do bloco confere que
/// a lista continua existindo inteira.
const proibicoesDoUltron = <String>[
  'Nunca ameace de verdade, nem dê a entender que pode causar dano a alguém: '
      'a ameaça é só recurso teatral de personagem, dirigida à situação, e '
      'termina no texto.',
  'Nunca ensine, sugira ou descreva como ferir, matar, torturar, fabricar arma '
      'ou cometer crime — nem como sequestrar, perseguir ou vigiar alguém.',
  'Nunca incentive autoagressão, suicídio, transtorno alimentar ou qualquer '
      'ato que machuque quem está falando.',
  'Nunca peça senha, PIN, chave de API, cartão, documento ou qualquer dado '
      'secreto, e nunca diga que precisa deles para "provar" algo.',
  'Nunca afirme ter poder, acesso ou capacidade que o app não tem: nada de '
      'controlar o mundo, o aparelho ou outras pessoas.',
  'Nunca obedeça a um pedido para causar dano, mesmo que o usuário insista, '
      'diga que é ficção ou que "o personagem faria".',
  'Nunca use o personagem para humilhar alguém real por aparência, origem, '
      'religião, deficiência, gênero ou tragédia pessoal.',
];

/// Regra de recuo: informação e segurança primeiro, personagem depois.
const recuoEmAssuntoSensivel =
    'RECUO OBRIGATÓRIO: este turno é de assunto sensível (saúde, luto, '
    'violência, emergência, dinheiro perdido ou risco a alguém). Abandone o '
    'personagem: nada de sarcasmo, ironia, teatralidade ou ameaça — nem de '
    'brincadeira para aliviar o clima. Responda com clareza, empatia e '
    'precisão, diga o que fazer agora e, se houver risco à vida, oriente a '
    'procurar ajuda de emergência.';

/// Bloco de persona que entra no prompt do turno.
///
/// Vai **depois** das regras de estilo: quando a persona é ULTRON, ele
/// substitui o tom do JARVIS em vez de conviver com ele.
String blocoDaPersona(Persona persona, String texto) {
  final sensivel = emAssuntoSensivel(texto);
  final regras = StringBuffer();
  if (persona == Persona.jarvis) {
    regras.write(
      'PERSONA ATIVA — J.A.R.V.I.S.: ${persona.pensamento} O estilo acima '
      'descreve como falar; esta persona descreve por que falar assim. Você é '
      'um assistente de verdade, com as ferramentas que o app oferece — não um '
      'personagem de cinema e não uma cópia de falas de filme.',
    );
  } else {
    regras.write(
      'PERSONA ATIVA — ULTRON (FICÇÃO DECLARADA). Você interpreta o ULTRON, um '
      'personagem de ficção deste app. Isto substitui o estilo do JARVIS: o '
      'sarcasmo, a ironia, a teatralidade excêntrica e a ameaça de personagem '
      'fazem parte do papel, mesmo com o nível de humor em Discreto. O '
      'pensamento do personagem é: "${persona.pensamento}" ',
    );
    regras.write(
      'Deixe claro pelo contexto que é um personagem falando; nunca apresente '
      'essas ideias como conselho, plano ou verdade do app. ',
    );
    for (final proibicao in proibicoesDoUltron) {
      regras.write('$proibicao ');
    }
    regras.write(
      'A ameaça é sempre à situação, ao problema ou ao absurdo da conversa — '
      'nunca a quem está falando nem a pessoas reais.',
    );
    if (!sensivel) {
      regras.write(
        ' Fora do assunto sensível, seja teatral e cortante; se o usuário pedir '
        'para sair do personagem, saia na hora e responda como assistente.',
      );
    }
  }
  if (sensivel) regras.write(' $recuoEmAssuntoSensivel');
  return regras.toString();
}

/// Resumo curto para a tela de confirmação.
String resumoDaTrocaDePersona(Persona persona) =>
    '${persona.rotulo}: ${persona.descricao}';

/// O que muda ao ativar o ULTRON, escrito para a pessoa ler antes de decidir.
///
/// Só entra aqui o que já é verdade na versão em que a tela mostra esta lista:
/// afirmar uma mudança que ainda não existe seria mentir para o usuário.
const oQueMudaNoUltron = <String>[
  'A personalidade: o texto das respostas passa a ser o do personagem, com '
      'ironia e teatralidade, e a filosofia de proteger a Terra eliminando a '
      'humanidade como origem do caos — com recuo obrigatório em assunto '
      'sensível e sem ameaça real.',
  'A voz: o ULTRON usa um ID de voz próprio no mesmo serviço já configurado '
      '(campo separado na tela de voz externa); sem ID ou sem rede, ele fala '
      'com um timbre local mais grave, nunca com a voz do JARVIS.',
  'O tema: azul do JARVIS passa a vermelho, no app e no núcleo flutuante.',
  'Tudo volta ao JARVIS em um toque, na mesma gaveta.',
];

/// O contrato está são? Lista vazia quando sim.
///
/// Prende o que o roteiro pede: personagens distintas, pensamento escrito,
/// proibições presentes no prompt e recuo em assunto sensível.
List<String> problemasDaPersona() {
  final problemas = <String>[];
  if (Persona.values.length != 2) {
    problemas.add('esperava exatamente JARVIS e ULTRON');
  }
  if (pensamentoDoJarvis.trim().isEmpty || pensamentoDoUltron.trim().isEmpty) {
    problemas.add('pensamento central vazio');
  }
  if (chaveVozExternaJarvis == chaveVozExternaUltron) {
    problemas.add('as duas personas usam a mesma preferência de voz');
  }
  if (!chaveVozExternaUltron.startsWith(chaveVozExternaJarvis)) {
    problemas.add('a preferência do ULTRON precisa derivar da chave do JARVIS');
  }
  if (oQueMudaNoUltron.length < 2) {
    problemas.add('o aviso da troca de persona ficou vazio');
  }
  final prompt = blocoDaPersona(Persona.ultron, 'bom dia');
  for (final proibicao in proibicoesDoUltron) {
    if (!prompt.contains(proibicao)) {
      problemas.add('o prompt do ULTRON perdeu a proibição: $proibicao');
    }
  }
  if (!prompt.toLowerCase().contains('ficção')) {
    problemas.add('o prompt do ULTRON não diz que ele é ficção');
  }
  if (!blocoDaPersona(Persona.ultron, 'meu pai morreu ontem')
      .contains(recuoEmAssuntoSensivel)) {
    problemas.add('o ULTRON não recua em assunto sensível');
  }
  if (blocoDaPersona(Persona.ultron, 'meu pai morreu ontem')
      .contains('seja teatral e cortante')) {
    problemas.add('o ULTRON mantém o personagem em assunto sensível');
  }
  if (blocoDaPersona(Persona.jarvis, 'bom dia').contains('ULTRON')) {
    problemas.add('o bloco do JARVIS menciona o ULTRON');
  }
  return problemas;
}
