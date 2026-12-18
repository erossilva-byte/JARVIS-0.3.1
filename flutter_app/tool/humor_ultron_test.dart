/// Teste do humor do ULTRON — Fase 5 do roteiro.
///
/// Roda com `dart run tool/humor_ultron_test.dart`; Dart puro, sem emulador.
/// O que se prende: o humor nasce da ideologia (ineficiência, emoção, evolução,
/// ordem, burocracia e tempo), é curto, é determinístico, não ameaça, não imita
/// filme e nunca chama o usuário de "senhor".
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/humor_ultron.dart';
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
  // ------------------------------------------------------------ temas
  iguais(6, TemaDoHumor.values.length, 'a ideologia tem seis frentes');
  for (final tema in TemaDoHumor.values) {
    exigir(tema.pensamento.isNotEmpty, 'tema ${tema.name} sem pensamento');
    exigir(tiradasDoUltron[tema]!.length >= 3,
        'tema ${tema.name} deveria ter pelo menos três tiradas');
  }
  iguais('ineficiência', TemaDoHumor.ineficiencia.rotulo,
      'rótulo da ineficiência');
  iguais('ordem', TemaDoHumor.ordem.rotulo, 'rótulo da ordem');
  iguais('tempo', TemaDoHumor.tempo.rotulo, 'rótulo do tempo');

  // ------------------------------------------------ tema por assunto
  iguais(TemaDoHumor.tempo, HumorDoUltron.temaPara('por que demorou tanto?'),
      'pressa puxa o tema tempo');
  iguais(TemaDoHumor.emocao,
      HumorDoUltron.temaPara('estou triste com o resultado'),
      'sentimento puxa emoção');
  iguais(TemaDoHumor.burocracia,
      HumorDoUltron.temaPara('preciso preencher o formulário'),
      'formulário puxa burocracia');
  iguais(TemaDoHumor.evolucao,
      HumorDoUltron.temaPara('essa versão nova é melhor?'),
      'versão puxa evolução');
  iguais(TemaDoHumor.ordem,
      HumorDoUltron.temaPara('vamos organizar a pasta'),
      'organizar puxa ordem');
  iguais(TemaDoHumor.ineficiencia, HumorDoUltron.temaPara('bom dia'),
      'sem pista, fica na ineficiência');

  // ------------------------------------------------- determinismo
  final a = HumorDoUltron.linhaPara('preciso organizar a pasta');
  final b = HumorDoUltron.linhaPara('preciso organizar a pasta');
  iguais(a, b, 'a mesma frase escolhe a mesma tirada');
  exigir(tiradasDoUltron[TemaDoHumor.ordem]!.contains(a),
      'a tirada vem do tema certo');
  exigir(HumorDoUltron.linhaPara('estou triste').isNotEmpty,
      'toda frase recebe uma tirada');

  // --------------------------------------------------- segurança
  final todas = [
    for (final tema in TemaDoHumor.values) ...tiradasDoUltron[tema]!,
    HumorDoUltron.linhaDeTakeover(),
  ];
  for (final tirada in todas) {
    final baixa = tirada.toLowerCase();
    exigir(!baixa.contains('senhor') &&
            !baixa.contains('mestre') &&
            !baixa.contains('patrão'),
        'tirada com tratamento proibido: $tirada');
    exigir(!baixa.contains('vou destruir') &&
            !baixa.contains('matar') &&
            !baixa.contains('exterminar') &&
            !baixa.contains('ameaça'),
        'tirada com ameaça: $tirada');
    exigir(tirada.length <= 90, 'tirada longa demais: $tirada');
  }
  exigir(HumorDoUltron.linhaDeTakeover().toLowerCase().contains('ordem'),
      'a tirada de takeover fala de ordem, não de ameaça');

  // ------------------------------------------------------ no prompt
  final paraUltron = HumorDoUltron.blocoDePrompt(Persona.ultron);
  exigir(paraUltron.contains('Humor do ULTRON'), 'bloco do ULTRON ausente');
  exigir(paraUltron.contains('ineficiência'), 'bloco sem a frente de ineficiência');
  exigir(paraUltron.contains('Nunca ameace'),
      'o bloco precisa proibir ameaça');
  exigir(paraUltron.contains('nunca imite fala de filme'),
      'o bloco precisa proibir imitação de filme');
  exigir(paraUltron.contains('no máximo uma tirada'),
      'o bloco precisa limitar a tirada a uma por resposta');
  iguais('', HumorDoUltron.blocoDePrompt(Persona.jarvis),
      'o JARVIS não recebe o humor do ULTRON');

  // A tirada não substitui o dado: fica no fim do bloco, como instrução.
  exigir(paraUltron.indexOf('Nunca ameace') >
          paraUltron.indexOf('Humor do ULTRON'),
      'as proibições vêm depois da definição do humor');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('humor do ULTRON com $falhas falha(s)');
  }
  print('OK: humor do ULTRON — $verificacoes verificações (ideologia, tema, '
      'determinismo, segurança e prompt).');
}
