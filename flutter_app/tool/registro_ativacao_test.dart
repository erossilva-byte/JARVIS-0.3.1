/// Teste do registro dos disparos da palavra de ativação — bloco 157.
///
/// Roda com `dart run tool/registro_ativacao_test.dart`; Dart puro.
/// Prende: o teto de 20, a ordem (mais novo primeiro), a hora, o conjunto
/// armado, a confiança honesta ("não informada" quando falta) e a leitura de
/// mapa sem inventar dados.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/registro_ativacao.dart';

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

DisparoDaAtivacao disparo(int segundo, {Persona? conjunto, double? confianca}) =>
    DisparoDaAtivacao(
      momento: DateTime(2026, 12, 9, 14, 32, segundo),
      palavra: 'Jarvis',
      conjunto: conjunto ?? Persona.jarvis,
      confianca: confianca,
    );

void main() {
  // --------------------------------------------------------------- limite
  iguais(20, RegistroDeDisparos.limite, 'o roteiro pede os últimos vinte');

  var lista = <DisparoDaAtivacao>[];
  for (var i = 1; i <= 25; i++) {
    lista = RegistroDeDisparos.comNovo(lista, disparo(i % 60));
  }
  iguais(20, lista.length, 'o registro para em vinte');
  iguais('14:32:25', lista.first.horaTexto, 'o mais novo fica na frente');
  exigir(lista.first.momento.isAfter(lista.last.momento),
      'a lista precisa estar em ordem decrescente');

  final vazio = RegistroDeDisparos.comNovo(const [], disparo(7));
  iguais(1, vazio.length, 'o primeiro disparo entra');

  // -------------------------------------------------------------- campos
  final semNota = disparo(5, conjunto: Persona.ultron);
  iguais('14:32:05', semNota.horaTexto, 'hora com dois dígitos');
  iguais('conjunto do ULTRON', semNota.conjuntoTexto, 'conjunto armado');
  iguais('não informada', semNota.confiancaTexto,
      'sem nota do motor, o registro não inventa número');
  iguais('87%', disparo(5, confianca: .87).confiancaTexto, 'nota em porcentagem');
  iguais('100%', disparo(5, confianca: 2).confiancaTexto, 'nota presa em 100');
  iguais('0%', disparo(5, confianca: -1).confiancaTexto, 'nota presa em 0');
  exigir(semNota.descricao.contains('ULTRON') &&
          semNota.descricao.contains('não informada'),
      'a descrição traz conjunto e confiança');

  // ----------------------------------------------------------- mapa
  final mapa = disparo(9, conjunto: Persona.ultron, confianca: .62).paraMapa();
  final voltou = DisparoDaAtivacao.deMapa(mapa);
  iguais('Jarvis', voltou?.palavra, 'palavra sobrevive ao mapa');
  iguais(Persona.ultron, voltou?.conjunto, 'conjunto sobrevive ao mapa');
  iguais(0.62, voltou?.confianca, 'confiança sobrevive ao mapa');
  iguais(2026, voltou?.momento.year, 'momento sobrevive ao mapa');
  exigir(DisparoDaAtivacao.deMapa(null) == null, 'mapa nulo não vira disparo');
  exigir(DisparoDaAtivacao.deMapa({'palavra': 'Jarvis'}) == null,
      'sem momento não há disparo');
  exigir(DisparoDaAtivacao.deMapa({'momento': '2026-12-09T14:32:00'}) == null,
      'sem palavra não há disparo');
  final antigo = DisparoDaAtivacao.deMapa({
    'momento': '2026-12-09T14:32:00',
    'palavra': 'Jarvis',
    'conjunto': 'modo desconhecido',
  });
  iguais(Persona.jarvis, antigo?.conjunto,
      'conjunto desconhecido cai no padrão, sem derrubar a leitura');

  // ---------------------------------------------------------- saneamento
  final sanada = RegistroDeDisparos.sanear([
    for (var i = 0; i < 30; i++)
      disparo(i % 60, conjunto: i.isEven ? Persona.jarvis : Persona.ultron)
          .paraMapa(),
    'lixo',
    null,
  ]);
  iguais(20, sanada.length, 'a leitura também prende em vinte');
  exigir(RegistroDeDisparos.sanear(const []).isEmpty, 'lista vazia é válida');
  exigir(RegistroDeDisparos.sanear(['lixo']).isEmpty,
      'item inválido é descartado, não inventado');

  // -------------------------------------------------------------- resumo
  exigir(RegistroDeDisparos.resumo(const []).contains('Nenhum disparo'),
      'sem disparos o resumo é honesto');
  final resumo = RegistroDeDisparos.resumo([
    disparo(1),
    disparo(2, conjunto: Persona.ultron),
    disparo(3, conjunto: Persona.ultron),
  ]);
  exigir(resumo.contains('3 disparo'), 'o resumo conta os disparos');
  exigir(resumo.contains('JARVIS: 1') && resumo.contains('ULTRON: 2'),
      'o resumo separa por conjunto armado');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('registro de ativação com $falhas falha(s)');
  }
  print('OK: registro de ativação — $verificacoes verificações (limite, ordem, '
      'campos, mapa e resumo).');
}
