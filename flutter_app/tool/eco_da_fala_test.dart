/// Teste do eco da fala — bloco 206 (Fase 3 do roteiro).
///
/// Roda com `dart run --enable-asserts tool/eco_da_fala_test.dart`; Dart puro,
/// sem emulador. Prende a regra: só a transição de captura fechada para aberta,
/// com o JARVIS falando, cala a fala.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/eco_da_fala.dart';

int verificacoes = 0;
int falhas = 0;

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

void main() {
  // ------------------------------------------------------- transição
  iguais(true, capturaAbriu(antesCapturando: false, capturando: true),
      'fechada para aberta é abertura');
  iguais(false, capturaAbriu(antesCapturando: true, capturando: true),
      'já aberta não abre de novo');
  iguais(false, capturaAbriu(antesCapturando: true, capturando: false),
      'fechar não é abertura');
  iguais(false, capturaAbriu(antesCapturando: false, capturando: false),
      'fechada continua fechada');

  // ---------------------------------------------------------- regra
  iguais(
    true,
    deveCalarFalaNaCaptura(
      falando: true,
      capturando: true,
      jaEstavaCapturando: false,
    ),
    'microfone reabre com o JARVIS falando: cala',
  );
  iguais(
    false,
    deveCalarFalaNaCaptura(
      falando: false,
      capturando: true,
      jaEstavaCapturando: false,
    ),
    'sem fala não há o que calar',
  );
  iguais(
    false,
    deveCalarFalaNaCaptura(
      falando: true,
      capturando: false,
      jaEstavaCapturando: false,
    ),
    'captura fechada não cala a fala',
  );
  iguais(
    false,
    deveCalarFalaNaCaptura(
      falando: true,
      capturando: true,
      jaEstavaCapturando: true,
    ),
    'captura já aberta não cala outra vez',
  );
  iguais(
    false,
    deveCalarFalaNaCaptura(
      falando: false,
      capturando: false,
      jaEstavaCapturando: true,
    ),
    'fechar a captura durante a fala não interrompe',
  );

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('eco da fala com $falhas falha(s)');
  }
  print('OK: eco da fala — $verificacoes verificações (transição de captura '
      'e regra de calar a fala).');
}
