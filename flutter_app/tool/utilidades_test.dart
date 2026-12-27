// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/utilidades.dart';

void main() {
  // calculo
  assert(avaliarUtilidades('2+3*4') == 14);
  assert(avaliarUtilidades('(2+3)*4') == 20);
  assert(avaliarUtilidades('2^10') == 1024);
  assert(avaliarUtilidades('5!') == 120);
  assert(avaliarUtilidades('raiz(16)+1') == 5);
  assert(avaliarUtilidades('-3+10') == 7);
  assert((avaliarUtilidades('pi')! - mathPi()).abs() < 1e-9);
  assert(avaliarUtilidades('1/0') == null);
  assert(avaliarUtilidades('2+') == null);
  // math
  assert(fatorialUtilidades(5) == 120);
  assert(fibonacciUtilidades(10) == 55);
  assert(fatorarUtilidades(360)!.join(',') == '2,2,2,3,3,5');
  assert(mdcUtilidades(12, 18) == 6);
  assert(mmcUtilidades(4, 6) == 12);
  final eq = equacao2Utilidades(1, -5, 6)!;
  final raizes = (eq['raizes'] as List).map((e) => (e as num).toInt()).toList()..sort();
  assert(raizes.join(',') == '2,3');
  assert(equacao2Utilidades(1, 0, 1)!['tipo'] == 'complexas');
  assert(primosUtilidades(10)!.join(',') == '2,3,5,7');
  // estatistica
  final e = estatisticaUtilidades([2, 4, 4, 4, 5, 5, 7, 9])!;
  assert(e['media'] == 5);
  assert(e['mediana'] == 4.5);
  assert(e['max'] == 9);
  assert(porcentagemUtilidades(20, 250)!['valor'] == 50);
  assert(regraDeTresUtilidades(2, 10, 4) == 20);
  // matrizes
  final ms = MatrizUtilidades.somar([[1, 2]], [[3, 4]])!;
  assert(ms[0][0] == 4 && ms[0][1] == 6);
  // base
  assert(baseUtilidades('255', 'dec', 'hex') == 'FF');
  assert(baseUtilidades('1010', 'bin', 'dec') == '10');
  assert(baseUtilidades('ff', 'hex', 'bin') == '11111111');
  assert(baseUtilidades('x', 'dec', 'hex') == null);
  // conversao
  assert((converterUtilidades(100, 'c', 'f')!['valor'] as num) == 212);
  assert((converterUtilidades(0, 'c', 'k')!['valor'] as num) == 273.15);
  // imc
  final imc = imcUtilidades(80, 1.8)!;
  assert((imc['valor'] as num) > 24.6 && (imc['valor'] as num) < 24.7);
  assert(imc['classe'] == 'peso normal');
  assert(imcUtilidades(80, 180)!['valor'] == imc['valor']);
  assert(imcUtilidades(120, 1.6)!['classe'] == 'obesidade grau III');
  // taxa metabolica
  assert(taxaMetabolicaUtilidades('m', 80, 180, 30)!['bmr'] == 1780);
  assert(taxaMetabolicaUtilidades('f', 60, 165, 30)!['bmr'] == 1320.25);
  // calorias
  assert(caloriasUtilidades(1780, 1.55)!['manutencao'] == 2759);
  // financas
  assert(jurosSimplesUtilidades(1000, 1, 12)!['montante'] == 1120);
  final jc = jurosCompostosUtilidades(1000, 1, 12)!;
  assert((jc['montante'] as num) > 1126.8 && (jc['montante'] as num) < 1126.9);
  final p = parcelaPriceUtilidades(1000, 1, 10)!;
  assert((p['parcela'] as num) > 105.5 && (p['parcela'] as num) < 105.6);
  assert(roiUtilidades(150, 100)!['percentual'] == 50);
  assert(moedaUtilidades(10, 'USD', 'BRL', {'USD': 5, 'BRL': 1})!['valor'] == 50);
  // aleatoriedade
  final s = senhaUtilidades(20)!;
  assert(s.length == 20);
  assert(forcaSenhaUtilidades('abc')['nivel'] == 'fraca');
  assert(forcaSenhaUtilidades('A9!kLm2#Qw7Pz4Rt')['nivel'] == 'forte');
  final lista = embaralharUtilidades([1, 2, 3, 4]);
  assert(lista.length == 4);
  // interpretar
  assert(interpretarUtilidades('quanto é 2+2')!['valor'] == 4);
  assert(interpretarUtilidades('quanto é 20% de 250')!['valor'] == 50);
  assert(interpretarUtilidades('converter 10 km para milhas')!['tipo'] == 'conversao');
  assert(interpretarUtilidades('imc 80 kg 1,80 m')!['texto'].toString().contains('IMC é'));
  assert(interpretarUtilidades('juros compostos de 1000 a 1% por 12 meses')!['texto'].toString().contains('Montante'));
  assert((interpretarUtilidades('senha de 16')!['valor'] as String).length == 16);
  assert(interpretarUtilidades('fatorial de 5')!['valor'] == 120);
  assert(interpretarUtilidades('raiz quadrada de 81')!['valor'] == 9);
  assert(interpretarUtilidades('nada a ver') == null);
  print('ok utilidades');
}

double mathPi() => 3.141592653589793;
