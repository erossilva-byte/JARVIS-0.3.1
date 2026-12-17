// Teste puro do Bloco 189 — telas de ajustes, módulos, bloqueio e tarefas
// falam a persona em vigor.
//
// Roda sem Flutter: `dart run --enable-asserts tool/textos_das_telas_test.dart`.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/textos_das_telas.dart';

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
  final jarvis = TextosDasTelas.daPersona(Persona.jarvis);
  final ultron = TextosDasTelas.daPersona(Persona.ultron);

  // JARVIS: os textos antigos continuam iguais.
  exigir(jarvis.capacidadesTitulo == 'Capacidades do J.A.R.V.I.S.',
      'módulos do JARVIS');
  exigir(jarvis.personalidadeTitulo == 'COMO O J.A.R.V.I.S. FALA',
      'personalidade do JARVIS');
  exigir(jarvis.bloqueioTitulo == 'J.A.R.V.I.S. BLOQUEADO',
      'bloqueio do JARVIS');
  exigir(jarvis.visitaTitulo == 'J.A.R.V.I.S.', 'visita do JARVIS');
  exigir(jarvis.tarefaPrefixo == 'JARVIS · ', 'tarefa do JARVIS');
  exigir(
      jarvis.envioSemToqueLigado.startsWith('Ligado. Depois de abrir a conversa'),
      'envio sem toque ligado do JARVIS');
  exigir(jarvis.envioSemToqueLigado.contains('o JARVIS toca no botão Enviar'),
      'envio sem toque diz quem toca no JARVIS');
  exigir(jarvis.envioSemToqueDesligado.contains('O JARVIS abre a conversa'),
      'envio sem toque desligado do JARVIS');
  exigir(jarvis.limiteAcessibilidade.contains('o JARVIS diz que não encontrou'),
      'limite de acessibilidade do JARVIS');

  // ULTRON: tudo troca junto com a persona.
  exigir(ultron.capacidadesTitulo == 'Capacidades do ULTRON', 'módulos do ULTRON');
  exigir(ultron.personalidadeTitulo == 'COMO O ULTRON FALA',
      'personalidade do ULTRON');
  exigir(ultron.bloqueioTitulo == 'ULTRON BLOQUEADO', 'bloqueio do ULTRON');
  exigir(ultron.visitaTitulo == 'ULTRON', 'visita do ULTRON');
  exigir(ultron.tarefaPrefixo == 'ULTRON · ', 'tarefa do ULTRON');
  exigir(ultron.envioSemToqueLigado.contains('o ULTRON toca no botão Enviar'),
      'envio sem toque diz quem toca no ULTRON');
  exigir(ultron.envioSemToqueDesligado.contains('O ULTRON abre a conversa'),
      'envio sem toque desligado do ULTRON');
  exigir(ultron.limiteAcessibilidade.contains('o ULTRON diz que não encontrou'),
      'limite de acessibilidade do ULTRON');

  // Nenhum texto vazio e nenhuma menção cruzada.
  for (final textos in [jarvis, ultron]) {
    for (final entrada in textos.paraMapa().entries) {
      exigir(entrada.value.trim().isNotEmpty, 'texto vazio em ${entrada.key}');
    }
  }
  exigir(!ultron.paraMapa().values.any((t) => t.contains('JARVIS')),
      'ULTRON não menciona o JARVIS nas telas');
  exigir(!jarvis.paraMapa().values.any((t) => t.contains('ULTRON')),
      'JARVIS não menciona o ULTRON nas telas');

  // O mapa tem as oito chaves usadas pelas telas.
  for (final chave in [
    'capacidadesTitulo',
    'personalidadeTitulo',
    'bloqueioTitulo',
    'visitaTitulo',
    'tarefaPrefixo',
    'envioSemToqueLigado',
    'envioSemToqueDesligado',
    'limiteAcessibilidade',
  ]) {
    exigir(jarvis.paraMapa().containsKey(chave), 'mapa sem «$chave»');
  }

  // A persona em vigor manda.
  PersonaAtiva.definir(Persona.jarvis);
  exigir(TextosDasTelas.atual.bloqueioTitulo == 'J.A.R.V.I.S. BLOQUEADO',
      'persona em vigor JARVIS no bloqueio');
  PersonaAtiva.definir(Persona.ultron);
  exigir(TextosDasTelas.atual.bloqueioTitulo == 'ULTRON BLOQUEADO',
      'persona em vigor ULTRON no bloqueio');
  exigir(TextosDasTelas.atual.tarefaPrefixo == 'ULTRON · ',
      'persona em vigor ULTRON na tarefa');
  PersonaAtiva.definir(Persona.jarvis);

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) throw StateError('$falhas falha(s) no teste puro');
}
