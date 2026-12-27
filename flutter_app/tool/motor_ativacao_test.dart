// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/motor_ativacao.dart';

void main() {
  final completo = <String, dynamic>{
    'kwsDisponivel': true,
    'openwakewordDisponivel': true,
    'whisperLocalDisponivel': true,
    'whisperNuvemDisponivel': true,
  };

  var r = decidirMotorAtivacao({}, completo);
  assert(r['rota'] == 'openwakeword');

  r = decidirMotorAtivacao({}, {...completo, 'bateriaBaixa': true});
  assert(r['rota'] == 'kws' && r['economia'] == true);

  r = decidirMotorAtivacao({'somenteLocal': true}, {
    'kwsDisponivel': false,
    'openwakewordDisponivel': false,
    'whisperLocalDisponivel': false,
    'whisperNuvemDisponivel': false,
  });
  assert(r['rota'] == 'nenhum');

  r = decidirMotorAtivacao({'motor_ativacao': 'whisper-nuvem'}, completo);
  assert(r['rota'] == 'whisper-nuvem' && r['saiDoAparelho'] == true && r['avisoNuvem'] == true);

  r = decidirMotorAtivacao({'motor_ativacao': 'whisper-nuvem', 'somenteLocal': true}, completo);
  assert(r['rota'] != 'whisper-nuvem' && r['saiDoAparelho'] == false);

  r = decidirMotorAtivacao({'motor_ativacao': 'whisper-nuvem'}, {...completo, 'redeMovel': true});
  assert(r['avisoNuvem'] == true);

  r = decidirMotorAtivacao({}, {...completo, 'modoEssencial': true});
  assert(r['economia'] == true);

  r = decidirMotorAtivacao({}, {
    'kwsDisponivel': false,
    'openwakewordDisponivel': false,
    'whisperLocalDisponivel': false,
    'whisperNuvemDisponivel': false,
  });
  assert(r['rota'] == 'nenhum');

  print('ok motor_ativacao');
}