// Teste puro do Bloco 187 — a conversa e o título do app falam a persona.
//
// Roda sem Flutter: `dart run --enable-asserts tool/textos_da_conversa_test.dart`.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/textos_da_conversa.dart';

int verificacoes = 0;
int falhas = 0;

void exigir(bool condicao, String motivo) {
  verificacoes++;
  if (!condicao) {
    falhas++;
    print('FALHA: $motivo');
  }
}

void main() {
  final jarvis = TextosDaConversa.de(Persona.jarvis.textos);
  final ultron = TextosDaConversa.de(Persona.ultron.textos);

  // JARVIS: os textos antigos continuam iguais.
  exigir(jarvis.tituloApp == 'J.A.R.V.I.S. Nova', 'título do app no JARVIS');
  exigir(jarvis.autorAssistente == 'JARVIS',
      'autor da resposta no JARVIS');
  exigir(jarvis.processando == 'JARVIS está processando…',
      'aviso de processamento do JARVIS');
  exigir(jarvis.placeholder == 'Fale ou escreva o pedido…',
      'dica do campo no JARVIS');

  // ULTRON: tudo troca junto com a persona.
  exigir(ultron.tituloApp == 'ULTRON', 'título do app no ULTRON');
  exigir(ultron.autorAssistente == 'ULTRON', 'autor da resposta no ULTRON');
  exigir(ultron.processando == 'ULTRON está processando…',
      'aviso de processamento do ULTRON');
  exigir(ultron.placeholder == 'Diga o comando.',
      'dica do campo no ULTRON');

  // Nenhum texto vazio e nenhuma menção cruzada.
  for (final textos in [jarvis, ultron]) {
    for (final entrada in textos.paraMapa().entries) {
      exigir(entrada.value.trim().isNotEmpty,
          'texto vazio em ${entrada.key}');
    }
  }
  exigir(!ultron.paraMapa().values.any((t) => t.contains('JARVIS')),
      'ULTRON não menciona o JARVIS nos textos da conversa');
  exigir(!jarvis.paraMapa().values.any((t) => t.contains('ULTRON')),
      'JARVIS não menciona o ULTRON nos textos da conversa');

  // O autor do compartilhamento é o rótulo curto, não o nome comprido.
  exigir(!jarvis.autorAssistente.contains('.'), 'autor do JARVIS é curto');
  exigir(jarvis.autorAssistente != jarvis.tituloApp,
      'autor curto difere do título do app');

  // O mapa tem todas as chaves que a tela usa.
  for (final chave in [
    'tituloApp',
    'autorAssistente',
    'processando',
    'placeholder',
  ]) {
    exigir(jarvis.paraMapa().containsKey(chave), 'mapa sem «$chave»');
  }

  // A persona em vigor manda: trocar a persona troca os textos.
  PersonaAtiva.definir(Persona.jarvis);
  exigir(TextosDaConversa.atual.tituloApp == 'J.A.R.V.I.S. Nova',
      'persona em vigor JARVIS no título');
  PersonaAtiva.definir(Persona.ultron);
  exigir(TextosDaConversa.atual.tituloApp == 'ULTRON',
      'persona em vigor ULTRON no título');
  exigir(TextosDaConversa.atual.placeholder == 'Diga o comando.',
      'persona em vigor ULTRON na dica do campo');
  PersonaAtiva.definir(Persona.jarvis);

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) throw StateError('$falhas falha(s) no teste puro');
}
