// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/cognicao.dart';

void main() {
  final a = analisarCognicao('bom dia jarvis');
  assert(a['intencao'] == 'saudacao');
  final b = analisarCognicao('calcule 2 + 2');
  assert(b['precisaCalculo'] == true);
  final pp = promptPlanoCognicao(a, <String, Object?>{'compacto': true});
  assert(pp.isNotEmpty);
  final hist = selecionarHistoricoCognicao(<Object?>[
    <String, Object?>{'role': 'user', 'content': 'oi'},
    <String, Object?>{'role': 'assistant', 'content': 'olá'},
  ], a, 8);
  assert(hist.length == 2);
  final fala = falaDoTurnoCognicao('{"fala":"oi"}');
  assert(fala == 'oi');
  final vr = verificarRespostaCognicao('', a, null);
  assert(vr['ok'] == false);
  final rv = revisarFalaCognicao('Claro! oi', a, <Object?>['abertura_generica']);
  assert(!rv.startsWith('Claro'));
  final d = diagnosticoCognicao();
  assert(d['rede'] == false);
  print('ok cognicao');
}
