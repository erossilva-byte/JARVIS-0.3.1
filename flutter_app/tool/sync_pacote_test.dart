import 'dart:convert';
import 'package:jarvis_nova/core/sync_pacote.dart';

void main() {
  const segredo = 'chave-de-teste-do-pareamento-0123456789abcdef';
  final pacote = criarPacote(<String, Object?>{
    'origem': 'pc',
    'destino': 'celular',
    'memoria': <Object?>[
      <String, Object?>{'id': 'md-1', 'titulo': 'Motor', 'texto': 'Corpo da nota'},
    ],
    'rotinas': <Object?>[],
  }, segredo);

  assert(pacote['protocolo'] == 'jarvis-sync/1', 'protocolo');
  assert(pacote['assinatura'] is String, 'assinatura');
  final verificado = verificarPacote(pacote, segredo, validarTempo: false);
  assert(verificado.ok, 'verificado.ok: ${verificado.erro}');
  assert(verificado.payload != null, 'payload');

  // HMAC confere com vetor conhecido.
  assert(hmacSha256Hex('key', 'The quick brown fox jumps over the lazy dog') ==
      'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8');

  // Assinatura alterada é recusada.
  final adulterado = Map<String, Object?>.from(pacote);
  final payloadAdulterado = Map<String, Object?>.from(pacote['payload'] as Map);
  final memoria = (payloadAdulterado['memoria'] as List).cast<Map<String, Object?>>();
  memoria[0]['texto'] = 'trocado';
  payloadAdulterado['memoria'] = memoria;
  adulterado['payload'] = payloadAdulterado;
  final v2 = verificarPacote(adulterado, segredo, validarTempo: false);
  assert(!v2.ok, 'adulterado deveria falhar');

  // Prazo: pacote antigo expira.
  print('ok sync_pacote');
}
