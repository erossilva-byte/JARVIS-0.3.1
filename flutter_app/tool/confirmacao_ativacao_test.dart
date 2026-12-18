/// Teste da confirmação sonora da ativação — bloco 160.
///
/// Roda com `dart run tool/confirmacao_ativacao_test.dart`; Dart puro.
/// Prende: desenhos distintos por persona, duração curta o bastante para não
/// atrasar a escuta, toques válidos e descrição honesta.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/confirmacao_ativacao.dart';
import 'package:jarvis_nova/core/persona.dart';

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
  // ------------------------------------------------------------ desenhos
  iguais(2, ConfirmacaoDaAtivacao.toques(Persona.jarvis),
      'o JARVIS faz dois bipes');
  iguais(1, ConfirmacaoDaAtivacao.toques(Persona.ultron),
      'o ULTRON faz um toque só');
  exigir(ConfirmacaoDaAtivacao.distintas(),
      'as confirmações precisam ser diferentes entre as personas');

  iguais('beep', ConfirmacaoDaAtivacao.de(Persona.jarvis).first.perfil,
      'o JARVIS usa bipe');
  iguais('alerta', ConfirmacaoDaAtivacao.de(Persona.ultron).first.perfil,
      'o ULTRON usa alerta');
  exigir(ConfirmacaoDaAtivacao.de(Persona.jarvis).first.pausaDepoisMs > 0,
      'o primeiro bipe do JARVIS precisa de pausa antes do segundo');
  iguais(0, ConfirmacaoDaAtivacao.de(Persona.ultron).first.pausaDepoisMs,
      'o ULTRON não repete, então não tem pausa');

  // ---------------------------------------------------------- duração
  iguais(220, ConfirmacaoDaAtivacao.duracaoTotal(Persona.jarvis),
      'JARVIS: 70 + 80 de pausa + 70');
  iguais(110, ConfirmacaoDaAtivacao.duracaoTotal(Persona.ultron),
      'ULTRON: um toque de 110 ms');
  exigir(ConfirmacaoDaAtivacao.cabeNoTempo(Persona.jarvis),
      'a confirmação do JARVIS não pode atrasar a escuta');
  exigir(ConfirmacaoDaAtivacao.cabeNoTempo(Persona.ultron),
      'a confirmação do ULTRON não pode atrasar a escuta');
  exigir(ConfirmacaoDaAtivacao.duracaoTotal(Persona.ultron) <
          ConfirmacaoDaAtivacao.duracaoTotal(Persona.jarvis),
      'o ULTRON é mais seco: menos tempo que o JARVIS');

  // ---------------------------------------------------------- validade
  for (final persona in Persona.values) {
    for (final tom in ConfirmacaoDaAtivacao.de(persona)) {
      exigir(tom.valido, 'toque inválido em ${persona.name}');
      exigir(tom.duracaoMs <= 200,
          'toque longo demais em ${persona.name}: ${tom.duracaoMs} ms');
    }
  }

  // -------------------------------------------------------- descrição
  final jarvis = ConfirmacaoDaAtivacao.descricao(Persona.jarvis);
  final ultron = ConfirmacaoDaAtivacao.descricao(Persona.ultron);
  exigir(jarvis.contains('dois bipes'), 'a descrição do JARVIS conta os bipes');
  exigir(ultron.contains('um toque'), 'a descrição do ULTRON conta um toque');
  exigir(jarvis != ultron, 'as descrições precisam ser diferentes');
  exigir(!ultron.toLowerCase().contains('senhor'),
      'a confirmação não fala tratamento proibido');

  // ------------------------------------------------------------ estável
  iguais(ConfirmacaoDaAtivacao.duracaoTotal(Persona.ultron),
      ConfirmacaoDaAtivacao.duracaoTotal(Persona.ultron),
      'o desenho é fixo, não sorteado');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('confirmação da ativação com $falhas falha(s)');
  }
  print('OK: confirmação da ativação — $verificacoes verificações (desenhos, '
      'duração, validade e descrição).');
}
