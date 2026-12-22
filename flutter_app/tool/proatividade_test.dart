// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/proatividade.dart';

void main() {
  // Enums.
  assert(TamanhoResposta.values.length == 3);
  assert(FormalidadeResposta.values.length == 3);
  assert(TomResposta.values.length == 3);

  final agora = DateTime(2026, 12, 22, 8, 0);
  final briefing = montarBriefing(
    data: agora,
    agenda: const [ItemBriefing(titulo: 'Reunião', detalhe: '10h')],
    emailsAcao: const [ItemBriefing(titulo: 'João', detalhe: 'Proposta')],
    lembretes: const [ItemBriefing(titulo: 'Pagar conta', detalhe: 'hoje')],
    tempo: '24°C',
  );
  assert(!briefing.vazio);
  assert(briefing.totalItens == 3);
  assert(textoBriefingVoz(briefing).contains('Briefing de hoje'));
  assert(textoBriefingTela(briefing).contains('Agenda:'));

  // JSON round-trip.
  final lidos = briefingsDeJson(jsonDeBriefings([briefing]));
  assert(lidos.length == 1);
  assert(lidos.first.totalItens == 3);

  // Triagem.
  final triadas = triarNotificacoes([
    (titulo: 'Promoção', texto: '50% off'),
    (titulo: 'Pagamento', texto: 'Boleto vence hoje'),
  ]);
  assert(triadas.length == 2);
  assert(!triadas[0].importante);
  assert(triadas[1].importante);
  assert(silenciarRuido([(titulo: 'Promoção', texto: '50% off'),
        (titulo: 'Urgente', texto: 'Reunião cancelada')]).length == 1);

  // Resposta para voz (corte).
  final longo = 'Primeira frase. Segunda frase. Terceira frase muito longa.';
  final curto = respostaParaVoz(longo, limite: 30);
  assert(curto.length <= 31);
  assert(respostaParaTela(longo) == longo);

  // Estilo e correção.
  var estilo = const EstiloResposta();
  assert(estilo.correcoes == 0);
  estilo = aplicarCorrecao(estilo, tamanho: TamanhoResposta.curto);
  assert(estilo.correcoes == 1);
  assert(estilo.tamanho == TamanhoResposta.curto);
  assert(blocoEstiloPrompt(estilo).contains('ESTILO'));
  final revertido = reverterEstilo(estilo);
  assert(revertido.correcoes == 0);
  final estilo2 = estiloDeJson(jsonDeEstilo(estilo));
  assert(estilo2.correcoes == 1);

  // Pedidos.
  assert(ehPedidoDeBriefing('meu dia'));
  assert(ehPedidoDeTriagem('triar notificações'));

  print('ok — proatividade');
}
