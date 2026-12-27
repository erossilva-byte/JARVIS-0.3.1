// ignore_for_file: avoid_print

import 'dart:io';

import '../lib/core/voz_motor.dart';

int falhas = 0;
int okCount = 0;

void ok(String nome, bool cond, [Object? detalhe]) {
  if (cond) {
    okCount++;
  } else {
    falhas++;
    print('FALHA: $nome${detalhe != null ? ' -> $detalhe' : ''}');
  }
}

bool lancouEmbedding(void Function() fn, {String? contem}) {
  try {
    fn();
    return false;
  } on ErroEmbeddingNeural catch (e) {
    return contem == null || e.mensagem.contains(contem);
  } catch (_) {
    return false;
  }
}

class MotorFalso {
  MotorFalso({this.resposta, this.erro});
  final Map<String, dynamic>? resposta;
  final Object? erro;
  Map<String, dynamic>? ultimasOpcoes;
  List<dynamic>? ultimosArgs;

  Map<String, dynamic> comparar(dynamic perfil, dynamic amostra,
      [Map<String, dynamic>? opcoes]) {
    ultimosArgs = [perfil, amostra];
    ultimasOpcoes = opcoes;
    if (erro != null) throw erro!;
    return resposta ??
        {'estado': 'compativel', 'similaridade': 0.9, 'motivos': <String>[]};
  }

  Map<String, dynamic> identificar(List<dynamic> perfis, dynamic amostra,
      [Map<String, dynamic>? opcoes]) {
    ultimosArgs = [perfis, amostra];
    ultimasOpcoes = opcoes;
    if (erro != null) throw erro!;
    return resposta ??
        {'estado': 'compativel', 'id': 'a', 'nome': 'A', 'motivos': <String>[]};
  }
}

class MotorSemMetodo {
  final int x = 1;
}

void main() {
  // 1. Constantes iguais às do JS.
  ok('limiar neural padrão é 0,3', neuralLimiarVoz == 0.3, neuralLimiarVoz);
  ok('mínimo de segundos é 0,8', neuralMinSegundosVoz == 0.8, neuralMinSegundosVoz);
  ok('modelo neural é o ONNX fixado',
      neuralModeloVoz == 'voxceleb_resnet34_LM.onnx', neuralModeloVoz);
  ok('margem neural é 0,06', neuralMargemVoz == 0.06, neuralMargemVoz);

  // 2. Cosseno neural: casos válidos e erros com código.
  ok('cosseno de vetores iguais é 1', cossenoNeural([1, 2, 3], [1, 2, 3]).toStringAsFixed(6) == '1.000000');
  ok('cosseno de ortogonais é 0', cossenoNeural([1, 0], [0, 1]).abs() < 1e-12);
  ok('cosseno de opostos é -1', (cossenoNeural([1, 2], [-1, -2]) + 1).abs() < 1e-12);
  ok('cosseno normaliza escala', cossenoNeural([1, 2, 3], [2, 4, 6]) > 0.999999);
  ok('cosseno recusa vazio', lancouEmbedding(() => cossenoNeural(<double>[], [1]), contem: 'vazio ou inválido'));
  ok('cosseno recusa perfil nulo', lancouEmbedding(() => cossenoNeural(null, [1]), contem: 'perfil'));
  ok('cosseno recusa amostra não-lista', lancouEmbedding(() => cossenoNeural([1], 'x'), contem: 'amostra'));
  ok('cosseno recusa valor infinito', lancouEmbedding(() => cossenoNeural([1, double.infinity], [1, 2]), contem: 'valor inválido'));
  ok('cosseno recusa vetor todo zero', lancouEmbedding(() => cossenoNeural([0, 0], [1, 2]), contem: 'todo zero'));
  ok('cosseno recusa dimensões diferentes', lancouEmbedding(() => cossenoNeural([1, 2], [1, 2, 3]), contem: 'dimensões diferentes'));
  try {
    cossenoNeural([0, 0], [1]);
    ok('erro de embedding tem código', false);
  } on ErroEmbeddingNeural catch (e) {
    ok('erro de embedding tem código embedding', e.codigo == 'embedding', e.codigo);
    ok('erro toString devolve a mensagem', e.toString() == e.mensagem);
  }

  // 3. Média de embeddings (enroll).
  final media = mediaEmbeddings([
    [1.0, 0.0, 2.0],
    [3.0, 4.0, 0.0],
  ]);
  ok('média soma e divide pelos clipes', media.length == 3 && media[0] == 2.0 && media[1] == 2.0 && media[2] == 1.0, media);
  final mediaArredondada = mediaEmbeddings([
    [1.0, 0.0],
    [0.0, 1.0],
    [0.0, 2.0],
  ]);
  ok('média arredonda em 6 casas', mediaArredondada[0] == 0.333333 && mediaArredondada[1] == 1.0, mediaArredondada);
  ok('média recusa embedding todo zero', lancouEmbedding(() => mediaEmbeddings([
        [0.0, 0.0],
      ]), contem: 'Embedding 0 é todo zero'));
  ok('média recusa lista vazia', lancouEmbedding(() => mediaEmbeddings([]), contem: 'Lista de embeddings vazia'));
  ok('média recusa dimensões diferentes', lancouEmbedding(() => mediaEmbeddings([
        [1, 2],
        [1, 2, 3],
      ]), contem: 'dimensões diferentes'));
  ok('média recusa item inválido com índice', lancouEmbedding(() => mediaEmbeddings([
        [1, 2],
        [0, 0],
      ]), contem: 'Embedding 1'));

  // 4. Clipe curto passa sem julgamento e não chama o modelo.
  var chamadas = 0;
  final motorCurto = criarMotorNeural(extrair: (a) {
    chamadas++;
    return [1.0, 0.0];
  });
  final curtoLista = motorCurto.comparar({'embedding': [1.0, 0.0]}, List<double>.filled(8000, 0.1));
  ok('clipe de 0,5 s passa sem julgamento', curtoLista['estado'] == 'sem-julgamento' && curtoLista['passou'] == true && curtoLista['julgado'] == false, curtoLista);
  ok('sem julgamento usa motor curto e decisão passar', curtoLista['motor'] == 'curto' && curtoLista['decisao'] == 'passar', curtoLista);
  ok('sem julgamento não tem similaridade', curtoLista['similaridade'] == null && curtoLista['confianca'] == 0, curtoLista);
  ok('sem julgamento arredonda duração e limiar', curtoLista['duracaoSeg'] == 0.5 && curtoLista['limiar'] == 0.3, curtoLista);
  ok('sem julgamento explica em português', (curtoLista['motivos'] as List).first.toString().contains('menos de 0,8 s'), curtoLista['motivos']);
  ok('clipe curto não chama o extrator', chamadas == 0, chamadas);
  final curtoMapa = motorCurto.comparar({'embedding': [1.0, 0.0]}, {
    'qualidade': {'passthrough': true, 'falaSeg': 2.0},
  });
  ok('passthrough da qualidade conta como clipe curto', curtoMapa['estado'] == 'sem-julgamento' && curtoMapa['duracaoSeg'] == 0.0, curtoMapa);
  final curtoMapaFala = motorCurto.comparar({'embedding': [1.0, 0.0]}, {
    'qualidade': {'falaSeg': 0.4},
  });
  ok('duração vem de qualidade.falaSeg', curtoMapaFala['estado'] == 'sem-julgamento' && curtoMapaFala['duracaoSeg'] == 0.4, curtoMapaFala);
  final curtoSegundos = motorCurto.comparar({'embedding': [1.0, 0.0]}, {'segundos': 0.2});
  ok('duração vem de segundos', curtoSegundos['estado'] == 'sem-julgamento' && curtoSegundos['duracaoSeg'] == 0.2, curtoSegundos);
  final curtoIdent = motorCurto.identificar([
    {'id': 'a', 'nome': 'A', 'embedding': [1.0, 0.0]},
  ], {'duracaoSeg': 0.1});
  ok('identificação curta também passa sem julgamento', curtoIdent['estado'] == 'sem-julgamento' && curtoIdent['id'] == null && curtoIdent['nome'] == null, curtoIdent);
  final curtoForcadoLongo = motorCurto.comparar({'embedding': [1.0, 0.0]}, {'duracaoSeg': 0.5}, {'minSegundos': 0.4});
  ok('minSegundos da chamada substitui o padrão', curtoForcadoLongo['estado'] == 'compativel', curtoForcadoLongo);
  final curtoOpcaoDuracao = motorCurto.comparar({'embedding': [1.0, 0.0]}, [0.1, 0.2], {'duracaoSeg': 0.1});
  ok('duracaoSeg na chamada tem prioridade', curtoOpcaoDuracao['estado'] == 'sem-julgamento' && curtoOpcaoDuracao['duracaoSeg'] == 0.1, curtoOpcaoDuracao);
  final curtoLimiarCustom = motorCurto.comparar({'embedding': [1.0, 0.0]}, {'duracaoSeg': 0.1}, {'limiar': 0.9});
  ok('sem julgamento usa limiar da chamada', curtoLimiarCustom['limiar'] == 0.9, curtoLimiarCustom);
  final curtoLimiarInvalido = motorCurto.comparar({'embedding': [1.0, 0.0]}, {'duracaoSeg': 0.1}, {'limiar': 2.0});
  ok('limiar inválido volta ao padrão', curtoLimiarInvalido['limiar'] == 0.3, curtoLimiarInvalido);

  // 5. Comparação neural compatível e diferente.
  final perfilA = {
    'id': 'a',
    'nome': 'A',
    'embedding': [1.0, 0.0, 0.0],
  };
  final motor = criarMotorNeural(extrair: (a) => [0.99, 0.1, 0.0]);
  ok('modelo disponível com extrator', motor.disponivel() == true && motor.motorAtivo() == 'neural');
  ok('modelo padrão é preservado', motor.modelo == neuralModeloVoz, motor.modelo);
  final comp = motor.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('embedding próximo é compatível', comp['estado'] == 'compativel' && comp['julgado'] == true && comp['motor'] == 'neural' && comp['fallback'] == false, comp);
  ok('compatível devolve limiar e limiar neural', comp['limiar'] == 0.3 && comp['limiarNeural'] == 0.3, comp);
  ok('compatível arredonda similaridade em 3 casas', comp['similaridade'] is double && comp['similaridade'] == double.parse((comp['similaridade'] as double).toStringAsFixed(3)), comp['similaridade']);
  ok('compatível tem confiança igual à similaridade', (comp['confianca'] as num) > 0.99 && (comp['confianca'] as num) <= 1, comp['confianca']);
  ok('compatível não tem motivos', (comp['motivos'] as List).isEmpty, comp['motivos']);

  final motorLonge = criarMotorNeural(extrair: (a) => [0.0, 1.0, 0.0]);
  final dif = motorLonge.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('embedding distante é diferente', dif['estado'] == 'diferente' && dif['julgado'] == true && dif['motor'] == 'neural', dif);
  ok('diferente devolve id nulo só na identificação', !dif.containsKey('id'), dif);
  ok('diferente explica percentual do limiar', (dif['motivos'] as List).first.toString().contains('30%'), dif['motivos']);
  ok('diferente calcula confiança 1-sim', (dif['confianca'] as num) > 0.9 && (dif['confianca'] as num) <= 1, dif['confianca']);

  final motorLimiarAlto = criarMotorNeural(extrair: (a) => [0.9, 0.3, 0.0], limiar: 0.99);
  ok('limiar customizado no motor valido', motorLimiarAlto.limiarPadrao == 0.99, motorLimiarAlto.limiarPadrao);
  final fora = motorLimiarAlto.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('limiar customizado pode reprovar voz parecida', fora['estado'] == 'diferente' && fora['limiar'] == 0.99, fora);
  final chamadaLimiar = motorLimiarAlto.comparar(perfilA, {'duracaoSeg': 1.5}, {'limiar': 0.2});
  ok('limiar da chamada vence o do motor', chamadaLimiar['estado'] == 'compativel' && chamadaLimiar['limiar'] == 0.2 && chamadaLimiar['limiarNeural'] == 0.99, chamadaLimiar);
  final chamadaInvalida = motorLimiarAlto.comparar(perfilA, {'duracaoSeg': 1.5}, {'limiar': -1.0});
  ok('limiar negativo da chamada cai no do motor', chamadaInvalida['limiar'] == 0.99, chamadaInvalida);

  ok('construção com limiar inválido cai em 0,3', criarMotorNeural(extrair: (a) => [1], limiar: 4).limiarPadrao == 0.3);
  ok('construção com margem negativa cai em 0,06', criarMotorNeural(extrair: (a) => [1], margem: -2).margemPadrao == 0.06);
  ok('construção com minSegundos negativo cai em 0,8', criarMotorNeural(extrair: (a) => [1], minSegundos: -1).minSegPadrao == 0.8);
  ok('modelo customizado é limpo', criarMotorNeural(extrair: (a) => [1], modelo: '  x.onnx  ').modelo == 'x.onnx');
  ok('modelo vazio cai no padrão', criarMotorNeural(extrair: (a) => [1], modelo: '   ').modelo == neuralModeloVoz);

  // 6. Várias formas de perfil e vários embeddings; usa o melhor.
  ok('perfil em lista de vetores pega o melhor', motor.comparar([
    [0.0, 1.0, 0.0],
    [1.0, 0.0, 0.0],
  ], {'duracaoSeg': 1.5})['estado'] == 'compativel');
  ok('perfil com campo embeddings em mapas', motor.comparar({
    'embeddings': [
      {'v': [0.0, 1.0, 0.0]},
      {'v': [1.0, 0.0, 0.0]},
    ],
  }, {'duracaoSeg': 1.5})['estado'] == 'compativel');
  ok('perfil com campo neural em mapa', motor.comparar({
    'neural': {'v': [1.0, 0.0, 0.0]},
  }, {'duracaoSeg': 1.5})['estado'] == 'compativel');
  ok('perfil com campo vozes também é aceito', motor.comparar({
    'vozes': [
      {'v': [1.0, 0.0, 0.0]},
    ],
  }, {'duracaoSeg': 1.5})['estado'] == 'compativel');
  ok('perfil sem embedding neural é inconclusivo', motor.comparar({'id': 'x', 'nome': 'X'}, {'duracaoSeg': 1.5})['estado'] == 'inconclusivo');
  ok('motivo de perfil sem embedding é claro', (motor.comparar({'id': 'x'}, {'duracaoSeg': 1.5})['motivos'] as List).first.toString().contains('sem embedding neural cadastrado'));
  final perfilRuim = {
    'embedding': [0.0, 0.0, 0.0],
  };
  final inconclusivoRuim = motor.comparar(perfilRuim, {'duracaoSeg': 1.5});
  ok('perfil com embedding inválido é inconclusivo', inconclusivoRuim['estado'] == 'inconclusivo' && inconclusivoRuim['motor'] == 'neural', inconclusivoRuim);
  ok('perfil inválido explica o erro', (inconclusivoRuim['motivos'] as List).first.toString().contains('Nenhum embedding do perfil'));

  final motorSemEmbedding = criarMotorNeural(extrair: (a) => [0.0, 0.0, 0.0]);
  final inconclusivoAmostra = motorSemEmbedding.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('amostra sem embedding válido é inconclusiva', inconclusivoAmostra['estado'] == 'inconclusivo' && inconclusivoAmostra['fallback'] == false, inconclusivoAmostra);
  ok('amostra inválida explica o erro', (inconclusivoAmostra['motivos'] as List).first.toString().contains('não conseguiu analisar a amostra'));

  final motorDimensaoErrada = criarMotorNeural(extrair: (a) => [1.0, 2.0]);
  ok('embedding de dimensão diferente do perfil é inconclusivo', motorDimensaoErrada.comparar(perfilA, {'duracaoSeg': 1.5})['estado'] == 'inconclusivo');

  // 7. Fallback para o motor atual quando o ONNX falta ou falha.
  final falso = MotorFalso();
  final semOnnx = criarMotorNeural(motorAtual: falso);
  ok('sem extrator o motor neural não está disponível', semOnnx.disponivel() == false && semOnnx.motorAtivo() == 'atual');
  final fb = semOnnx.comparar(perfilA, {'duracaoSeg': 1.5}, {
    'fallback': {'limiar': 0.6},
  });
  ok('sem ONNX cai no motor atual', fb['estado'] == 'compativel' && fb['motor'] == 'atual' && fb['fallback'] == true, fb);
  ok('fallback marca motivo e limiar neural', fb['fallbackMotivo'].toString().contains('ONNX') && fb['limiarNeural'] == 0.3 && fb['julgado'] == true, fb);
  ok('fallback repassa opções de fallback', falso.ultimasOpcoes != null && falso.ultimasOpcoes!['limiar'] == 0.6, falso.ultimasOpcoes);
  ok('fallback recebe perfil e amostra', falso.ultimosArgs?[0] == perfilA && falso.ultimosArgs?[1] is Map, falso.ultimosArgs);

  final falsoId = MotorFalso();
  final fbIdent = semOnnx.identificar([perfilA], {'duracaoSeg': 1.5});
  ok('identificação também cai no motor atual', fbIdent['estado'] == 'compativel' && fbIdent['fallback'] == true && fbIdent['id'] == 'a', fbIdent);
  ok('fallback de identificação sem métrica mantém id nulo só quando falha', fbIdent['id'] != null);

  final desligadoDisponivel = criarMotorNeural(extrair: (a) => [1.0, 0.0, 0.0], disponivel: false, motorAtual: MotorFalso());
  ok('disponivel:false desliga o neural e usa fallback', desligadoDisponivel.disponivel() == false && desligadoDisponivel.motorAtivo() == 'atual');
  ok('onnx:false também desliga', criarMotorNeural(extrair: (a) => [1], onnx: false).disponivel() == false);
  ok('modelo:false também desliga', criarMotorNeural(extrair: (a) => [1], modelo: false).disponivel() == false);
  ok('modelo:false ainda mantém nome padrão', criarMotorNeural(extrair: (a) => [1], modelo: false).modelo == neuralModeloVoz);

  final semMotor = criarMotorNeural();
  ok('sem extrator e sem motor atual fica nenhum', semMotor.motorAtivo() == 'nenhum' && semMotor.disponivel() == false);
  final fbNenhum = semMotor.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('sem motor atual devolve inconclusivo com motor nenhum', fbNenhum['estado'] == 'inconclusivo' && fbNenhum['motor'] == 'nenhum' && fbNenhum['fallback'] == false, fbNenhum);
  ok('sem motor atual avisa que não vai adivinhar', (fbNenhum['motivos'] as List).first.toString().contains('não vou adivinhar'));
  final fbNenhumIdent = semMotor.identificar([perfilA], {'duracaoSeg': 1.5});
  ok('identificação sem motor atual devolve id nulo', fbNenhumIdent['motor'] == 'nenhum' && fbNenhumIdent.containsKey('id') && fbNenhumIdent['id'] == null, fbNenhumIdent);

  final motorComFalha = criarMotorNeural(motorAtual: MotorFalso(erro: StateError('quebrou')));
  final fbFalhou = motorComFalha.identificar([perfilA], {'duracaoSeg': 1.5}, {'fallback': {'x': 1}});
  ok('falha do motor atual devolve inconclusivo', fbFalhou['estado'] == 'inconclusivo' && fbFalhou['motor'] == 'atual' && fbFalhou['fallback'] == true, fbFalhou);
  ok('falha do motor atual é explicada', (fbFalhou['motivos'] as List).first.toString().contains('motor atual falhou') && (fbFalhou['motivos'] as List).first.toString().contains('quebrou'), fbFalhou['motivos']);
  ok('falha do motor atual devolve id nulo', fbFalhou['id'] == null && fbFalhou['nome'] == null, fbFalhou);

  final motorSemMetodo = criarMotorNeural(motorAtual: MotorSemMetodo());
  ok('motor atual sem método fica nenhum', motorSemMetodo.motorAtivo() == 'nenhum');
  final fbSemMetodo = motorSemMetodo.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('motor atual sem método avisa indisponível', fbSemMetodo['motor'] == 'nenhum' && fbSemMetodo['fallback'] == false && (fbSemMetodo['motivos'] as List).first.toString().contains('também não está disponível'), fbSemMetodo);

  final falsoNaoMapa = _MotorRespostaRuim();
  final motorRuim = criarMotorNeural(motorAtual: falsoNaoMapa);
  final fbNaoMapa = motorRuim.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('motor atual sem decisão é inconclusivo', fbNaoMapa['estado'] == 'inconclusivo' && (fbNaoMapa['motivos'] as List).first.toString().contains('não retornou decisão'), fbNaoMapa);

  // 8. Extrator nulo, indisponível e erro.
  final motorNulo = criarMotorNeural(extrair: (a) => null, motorAtual: MotorFalso());
  final fbNulo = motorNulo.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('extrator nulo cai no fallback', fbNulo['motor'] == 'atual' && fbNulo['fallback'] == true && fbNulo['fallbackMotivo'].toString().contains('indisponível'), fbNulo);
  for (final codigo in ['indisponivel', 'sem-modelo', 'onnx-ausente']) {
    final m = criarMotorNeural(extrair: (a) => throw ErroEmbeddingNeural('sem modelo', codigo), motorAtual: MotorFalso());
    final r = m.comparar(perfilA, {'duracaoSeg': 1.5});
    ok('código $codigo cai no fallback', r['motor'] == 'atual' && r['fallback'] == true, r);
  }
  final motorErroNeural = criarMotorNeural(extrair: (a) => throw ErroEmbeddingNeural('falha do modelo'));
  final rErroNeural = motorErroNeural.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('erro comum do extrator é inconclusivo neural', rErroNeural['estado'] == 'inconclusivo' && rErroNeural['motor'] == 'neural' && rErroNeural['fallback'] == false, rErroNeural);
  ok('erro do extrator aparece no motivo', (rErroNeural['motivos'] as List).first.toString().contains('falha do modelo'), rErroNeural['motivos']);
  final motorErroLongo = criarMotorNeural(extrair: (a) => throw 'x' * 300);
  final rErroLongo = motorErroLongo.comparar(perfilA, {'duracaoSeg': 1.5});
  ok('mensagem longa de erro é cortada', (rErroLongo['motivos'] as List).first.toString().length < 260, (rErroLongo['motivos'] as List).first.toString().length);

  // 9. Identificação neural entre perfis.
  final perfis = [
    {'id': 'ana', 'nome': 'Ana', 'embedding': [1.0, 0.0, 0.0]},
    {'id': 'bia', 'nome': 'Bia', 'embedding': [0.0, 1.0, 0.0]},
  ];
  final motorId = criarMotorNeural(extrair: (a) => [0.95, 0.05, 0.0]);
  final idAna = motorId.identificar(perfis, {'duracaoSeg': 1.5});
  ok('identifica o perfil mais parecido', idAna['estado'] == 'compativel' && idAna['id'] == 'ana' && idAna['nome'] == 'Ana', idAna);
  ok('identificação devolve candidatos ordenados', (idAna['candidatos'] as List).length == 2 && (idAna['candidatos'] as List).first['id'] == 'ana', idAna['candidatos']);
  ok('identificação devolve margem arredondada', idAna['margem'] is double && (idAna['margem'] as double) > 0.8, idAna['margem']);
  ok('identificação compatível não tem motivos', (idAna['motivos'] as List).isEmpty, idAna['motivos']);

  final motorIdLonge = criarMotorNeural(extrair: (a) => [0.0, 0.0, 1.0]);
  final idNinguem = motorIdLonge.identificar(perfis, {'duracaoSeg': 1.5});
  ok('sem perfil acima do limiar fica diferente', idNinguem['estado'] == 'diferente' && idNinguem['id'] == null && idNinguem['nome'] == null, idNinguem);
  ok('identificação diferente explica o limiar', (idNinguem['motivos'] as List).first.toString().contains('limiar neural (30%)'), idNinguem['motivos']);

  final perfisEmpate = [
    {'id': 'a', 'nome': 'A', 'embedding': [1.0, 0.0, 0.0]},
    {'id': 'b', 'nome': 'B', 'embedding': [1.0, 0.0, 0.0]},
  ];
  final idEmpate = motorId.identificar(perfisEmpate, {'duracaoSeg': 1.5});
  ok('perfis próximos ficam inconclusivos', idEmpate['estado'] == 'inconclusivo' && idEmpate['id'] == null, idEmpate);
  ok('ambiguidade lista os dois perfis', (idEmpate['ambiguos'] as List).length == 2, idEmpate['ambiguos']);
  ok('ambiguidade usa margem padrão 0,06', (idEmpate['margem'] as double) < 0.06, idEmpate['margem']);
  ok('ambiguidade explica que não vai adivinhar', (idEmpate['motivos'] as List).first.toString().contains('não vou adivinhar'), idEmpate['motivos']);
  final idMargemMenor = motorId.identificar([
    {'id': 'a', 'nome': 'A', 'embedding': [1.0, 0.0, 0.0]},
    {'id': 'b', 'nome': 'B', 'embedding': [0.9, 0.1, 0.0]},
  ], {'duracaoSeg': 1.5}, {'margem': 0.0001});
  ok('margem pequena da chamada desfaz empate', idMargemMenor['estado'] != 'inconclusivo', idMargemMenor);

  final idVazio = motorId.identificar(const [], {'duracaoSeg': 1.5});
  ok('sem perfis cadastrados devolve sem-perfil', idVazio['estado'] == 'sem-perfil' && idVazio['motor'] == 'neural', idVazio);
  final idSemNeural = motorId.identificar([
    {'id': 'a', 'nome': 'A', 'v': [1.0, 2.0]},
  ], {'duracaoSeg': 1.5});
  ok('perfis sem embedding neural ficam de fora', idSemNeural['estado'] == 'sem-perfil' || (idSemNeural['candidatos'] as List?) == null, idSemNeural);
  final idPerfilInvalido = motorIdLonge.identificar([
    {'id': 'a', 'nome': 'A', 'embedding': [0.0, 0.0, 0.0]},
  ], {'duracaoSeg': 1.5});
  ok('todos os perfis inválidos ficam inconclusivos', idPerfilInvalido['estado'] == 'inconclusivo' && (idPerfilInvalido['motivos'] as List).first.toString().contains('Nenhum embedding de perfil'), idPerfilInvalido);

  final idMulti = motorId.identificar([
    {
      'id': 'a',
      'nome': 'A',
      'embeddings': [
        [0.0, 1.0, 0.0],
        [1.0, 0.0, 0.0],
      ],
    },
  ], {'duracaoSeg': 1.5});
  ok('identificação usa o melhor embedding do perfil', idMulti['estado'] == 'compativel' && idMulti['id'] == 'a', idMulti);

  final idSemNome = motorId.identificar([
    {'id': 'sem-nome', 'embedding': [1.0, 0.0, 0.0]},
  ], {'duracaoSeg': 1.5});
  ok('nome ausente usa o id', idSemNome['nome'] == 'sem-nome', idSemNome);

  // 10. Identificação com durações variadas e opções inválidas.
  final idCurto = motorId.identificar(perfis, {'duracaoSeg': 0.3});
  ok('identificação curta passa sem julgamento', idCurto['estado'] == 'sem-julgamento' && idCurto['id'] == null, idCurto);
  final idMapaFala = motorId.identificar(perfis, {
    'qualidade': {'falaSeg': 1.2},
  });
  ok('identificação lê qualidade.falaSeg', idMapaFala['estado'] == 'compativel', idMapaFala);
  final idFala = motorId.identificar(perfis, {'falaSeg': 1.1});
  ok('identificação lê falaSeg', idFala['estado'] == 'compativel', idFala);
  final idSegundos = motorId.identificar(perfis, {'segundos': 1.1});
  ok('identificação lê segundos', idSegundos['estado'] == 'compativel', idSegundos);
  final idListaCurta = motorId.identificar(perfis, List<double>.filled(16000, 0.0));
  ok('lista de 1 s a 16 kHz é julgada', idListaCurta['estado'] == 'compativel', idListaCurta);
  final idListaMeia = motorId.identificar(perfis, List<double>.filled(8000, 0.0));
  ok('lista de 0,5 s a 16 kHz passa sem julgamento', idListaMeia['estado'] == 'sem-julgamento', idListaMeia);
  final idLista48 = motorId.identificar(perfis, List<double>.filled(24000, 0.0), {'sampleRate': 48000});
  ok('sampleRate da chamada muda a duração', idLista48['estado'] == 'sem-julgamento', idLista48);
  final idOpcaoInvalida = motorId.identificar(perfis, [0.1, 0.2], {'duracaoSeg': -1});
  ok('duracaoSeg inválida é ignorada e não encurta o julgamento', idOpcaoInvalida['estado'] == 'compativel', idOpcaoInvalida);

  if (falhas == 0) {
    print('OK: motor neural Dart (${okCount} verificações) — paridade com voz_motor.js');
  } else {
    print('$falhas falha(s) de ${okCount + falhas} verificações.');
    exitCode = 1;
  }
}

class _MotorRespostaRuim {
  String comparar(dynamic p, dynamic a, [Map<String, dynamic>? o]) => 'não é mapa';
  String identificar(List<dynamic> p, dynamic a, [Map<String, dynamic>? o]) => 'não é mapa';
}
