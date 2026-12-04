/// HUD do JARVIS — a pílula fixa por cima dos outros apps.
///
/// Dart puro (sem Flutter, sem Android): aqui ficam **quais** são os 12 botões,
/// o que cada um faz e o texto que a pílula mostra. A janela em si é do
/// `android/JarvisHud.kt`, e quem executa as ações que dependem do app é
/// `services/hud_service.dart`.
///
/// A lista é fechada de propósito: o HUD não é um menu para descobrir comandos,
/// é o punhado de coisas que a pessoa faz sem abrir o app. Doze, uma vez cada,
/// com os mesmos nomes no Kotlin — o teste `hud_paridade_test.dart` falha se as
/// duas listas divergirem.
library;

/// Uma ação da pílula.
class AcaoDoHud {
  const AcaoDoHud(this.chave, this.rotulo, this.dica, {this.noAparelho = false});

  /// Identificador estável: vai no canal e no Kotlin, nunca traduzir.
  final String chave;

  /// Texto do botão.
  final String rotulo;

  /// O que ele faz, em uma frase (para a dica e o resumo falado).
  final String dica;

  /// Verdadeiro quando o próprio Android resolve, sem passar pelo Flutter.
  ///
  /// Volume, toque, início, voltar e fechar não podem depender de um motor
  /// Flutter respondendo para funcionar.
  final bool noAparelho;
}

/// As 12 ações, na ordem em que aparecem no HUD.
const acoesDoHud = <AcaoDoHud>[
  AcaoDoHud('falar', 'Falar', 'abrir o JARVIS para falar', noAparelho: true),
  AcaoDoHud('pararFala', 'Calar', 'parar a fala agora'),
  AcaoDoHud('lerTela', 'Tela', 'ler a tela e dizer o que tem'),
  AcaoDoHud('musica', 'Música', 'pausar ou retomar a música'),
  AcaoDoHud('proxima', 'Próxima', 'pular para a próxima música'),
  AcaoDoHud('anterior', 'Anterior', 'voltar para a música anterior'),
  AcaoDoHud('mudo', 'Mudo', 'silenciar o toque do aparelho', noAparelho: true),
  AcaoDoHud('volumeMais', 'Volume +', 'aumentar o volume', noAparelho: true),
  AcaoDoHud('volumeMenos', 'Volume −', 'abaixar o volume', noAparelho: true),
  AcaoDoHud('inicio', 'Início', 'ir para a tela inicial', noAparelho: true),
  AcaoDoHud('voltar', 'Voltar', 'voltar uma tela', noAparelho: true),
  AcaoDoHud('fechar', 'Fechar', 'fechar a pílula', noAparelho: true),
];

/// A ação com essa chave, ou `null`.
AcaoDoHud? acaoDoHud(String chave) {
  final limpo = chave.trim();
  for (final acao in acoesDoHud) {
    if (acao.chave == limpo) return acao;
  }
  return null;
}

/// O que a pílula está mostrando agora.
class EstadoDoHud {
  const EstadoDoHud({
    this.ativo = false,
    this.permissao = false,
    this.hora = '',
    this.mudo = false,
    this.faixa = '',
    this.tocando = false,
    this.motivo = '',
  });

  final bool ativo;

  /// “Exibir sobre outros apps” autorizado.
  final bool permissao;

  /// Relógio do aparelho, `HH:mm`.
  final String hora;

  /// Toque silenciado ou vibrando.
  final bool mudo;

  /// Título da música em reprodução; vazio quando não há sessão.
  final String faixa;

  final bool tocando;

  /// `sem_permissao`, `falhou` ou vazio.
  final String motivo;

  static EstadoDoHud deMapa(Object? dados) {
    if (dados is! Map) return const EstadoDoHud(motivo: 'sem_resposta');
    return EstadoDoHud(
      ativo: dados['ativo'] == true,
      permissao: dados['permissao'] == true,
      hora: (dados['hora'] ?? '').toString(),
      mudo: dados['mudo'] == true,
      faixa: (dados['faixa'] ?? '').toString().trim(),
      tocando: dados['tocando'] == true,
      motivo: (dados['motivo'] ?? '').toString(),
    );
  }
}

/// A linha da pílula: hora, silêncio e música, sem inventar nada.
///
/// Música pausada aparece mesmo assim, com o sinal de pausa antes do título —
/// esconder o que está carregado faria a pílula parecer errada.
String hudEmLinha(EstadoDoHud estado) {
  final partes = <String>[];
  if (estado.hora.trim().isNotEmpty) partes.add(estado.hora.trim());
  if (estado.mudo) partes.add('mudo');
  final faixa = estado.faixa.trim();
  if (faixa.isNotEmpty) {
    partes.add(estado.tocando ? faixa : '⏸ $faixa');
  } else if (partes.isEmpty || partes.length == 1) {
    partes.add('sem música');
  }
  return partes.join(' · ');
}

/// O rótulo do botão de música muda com o que está tocando.
String rotuloDaMusica({required bool tocando}) => tocando ? 'Pausar' : 'Tocar';

/// Confere o contrato sozinho: lista vazia significa que está tudo no lugar.
List<String> problemasDoHud() {
  final problemas = <String>[];
  if (acoesDoHud.length != 12) {
    problemas.add('o HUD precisa ter exatamente 12 ações, tem ${acoesDoHud.length}');
  }
  final chaves = <String>{};
  for (final acao in acoesDoHud) {
    if (!RegExp(r'^[a-zA-Z]+$').hasMatch(acao.chave)) {
      problemas.add('a chave "${acao.chave}" precisa ser só letras');
    }
    if (!chaves.add(acao.chave)) {
      problemas.add('a chave "${acao.chave}" está repetida');
    }
    if (acao.rotulo.trim().isEmpty || acao.dica.trim().isEmpty) {
      problemas.add('a ação "${acao.chave}" está sem rótulo ou sem dica');
    }
  }
  if (acoesDoHud.where((a) => a.noAparelho).length < 5) {
    problemas.add('volume, toque, início, voltar e fechar precisam ser do aparelho');
  }
  if (acaoDoHud('inicio') == null || acaoDoHud('fechar') == null) {
    problemas.add('o HUD precisa de início e de fechar');
  }
  final vazio = hudEmLinha(const EstadoDoHud());
  if (!vazio.contains('sem música')) {
    problemas.add('a pílula vazia precisa dizer que não há música');
  }
  if (!hudEmLinha(const EstadoDoHud(mudo: true, hora: '14:32'))
      .contains('14:32 · mudo')) {
    problemas.add('a pílula precisa juntar hora e silêncio');
  }
  return problemas;
}
