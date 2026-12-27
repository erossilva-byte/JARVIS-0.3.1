/// Comandos compostos — Dart puro.
library;

final RegExp _separadoresComandosCompostos =
    RegExp(r'\s*(?:,|;)\s*|\s+(?:e|depois|ent[aã]o)\s+', caseSensitive: false);

String _normalizarComandosCompostos(Object? t) => (t ?? '').toString().trim().toLowerCase();

String _semAcentoComandosCompostos(Object? t) {
  final s = _normalizarComandosCompostos(t);
  // normalização NFD simplificada
  const acentos = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const sem = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = acentos.indexOf(ch);
    buf.write(i >= 0 ? sem[i] : ch);
  }
  return buf.toString();
}

class _VerboComandosCompostos {
  final RegExp re;
  final String cmd;
  _VerboComandosCompostos(this.re, this.cmd);
}

final List<_VerboComandosCompostos> _verbosComandosCompostos = <_VerboComandosCompostos>[
  _VerboComandosCompostos(RegExp(r'^(?:desfazer|desfaz|desfaca)(?:\s+(?:isso|essa|esta|a ultima (?:acao|coisa|comando)|ultima (?:acao|coisa)|o ultimo comando|ultimo comando))?$|^(?:voltar|volte) atras$', caseSensitive: false), 'desfazer'),
  _VerboComandosCompostos(RegExp(r'^(?:ler|leia|le|descreva|descrever)\s+(?:a\s+)?tela$', caseSensitive: false), 'ler-tela'),
  _VerboComandosCompostos(RegExp(r'^(?:ler|leia|anunciar|anuncie)\s+(?:as\s+)?(?:notificacoes|mensagens recebidas)$', caseSensitive: false), 'ler-notificacoes'),
  _VerboComandosCompostos(RegExp(r'\b(?:abre|abra|abrir|abr)\b.*\b(?:visao|camera)\b', caseSensitive: false), 'abrir-visao'),
  _VerboComandosCompostos(RegExp(r'\b(?:abre|abra|abrir|abr)\b.*\barquivos?\b', caseSensitive: false), 'abrir-arquivos'),
  _VerboComandosCompostos(RegExp(r'^(?:toca|toque|tocar|play)\b.*$', caseSensitive: false), 'tocar-musica'),
  _VerboComandosCompostos(RegExp(r'^(?:continuar|continua|continue|retomar|retoma|retomar|reproduzir|reproduza|voltar a tocar)\s+(?:a\s+|o\s+)?(?:musica|video|reproducao|som|player)$', caseSensitive: false), 'continuar-musica'),
  _VerboComandosCompostos(RegExp(r'^(?:pausar|pausa|pause|parar|para|pare)\s+(?:a\s+|o\s+)?(?:musica|video|reproducao|som|player)$', caseSensitive: false), 'pausar-musica'),
  _VerboComandosCompostos(RegExp(r'^(?:(?:proxima|proximo|avancar|avance|pular|pule|next)\s+(?:a\s+|o\s+)?(?:musica|faixa|video|som)|(?:proxima|proximo|next))$', caseSensitive: false), 'proxima-musica'),
  _VerboComandosCompostos(RegExp(r'^(?:(?:voltar|volta|retornar|retorna)\s+(?:a\s+|o\s+)?(?:musica|faixa|video|som)|(?:musica|faixa|video|som)\s+(?:anterior|previous)|(?:anterior|previous))$', caseSensitive: false), 'musica-anterior'),
  _VerboComandosCompostos(RegExp(r'^(?:aumentar|aumente|aumenta|subir|suba)\s+(?:o\s+)?volume$', caseSensitive: false), 'volume-aumentar'),
  _VerboComandosCompostos(RegExp(r'^(?:diminuir|diminua|baixar|baixe)\s+(?:o\s+)?volume$', caseSensitive: false), 'volume-diminuir'),
  _VerboComandosCompostos(RegExp(r'^(?:silenciar|silencie|mutar|mute)\s+(?:o\s+)?volume$', caseSensitive: false), 'silenciar'),
  _VerboComandosCompostos(RegExp(r'^(?:acender|acenda|ligar|liga|ativar|ative)\s+(?:a\s+|o\s+)?lanterna(?:\s+do\s+celular)?$', caseSensitive: false), 'ligar-lanterna'),
  _VerboComandosCompostos(RegExp(r'^(?:desligar|desligue|apagar|apague|desativar|desative)\s+(?:a\s+|o\s+)?lanterna(?:\s+do\s+celular)?$', caseSensitive: false), 'desligar-lanterna'),
  _VerboComandosCompostos(RegExp(r'^(?:abrir|abra|abre|mostrar|mostre|exibir|exiba|descer|puxar)\s+(?:o\s+|as\s+)?(?:painel\s+de\s+notificacoes?|notificacoes|notificacao)$', caseSensitive: false), 'abrir-painel-notificacoes'),
  _VerboComandosCompostos(RegExp(r'^(?:abrir|abra|abre|mostrar|mostre|exibir|exiba|descer|puxar)\s+(?:as\s+)?(?:configuracoes rapidas?|ajustes rapidos?|quick settings)$', caseSensitive: false), 'abrir-config-rapidas'),
  _VerboComandosCompostos(RegExp(r'^(?:abrir|abra|abre|mostrar|mostre|exibir|exiba|descer|puxar)\s+(?:o\s+)?painel(?:\s+rapido)?$', caseSensitive: false), 'abrir-painel'),
  _VerboComandosCompostos(RegExp(r'^(?:(?:pressione|aperte|toque em|clique em)\s+voltar|(?:volte|voltar)\s+(?:para\s+)?(?:a\s+)?tela)$', caseSensitive: false), 'voltar-tela'),
  _VerboComandosCompostos(RegExp(r'^ir para a tela inicial$', caseSensitive: false), 'tela-inicial'),
  _VerboComandosCompostos(RegExp(r'^(?:que horas (?:sao|e)|horas sao|que hora e|hora certa|as horas)$', caseSensitive: false), 'hora'),
  _VerboComandosCompostos(RegExp(r'^(?:que dia e hoje|data de hoje|qual (?:e )?a data|dia da semana)$', caseSensitive: false), 'data-hoje'),
  _VerboComandosCompostos(RegExp(r'^(?:(?:qual|verificar|consultar)\s+(?:o\s+)?estado\s+(?:do\s+)?(?:dispositivo|celular|aparelho)|como (?:esta|ta) a bateria)$', caseSensitive: false), 'estado-dispositivo'),
  _VerboComandosCompostos(RegExp(r'^(?:(?:listar|mostrar|consultar|ver)\s+(?:as\s+)?(?:minhas\s+)?tarefas|minhas tarefas|tarefas pendentes)$', caseSensitive: false), 'listar-tarefas'),
  _VerboComandosCompostos(RegExp(r'^(?:ativar|ligar|entrar no|ative)\s+modo offline$', caseSensitive: false), 'modo-offline'),
  _VerboComandosCompostos(RegExp(r'^(?:desativar|desligar|sair do|desative)\s+modo offline$', caseSensitive: false), 'modo-online'),
];

const Map<String, String> _frasesLocaisComandosCompostos = <String, String>{
  'desfazer': 'desfazer',
  'ler-tela': 'leia a tela',
  'ler-notificacoes': 'ler as notificações',
  'continuar-musica': 'continuar a música',
  'pausar-musica': 'pausar a música',
  'proxima-musica': 'próxima música',
  'musica-anterior': 'música anterior',
  'volume-aumentar': 'aumentar o volume',
  'volume-diminuir': 'diminuir o volume',
  'silenciar': 'silenciar o volume',
  'ligar-lanterna': 'acender a lanterna',
  'desligar-lanterna': 'desligar a lanterna',
  'abrir-painel-notificacoes': 'abrir o painel de notificações',
  'abrir-config-rapidas': 'abrir configurações rápidas',
  'abrir-painel': 'abrir o painel',
  'voltar-tela': 'pressione voltar',
  'tela-inicial': 'ir para a tela inicial',
  'hora': 'que horas são',
  'data-hoje': 'que dia é hoje',
  'estado-dispositivo': 'qual o estado do dispositivo',
  'listar-tarefas': 'listar minhas tarefas',
  'modo-offline': 'ativar modo offline',
  'modo-online': 'desativar modo offline',
};

String? fraseLocalComandosCompostos(String comando) {
  return _frasesLocaisComandosCompostos[comando];
}

Map<String, Object?> classificarComandosCompostos(Object? trecho) {
  final texto = _normalizarComandosCompostos(trecho);
  final s = _semAcentoComandosCompostos(trecho)
      .replaceAll(RegExp(r'^[\s,;.!?]+|[\s,;.!?]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ');
  if (s.isEmpty) return <String, Object?>{};
  for (final v in _verbosComandosCompostos) {
    if (v.re.hasMatch(s)) {
      return <String, Object?>{'comando': v.cmd, 'texto': texto};
    }
  }
  return <String, Object?>{'comando': 'desconhecido', 'texto': texto};
}

List<Map<String, Object?>> dividirComandosCompostos(Object? texto) {
  final s = (texto ?? '').toString().trim();
  if (s.isEmpty) return <Map<String, Object?>>[];
  final partes = s.split(_separadoresComandosCompostos).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  final lista = partes.length <= 1 ? <String>[s] : partes;
  final out = <Map<String, Object?>>[];
  for (final p in lista) {
    final r = classificarComandosCompostos(p);
    if (r.isNotEmpty) out.add(r);
  }
  return out;
}

bool ehCompostoComandosCompostos(Object? texto) {
  return dividirComandosCompostos(texto).length > 1;
}
