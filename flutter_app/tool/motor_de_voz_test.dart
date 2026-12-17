/// Teste do motor de voz preferido — bloco 183 (roteiro, Fase 3).
///
/// Roda com `dart run tool/motor_de_voz_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/motor_de_voz.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

MotorDeVoz motor(String pacote, String rotulo, {bool? portugues}) =>
    MotorDeVoz(pacote: pacote, rotulo: rotulo, portugues: portugues);

void main() {
  // -------------------------------------------------- Google ou não
  exigir(motorEhGoogle(motorDoGoogle, ''), 'o pacote do Google é Google');
  exigir(
    motorEhGoogle('com.google.android.tts', 'Speech Services by Google'),
    'pacote com google e tts é Google',
  );
  exigir(
    motorEhGoogle('', 'Speech Services by Google'),
    'rótulo do Google é reconhecido pelo nome',
  );
  exigir(
    !motorEhGoogle('com.svox.pico', 'Pico TTS'),
    'motor do sistema não é Google',
  );
  exigir(!motorEhGoogle('', ''), 'vazio não é Google');
  exigir(
    !motorEhGoogle('org.voz.generica', 'Voz do aparelho'),
    'pacote com google fora de tts não é Google',
  );

  // -------------------------------------------------- leitura dos mapas
  final lido = MotorDeVoz.deMapa({
    'pacote': ' com.google.android.tts ',
    'rotulo': 'Speech Services by Google',
    'portugues': true,
  });
  exigir(lido != null, 'mapa com pacote vira motor');
  exigir(lido!.pacote == 'com.google.android.tts', 'pacote é aparado');
  exigir(lido.portugues == true, 'portugues verdadeiro é lido');
  exigir(lido.google, 'motor lido do Google é Google');
  exigir(lido.nome == 'Speech Services by Google', 'o nome usa o rótulo');

  final semRotulo = MotorDeVoz.deMapa({'pacote': 'com.svox.pico'});
  exigir(semRotulo != null && semRotulo.nome == 'com.svox.pico',
      'sem rótulo, o nome usa o pacote');
  exigir(semRotulo!.portugues == null,
      'portugues ausente é desconhecido, não falso');

  final portuguesFalso = MotorDeVoz.deMapa(
      {'pacote': 'com.svox.pico', 'rotulo': 'Pico', 'portugues': false});
  exigir(portuguesFalso!.portugues == false, 'portugues falso é lido');

  exigir(MotorDeVoz.deMapa({'pacote': '  '}) == null,
      'pacote vazio não vira motor');
  exigir(MotorDeVoz.deMapa('texto') == null, 'mapa inválido não vira motor');
  exigir(MotorDeVoz.deMapa(null) == null, 'nulo não vira motor');

  final lista = MotorDeVoz.listaDeMapas([
    {'pacote': 'com.svox.pico', 'rotulo': 'Pico'},
    {'pacote': 'com.svox.pico', 'rotulo': 'Pico repetido'},
    {'pacote': ''},
    'lixo',
    {'pacote': 'com.google.android.tts', 'rotulo': 'Google'},
  ]);
  exigir(lista.length == 2, 'lista sem pacote repetido e sem vazio');
  exigir(lista.first.pacote == 'com.svox.pico', 'a ordem do Android é mantida');
  exigir(MotorDeVoz.listaDeMapas(null).isEmpty,
      'lista ausente vira lista vazia');
  exigir(MotorDeVoz.listaDeMapas('texto').isEmpty,
      'lista inválida vira lista vazia');

  final pico = motor('com.svox.pico', 'Pico TTS', portugues: false);
  final google = motor(motorDoGoogle, 'Speech Services by Google',
      portugues: true);
  final outro = motor('org.voz.boa', 'Voz Boa', portugues: true);

  // -------------------------------------------------- escolha do motor
  final preferidoManda = escolherMotor(
    instalados: [google, pico],
    preferido: 'com.svox.pico',
    atual: motorDoGoogle,
  );
  exigir(preferidoManda.motor?.pacote == 'com.svox.pico',
      'o preferido instalado manda sobre o motor em uso');
  exigir(preferidoManda.doPreferido, 'preferido instalado marca doPreferido');
  exigir(!preferidoManda.preferidoAusente,
      'preferido instalado não marca ausente');

  final ausente = escolherMotor(
    instalados: [google, pico],
    preferido: 'com.nao.existe',
    atual: motorDoGoogle,
  );
  exigir(ausente.preferidoAusente, 'preferido não instalado marca ausente');
  exigir(ausente.motor?.pacote == motorDoGoogle,
      'preferido ausente usa o motor em uso');
  exigir(!ausente.doPreferido, 'preferido ausente não é do preferido');

  final semPreferido = escolherMotor(
    instalados: [google, pico],
    atual: 'com.svox.pico',
  );
  exigir(semPreferido.motor?.pacote == 'com.svox.pico',
      'sem preferido, o motor em uso fica');
  exigir(!semPreferido.doPreferido, 'sem preferido não é do preferido');

  final semAtual = escolherMotor(instalados: [google, outro]);
  exigir(semAtual.motor?.pacote == 'org.voz.boa',
      'sem atual, prefere o primeiro que não é Google');

  final soGoogle = escolherMotor(instalados: [google]);
  exigir(soGoogle.motor?.pacote == motorDoGoogle,
      'só Google instalado fica o Google');
  exigir(soGoogle.google, 'só Google marca google');
  exigir(soGoogle.temPortugues, 'portugues do motor em uso vale');

  final vazio = escolherMotor(instalados: const [], preferido: 'com.x');
  exigir(!vazio.temMotor, 'sem motor instalado a escolha fica vazia');
  exigir(vazio.preferidoAusente, 'sem motor e com preferido marca ausente');
  exigir(!vazio.google && !vazio.temPortugues && !vazio.semPortugues,
      'escolha vazia não afirma nada sobre o motor');

  final repetidos = escolherMotor(
    instalados: [pico, pico],
    preferido: 'com.svox.pico',
  );
  exigir(repetidos.motor?.pacote == 'com.svox.pico',
      'pacote repetido não atrapalha a escolha');

  // -------------------------------------------------- modo ULTRON
  final evito = escolherMotor(
    instalados: [google, pico],
    preferido: motorDoGoogle,
    evitarGoogle: true,
  );
  exigir(evito.motor?.pacote == 'com.svox.pico',
      'evitarGoogle troca o Google por outro instalado');
  exigir(evito.evitouGoogle, 'evitarGoogle marca evitouGoogle');
  exigir(!evito.doPreferido,
      'o Google preferido foi evitado, então não conta como do preferido');
  exigir(!evito.google, 'a escolha evitada não é Google');

  final evitoSoGoogle = escolherMotor(
    instalados: [google],
    evitarGoogle: true,
  );
  exigir(evitoSoGoogle.motor?.pacote == motorDoGoogle,
      'só Google: evita não tem com quem trocar');
  exigir(!evitoSoGoogle.evitouGoogle, 'só Google não marca evitouGoogle');
  exigir(evitoSoGoogle.google, 'só Google continua Google');

  final evitoSemGoogle = escolherMotor(
    instalados: [pico, outro],
    preferido: 'org.voz.boa',
    evitarGoogle: true,
  );
  exigir(evitoSemGoogle.motor?.pacote == 'org.voz.boa',
      'evitarGoogle não mexe quando o preferido não é Google');
  exigir(evitoSemGoogle.doPreferido && !evitoSemGoogle.evitouGoogle,
      'evitarGoogle sem Google mantém preferido');

  // -------------------------------------------------- avisos
  final googleJarvis = avisoDoMotor(
    escolherMotor(instalados: [google], atual: motorDoGoogle),
  );
  exigir(googleJarvis.contains('Google'),
      'aviso do Google cita o Google');
  exigir(googleJarvis.contains('JARVIS'),
      'aviso do Google cita o JARVIS');
  exigir(googleJarvis.contains('Ajustes'),
      'aviso do Google manda às Ajustes');

  final googleUltron = avisoDoMotor(
    escolherMotor(instalados: [google], atual: motorDoGoogle),
    ultron: true,
  );
  exigir(googleUltron.contains('ULTRON'),
      'aviso do ULTRON cita o ULTRON');
  exigir(googleUltron.contains('evita por padrão'),
      'aviso do ULTRON diz que ele evita o Google');
  exigir(googleUltron != googleJarvis,
      'o aviso do ULTRON não é o mesmo do JARVIS');

  final escolhidoGoogle = avisoDoMotor(
    escolherMotor(
      instalados: [google, pico],
      preferido: motorDoGoogle,
      atual: motorDoGoogle,
    ),
  );
  exigir(escolhidoGoogle.isEmpty,
      'Google escolhido de propósito nas Ajustes não recebe aviso');

  final ausenteAviso = avisoDoMotor(
    escolherMotor(
      instalados: [pico],
      preferido: 'com.nao.existe',
      atual: 'com.svox.pico',
    ),
  );
  exigir(ausenteAviso.contains('não está instalado'),
      'preferido ausente avisa que não está instalado');
  exigir(ausenteAviso.contains('Pico TTS'),
      'aviso do preferido ausente diz qual foi usado');

  final semPt = avisoDoMotor(
    escolherMotor(instalados: [pico], atual: 'com.svox.pico'),
  );
  exigir(semPt.contains('português do Brasil'),
      'sem português avisa que falta a voz pt-BR');
  exigir(semPt.contains('Pico TTS'),
      'sem português cita o motor');

  final desconhecidoPt = avisoDoMotor(escolherMotor(instalados: [
    motor('org.voz.boa', 'Voz Boa'),
  ], atual: 'org.voz.boa'));
  exigir(desconhecidoPt.isEmpty,
      'português desconhecido não vira aviso de falta');

  final bom = avisoDoMotor(escolherMotor(
    instalados: [outro],
    atual: 'org.voz.boa',
  ));
  exigir(bom.isEmpty, 'motor bom com português não tem aviso');

  final nenhum = avisoDoMotor(escolherMotor(instalados: const []));
  exigir(nenhum.contains('nenhum motor'),
      'sem motores instalados avisa que não há');
  exigir(!nenhum.contains('preferido'),
      'sem preferido não fala do preferido');

  final nenhumPreferido = avisoDoMotor(
      escolherMotor(instalados: const [], preferido: 'com.nao.existe'));
  exigir(nenhumPreferido.contains('motor preferido'),
      'sem motores e com preferido cita o preferido');

  // -------------------------------------------------- resumo
  final resumoPt = resumoDoMotor(escolherMotor(
    instalados: [google],
    atual: motorDoGoogle,
  ));
  exigir(resumoPt.contains('Speech Services by Google'),
      'resumo mostra o nome do motor');
  exigir(resumoPt.contains('português do Brasil'),
      'resumo mostra o português quando o Android confirmou');

  final resumoSemPt = resumoDoMotor(escolherMotor(
    instalados: [pico],
    atual: 'com.svox.pico',
  ));
  exigir(resumoSemPt.contains('motor do aparelho'),
      'resumo sem português confirmado não promete pt-BR');

  final resumoVazio = resumoDoMotor(escolherMotor(instalados: const []));
  exigir(resumoVazio.contains('Nenhum motor'),
      'resumo sem motores é honesto');

  // -------------------------------------------------- ULTRON na escolha
  final ultronSoGoogle = escolherMotor(
    instalados: [google],
    preferido: motorDoGoogle,
    atual: motorDoGoogle,
    evitarGoogle: true,
  );
  final avisoUltronSoGoogle = avisoDoMotor(ultronSoGoogle, ultron: true);
  exigir(avisoUltronSoGoogle.contains('ULTRON'),
      'no ULTRON, Google preferido que sobrou ainda gera aviso');
  exigir(avisoUltronSoGoogle.contains('evita por padrão'),
      'aviso do ULTRON com Google preferido lembra que ele evita o Google');
  exigir(
    avisoDoMotor(ultronSoGoogle).isEmpty,
    'fora do ULTRON, Google escolhido de propósito continua sem aviso',
  );

  final ultronTrocou = escolherMotor(
    instalados: [google, outro],
    preferido: motorDoGoogle,
    atual: motorDoGoogle,
    evitarGoogle: true,
  );
  exigir(ultronTrocou.motor?.pacote == 'org.voz.boa',
      'no ULTRON, o Google preferido é trocado pelo outro instalado');
  exigir(
    avisoDoMotor(ultronTrocou, ultron: true).isEmpty,
    'no ULTRON com motor não-Google em pt-BR não sobra aviso',
  );

  final ultronSemPreferido = escolherMotor(
    instalados: [google, pico, outro],
    atual: motorDoGoogle,
    evitarGoogle: true,
  );
  exigir(ultronSemPreferido.motor?.pacote == 'com.svox.pico',
      'no ULTRON sem preferido, evita o Google e pega o primeiro não-Google');
  exigir(ultronSemPreferido.evitouGoogle,
      'a troca no ULTRON marca evitouGoogle');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) {
    throw StateError('motor de voz: $falhas falha(s)');
  }
}
