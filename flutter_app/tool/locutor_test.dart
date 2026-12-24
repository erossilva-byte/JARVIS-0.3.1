import 'dart:io';

import 'package:jarvis_nova/core/locutor.dart';

void main() {
  // 1. Decisão pela margem: compatível, diferente e inconclusivo.
  assert(RegraLocutor.decidir(0.80, limiar: 0.62) == ResultadoLocutor.compativel,
      '0.80 com limiar 0.62 deveria ser compatível');
  assert(RegraLocutor.decidir(0.62, limiar: 0.62) == ResultadoLocutor.compativel,
      'limiar exato deveria ser compatível');
  assert(RegraLocutor.decidir(0.50, limiar: 0.62) == ResultadoLocutor.diferente,
      '0.50 deveria ficar abaixo da margem e ser diferente');
  assert(RegraLocutor.decidir(0.54, limiar: 0.62) == ResultadoLocutor.diferente,
      'limiar menos margem é o limite de diferente');
  assert(
      RegraLocutor.decidir(0.58, limiar: 0.62) == ResultadoLocutor.inconclusivo,
      'dentro da margem deveria ser inconclusivo');
  assert(RegraLocutor.decidir(0.55, limiar: 0.62) == ResultadoLocutor.inconclusivo,
      'margem curta deveria ser inconclusivo');
  assert(RegraLocutor.decidir(null) == ResultadoLocutor.inconclusivo,
      'sem similaridade não pode acordar');
  assert(RegraLocutor.decidir(double.nan) == ResultadoLocutor.inconclusivo,
      'NaN não pode acordar');

  // 2. Faixa segura do limiar e passo.
  assert(RegraLocutor.limiarPadrao == 0.62, 'limiar padrão');
  assert(RegraLocutor.margemMinima == 0.08, 'margem mínima');
  assert(RegraLocutor.seguroLimiar(-1) == RegraLocutor.limiarMinimo,
      'limiar abaixo do mínimo');
  assert(RegraLocutor.seguroLimiar(9) == RegraLocutor.limiarMaximo,
      'limiar acima do máximo');
  assert(RegraLocutor.seguroLimiar(double.nan) == RegraLocutor.limiarPadrao,
      'NaN volta ao padrão');
  assert((RegraLocutor.limiarComPasso(0.63) - 0.63).abs() <= 0.02,
      'arredondamento para o passo');

  // 3. Cosseno normalizado: 1, -1, 0 e casos sem prova.
  final a = [1.0, 2.0, 3.0];
  final igual = RegraLocutor.cosseno(a, [2.0, 4.0, 6.0]);
  assert((igual! - 1.0).abs() < 1e-9, 'vetores na mesma direção = 1');
  final oposto = RegraLocutor.cosseno(a, [-1.0, -2.0, -3.0]);
  assert((oposto! + 1.0).abs() < 1e-9, 'vetores opostos = -1');
  final ortogonal = RegraLocutor.cosseno([1.0, 0.0], [0.0, 1.0]);
  assert((ortogonal! - 0.0).abs() < 1e-9, 'ortogonais = 0');
  assert(RegraLocutor.cosseno([0.0, 0.0], [1.0, 2.0]) == null,
      'vetor nulo não tem direção');
  assert(RegraLocutor.cosseno(const [], const []) == null, 'vazio = null');
  assert(RegraLocutor.cosseno([1.0], [1.0, 2.0]) == null,
      'tamanhos diferentes = null');

  // 4. Desligado e textos.
  assert(RegraLocutor.descricaoResultado(ResultadoLocutor.desligado)
      .contains('nada foi filtrado'), 'texto de desligado');
  assert(RegraLocutor.nome(ResultadoLocutor.compativel) == 'compatível',
      'nome de compatível');
  assert(RegraLocutor.avisoNaoAutenticacao.contains('não é autenticação'),
      'aviso de não autenticação');
  assert(RegraLocutor.consentimento.contains('Autorizo'),
      'texto de consentimento');
  assert(RegraLocutor.textoEsquecer.contains('Esquecer minha voz'),
      'texto de esquecer');
  assert(
      RegraLocutor.textoEstado(
              disponivel: false, temPerfil: false, ligado: false, motivo: 'x')
          .contains('indisponível'),
      'estado indisponível');
  assert(
      RegraLocutor.textoEstado(
              disponivel: true, temPerfil: true, ligado: true)
          .contains('só acorda'),
      'estado ligado');
  assert(RegraLocutor.modeloSha256.length == 64, 'SHA-256 do modelo');
  assert(RegraLocutor.modeloNome.endsWith('.onnx'), 'nome do modelo');

  stdout.writeln(
      'OK: locutor — margem, cosseno, limiar seguro, textos e limites.');
}
