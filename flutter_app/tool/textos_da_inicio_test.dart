// Teste puro do Bloco 188 — a tela inicial e o menu falam a persona.
//
// Roda sem Flutter: `dart run --enable-asserts tool/textos_da_inicio_test.dart`.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/textos_da_inicio.dart';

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
  final jarvis = TextosDaInicio.de(Persona.jarvis.textos);
  final ultron = TextosDaInicio.de(Persona.ultron.textos);

  // JARVIS: os textos antigos continuam iguais.
  exigir(jarvis.tituloBarra == 'J.A.R.V.I.S. NOVA', 'barra do JARVIS');
  exigir(jarvis.subtituloBarra == 'ASSISTENTE PESSOAL',
      'subtítulo do JARVIS vem de Persona.textos');
  exigir(jarvis.tituloMenu == 'J.A.R.V.I.S. Nova', 'menu do JARVIS');
  exigir(jarvis.rotuloMenu == 'COMMAND CENTER', 'rótulo do menu do JARVIS');
  exigir(
      jarvis.avisoMudo ==
          'JARVIS MUDO · microfone desligado e fala interrompida',
      'faixa de mudo do JARVIS');
  exigir(
      jarvis.avisoAtivo == 'JARVIS ATIVO · microfone aberto, pode falar',
      'faixa de ativo do JARVIS');

  // ULTRON: tudo troca junto com a persona.
  exigir(ultron.tituloBarra == 'ULTRON', 'barra do ULTRON');
  exigir(ultron.subtituloBarra == 'CONTROLE ASSUMIDO',
      'subtítulo do ULTRON');
  exigir(ultron.tituloMenu == 'ULTRON', 'menu do ULTRON');
  exigir(ultron.rotuloMenu == 'CONTROLE ULTRON', 'rótulo do menu do ULTRON');
  exigir(
      ultron.avisoMudo ==
          'ULTRON MUDO · microfone desligado e fala interrompida',
      'faixa de mudo do ULTRON');
  exigir(
      ultron.avisoAtivo == 'ULTRON ATIVO · microfone aberto, pode falar',
      'faixa de ativo do ULTRON');

  // Nenhum texto vazio e nenhuma menção cruzada.
  for (final textos in [jarvis, ultron]) {
    for (final entrada in textos.paraMapa().entries) {
      exigir(entrada.value.trim().isNotEmpty,
          'texto vazio em ${entrada.key}');
    }
  }
  exigir(!ultron.paraMapa().values.any((t) => t.contains('JARVIS')),
      'ULTRON não menciona o JARVIS nos textos da tela inicial');
  exigir(!jarvis.paraMapa().values.any((t) => t.contains('ULTRON')),
      'JARVIS não menciona o ULTRON nos textos da tela inicial');

  // O mapa tem as seis chaves usadas pela tela e pelo menu.
  for (final chave in [
    'tituloBarra',
    'subtituloBarra',
    'tituloMenu',
    'rotuloMenu',
    'avisoMudo',
    'avisoAtivo',
  ]) {
    exigir(jarvis.paraMapa().containsKey(chave), 'mapa sem «$chave»');
  }

  // A persona em vigor manda.
  PersonaAtiva.definir(Persona.jarvis);
  exigir(TextosDaInicio.atual.tituloBarra == 'J.A.R.V.I.S. NOVA',
      'persona em vigor JARVIS na barra');
  PersonaAtiva.definir(Persona.ultron);
  exigir(TextosDaInicio.atual.tituloMenu == 'ULTRON',
      'persona em vigor ULTRON no menu');
  exigir(TextosDaInicio.atual.avisoAtivo.startsWith('ULTRON ATIVO'),
      'persona em vigor ULTRON na faixa de ativo');
  PersonaAtiva.definir(Persona.jarvis);

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) throw StateError('$falhas falha(s) no teste puro');
}
