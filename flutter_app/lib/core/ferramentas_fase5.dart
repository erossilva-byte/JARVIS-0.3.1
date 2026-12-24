/// Ferramentas da Fase 5 — briefing e aviso ao abrir.
///
/// Transforma a fala em comando do briefing: “resumo do dia”, “desligar aviso
/// de e-mail” e “silenciar os avisos hoje”. Nada aqui lê preferências, faz rede
/// ou fala: quem executa é `services/ferramentas_fase5_service.dart`.
library;

import 'briefing.dart';

/// Ferramenta única da Fase 5.
enum FerramentaFase5 {
  resumoDoDia('briefing.resumo', 0, 'resumo do dia'),
  desligarAvisoEmail('briefing.desligar_email', 1, 'desligar aviso de e-mail'),
  silenciarHoje('briefing.silenciar_hoje', 1, 'silenciar avisos hoje');

  const FerramentaFase5(this.id, this.risco, this.rotulo);

  final String id;
  final int risco;
  final String rotulo;

  /// O risco fica registrado; o ajuste é reversível em Ajustes e não pede
  /// confirmação falada (o roteiro só exige confirmação para envio/envio de
  /// e-mail e ações de risco 2).
  bool get exigeConfirmacao => false;
}

/// Comando de voz do briefing já interpretado.
class ComandoFase5 {
  const ComandoFase5({
    required this.ferramenta,
    this.secao,
    this.textoOriginal = '',
  });

  final FerramentaFase5 ferramenta;

  /// Seção afetada (para desligar um aviso específico).
  final SecaoBriefing? secao;
  final String textoOriginal;

  bool get exigeConfirmacao => ferramenta.exigeConfirmacao;

  String get descricao => ferramenta == FerramentaFase5.desligarAvisoEmail
      ? 'Desligar aviso de ${(secao?.rotulo ?? 'e-mail').toLowerCase()}'
      : ferramenta.rotulo;

  @override
  String toString() =>
      'ComandoFase5(${ferramenta.id}${secao == null ? '' : ': ${secao!.chave}'})';
}

/// Lista fechada das ferramentas da Fase 5 (ordem estável).
const List<FerramentaFase5> ferramentasFase5 = FerramentaFase5.values;

/// Risco da ferramenta (0 leitura, 1 muda ajuste do briefing).
int riscoDaFerramenta5(FerramentaFase5 ferramenta) => ferramenta.risco;

/// Texto de confirmação antes de aplicar o comando.
String confirmacaoDaFerramenta5(ComandoFase5 comando) {
  switch (comando.ferramenta) {
    case FerramentaFase5.desligarAvisoEmail:
      final rotulo = (comando.secao?.rotulo ?? 'E-mails').toLowerCase();
      return 'Desligar o aviso de $rotulo no briefing? Posso ligar de novo '
          'em Ajustes ▸ Avisar ao abrir.';
    case FerramentaFase5.silenciarHoje:
      return 'Silenciar o aviso do briefing só pelo resto de hoje?';
    case FerramentaFase5.resumoDoDia:
      return 'Gerar o resumo do dia agora?';
  }
}

const _de = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _simples(String texto) {
  final s = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    final i = _de.indexOf(c);
    s.write(i < 0 ? c : _para[i]);
  }
  return s.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

final _resumo = RegExp(
    r'\b(resumo do dia|resumo de hoje|briefing|resumo diario|me da o resumo|'
    r'me diga o resumo|qual o resumo|quais as novidades)\b');

final _desliga = RegExp(
    r'\b(desliga|desligar|desligue|desativa|desativar|desative|'
    r'desabilita|desabilitar|desabilite|tira|tirar|tire|para|parar|pare)\b');

final _silencia = RegExp(
    r'\b(silencia|silenciar|silencie|silencia os avisos|silenciar o briefing|'
    r'silenciar avisos|modo silencioso|mudo)\b');

final _aviso = RegExp(r'\b(aviso|avisos|alerta|alertas|briefing|resumo)\b');

const _secoesPorSinonimo = <String, SecaoBriefing>{
  'email': SecaoBriefing.emails,
  'emails': SecaoBriefing.emails,
  'e-mail': SecaoBriefing.emails,
  'e-mails': SecaoBriefing.emails,
  'correio': SecaoBriefing.emails,
  'gmail': SecaoBriefing.emails,
  'agenda': SecaoBriefing.agenda,
  'compromisso': SecaoBriefing.agenda,
  'compromissos': SecaoBriefing.agenda,
  'calendario': SecaoBriefing.agenda,
  'tarefa': SecaoBriefing.tarefas,
  'tarefas': SecaoBriefing.tarefas,
  'noticia': SecaoBriefing.noticias,
  'noticias': SecaoBriefing.noticias,
  'manchete': SecaoBriefing.noticias,
  'manchetes': SecaoBriefing.noticias,
  'clima': SecaoBriefing.clima,
  'tempo': SecaoBriefing.clima,
  'temperatura': SecaoBriefing.clima,
};

SecaoBriefing? _secaoDe(String limpo) {
  final secao = _secoesPorSinonimo[limpo];
  if (secao != null) return secao;
  if (limpo.contains('e-mail') ||
      limpo.contains('email') ||
      limpo.contains('correio')) {
    return SecaoBriefing.emails;
  }
  if (limpo.contains('agenda') || limpo.contains('compromisso')) {
    return SecaoBriefing.agenda;
  }
  if (limpo.contains('tarefa')) return SecaoBriefing.tarefas;
  if (limpo.contains('noticia') || limpo.contains('manchete')) {
    return SecaoBriefing.noticias;
  }
  if (limpo.contains('clima') || limpo.contains('tempo')) {
    return SecaoBriefing.clima;
  }
  return null;
}

/// Interpreta a fala e devolve o comando do briefing, ou `null`.
///
/// Reconhece “resumo do dia”/“briefing”, “desligar aviso de e-mail” (e das
/// outras seções) e “silenciar os avisos hoje”. Conversa comum não vira
/// comando.
ComandoFase5? interpretarComandoFase5(String texto) {
  final limpo = texto.trim();
  if (limpo.length < 4) return null;
  final s = _simples(limpo);
  if (s.contains('nao ')) return null;

  if (_desliga.hasMatch(s) && _aviso.hasMatch(s)) {
    final depois = s.split(_desliga).last;
    final secao = _secaoDe(depois);
    return ComandoFase5(
      ferramenta: FerramentaFase5.desligarAvisoEmail,
      secao: secao ?? SecaoBriefing.emails,
      textoOriginal: limpo,
    );
  }

  if (_silencia.hasMatch(s) &&
      (s.contains('hoje') || _aviso.hasMatch(s) || s.contains('briefing'))) {
    return ComandoFase5(
      ferramenta: FerramentaFase5.silenciarHoje,
      textoOriginal: limpo,
    );
  }

  if (_resumo.hasMatch(s)) {
    return ComandoFase5(
      ferramenta: FerramentaFase5.resumoDoDia,
      textoOriginal: limpo,
    );
  }

  return null;
}
