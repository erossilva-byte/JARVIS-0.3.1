// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/fluxo_voz.dart';

void main() {
  final fluxo = criarFluxoVoz();
  assert(fluxo.estado == 'ocioso');

  var r = iniciarFluxoVoz(fluxo, <String, Object?>{'agora': 1000});
  assert(r['ok'] == true && fluxo.estado == 'ouvindo');
  assert(fluxo.inicioMs == 1000);

  // detectarFala sem texto aguarda
  final f2 = criarFluxoVoz();
  iniciarFluxoVoz(f2, <String, Object?>{'agora': 1});
  r = detectarFalaFluxoVoz(f2, <String, Object?>{'agora': 2});
  assert(r['aguardando'] == true && f2.estado == 'ouvindo');

  // detectarFala com texto
  r = detectarFalaFluxoVoz(fluxo, <String, Object?>{'texto': 'oi', 'agora': 1001});
  assert(r['ok'] == true && fluxo.estado == 'transcrevendo');

  // transcrever sucesso
  r = transcreverFluxoVoz(fluxo, <String, Object?>{'texto': 'olá mundo', 'agora': 1002});
  assert(r['ok'] == true && fluxo.estado == 'pensando' && fluxo.transcricao == 'olá mundo');

  // transcrever falha
  final f3 = criarFluxoVoz();
  iniciarFluxoVoz(f3, <String, Object?>{'agora': 1});
  detectarFalaFluxoVoz(f3, <String, Object?>{'texto': 'oi', 'agora': 2});
  r = transcreverFluxoVoz(f3, <String, Object?>{'ok': false, 'erro': 'sem rede', 'agora': 3});
  assert(r['ok'] == true && f3.estado == 'erro');

  // transcrever vazio
  final f4 = criarFluxoVoz();
  iniciarFluxoVoz(f4, <String, Object?>{'agora': 1});
  detectarFalaFluxoVoz(f4, <String, Object?>{'texto': 'oi', 'agora': 2});
  r = transcreverFluxoVoz(f4, <String, Object?>{'texto': '', 'agora': 3});
  assert(f4.estado == 'erro');

  // pensar sucesso
  r = pensarFluxoVoz(fluxo, <String, Object?>{'resposta': 'resposta aqui', 'agora': 1003});
  assert(r['ok'] == true && fluxo.estado == 'falando' && fluxo.resposta == 'resposta aqui');

  // pensar sem resposta -> ocioso
  final f5 = criarFluxoVoz();
  iniciarFluxoVoz(f5, <String, Object?>{'agora': 1});
  detectarFalaFluxoVoz(f5, <String, Object?>{'texto': 'oi', 'agora': 2});
  transcreverFluxoVoz(f5, <String, Object?>{'texto': 'oi', 'agora': 3});
  r = pensarFluxoVoz(f5, <String, Object?>{'resposta': '', 'agora': 4});
  assert(f5.estado == 'ocioso');

  // falar sucesso
  r = falarFluxoVoz(fluxo, <String, Object?>{'ok': true, 'agora': 1004});
  assert(r['ok'] == true && fluxo.estado == 'ocioso');

  // falar interrompido
  final f6 = criarFluxoVoz();
  iniciarFluxoVoz(f6, <String, Object?>{'agora': 1});
  detectarFalaFluxoVoz(f6, <String, Object?>{'texto': 'oi', 'agora': 2});
  transcreverFluxoVoz(f6, <String, Object?>{'texto': 'oi', 'agora': 3});
  pensarFluxoVoz(f6, <String, Object?>{'resposta': 'r', 'agora': 4});
  r = falarFluxoVoz(f6, <String, Object?>{'interrompido': true, 'motivo': 'usuário', 'agora': 5});
  assert(f6.estado == 'cancelado' && f6.canceladoMotivo == 'usuário');

  // cancelar
  final f7 = criarFluxoVoz();
  iniciarFluxoVoz(f7, <String, Object?>{'agora': 1});
  r = cancelarFluxoVoz(f7, <String, Object?>{'motivo': 'stop', 'agora': 2});
  assert(f7.estado == 'cancelado' && f7.canceladoMotivo == 'stop');

  // cancelar em ocioso não muda
  final f8 = criarFluxoVoz();
  r = cancelarFluxoVoz(f8, <String, Object?>{'agora': 1});
  assert(r['mudou'] == false && f8.estado == 'ocioso');

  // recuperar
  final f9 = criarFluxoVoz();
  iniciarFluxoVoz(f9, <String, Object?>{'agora': 1});
  cancelarFluxoVoz(f9, <String, Object?>{'agora': 2});
  r = recuperarFluxoVoz(f9, <String, Object?>{'agora': 3});
  assert(f9.estado == 'ocioso');

  // podeFalar
  final pr = podeFalarFluxoVoz(fluxo, <String, Object?>{'texto': ''});
  assert(pr['pode'] == false);
  final pr2 = podeFalarFluxoVoz(fluxo, <String, Object?>{'texto': 'oi', 'microfoneAberto': true});
  assert(pr2['pode'] == false);
  final pr3 = podeFalarFluxoVoz(fluxo, <String, Object?>{'texto': 'oi'});
  assert(pr3['pode'] == true);
  final pr4 = podeFalarFluxoVoz(fluxo, <String, Object?>{'texto': 'oi', 'politicaVoz': <String, Object?>{'rota': 'nenhuma'}});
  assert(pr4['pode'] == false);

  // retry
  final fr = criarFluxoVoz();
  var rr = retryFluxoVoz(fr, <String, Object?>{'maxTentativas': 3});
  assert(rr['podeRetentar'] == true && rr['atrasoMs'] == 500 && rr['tentativa'] == 1);
  fr.tentativas = 2;
  rr = retryFluxoVoz(fr, <String, Object?>{'maxTentativas': 3});
  assert(rr['podeRetentar'] == true && rr['atrasoMs'] == 2000);
  fr.tentativas = 3;
  rr = retryFluxoVoz(fr, <String, Object?>{'maxTentativas': 3});
  assert(rr['podeRetentar'] == false);

  // timeout
  final ft = criarFluxoVoz();
  iniciarFluxoVoz(ft, <String, Object?>{'agora': 1000});
  var rt = timeoutFluxoVoz(ft, <String, Object?>{'limiteMs': 5000, 'agora': 3000});
  assert(rt['expirado'] == false && rt['restanteMs'] == 3000);
  rt = timeoutFluxoVoz(ft, <String, Object?>{'limiteMs': 5000, 'agora': 7000});
  assert(rt['expirado'] == true && rt['restanteMs'] == 0);

  // resumo
  final res = resumoFluxoVoz(fluxo);
  assert(res['estado'] == 'ocioso');

  // historico
  assert(historicoFluxoVoz(fluxo) is List);

  // constantes
  assert(backoffBaseFluxoVoz == 500 && estadosFluxoVoz.length == 7);

  // transição inválida
  final fi = criarFluxoVoz();
  r = transcreverFluxoVoz(fi, <String, Object?>{'texto': 'x', 'agora': 1});
  assert(r['ok'] == false && r['motivo'] == 'estado-invalido');

  print('ok fluxo_voz');
}