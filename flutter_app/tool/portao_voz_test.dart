/// Testes puros do portão de voz — Fase 2, bloco 2D.
///
/// Blocos sintéticos (silêncio, fala, silêncio) exercitam o limiar adaptativo
/// sem microfone, sem Flutter e sem emulador:
/// `dart --packages=... --enable-asserts tool/portao_voz_test.dart`.
library;

import 'package:jarvis_nova/core/portao_voz.dart';

int falhas = 0;
int rodados = 0;

void exigir(bool condicao, String mensagem) {
  rodados++;
  if (!condicao) {
    falhas++;
    print('FALHA: $mensagem');
  }
}

/// Bloco com amplitude (0–32767) numa senoide simples; 100 ms a 16 kHz.
List<int> bloco(int amplitude, {int amostras = 1600, bool silencioDigital = false}) {
  if (silencioDigital || amplitude <= 0) return List<int>.filled(amostras, 0);
  // Onda quadrada basta: o RMS fica perto de amplitude / 32768.
  return List<int>.generate(amostras, (i) => (i % 2 == 0) ? amplitude : -amplitude);
}

void main() {
  // Silêncio inicial não abre o portão e conta silêncio.
  final portao = PortaoDeEnergia(taxa: 16000);
  exigir(!portao.abriu, 'portão começa fechado');
  exigir(portao.fechou, 'fechou() é verdadeiro no início');
  final quieto = bloco(40); // RMS ≈ 0,0012
  exigir(!portao.temFala(quieto), 'silêncio baixo não abre o portão');
  exigir(portao.fechou, 'portão segue fechado após silêncio');
  exigir(portao.silencioMs == 100, '100 ms de silêncio contados por bloco');
  exigir(portao.ruido >= PortaoDeEnergia.ruidoMinimo,
      'piso de ruído fica no mínimo ou acima');

  // Fala abre o portão e zera o silêncio.
  final fala = bloco(6000); // RMS ≈ 0,183
  exigir(portao.temFala(fala), 'speech acima de 3x o ruído abre o portão');
  exigir(portao.abriu, 'abriu fica verdadeiro durante a fala');
  exigir(portao.silencioMs == 0, 'fala zera o silêncio');

  // Silêncio depois da fala fecha e acumula silêncio.
  final silencio = bloco(40);
  exigir(!portao.temFala(silencio), 'silêncio depois da fala fecha o portão');
  exigir(portao.fechou, 'portão fecha no silêncio');
  exigir(portao.silencioMs == 100, 'silêncio acumulado depois da fala');
  for (var i = 0; i < 11; i++) {
    portao.temFala(silencio);
  }
  exigir(portao.silencioMs == 1200, '12 blocos = 1,2 s de silêncio');

  // Histerese: durante a fala, bloco mais fraco que a abertura continua aberto.
  final portao2 = PortaoDeEnergia(taxa: 16000);
  portao2.temFala(bloco(40)); // calibra ruído baixo
  exigir(portao2.temFala(bloco(6000)), 'fala forte abre');
  // RMS 0,012: abaixo da abertura (3x 0,006 = 0,018) mas acima do fechamento.
  final medio = bloco(400);
  exigir(portao2.temFala(medio),
      'portão aberto mantém fala acima do limiar de fechamento');
  exigir(portao2.abriu, 'histerese mantém o portão aberto');
  exigir(portao2.silencioMs == 0, 'histerese não conta silêncio');

  // Ruído de ambiente mais alto sobe o limiar (RMS adaptativo).
  final portaoRuidoso = PortaoDeEnergia(taxa: 16000);
  final ruidoAlto = bloco(260); // RMS ≈ 0,0079
  for (var i = 0; i < 60; i++) {
    portaoRuidoso.temFala(ruidoAlto);
  }
  final ruidoAprendido = portaoRuidoso.ruido;
  exigir(ruidoAprendido > PortaoDeEnergia.ruidoInicial,
      'piso de ruído aprende com o ambiente');
  exigir(ruidoAprendido <= PortaoDeEnergia.ruidoMaximo,
      'piso de ruído respeita o teto');
  // Fala que abriria no silêncio (RMS ≈ 0,021 ≈ 3,5x o ruído inicial) mas não
  // passa de 3x o ruído aprendido (~0,0079 * 3 = 0,0238) fica de fora.
  final portaoCalmo = PortaoDeEnergia(taxa: 16000);
  for (var i = 0; i < 60; i++) {
    portaoCalmo.temFala(bloco(40));
  }
  final meioRuido = bloco(600); // RMS ≈ 0,0183
  exigir(portaoRuidoso.temFala(meioRuido) == false,
      'ambiente barulhento exige mais para abrir');
  exigir(portaoCalmo.temFala(meioRuido) == true,
      'ambiente calmo abre com o mesmo bloco médio');

  // Reiniciar volta ao estado inicial.
  portao2.reiniciar();
  exigir(!portao2.abriu && portao2.silencioMs == 0 &&
          portao2.ruido == PortaoDeEnergia.ruidoInicial,
      'reiniciar devolve estado inicial');

  // Bloco vazio e taxa inválida não abrem nem quebram.
  final portao3 = PortaoDeEnergia(taxa: 16000);
  exigir(!portao3.temFala(const []), 'bloco vazio não abre');
  exigir(!PortaoDeEnergia(taxa: 0).temFala(bloco(6000)),
      'taxa inválida não abre');

  // Silêncio digital absoluto: o piso não desce abaixo do mínimo.
  final portao4 = PortaoDeEnergia(taxa: 16000);
  for (var i = 0; i < 20; i++) {
    portao4.temFala(bloco(0));
  }
  exigir(portao4.ruido >= PortaoDeEnergia.ruidoMinimo,
      'silêncio digital não derruba o ruído abaixo do mínimo');
  exigir(!portao4.abriu, 'silêncio digital não abre o portão');
  exigir(portao4.silencioMs == 2000, 'silêncio digital conta 2 s');

  if (falhas > 0) {
    print('\nportao_voz: $falhas falha(s) em $rodados verificações.');
    throw StateError('portao_voz_test falhou');
  }
  print('OK: portao_voz — limiar adaptativo, histerese e silêncio com blocos '
      'sintéticos ($rodados verificações).');
}
