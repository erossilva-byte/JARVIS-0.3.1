import 'package:jarvis_nova/core/reciclagem_kws.dart';

void main() {
  final agora = DateTime(2026, 12, 27, 12);
  final oito = intervaloPadraoReciclagemKwsMs;

  // 1. Constantes.
  assert(intervaloPadraoReciclagemKwsMs == 8 * 60 * 1000);
  assert(intervaloMinReciclagemKwsMs == 60000);
  assert(intervaloMaxReciclagemKwsMs == 3600000);

  // 2. Desabilitado.
  var r = decidirReciclagemKws(agora, ultimaReciclagem: agora.subtract(const Duration(minutes: 10)), habilitado: false);
  assert(r.ok && !r.reciclar && r.motivo == 'desabilitado');
  assert(r.proximaEm == agora.subtract(const Duration(minutes: 10)).add(Duration(milliseconds: oito)));

  // 3. Primeira execução.
  r = decidirReciclagemKws(agora, ultimaReciclagem: null);
  assert(r.ok && !r.reciclar && r.motivo == 'primeira-execucao');
  assert(r.proximaEm == agora.add(Duration(milliseconds: oito)));
  assert(r.restanteMs == oito);

  // 4. Relógio anômalo.
  r = decidirReciclagemKws(agora, ultimaReciclagem: agora.add(const Duration(seconds: 1)));
  assert(r.motivo == 'relogio-anomalo' && !r.reciclar);
  assert(r.proximaEm == agora.add(Duration(milliseconds: oito)));

  // 5. Intervalo vencido.
  r = decidirReciclagemKws(agora, ultimaReciclagem: agora.subtract(Duration(milliseconds: oito)));
  assert(r.reciclar && r.motivo == 'intervalo-vencido' && r.restanteMs == 0);
  r = decidirReciclagemKws(agora, ultimaReciclagem: agora.subtract(Duration(milliseconds: oito + 1000)));
  assert(r.reciclar);

  // 6. Aguardando.
  r = decidirReciclagemKws(agora, ultimaReciclagem: agora.subtract(const Duration(minutes: 3)));
  assert(!r.reciclar && r.motivo == 'aguardando');
  assert(r.restanteMs == oito - 3 * 60 * 1000);
  assert(r.proximaEm == agora.subtract(const Duration(minutes: 3)).add(Duration(milliseconds: oito)));

  // 7. Intervalo customizado e clamp.
  r = decidirReciclagemKws(agora, ultimaReciclagem: agora.subtract(const Duration(minutes: 2)), intervaloMs: 5 * 60 * 1000);
  assert(r.intervaloMs == 5 * 60 * 1000);
  r = decidirReciclagemKws(agora, ultimaReciclagem: null, intervaloMs: 1000);
  assert(r.intervaloMs == intervaloMinReciclagemKwsMs);
  r = decidirReciclagemKws(agora, ultimaReciclagem: null, intervaloMs: 10 * 60 * 60 * 1000);
  assert(r.intervaloMs == intervaloMaxReciclagemKwsMs);

  // 8. Erros.
  assert(decidirReciclagemKws('ontem').ok == false);
  // ultimaReciclagem inválida via string não numérica
  assert(decidirReciclagemKws(agora, ultimaReciclagem: 'ontem').ok == false);

  // 9. Aceita DateTime.
  r = decidirReciclagemKws(agora, ultimaReciclagem: agora.subtract(Duration(milliseconds: oito)));
  assert(r.reciclar);

  // 10. tempoAteReciclagemKws.
  assert(tempoAteReciclagemKws(agora, ultimaReciclagem: agora.subtract(const Duration(minutes: 3))) == oito - 3 * 60 * 1000);
  assert(tempoAteReciclagemKws(agora, ultimaReciclagem: agora.subtract(Duration(milliseconds: oito))) == 0);
  assert(tempoAteReciclagemKws('ontem') == null);

  print('ok reciclagem_kws');
}
