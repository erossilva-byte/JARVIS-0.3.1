// ignore_for_file: avoid_print

import 'dart:io';

import '../lib/core/timbre_voz.dart';

int okCount = 0;
int falhas = 0;

void ok(String nome, bool cond, [Object? detalhe]) {
  if (cond) {
    okCount++;
  } else {
    falhas++;
    print('FALHA: $nome${detalhe != null ? ' -> $detalhe' : ''}');
  }
}

const vozes = <VozNeuralTimbre>[
  VozNeuralTimbre(id: 'br-f-ana', nome: 'Ana', sexo: 'feminino', regiao: 'pt-BR', qualidade: 4, instalada: false),
  VozNeuralTimbre(id: 'br-m-bruno', nome: 'Bruno', sexo: 'masculino', regiao: 'pt-BR', qualidade: 3, instalada: true),
  VozNeuralTimbre(id: 'pt-f-clara', nome: 'Clara', sexo: 'feminino', regiao: 'pt-PT', qualidade: 5, instalada: true),
  VozNeuralTimbre(id: 'us-f-emma', nome: 'Emma', sexo: 'feminino', regiao: 'en-US', qualidade: 5, instalada: true),
  VozNeuralTimbre(id: 'br-n-neutra', nome: 'Neutra', sexo: 'neutro', regiao: 'pt-BR', qualidade: 2, instalada: true),
];

void main() {
  // 1. Catálogo vazio.
  final vazio = escolherTimbreNeural(const []);
  ok('catálogo vazio não escolhe voz', vazio.ok == false && vazio.voz == null && vazio.erro.isEmpty, vazio);
  ok('catálogo vazio explica o motivo', vazio.motivo == 'Nenhuma voz neural disponível.', vazio.motivo);
  ok('texto do catálogo vazio é honesto', textoEscolhaTimbreNeural(vazio).contains('Nenhuma voz neural disponível'));

  // 2. Preferência inválida.
  final sexoRuim = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'alienígena'));
  ok('sexo desconhecido é recusado', sexoRuim.ok == false && sexoRuim.erro.contains('sexo desconhecido'), sexoRuim.erro);
  ok('preferência inválida explica o motivo', sexoRuim.motivo.startsWith('Preferência inválida:'), sexoRuim.motivo);
  ok('texto de sexo inválido devolve o motivo', textoEscolhaTimbreNeural(sexoRuim) == sexoRuim.motivo);
  final regiaoRuim = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(regiao: 'português'));
  ok('região inválida é recusada', regiaoRuim.ok == false && regiaoRuim.erro.contains('região inválida'), regiaoRuim.erro);
  final qualRuim = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(qualidade: 6));
  ok('qualidade fora de 1 a 5 é recusada', qualRuim.ok == false && qualRuim.erro.contains('qualidade fora de 1 a 5'), qualRuim.erro);
  final qualBaixa = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(qualidade: 0));
  ok('qualidade zero é recusada', qualBaixa.ok == false && qualBaixa.erro.contains('qualidade'), qualBaixa.erro);
  final variosErros = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'x', regiao: '??', qualidade: 9));
  ok('vários erros aparecem juntos', variosErros.erro.split(';').length == 3, variosErros.erro);

  // 3. Escolha completa: sexo, região e qualidade atendidos.
  final escolha = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'feminino', regiao: 'pt-BR', qualidade: 3));
  ok('escolhe voz que atende tudo', escolha.ok && escolha.voz != null && escolha.voz!.id == 'br-f-ana', escolha.voz?.id);
  ok('marca sexo, região e qualidade atendidos', escolha.atendeuSexo && escolha.atendeuRegiao && escolha.atendeuQualidade, escolha.motivo);
  ok('voz não instalada pede download', escolha.precisaBaixar == true, escolha.precisaBaixar);
  ok('motivo diz que atendeu a preferência', escolha.motivo.contains('atender à preferência'), escolha.motivo);
  ok('motivo avisa que precisa baixar', escolha.motivo.contains('baixada no aparelho'), escolha.motivo);
  ok('texto da escolha é o motivo', textoEscolhaTimbreNeural(escolha) == escolha.motivo);

  // 4. Voz instalada ganha quando atende a preferência.
  final instalada = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'masculino', regiao: 'pt-BR'));
  ok('escolhe a voz masculina instalada', instalada.ok && instalada.voz!.id == 'br-m-bruno' && instalada.precisaBaixar == false, instalada.voz?.id);
  ok('sem qualidade pedida não cobra qualidade', instalada.atendeuQualidade == true && !instalada.motivo.contains('baixada'), instalada.motivo);

  // 5. Sexo pedido pesa mais que voz instalada de outro sexo.
  final feminina = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'f', regiao: 'pt-BR'));
  ok('sexo pedido vence voz instalada de outro sexo', feminina.ok && feminina.voz!.id == 'br-f-ana', feminina.voz?.id);
  ok('voz feminina não instalada é marcada para baixar', feminina.precisaBaixar == true);
  final masculina = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'M', regiao: 'pt-BR'));
  ok('masculino com M maiúsculo é aceito', masculina.ok && masculina.voz!.id == 'br-m-bruno', masculina.voz?.id);
  final neutra = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'neutra', regiao: 'pt-BR'));
  ok('neutra é aceita e acha a voz neutra', neutra.ok && neutra.voz!.id == 'br-n-neutra', neutra.voz?.id);
  final femininaAcento = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'FEMININA'));
  ok('sexo com acento e maiúscula é normalizado', femininaAcento.ok && femininaAcento.voz!.sexo == 'feminino', femininaAcento.voz?.id);

  // 6. Região exata pesa mais que instalada de outra região (mesmo idioma).
  final ptBrFem = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'feminino', regiao: 'pt-br'));
  ok('região em minúscula é aceita', ptBrFem.ok && ptBrFem.voz!.id == 'br-f-ana' && ptBrFem.atendeuRegiao, ptBrFem.voz?.id);

  // 7. Sem voz na região exata, mas no mesmo idioma: escolhe e diz a verdade.
  final soPtPt = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'pt-m-joao', nome: 'João', sexo: 'masculino', regiao: 'pt-PT', qualidade: 4, instalada: true),
  ];
  final fallbackRegiao = escolherTimbreNeural(soPtPt, preferencia: const PreferenciaTimbreNeural(sexo: 'masculino', regiao: 'pt-BR'));
  ok('mesmo idioma é usado quando a região falta', fallbackRegiao.ok && fallbackRegiao.voz!.id == 'pt-m-joao', fallbackRegiao.voz?.id);
  ok('fallback de região é marcado como não atendido', fallbackRegiao.atendeuRegiao == false, fallbackRegiao.atendeuRegiao);
  ok('fallback de região explica no motivo', fallbackRegiao.motivo.contains('pt-BR') && fallbackRegiao.motivo.contains('mesmo idioma'), fallbackRegiao.motivo);
  final semRegiaoNaVoz = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'x', nome: 'X', sexo: 'feminino', qualidade: 3, instalada: true),
  ];
  final fallbackSemRegiao = escolherTimbreNeural(semRegiaoNaVoz, preferencia: const PreferenciaTimbreNeural(regiao: 'pt-BR'));
  ok('voz sem região entra como mesmo idioma', fallbackSemRegiao.ok && fallbackSemRegiao.atendeuRegiao == false, fallbackSemRegiao.motivo);
  ok('voz sem região é descrita honestamente', fallbackSemRegiao.motivo.contains('sem região informada'), fallbackSemRegiao.motivo);

  // 8. Só voz de outro idioma: não adivinha.
  final soIngles = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'us-f-emma', nome: 'Emma', sexo: 'feminino', regiao: 'en-US', qualidade: 5, instalada: true),
  ];
  final outroIdioma = escolherTimbreNeural(soIngles, preferencia: const PreferenciaTimbreNeural(sexo: 'feminino', regiao: 'pt-BR'));
  ok('voz de outro idioma não é escolhida', outroIdioma.ok == false && outroIdioma.voz == null, outroIdioma.voz?.id);
  ok('motivo diz que não escolhe outra língua', outroIdioma.motivo.contains('idioma pt') && outroIdioma.motivo.contains('outra língua'), outroIdioma.motivo);
  ok('texto de outro idioma devolve o motivo', textoEscolhaTimbreNeural(outroIdioma) == outroIdioma.motivo);

  // 9. Sem região pedida, qualquer idioma vale.
  final livre = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'feminino', qualidade: 5));
  ok('sem região aceita qualquer idioma', livre.ok && livre.voz != null, livre.voz?.id);
  ok('escolha sem região prefere voz instalada', livre.voz!.id == 'pt-f-clara' || livre.voz!.id == 'us-f-emma', livre.voz?.id);

  // 10. Sexo não encontrado: escolhe a melhor disponível e admite.
  final semHomem = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'f1', nome: 'F1', sexo: 'feminino', regiao: 'pt-BR', qualidade: 4, instalada: true),
    const VozNeuralTimbre(id: 'n1', nome: 'N1', sexo: 'neutro', regiao: 'pt-BR', qualidade: 5, instalada: true),
  ];
  final semSexo = escolherTimbreNeural(semHomem, preferencia: const PreferenciaTimbreNeural(sexo: 'masculino', regiao: 'pt-BR'));
  ok('sem sexo pedido escolhe a melhor compatível', semSexo.ok && semSexo.voz!.id == 'n1', semSexo.voz?.id);
  ok('sexo não atendido é marcado', semSexo.atendeuSexo == false, semSexo.motivo);
  ok('motivo admite que não há voz do sexo pedido', semSexo.motivo.contains('Nenhuma voz masculino'), semSexo.motivo);
  final vozSemSexo = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'x', nome: 'X', regiao: 'pt-BR', qualidade: 3, instalada: true),
  ];
  final sexoDesconhecido = escolherTimbreNeural(vozSemSexo, preferencia: const PreferenciaTimbreNeural(sexo: 'feminino'));
  ok('voz sem sexo informado admite no motivo', sexoDesconhecido.ok && sexoDesconhecido.atendeuSexo == false && sexoDesconhecido.motivo.contains('sexo não informado'), sexoDesconhecido.motivo);

  // 11. Qualidade abaixo do pedido é admitida; qualidade igual/maior atende.
  final soBaixa = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'b', nome: 'B', sexo: 'feminino', regiao: 'pt-BR', qualidade: 2, instalada: true),
  ];
  final qualAbaixo = escolherTimbreNeural(soBaixa, preferencia: const PreferenciaTimbreNeural(qualidade: 5));
  ok('qualidade abaixo ainda é escolhida com aviso', qualAbaixo.ok && qualAbaixo.atendeuQualidade == false, qualAbaixo.motivo);
  ok('motivo mostra a qualidade real e a pedida', qualAbaixo.motivo.contains('Qualidade 2') && qualAbaixo.motivo.contains('5'), qualAbaixo.motivo);
  final qualIgual = escolherTimbreNeural(soBaixa, preferencia: const PreferenciaTimbreNeural(qualidade: 2));
  ok('qualidade igual atende', qualIgual.ok && qualIgual.atendeuQualidade == true);
  final qualNaoInformada = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'q0', nome: 'Q0', sexo: 'feminino', regiao: 'pt-BR', qualidade: 0, instalada: true),
  ];
  final qualZero = escolherTimbreNeural(qualNaoInformada, preferencia: const PreferenciaTimbreNeural(qualidade: 1));
  ok('voz sem qualidade não atende pedido de qualidade', qualZero.ok && qualZero.atendeuQualidade == false, qualZero.motivo);

  // 12. Desempate determinístico pelo id e escolha da maior qualidade.
  final empate = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'zeta', nome: 'Zeta', sexo: 'feminino', regiao: 'pt-BR', qualidade: 3, instalada: true),
    const VozNeuralTimbre(id: 'alfa', nome: 'Alfa', sexo: 'feminino', regiao: 'pt-BR', qualidade: 3, instalada: true),
  ];
  final escolhaEmpate = escolherTimbreNeural(empate);
  ok('empate resolve pelo id em ordem alfabética', escolhaEmpate.ok && escolhaEmpate.voz!.id == 'alfa', escolhaEmpate.voz?.id);
  final escolhaEmpateInvertida = escolherTimbreNeural(empate.reversed.toList());
  ok('empate é estável mesmo com ordem invertida', escolhaEmpateInvertida.voz!.id == 'alfa', escolhaEmpateInvertida.voz?.id);
  final porQualidade = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'a', nome: 'A', sexo: 'feminino', regiao: 'pt-BR', qualidade: 2, instalada: true),
    const VozNeuralTimbre(id: 'z', nome: 'Z', sexo: 'feminino', regiao: 'pt-BR', qualidade: 5, instalada: true),
  ];
  ok('maior qualidade ganha sem preferência', escolherTimbreNeural(porQualidade).voz!.id == 'z');

  // 13. Id vazio é ignorado; lista de entrada não muda; padrão sem preferência.
  final comVazio = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: '  ', nome: 'Vazia', sexo: 'feminino', regiao: 'pt-BR', qualidade: 5, instalada: true),
    const VozNeuralTimbre(id: 'ok', nome: 'OK', sexo: 'feminino', regiao: 'pt-BR', qualidade: 1, instalada: false),
  ];
  ok('id vazio fica fora do catálogo', escolherTimbreNeural(comVazio).voz!.id == 'ok');
  final todosVazios = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: ' ', nome: 'Vazia'),
  ];
  ok('só ids vazios contam como catálogo vazio', escolherTimbreNeural(todosVazios).ok == false);
  final copiaAntes = List<VozNeuralTimbre>.from(vozes);
  escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(sexo: 'feminino', regiao: 'pt-BR', qualidade: 4));
  ok('lista de entrada não é alterada', List.generate(vozes.length, (i) => identical(vozes[i], copiaAntes[i])).every((x) => x));
  final padrao = escolherTimbreNeural(vozes);
  ok('sem preferência ainda escolhe uma voz', padrao.ok && padrao.voz != null, padrao.voz?.id);
  ok('sem preferência marca tudo atendido', padrao.atendeuSexo && padrao.atendeuRegiao && padrao.atendeuQualidade);
  ok('sem preferência não marca baixar para voz instalada', padrao.voz!.instalada ? padrao.precisaBaixar == false : true);
  final soInstalada = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'i', nome: 'I', instalada: true),
  ];
  ok('instalada por padrão dispensa download', escolherTimbreNeural(soInstalada).precisaBaixar == false);
  final naoInstalada = <VozNeuralTimbre>[
    const VozNeuralTimbre(id: 'n', nome: 'N'),
  ];
  ok('não instalada por padrão pede download', escolherTimbreNeural(naoInstalada).precisaBaixar == true);

  // 14. Região sem hífen (só idioma) é aceita.
  final regiaoIdioma = escolherTimbreNeural(vozes, preferencia: const PreferenciaTimbreNeural(regiao: 'pt'));
  ok('região só com idioma é válida', regiaoIdioma.ok && regiaoIdioma.voz != null, regiaoIdioma.erro);
  ok('região só com idioma prefere região exata ou instalada', regiaoIdioma.voz!.regiao.startsWith('pt'), regiaoIdioma.voz?.regiao);

  // 15. Timbre existente continua igual (regressão do contrato).
  ok('perfis de timbre continuam quatro', perfisTimbre.length == 4);
  ok('timbreDe ainda cai no padrão', timbreDe('nada').id == timbrePadrao);

  if (falhas == 0) {
    print('OK: timbre neural ($okCount verificações) — sexo, região, qualidade e desempate');
  } else {
    print('$falhas falha(s) de ${okCount + falhas} verificações.');
    exitCode = 1;
  }
}
