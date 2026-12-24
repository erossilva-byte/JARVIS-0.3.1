// Teste puro do bloco 7B: laço de agente com limite, repetição, emergência e
// resposta honesta quando bloqueado.
// Rodar: dart --enable-asserts tool/laco_agente_test.dart
import '../lib/core/ferramentas.dart';
import '../lib/core/laco_agente.dart';

Future<void> main() async {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  const relogioFixo = 1000;

  PassoDoAgente passo(PassoAgente tipo,
          {String ferramenta = '', String assinatura = '', ReciboFerramenta? recibo}) =>
      PassoDoAgente(
        passo: tipo,
        descricao: tipo.name,
        ferramenta: ferramenta,
        assinatura: assinatura,
        ok: recibo?.ok ?? (tipo == PassoAgente.planejar),
        quandoMs: relogioFixo,
        recibo: recibo,
      );

  // Tetos padrão.
  const limite = LimiteDoLaco();
  check(limite.maxPassos == 8, 'teto padrão de 8 passos');
  check(limite.maxRepeticoes == 2, 'teto padrão de 2 repetições');
  check(limite.prazoSegundos == 120, 'prazo padrão de 120 s');
  check(limite.maxRegistros > limite.maxPassos, 'teto de registros maior');

  // Transições do ciclo.
  final inicio = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo);
  check(proximoPasso(inicio, agoraMs: relogioFixo) == PassoAgente.planejar,
      'início planeja');
  inicio.registrar(PassoDoAgente(
    passo: PassoAgente.planejar,
    descricao: 'planejar',
    ferramenta: 'briefing.resumo',
    assinatura: 'briefing.resumo?',
    ok: true,
    quandoMs: relogioFixo,
    chamada: const ChamadaFerramenta(ferramenta: 'briefing.resumo'),
  ));
  check(proximoPasso(inicio, agoraMs: relogioFixo) == PassoAgente.agir,
      'planejar com ferramenta age');

  final aposAcao = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo);
  aposAcao.registrar(PassoDoAgente(
      passo: PassoAgente.agir,
      descricao: 'executar',
      ok: true,
      quandoMs: relogioFixo));
  check(proximoPasso(aposAcao, agoraMs: relogioFixo) == PassoAgente.observar,
      'agir observa');

  final obsOk = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo);
  obsOk.registrar(PassoDoAgente(
      passo: PassoAgente.observar,
      descricao: 'ok',
      ok: true,
      quandoMs: relogioFixo));
  check(proximoPasso(obsOk, agoraMs: relogioFixo) == PassoAgente.planejar,
      'observação ok volta a planejar');

  final obsFalha = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo);
  obsFalha.registrar(PassoDoAgente(
      passo: PassoAgente.observar,
      descricao: 'falhou',
      ok: false,
      quandoMs: relogioFixo));
  check(proximoPasso(obsFalha, agoraMs: relogioFixo) == PassoAgente.corrigir,
      'primeira falha corrige');

  final obsFalha2 = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo);
  obsFalha2.registrar(PassoDoAgente(
      passo: PassoAgente.corrigir,
      descricao: 'corrigir',
      ok: false,
      quandoMs: relogioFixo));
  check(proximoPasso(obsFalha2, agoraMs: relogioFixo) == PassoAgente.planejar,
      'depois de corrigir volta a planejar');
  obsFalha2.registrar(PassoDoAgente(
      passo: PassoAgente.observar,
      descricao: 'falhou de novo',
      ok: false,
      quandoMs: relogioFixo));
  check(proximoPasso(obsFalha2, agoraMs: relogioFixo) == PassoAgente.bloquear,
      'segunda falha bloqueia');

  final planoVazio = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo);
  planoVazio.registrar(PassoDoAgente(
      passo: PassoAgente.planejar,
      descricao: 'fim',
      ok: true,
      quandoMs: relogioFixo));
  check(proximoPasso(planoVazio, agoraMs: relogioFixo) == PassoAgente.concluir,
      'planejar sem ferramenta conclui');

  // Limite de passos e prazo.
  final limitado = LimiteDoLaco(maxPassos: 1);
  final noTeto = EstadoAgente(pedido: 'x', limite: limitado, iniciadoMs: relogioFixo);
  noTeto.registrar(PassoDoAgente(
      passo: PassoAgente.agir,
      descricao: 'ação',
      assinatura: 'a?',
      ok: true,
      quandoMs: relogioFixo));
  check(proximoPasso(noTeto, agoraMs: relogioFixo) == PassoAgente.bloquear,
      'teto de passos bloqueia');
  check(motivoDoBloqueio(noTeto).contains('limite de 1 passos'),
      'motivo cita o limite de passos');

  final velho = EstadoAgente(pedido: 'x', iniciadoMs: 0);
  check(velho.excedeuPrazo(agoraMs: 121000), 'prazo esgotado');
  check(!velho.excedeuPrazo(agoraMs: 120000), 'prazo ainda vale no limite');
  velho.registrar(PassoDoAgente(
      passo: PassoAgente.agir,
      descricao: 'ação',
      ok: true,
      quandoMs: 0));
  check(proximoPasso(velho, agoraMs: 121000) == PassoAgente.bloquear,
      'prazo esgotado bloqueia');
  check(motivoDoBloqueio(velho).contains('prazo de 120 s'),
      'motivo cita o prazo');

  // Repetição idêntica: a mesma chamada além do teto.
  final chamadaA = const ChamadaFerramenta(
      ferramenta: 'briefing.resumo', parametros: {'b': 2, 'a': 1});
  final chamadaB = const ChamadaFerramenta(
      ferramenta: 'briefing.resumo', parametros: {'a': 1, 'b': 2});
  check(assinaturaDe(chamadaA) == assinaturaDe(chamadaB),
      'assinatura não depende da ordem dos parâmetros');
  final assinatura = assinaturaDe(chamadaA);
  final hist = <PassoDoAgente>[
    passo(PassoAgente.agir, assinatura: assinatura),
    passo(PassoAgente.agir, assinatura: assinatura),
  ];
  check(repeticoesDe(hist, assinatura) == 2, 'conta repetições');
  check(!detectarRepeticao(hist), 'duas iguais ainda passam');
  check(detectarRepeticao(hist, proximaAssinatura: assinatura),
      'terceira igual é repetição');
  check(!detectarRepeticao(hist, proximaAssinatura: 'outra?'),
      'chamada diferente não repete');
  final hist3 = [...hist, passo(PassoAgente.agir, assinatura: assinatura)];
  check(detectarRepeticao(hist3), 'três iguais detectadas no histórico');
  check(detectarRepeticao(hist,
      maxRepeticoes: 1, proximaAssinatura: assinatura),
      'teto menor bloqueia antes');

  // Parada de emergência.
  final em = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo);
  ParadaDeEmergencia.parar();
  check(emergenciaPedida(), 'emergência ligada');
  check(proximoPasso(em, agoraMs: relogioFixo) == PassoAgente.bloquear,
      'emergência bloqueia o laço');
  check(motivoDoBloqueio(em) == 'parada de emergência',
      'motivo da emergência');
  ParadaDeEmergencia.limpar();
  check(proximoPasso(em, agoraMs: relogioFixo) == PassoAgente.planejar,
      'emergência limpa volta ao normal');
  final local = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo)
    ..paradoPorEmergencia = true;
  check(proximoPasso(local, agoraMs: relogioFixo) == PassoAgente.bloquear,
      'emergência local bloqueia');

  // Conclusão só com recibo ok de todas as ações.
  final semAcoes = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo);
  check(!podeConcluir(semAcoes), 'sem ação não conclui');
  final c = const ChamadaFerramenta(ferramenta: 'briefing.resumo');
  final ok = reciboDeSucesso(c, evidencia: 'resumo pronto');
  final falha = reciboDeFalha(c, motivo: 'sem conta conectada');
  final umOk = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo)
    ..registrar(passo(PassoAgente.agir, recibo: ok));
  check(podeConcluir(umOk), 'ação com recibo ok conclui');
  check(respostaDeConclusao(umOk).contains('Terminei o pedido com 1 ação'),
      'conclusão cita as ações confirmadas');
  final umOkUmaFalha = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo)
    ..registrar(passo(PassoAgente.agir, recibo: ok))
    ..registrar(passo(PassoAgente.agir, recibo: falha));
  check(!podeConcluir(umOkUmaFalha), 'ação sem confirmação impede concluir');

  // Resposta honesta quando bloqueado: sem palavra de sucesso.
  final bloqueado = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo);
  bloqueado.registrar(passo(PassoAgente.bloquear));
  final honesta = respostaHonestaQuandoBloqueado(bloqueado);
  check(honesta.contains('Não concluí'), 'bloqueio diz que não concluiu');
  check(!honesta.toLowerCase().contains('feito'),
      'bloqueio não usa a palavra feita');
  check(honesta.contains('Nenhuma ação rodou'), 'bloqueio sem ação avisa');
  final bloqueadoComAcao = EstadoAgente(pedido: 'x', iniciadoMs: relogioFixo)
    ..registrar(passo(PassoAgente.agir, recibo: ok))
    ..registrar(passo(PassoAgente.agir, recibo: falha))
    ..registrar(passo(PassoAgente.bloquear));
  final honesta2 = respostaHonestaQuandoBloqueado(bloqueadoComAcao);
  check(honesta2.contains('1 de 2'), 'bloqueio conta as ações');
  check(honesta2.contains('1 sem confirmação'), 'bloqueio conta as falhas');
  check(!honesta2.toLowerCase().contains('feito'),
      'resposta de bloqueio com ações não usa a palavra feita');

  // Interpretação do planejador.
  final acao = interpretarPlanejamento(
      'Claro: {"ferramenta":"briefing.resumo","parametros":{"x":1}} fim');
  check(!acao.invalida && !acao.concluir, 'JSON de ação lido');
  check(acao.ferramenta == 'briefing.resumo', 'ferramenta do JSON');
  check(acao.parametros['x'] == 1, 'parâmetros do JSON');
  final fim = interpretarPlanejamento('{"concluir":true,"motivo":"pronto"}');
  check(fim.concluir && fim.motivo == 'pronto', 'JSON de conclusão lido');
  check(interpretarPlanejamento('').invalida, 'vazio é inválido');
  check(interpretarPlanejamento('sem json').invalida, 'texto solto é inválido');
  check(interpretarPlanejamento('{"ferramenta":""}').invalida,
      'ferramenta vazia é inválida');
  check(interpretarPlanejamento('{"ferramenta":"x","parametros":[1]}').invalida,
      'parâmetros não mapa é inválido');

  // Mensagens do planejador trazem o catálogo e o pedido.
  final mensagens = mensagensDoPlanejador(EstadoAgente(
      pedido: 'abre o WhatsApp e desliga o aviso de e-mail',
      iniciadoMs: relogioFixo));
  check(mensagens.length == 2, 'duas mensagens ao planejador');
  check(mensagens.first['content']!.contains('android.abrir_app'),
      'planejador vê as ferramentas do registro');
  check(mensagens.first['content']!.contains('JSON'),
      'planejador sabe que a resposta é JSON');
  check(mensagens.last['content']!.contains('abre o WhatsApp'),
      'pedido chega ao planejador');

  // Objetivo de várias etapas.
  check(
      objetivoMultiEtapa(
          'pesquise X, resuma, crie um rascunho de e-mail pro João e me lembre amanhã'),
      'exemplo do roteiro é multi-etapa');
  check(objetivoMultiEtapa('abre o WhatsApp e desliga o aviso de e-mail'),
      'duas rotas é multi-etapa');
  check(!objetivoMultiEtapa('abre o WhatsApp'), 'uma ação não é multi-etapa');
  check(!objetivoMultiEtapa('o que é impedância?'), 'pergunta não é multi-etapa');
  check(!objetivoMultiEtapa('oi'), 'texto curto não é multi-etapa');

  // ------------------------------------------------------------- Laço inteiro
  // 1. Dois passos com sucesso e conclusão.
  var chamadas = 0;
  final respostasOk = <String>[
    '{"ferramenta":"briefing.resumo","parametros":{}}',
    '{"ferramenta":"android.lanterna","parametros":{"resumo":"ligar"}}',
    '{"concluir":true,"motivo":"pedido atendido"}',
  ];
  final r1 = await executarLacoDeAgente(
    pedido: 'resumo do dia e liga a lanterna',
    responder: (_) async => respostasOk[chamadas++],
    executar: (chamada) async {
      return reciboDeSucesso(chamada, evidencia: 'ok ${chamada.ferramenta}');
    },
  );
  check(r1.concluido, 'laço de 2 passos conclui');
  check(r1.acoes == 2, 'duas ações executadas');
  check(r1.recibos.length == 2 && r1.recibos.every((r) => r.ok),
      'todos os recibos ok');
  check(r1.mensagem.contains('Terminei o pedido com 2 ações confirmadas'),
      'mensagem de conclusão');
  check(r1.reciboFinal?.ok == true, 'recibo final ok');
  check(
      r1.estado.passos
          .any((p) => p.passo == PassoAgente.concluir && p.ok),
      'etapa de conclusão registrada');

  // 2. Sem provedor: não inventa passo e avisa.
  final rSem = await executarLacoDeAgente(
    pedido: 'abre o WhatsApp e desliga o aviso de e-mail',
    responder: null,
    executar: (chamada) async =>
        reciboDeSucesso(chamada, evidencia: 'ok'),
  );
  check(!rSem.concluido, 'sem provedor não conclui');
  check(rSem.acoes == 0, 'sem provedor não executa nada');
  check(rSem.mensagem.toLowerCase().contains('provedor'),
      'sem provedor explica que falta provedor');
  check(!rSem.mensagem.toLowerCase().contains('feito'),
      'sem provedor não diz que deu certo');

  // 3. Falha no meio: corrige uma vez, mas o recibo de falha impede dizer
  // que o pedido inteiro terminou.
  var n3 = 0;
  final respostas3 = <String>[
    '{"ferramenta":"briefing.resumo","parametros":{}}',
    '{"ferramenta":"android.lanterna","parametros":{"resumo":"ligar"}}',
    '{"ferramenta":"android.volume","parametros":{"resumo":"aumentar"}}',
    '{"concluir":true}',
  ];
  final r3 = await executarLacoDeAgente(
    pedido: 'resumo, lanterna e volume',
    responder: (_) async => respostas3[n3++],
    executar: (chamada) async {
      if (chamada.ferramenta == 'android.lanterna') {
        return reciboDeFalha(chamada, motivo: 'Android recusou a lanterna');
      }
      return reciboDeSucesso(chamada, evidencia: 'ok ${chamada.ferramenta}');
    },
  );
  check(!r3.concluido, 'falha no meio não permite afirmar conclusão');
  check(r3.estado.correcoes == 1, 'corrigiu uma vez');
  check(r3.acoes == 3, 'três ações: uma falhou e a correção rodou');
  check(r3.recibos.any((r) => !r.ok), 'recibo de falha preservado');
  check(r3.mensagem.contains('2 de 3'), 'resposta conta ok e falhas');
  check(r3.mensagem.contains('1 sem confirmação'),
      'resposta cita a ação sem confirmação');
  check(!r3.mensagem.toLowerCase().contains('feito'),
      'falha corrigida não vira afirmação de sucesso');

  // 4. Falha duas vezes: bloqueia com resposta honesta.
  var n4 = 0;
  final respostas4 = <String>[
    '{"ferramenta":"android.lanterna","parametros":{"resumo":"ligar"}}',
    '{"ferramenta":"android.lanterna","parametros":{"resumo":"ligar 2"}}',
  ];
  final r4 = await executarLacoDeAgente(
    pedido: 'liga a lanterna e aumenta o volume',
    responder: (_) async => n4 < respostas4.length
        ? respostas4[n4++]
        : '{"concluir":true}',
    executar: (chamada) async =>
        reciboDeFalha(chamada, motivo: 'Android recusou a ação'),
  );
  check(!r4.concluido, 'falha repetida não conclui');
  check(r4.estado.correcoes == 1, 'só uma correção tentada');
  check(r4.estado.bloqueado, 'laço bloqueado');
  check(motivoDoBloqueio(r4.estado).contains('correção não resolveu'),
      'motivo cita a correção que falhou');
  check(!r4.mensagem.toLowerCase().contains('feito'),
      'bloqueio não afirma sucesso');
  check(r4.mensagem.contains('0 de 2'), 'resposta conta o que falhou');

  // 5. Ciclo idêntico que não converge: repetição bloqueia.
  final r5 = await executarLacoDeAgente(
    pedido: 'resumo do dia e liga a lanterna',
    responder: (_) async =>
        '{"ferramenta":"briefing.resumo","parametros":{}}',
    executar: (chamada) async =>
        reciboDeSucesso(chamada, evidencia: 'resumo igual'),
  );
  check(!r5.concluido, 'ciclo repetido não conclui');
  check(r5.acoes == 2, 'duas execuções antes de bloquear');
  check(r5.mensagem.contains('repetição'), 'motivo é repetição idêntica');

  // 6. Teto de passos com ações diferentes.
  var n6 = 0;
  final r6 = await executarLacoDeAgente(
    pedido: 'pedido longo de várias etapas',
    limite: const LimiteDoLaco(maxPassos: 2),
    responder: (mensagens) async {
      n6++;
      return '{"ferramenta":"android.lanterna","parametros":{"resumo":"ação $n6"}}';
    },
    executar: (chamada) async =>
        reciboDeSucesso(chamada, evidencia: 'ok'),
  );
  check(!r6.concluido, 'teto de passos bloqueia');
  check(r6.acoes == 2, 'respeita o teto de 2 ações');
  check(r6.mensagem.contains('limite de 2 passos'),
      'mensagem cita o limite de passos');

  // 7. Parada de emergência no meio do laço.
  var n7 = 0;
  final r7 = await executarLacoDeAgente(
    pedido: 'resumo do dia e liga a lanterna',
    responder: (_) async =>
        '{"ferramenta":"briefing.resumo","parametros":{}}',
    executar: (chamada) async {
      n7++;
      pararPorEmergencia();
      return reciboDeSucesso(chamada, evidencia: 'ok');
    },
  );
  check(!r7.concluido, 'emergência bloqueia');
  check(n7 == 1, 'não executa a próxima ação depois de parar tudo');
  check(r7.mensagem.contains('parada de emergência'),
      'mensagem cita a parada de emergência');
  ParadaDeEmergencia.limpar();

  // 8. Resposta inválida do planejador e ferramenta desconhecida.
  final r8 = await executarLacoDeAgente(
    pedido: 'pedido de duas etapas',
    responder: (_) async => 'não sei o que fazer',
    executar: (chamada) async =>
        reciboDeSucesso(chamada, evidencia: 'ok'),
  );
  check(!r8.concluido && r8.acoes == 0, 'planejador inválido não executa');
  check(r8.mensagem.contains('não devolveu uma ação válida'),
      'resposta inválida explicada');
  final r9 = await executarLacoDeAgente(
    pedido: 'pedido de duas etapas',
    responder: (_) async =>
        '{"ferramenta":"nao.existe","parametros":{}}',
    executar: (chamada) async =>
        reciboDeSucesso(chamada, evidencia: 'ok'),
  );
  check(!r9.concluido && r9.acoes == 0, 'ferramenta desconhecida não roda');
  check(r9.mensagem.contains('desconhecida'),
      'ferramenta desconhecida explicada');

  // 9. Parâmetro obrigatório faltando bloqueia antes de executar.
  final r10 = await executarLacoDeAgente(
    pedido: 'manda um e-mail pro João dizendo que chego às 14h e resumo do dia',
    responder: (_) async =>
        '{"ferramenta":"gmail.enviar","parametros":{"corpo":"oi"}}',
    executar: (chamada) async =>
        reciboDeSucesso(chamada, evidencia: 'ok'),
  );
  check(!r10.concluido && r10.acoes == 0, 'parâmetro faltando não executa');
  check(r10.mensagem.contains('destinatario'),
      'parâmetro faltando é explicado');

  // 10. Prazo esgotado bloqueia (relógio controlado).
  var t = 0;
  final r11 = await executarLacoDeAgente(
    pedido: 'pedido de duas etapas com prazo curto',
    limite: const LimiteDoLaco(prazoSegundos: 10),
    relogio: () => t += 6000,
    responder: (mensagens) async =>
        '{"ferramenta":"android.lanterna","parametros":{"resumo":"a${t}"}}',
    executar: (chamada) async =>
        reciboDeSucesso(chamada, evidencia: 'ok'),
  );
  check(!r11.concluido, 'prazo esgotado bloqueia');
  check(r11.mensagem.contains('prazo de 10 s'), 'mensagem cita o prazo');

  if (erros == 0) {
    print('OK: laço de agente — tetos, repetição, emergência e resposta '
        'honesta (7B).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
