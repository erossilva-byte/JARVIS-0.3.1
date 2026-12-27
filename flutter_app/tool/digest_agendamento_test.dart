import 'package:jarvis_nova/core/digest_memoria.dart';

void main() {
  final dia = DateTime(2026, 12, 27, 23, 30);
  final manha = DateTime(2026, 12, 27, 3);
  final tarde = DateTime(2026, 12, 27, 15);

  // 1. Constantes.
  assert(horaInicioDigest == 22);
  assert(horaFimDigest == 6);

  // 2. naJanelaDigest.
  assert(naJanelaDigest(dia));
  assert(naJanelaDigest(manha));
  assert(!naJanelaDigest(tarde));
  assert(naJanelaDigest(tarde, horaInicio: 14, horaFim: 16));

  // 3. deveRodarDigest.
  var r = deveRodarDigest(dia, ultimaExecucao: null);
  assert(r.ok && r.rodar && r.motivo == 'primeira-execucao');

  r = deveRodarDigest(tarde, ultimaExecucao: null);
  assert(!r.rodar && r.motivo == 'fora-da-janela');

  final hoje = dia.subtract(const Duration(seconds: 1));
  r = deveRodarDigest(dia, ultimaExecucao: hoje);
  assert(!r.rodar && r.motivo == 'ja-rodou-hoje');

  final ontem = DateTime(2026, 12, 26, 23, 30);
  r = deveRodarDigest(dia, ultimaExecucao: ontem);
  assert(r.rodar && r.motivo == 'janela-e-novo-dia');
  assert(!r.mesmoDia);

  r = deveRodarDigest(dia, ultimaExecucao: hoje);
  assert(r.mesmoDia);

  // 4. Aceita DateTime nulo (usa now) — apenas não quebra.
  final r2 = deveRodarDigest(null);
  assert(r2.ok);

  print('ok digest_agendamento');
}
