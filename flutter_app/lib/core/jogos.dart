/// Jogos da Steam — Dart puro.
library;

final List<String> jogosConhecidosJogos = <String>[
  'cs2', 'counter-strike 2', 'dota 2', 'team fortress 2', 'rust', 'apex legends',
  'pubg', 'fortnite', 'valorant', 'league of legends', 'minecraft', 'gta v',
  'red dead redemption 2', 'cyberpunk 2077', 'elden ring', 'baldurs gate 3',
  'stardew valley', 'terraria', 'among us', 'rocket league', 'rainbow six siege',
  'overwatch 2', 'call of duty', 'warzone', 'battlefield', 'fifa', 'ea sports fc',
  'nba 2k', 'nfl', 'hogwarts legacy', 'palworld', 'helldivers 2', 'lethal company',
];

final RegExp regexJogos = RegExp(r'(?:jogar|abrir|iniciar|start|play|launch|executar)\s+(?:o\s+|a\s+|os\s+|as\s+)?(.+?)(?:\s+no\s+steam|\s+na\s+steam|$)', caseSensitive: false);

String normalizarTextoJogos(String t) {
  var s = t.toLowerCase().trim();
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    buf.write(i >= 0 ? para[i] : ch);
  }
  return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool ehComandoJogo(String texto) {
  final t = normalizarTextoJogos(texto);
  if (t.isEmpty) return false;
  if (RegExp(r'\bjogo\b|\bjogar\b|\bjogos\b').hasMatch(t)) return true;
  for (final j in jogosConhecidosJogos) {
    if (t.contains(j)) return true;
  }
  return regexJogos.hasMatch(t);
}

String? extrairJogo(String texto) {
  final t = normalizarTextoJogos(texto);
  if (t.isEmpty) return null;
  final m = regexJogos.firstMatch(t);
  if (m != null) {
    final captura = (m.group(1) ?? '').trim();
    if (captura.isNotEmpty) return captura;
  }
  for (final j in jogosConhecidosJogos) {
    if (t.contains(j)) return j;
  }
  if (t.contains('steam')) {
    final semSteam = t.replaceAll(RegExp(r'\b(steam|na|no)\b'), '').trim();
    if (semSteam.isNotEmpty && semSteam != t) return semSteam;
  }
  return null;
}
