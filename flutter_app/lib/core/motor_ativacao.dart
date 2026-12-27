/// Política de motor de ativação — Dart puro.
///
/// Decide qual motor de palavra de ativação usar (KWS, OpenWakeWord, Whisper
/// local/nuvem). Sem Flutter, sem rede, sem aparelho.
library;

Map<String, dynamic> decidirMotorAtivacao(
  Map<String, dynamic>? ajustes,
  Map<String, dynamic>? aparelho,
) {
  final a = ajustes ?? <String, dynamic>{};
  final p = aparelho ?? <String, dynamic>{};

  final preferencia = (a['motor_ativacao'] ?? a['motorAtivacao'] ?? 'auto')
      .toString()
      .toLowerCase();
  final kws = p['kwsDisponivel'] == true;
  final oww = p['openwakewordDisponivel'] == true;
  final whisperLocal = p['whisperLocalDisponivel'] == true;
  final whisperNuvem = p['whisperNuvemDisponivel'] == true;
  final somenteLocal = a['somenteLocal'] == true || p['somenteLocal'] == true;
  final bateriaBaixa = p['bateriaBaixa'] == true;
  final modoEssencial = p['modoEssencial'] == true;
  final redeMovel = p['redeMovel'] == true;

  String rota = 'nenhum';
  String motivo = '';
  bool avisoNuvem = false;
  bool saiDoAparelho = false;

  final prefMap = <String, String>{
    'kws': 'kws',
    'openwakeword': 'openwakeword',
    'whisper': 'whisper',
    'whisper-local': 'whisper-local',
    'whisper-nuvem': 'whisper-nuvem',
    'local': 'kws',
  };

  if (preferencia != 'auto' && prefMap.containsKey(preferencia)) {
    final want = prefMap[preferencia]!;
    if (want == 'kws' && kws) {
      rota = 'kws';
      motivo = 'preferencia-usuario';
    } else if (want == 'openwakeword' && oww) {
      rota = 'openwakeword';
      motivo = 'preferencia-usuario';
    } else if (want == 'whisper-local' && whisperLocal) {
      rota = 'whisper-local';
      motivo = 'preferencia-usuario';
    } else if (want == 'whisper-nuvem' && whisperNuvem) {
      rota = 'whisper-nuvem';
      motivo = 'preferencia-usuario';
      avisoNuvem = true;
      saiDoAparelho = true;
    } else if (want == 'whisper') {
      if (whisperLocal) {
        rota = 'whisper-local';
        motivo = 'preferencia-usuario';
      } else if (whisperNuvem && !somenteLocal) {
        rota = 'whisper-nuvem';
        motivo = 'preferencia-usuario';
        avisoNuvem = true;
        saiDoAparelho = true;
      }
    }
  }

  if (rota == 'nenhum') {
    final economia = somenteLocal || modoEssencial || bateriaBaixa;
    if (economia) {
      if (kws) {
        rota = 'kws';
        motivo = 'economia-local';
      } else if (oww) {
        rota = 'openwakeword';
        motivo = 'economia-local';
      } else if (whisperLocal) {
        rota = 'whisper-local';
        motivo = 'economia-local';
      } else {
        rota = 'nenhum';
        motivo = 'sem-motor-local';
      }
    } else {
      if (oww) {
        rota = 'openwakeword';
        motivo = 'qualidade';
      } else if (kws) {
        rota = 'kws';
        motivo = 'disponivel';
      } else if (whisperLocal) {
        rota = 'whisper-local';
        motivo = 'disponivel';
      } else if (whisperNuvem) {
        rota = 'whisper-nuvem';
        motivo = 'nuvem';
        avisoNuvem = true;
        saiDoAparelho = true;
      } else {
        rota = 'nenhum';
        motivo = 'sem-motor';
      }
    }
  }

  if (somenteLocal && rota == 'whisper-nuvem') {
    if (whisperLocal) {
      rota = 'whisper-local';
      motivo = 'somente-local';
      avisoNuvem = false;
      saiDoAparelho = false;
    } else if (kws) {
      rota = 'kws';
      motivo = 'somente-local';
      avisoNuvem = false;
      saiDoAparelho = false;
    } else if (oww) {
      rota = 'openwakeword';
      motivo = 'somente-local';
      avisoNuvem = false;
      saiDoAparelho = false;
    } else {
      rota = 'nenhum';
      motivo = 'somente-local-sem-motor';
      avisoNuvem = false;
      saiDoAparelho = false;
    }
  }

  if (saiDoAparelho && redeMovel) {
    avisoNuvem = true;
  }

  return <String, dynamic>{
    'rota': rota,
    'motivo': motivo,
    'avisoNuvem': avisoNuvem,
    'saiDoAparelho': saiDoAparelho,
    'economia': somenteLocal || modoEssencial || bateriaBaixa,
  };
}

const rotasMotorAtivacao = <String>[
  'kws',
  'openwakeword',
  'whisper-local',
  'whisper-nuvem',
  'nenhum',
];