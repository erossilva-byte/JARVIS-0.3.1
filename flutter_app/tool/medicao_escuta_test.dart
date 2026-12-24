import 'dart:convert';
import 'dart:io';

import 'package:jarvis_nova/core/medicao_escuta.dart';
import 'package:jarvis_nova/core/persona.dart';

AmostraDaEscuta amostra({
  DateTime? quando,
  Persona persona = Persona.jarvis,
  String motor = 'androidOffline',
  int? duracaoMs,
  String resultado = 'ok',
  int? erroCodigo,
  int sensibilidade = 75,
  double limiar = 0.25,
  double pontuacao = 1.8,
  int reciclagens = 0,
  String locutor = 'desligado',
  bool engano = false,
}) =>
    AmostraDaEscuta(
      momento: quando ?? DateTime(2026, 12, 23, 10),
      persona: persona,
      motor: motor,
      duracaoMs: duracaoMs,
      resultado: resultado,
      erroCodigo: erroCodigo,
      sensibilidade: sensibilidade,
      limiar: limiar,
      pontuacao: pontuacao,
      reciclagens: reciclagens,
      locutor: locutor,
      engano: engano,
    );

void main() {
  final agora = DateTime(2026, 12, 23, 12);

  // 1. Sem amostra, o resumo é honesto e não inventa número.
  var vazia = MedicaoDaEscuta.vazia;
  var resumo = vazia.resumo(agora: agora);
  assert(resumo.total == 0, 'vazia deveria ter total 0');
  assert(resumo.p50Ms == null && resumo.p95Ms == null, 'sem p50/p95');
  assert(resumo.taxaDeRecusa == null, 'sem locutor, taxa nula');
  assert(resumo.taxaDeRecusaTexto == '—', 'texto de taxa vazia');
  assert(resumo.resumoTexto.contains('Sem medição'), 'resumo vazio');

  // 2. p50 e p95 por posto mais próximo, só com transcrições concluídas.
  var medicao = MedicaoDaEscuta.vazia;
  for (final ms in [100, 200, 300, 400, 500]) {
    medicao = medicao.comAmostra(amostra(
      quando: agora.subtract(const Duration(minutes: 1)),
      duracaoMs: ms,
    ));
  }
  // Erro com duração não deve entrar no percentil de sucesso.
  medicao = medicao.comAmostra(amostra(
    quando: agora.subtract(const Duration(minutes: 1)),
    duracaoMs: 9999,
    resultado: 'erro',
    erroCodigo: 7,
  ));
  resumo = medicao.resumo(agora: agora);
  assert(resumo.total == 6, 'total deveria ser 6');
  assert(resumo.p50Ms == 300, 'p50 errado: ${resumo.p50Ms}');
  assert(resumo.p95Ms == 500, 'p95 errado: ${resumo.p95Ms}');
  assert(resumo.p50Texto == '300 ms', 'texto do p50');
  assert(resumo.p95Texto == '500 ms', 'texto do p95');
  assert(resumo.porResultado['ok'] == 5, 'contagem ok');
  assert(resumo.porResultado['erro'] == 1, 'contagem erro');

  // 3. Janela de 7 dias: o que é mais velho fica fora do resumo.
  var antiga = MedicaoDaEscuta.vazia.comAmostra(amostra(
    quando: agora.subtract(const Duration(days: 8)),
    duracaoMs: 50,
  ));
  assert(antiga.resumo(agora: agora).total == 0,
      'amostra de 8 dias não pode entrar na janela');
  var dentro = MedicaoDaEscuta.vazia.comAmostra(amostra(
    quando: agora.subtract(const Duration(days: 6)),
    duracaoMs: 50,
  ));
  assert(dentro.resumo(agora: agora).total == 1,
      'amostra de 6 dias precisa entrar na janela');

  // 4. Teto de amostras: o armazenamento não cresce sem limite.
  var cheia = MedicaoDaEscuta.vazia;
  for (var i = 0; i < MedicaoDaEscuta.limite + 20; i++) {
    cheia = cheia.comAmostra(amostra(
      quando: agora.subtract(Duration(minutes: i)),
      duracaoMs: 100 + i,
    ));
  }
  assert(cheia.amostras.length == MedicaoDaEscuta.limite,
      'teto de ${MedicaoDaEscuta.limite} não foi respeitado');

  // 5. Recusa do locutor e enganos.
  var comLocutor = MedicaoDaEscuta.vazia;
  comLocutor = comLocutor.comAmostra(amostra(
    quando: agora.subtract(const Duration(minutes: 3)),
    locutor: 'compativel',
  ));
  comLocutor = comLocutor.comAmostra(amostra(
    quando: agora.subtract(const Duration(minutes: 2)),
    locutor: 'diferente',
  ));
  comLocutor = comLocutor.comAmostra(amostra(
    quando: agora.subtract(const Duration(minutes: 1)),
    locutor: 'inconclusivo',
    reciclagens: 2,
    engano: true,
  ));
  comLocutor = comLocutor.comAmostra(amostra(
    quando: agora.subtract(const Duration(minutes: 1)),
    locutor: 'desligado',
  ));
  resumo = comLocutor.resumo(agora: agora);
  assert(resumo.aceitasLocutor == 1, 'aceitas do locutor');
  assert(resumo.recusadasLocutor == 2, 'recusadas do locutor');
  assert((resumo.taxaDeRecusa! - 2 / 3).abs() < 1e-9, 'taxa de recusa');
  assert(resumo.taxaDeRecusaTexto == '66.7%', 'texto da taxa');
  assert(resumo.reciclagens == 2, 'reciclagens do KWS');
  assert(resumo.enganos == 1, 'enganos marcados');

  // 6. Marcar o último como engano só altera a última amostra.
  final marcada = comLocutor.amostras.last.comEngano(true);
  assert(marcada.engano && marcada.motor == 'androidOffline',
      'cópia preserva campos');
  assert(!comLocutor.amostras.last.engano, 'original não muda');

  // 7. JSON: round-trip, corrompido e antigo sem campos novos.
  final json = jsonDecode(jsonEncode({
    'amostras': [for (final a in comLocutor.amostras) a.paraJson()],
  }));
  final lida = MedicaoDaEscuta.sanear((json as Map)['amostras'] as List);
  assert(lida.amostras.length == comLocutor.amostras.length,
      'round-trip perdeu amostra');
  assert(lida.amostras.last.engano, 'engano não sobreviveu ao JSON');
  final mista = MedicaoDaEscuta.sanear([
    {'lixo': true},
    {'momento': 'não é data', 'persona': 'jarvis'},
    {'momento': DateTime(2026, 12, 23).toIso8601String(), 'persona': 'ultron'},
  ]);
  assert(mista.amostras.length == 1, 'sanear precisa descartar inválidos');
  assert(mista.amostras.single.persona == Persona.ultron, 'persona lida');
  assert(mista.amostras.single.motor == 'androidOffline', 'motor padrão');

  // 8. Nenhum campo de texto falado no mapa gravado.
  final mapa = comLocutor.amostras.first.paraJson();
  for (final proibido in ['texto', 'fala', 'transcricao', 'textoFalado']) {
    assert(!mapa.containsKey(proibido), 'métrica não pode guardar $proibido');
  }

  stdout.writeln(
      'OK: medição da escuta — p50/p95, janela, teto, locutor, engano e JSON.');
}
