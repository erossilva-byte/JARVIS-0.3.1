/// Teste do ambiente da pílula — bloco 195.
///
/// Roda com `dart run --enable-asserts tool/ambiente_da_pilula_test.dart`; Dart
/// puro. Prende: leitura de tela bloqueada, app em foco e microfone/câmera em
/// uso; o que a pílula faz com cada um (esconder, indicador de privacidade); e
/// o reenvio do retrato quando o ambiente muda.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/ambiente_da_pilula.dart';
import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/core/leitura_da_pilula.dart';
import 'package:jarvis_nova/core/pilula_viva.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

void main() {
  // ------------------------------------------------------------- deMapa
  final vazio = AmbienteDaPilula.deMapa(null);
  exigir(!vazio.telaBloqueada, 'sem mapa a tela não está bloqueada');
  iguais('', vazio.appEmFoco, 'sem mapa não há app em foco');
  exigir(!vazio.microfoneEmUso && !vazio.cameraEmUso,
      'sem mapa não há indicador de privacidade');
  exigir(!vazio.privacidadeDisponivel,
      'sem mapa a vigilância de privacidade não está disponível');
  exigir(!AmbienteDaPilula.deMapa('texto').telaBloqueada,
      'mapa inválido cai no neutro');

  final ambiente = AmbienteDaPilula.deMapa(const {
    'telaBloqueada': true,
    'appEmFoco': 'com.google.android.youtube',
    'microfoneEmUso': true,
    'cameraEmUso': false,
    'privacidadeDisponivel': true,
  });
  exigir(ambiente.telaBloqueada, 'tela bloqueada vem do Android');
  iguais('com.google.android.youtube', ambiente.appEmFoco,
      'app em foco vem do Android');
  exigir(ambiente.microfoneEmUso, 'microfone em uso vem do Android');
  exigir(!ambiente.cameraEmUso, 'câmera parada vem do Android');
  exigir(ambiente.privacidadeDisponivel,
      'disponibilidade do indicador vem do Android');

  final volta = AmbienteDaPilula.deMapa(ambiente.paraMapa());
  exigir(volta.telaBloqueada && volta.microfoneEmUso,
      'paraMapa e deMapa preservam o ambiente');
  iguais(ambiente.appEmFoco, volta.appEmFoco, 'pacote preservado no mapa');
  final comEspaco = AmbienteDaPilula.deMapa(const {
    'appEmFoco': '  com.netflix.mediaclient  ',
  });
  iguais('com.netflix.mediaclient', comEspaco.appEmFoco,
      'pacote em foco é limpo dos espaços');

  // ------------------------------------------------ leitura da pílula
  final lido = LeituraDaPilula.deFontes(ambiente: ambiente);
  exigir(lido.telaBloqueada, 'tela bloqueada entra na leitura');
  iguais('com.google.android.youtube', lido.appEmFoco,
      'app em foco entra na leitura');
  exigir(lido.microfoneEmUso, 'microfone em uso entra na leitura');
  exigir(!lido.cameraEmUso, 'câmera em uso entra na leitura');
  exigir(lido.bateria == null, 'ambiente não inventa bateria');

  final semAmbiente = LeituraDaPilula.deFontes();
  exigir(!semAmbiente.telaBloqueada && !semAmbiente.microfoneEmUso,
      'sem ambiente a leitura continua neutra');
  iguais('', semAmbiente.appEmFoco, 'sem ambiente não há pacote');

  // --------------------------------------------- regras de convivência
  final bloqueada = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    telaBloqueada: true,
  );
  exigir(!bloqueada.visibilidade.visivel,
      'tela bloqueada esconde a pílula');
  iguais(RegrasDaIlha.motivoTelaBloqueada, bloqueada.paraMapa()['motivo'],
      'motivo é tela bloqueada');
  iguais(false, bloqueada.paraMapa()['visivel'],
      'retrato de tela bloqueada vai invisível');

  final video = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    appEmFoco: 'com.google.android.youtube',
  );
  exigir(!video.visibilidade.visivel, 'app de vídeo esconde a pílula');
  iguais(RegrasDaIlha.motivoVideoOuJogo, video.paraMapa()['motivo'],
      'motivo é vídeo ou jogo');

  final normal = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    appEmFoco: 'com.whatsapp',
  );
  exigir(normal.visibilidade.visivel, 'app comum mantém a pílula visível');

  // ---------------------------------------- indicador de privacidade
  final microfone = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    microfoneEmUso: true,
  );
  iguais('microfone em uso', microfone.privacidadeTexto,
      'microfone em uso aparece no indicador');
  exigir(microfone.linhasDoPainel.contains('microfone em uso'),
      'painel expandido mostra o microfone em uso');

  final camera = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    cameraEmUso: true,
  );
  iguais('câmera em uso', camera.privacidadeTexto,
      'câmera em uso aparece no indicador');

  final ambos = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    microfoneEmUso: true,
    cameraEmUso: true,
  );
  iguais('microfone e câmera em uso', ambos.privacidadeTexto,
      'os dois em uso aparecem juntos');

  final quieto = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
  );
  iguais('', quieto.privacidadeTexto, 'sem uso não há indicador');
  exigir(!quieto.linhasDoPainel.contains('microfone em uso'),
      'painel sem privacidade não ganha linha');

  // ---------------------------------------------------- mudou reenvia
  exigir(PilulaViva.mudou(quieto, microfone),
      'indicador de privacidade novo precisa reenviar o retrato');
  exigir(PilulaViva.mudou(quieto, bloqueada),
      'tela bloqueada precisa reenviar o retrato');
  exigir(PilulaViva.mudou(quieto, video),
      'app em vídeo precisa reenviar o retrato');
  exigir(!PilulaViva.mudou(quieto, normal),
      'app comum não muda o retrato');
  exigir(!PilulaViva.mudou(quieto,
          PilulaViva.montar(agora: DateTime(2026, 12, 15, 14, 32))),
      'ambiente igual não gasta a ponte');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('ambiente da pílula com $falhas falha(s)');
  }
  print('OK: ambiente da pílula — $verificacoes verificações (tela bloqueada, '
      'app em foco, privacidade e reenvio).');
}
