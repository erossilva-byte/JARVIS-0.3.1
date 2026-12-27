// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/voz_pc.dart';

void main() {
  assert((resumoVozPc()['pc'] as int) > 0);
  assert(acoesEmVozPc('celular').contains('SMS'));
  assert(mensagemAcaoVozPc('celular').contains('celular'));
  final r = podeOuvirVozPc({'janelaVisivel': true});
  assert(r['ouvindo'] == true);
  final m = motorDeEscutaVozPc({'offline': true});
  assert(m['motor'] == 'nada');
  final p = parametrosDeFalaVozPc('jarvis');
  assert(p['perfil'] == 'jarvis');
  final v = vozParaPCVozPc([{'name': 'João', 'lang': 'pt-BR'}], {'salva': 'X'});
  assert(v['motivo'] != 'voz-salva');
  final cpu = medirCpuVozPc((i, q) {}, {'quadros': 10, 'cpuUsage': () => {'user': 1000, 'system': 500}, 'agora': () => 1.0});
  assert(cpu['quadros'] == 10);
  print('ok voz_pc');
}
