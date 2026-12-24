// Teste puro do bloco 7C: plano persistente, JSON, retomada, vencimento,
// limite de planos, permissão pendente e aviso só em resultado/bloqueio/decisão.
// Rodar: dart --enable-asserts tool/plano_persistente_test.dart
import '../lib/core/ferramentas.dart';
import '../lib/core/laco_agente.dart';
import '../lib/core/plano_da_conversa.dart';
import '../lib/core/plano_persistente.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  final t0 = DateTime.fromMillisecondsSinceEpoch(1000000);
  final ms0 = t0.millisecondsSinceEpoch;

  List<({String ferramenta, Map<String, Object?> parametros, String descricao})>
      cincoPassos() => const [
        (
          ferramenta: 'briefing.resumo',
          parametros: <String, Object?>{},
          descricao: 'resumo do dia',
        ),
        (
          ferramenta: 'android.lanterna',
          parametros: <String, Object?>{'resumo': 'ligar'},
          descricao: 'ligar a lanterna',
        ),
        (
          ferramenta: 'gmail.listar',
          parametros: <String, Object?>{'consulta': ''},
          descricao: 'listar e-mails',
        ),
        (
          ferramenta: 'android.volume',
          parametros: <String, Object?>{'resumo': 'aumentar'},
          descricao: 'aumentar o volume',
        ),
        (
          ferramenta: 'hermes.plano',
          parametros: <String, Object?>{'pedido': 'resumo'},
          descricao: 'montar o plano',
        ),
      ];

  ReciboFerramenta ok(String ferramenta, String evid) => reciboDeSucesso(
        ChamadaFerramenta(ferramenta: ferramenta),
        evidencia: evid,
        quando: t0,
      );
  ReciboFerramenta falha(String ferramenta, String motivo) => reciboDeFalha(
        ChamadaFerramenta(ferramenta: ferramenta),
        motivo: motivo,
        quando: t0,
      );
  ReciboFerramenta pendente(String ferramenta, String pergunta) =>
      reciboPendente(
        ChamadaFerramenta(ferramenta: ferramenta),
        pergunta: pergunta,
        quando: t0,
      );

  // Criação do plano: passos numerados a partir de 1.
  final plano =
      criarPlano(pedido: 'tarefa de cinco passos', passos: cincoPassos(), agora: t0);
  check(plano.id.isNotEmpty, 'plano tem id');
  check(plano.totalPassos == 5, 'cinco passos');
  check(plano.passos.first.ordem == 1 && plano.passos.last.ordem == 5,
      'passos numerados de 1 a 5');
  check(plano.estado == EstadoTarefa.pendente, 'plano novo está pendente');
  check(plano.proximoPassoPendente?.ordem == 1, 'primeiro passo pendente é 1');
  check(plano.quandoMs == ms0, 'horário do plano');

  // Aceite: tarefa de 5 passos interrompida no passo 3 (passos 1 e 2 prontos).
  var andando = plano.comPassoConcluido(1, ok('briefing.resumo', 'resumo pronto'));
  check(andando.estado == EstadoTarefa.emCurso, 'depois do passo 1 fica em curso');
  check(andando.resultado.contains('passo 2 de 5'), 'resultado aponta o próximo');
  andando = andando.comPassoConcluido(
      2, ok('android.lanterna', 'lanterna ligada'));
  check(andando.proximoPassoPendente?.ordem == 3,
      'próximo passo pendente é 3');
  check(andando.passosConcluidos == 2, 'dois passos concluídos');
  check(andando.recibos.length == 2, 'dois recibos guardados');
  check(andando.recibos.first.evidencia == 'resumo pronto',
      'recibo do passo 1 preservado');
  check(andando.recibos.last.evidencia == 'lanterna ligada',
      'recibo do passo 2 preservado');

  // Fecha o app: grava, reabre e retoma do passo 3 com os recibos intactos.
  final gravado = planosParaJson([andando]);
  final reaberto = planosDeJson(gravado);
  check(reaberto.length == 1, 'um plano volta do JSON');
  final carregado = reaberto.first;
  check(carregado.id == andando.id && carregado.pedido == andando.pedido,
      'id e pedido preservados');
  check(carregado.totalPassos == 5, 'cinco passos preservados');
  check(carregado.passos[1].estado == EstadoPasso.concluido,
      'estado do passo 2 preservado');
  check(carregado.recibos.length == 2 &&
          carregado.recibos.every((r) => r.ok),
      'recibos dos passos 1 e 2 preservados');
  final retomada = carregado.retomarDe(t0.add(const Duration(hours: 1)));
  check(retomada.acao == AcaoDaRetomada.executar, 'retomada executa');
  check(retomada.passo?.ordem == 3, 'retoma do passo 3');
  check(retomada.plano.estado == EstadoTarefa.emCurso,
      'plano retomado fica em curso');
  check(retomada.plano.recibos.length == 2,
      'retomada mantém os recibos dos passos 1 e 2');

  // Passo 3 conclui, 4 e 5 também: plano concluída com recibos.
  var fim = retomada.plano
      .comPassoConcluido(3, ok('gmail.listar', '2 e-mails importantes'));
  fim = fim.comPassoConcluido(4, ok('android.volume', 'volume em 60%'));
  check(fim.estado == EstadoTarefa.emCurso, 'ainda falta o passo 5');
  fim = fim.comPassoConcluido(5, ok('hermes.plano', 'plano montado'));
  check(fim.estado == EstadoTarefa.concluida, 'todos ok concluem o plano');
  check(fim.todosConcluidos, 'todos os passos concluídos');
  check(fim.recibos.length == 5, 'cinco recibos ao final');
  check(fim.resultado.contains('plano concluído'), 'resultado de conclusão');
  check(fim.retomarDe(t0.add(const Duration(hours: 2))).acao ==
          AcaoDaRetomada.encerrado,
      'plano concluído não retoma');

  // Falha em um passo: plano falha e guarda o motivo.
  final comFalha = plano.comPassoConcluido(
      1, falha('briefing.resumo', 'sem conta conectada'));
  check(comFalha.estado == EstadoTarefa.falhou, 'falha marca o plano');
  check(comFalha.resultado.contains('sem conta conectada'),
      'motivo da falha no resultado');
  check(comFalha.passos.first.estado == EstadoPasso.falhou,
      'passo marcado como falhou');
  check(comFalha.retomarDe(t0).acao == AcaoDaRetomada.encerrado,
      'plano falhado não retoma');

  // Permissão pendente: fica esperando e só segue depois do “sim”.
  final esperando = plano.comPassoConcluido(
      1, pendente('gmail.enviar', 'Enviar o e-mail para o João?'));
  check(esperando.estado == EstadoTarefa.esperandoPermissao,
      'recibo pendente deixa o plano esperando permissão');
  check(esperando.passos.first.estado == EstadoPasso.aguardandoPermissao,
      'passo ficou aguardando permissão');
  check(esperando.resultado.contains('Enviar o e-mail'),
      'resultado mostra a pergunta');
  final decisao = esperando.retomarDe(t0.add(const Duration(minutes: 5)));
  check(decisao.acao == AcaoDaRetomada.esperarPermissao,
      'retomada só espera permissão');
  check(decisao.plano.estado == EstadoTarefa.esperandoPermissao,
      'plano continua esperando permissão');
  check(decisao.passo?.ordem == 1, 'passo que espera é o 1');
  check(decisao.plano.passos.first.estado == EstadoPasso.aguardandoPermissao,
      'nada avançou sem o sim');
  // Depois do “sim”: recibo ok conclui o passo e o plano volta a andar.
  final confirmado = decisao.plano.comPassoConcluido(
      1, ok('gmail.enviar', 'e-mail enviado para o João'));
  check(confirmado.passos.first.estado == EstadoPasso.concluido,
      'passo concluído depois do sim');
  check(confirmado.estado == EstadoTarefa.emCurso,
      'plano volta a ficar em curso');
  check(confirmado.proximoPassoPendente?.ordem == 2,
      'próximo passo agora é o 2');

  // Vencimento: mais de 7 dias sem fim.
  final antigo = plano.retomarDe(
    t0.add(const Duration(days: 8)),
  );
  check(antigo.acao == AcaoDaRetomada.vencido, 'plano vencido não retoma');
  check(antigo.plano.estado == EstadoTarefa.falhou,
      'plano vencido vira falha');
  check(antigo.plano.resultado.contains('vencido'), 'motivo do vencimento');
  check(antigo.passo == null, 'plano vencido não aponta passo');
  check(
      plano.planoVencido(agora: t0.add(const Duration(days: 8))),
      'oito dias vencem');
  check(
      !plano.planoVencido(agora: t0.add(const Duration(days: 6))),
      'seis dias ainda valem');
  check(
      plano.retomarDe(t0.add(const Duration(days: 6))).acao ==
          AcaoDaRetomada.executar,
      'dentro da validade retoma');

  // Parar/cancelar: não retoma nem notifica.
  final cancelado = plano.comEstado(EstadoTarefa.cancelada,
      resultado: 'parado por você', agora: t0);
  check(cancelado.retomarDe(t0).acao == AcaoDaRetomada.encerrado,
      'plano cancelado não retoma');

  // Notificação só em resultado, bloqueio ou decisão.
  check(avisoDoPlano(plano) == TipoAviso.nenhum,
      'plano pendente não notifica');
  check(avisoDoPlano(andando) == TipoAviso.nenhum,
      'plano em curso não notifica');
  check(avisoDoPlano(fim) == TipoAviso.resultado,
      'plano concluído notifica resultado');
  check(avisoDoPlano(comFalha) == TipoAviso.bloqueio,
      'plano com falha notifica bloqueio');
  check(avisoDoPlano(esperando) == TipoAviso.decisao,
      'plano esperando permissão notifica decisão');
  check(avisoDoPlano(cancelado) == TipoAviso.nenhum,
      'plano cancelado não notifica');
  check(deveNotificar(fim) && deveNotificar(comFalha) && deveNotificar(esperando),
      'os três casos avisam');
  check(!deveNotificar(andando) && !deveNotificar(plano),
      'em curso e pendente não avisam');
  check(tituloDoAviso(fim).contains('concluído'),
      'título de resultado');
  check(tituloDoAviso(comFalha).contains('bloqueado'),
      'título de bloqueio');
  check(tituloDoAviso(esperando).contains('Decisão'),
      'título de decisão');
  check(textoDoAviso(fim).contains('tarefa de cinco passos'),
      'texto do aviso cita o pedido');
  check(textoDoAviso(andando) == '', 'sem aviso não há texto');

  // Limite de planos: o mais antigo sai primeiro e não repete id.
  final lista = <PlanoPersistente>[];
  for (var i = 1; i <= limitePlanos + 3; i++) {
    lista.add(criarPlano(
      id: 'p$i',
      pedido: 'pedido $i',
      passos: cincoPassos().take(1).toList(),
      agora: t0.add(Duration(minutes: i)),
    ));
  }
  var guardados = <PlanoPersistente>[];
  for (final p in lista) {
    guardados = adicionarPlano(guardados, p);
  }
  check(guardados.length == limitePlanos, 'limite de 10 planos respeitado');
  check(guardados.first.id == 'p${limitePlanos + 3}',
      'mais recente fica na frente');
  check(!guardados.any((p) => p.id == 'p1'), 'mais antigo saiu primeiro');
  final repetido = adicionarPlano(
    guardados,
    criarPlano(
        id: guardados.first.id,
        pedido: 'atualizado',
        passos: cincoPassos().take(1).toList(),
        agora: t0),
  );
  check(repetido.length == limitePlanos, 'mesmo id não duplica');
  check(repetido.first.pedido == 'atualizado', 'mesmo id é substituído');

  // JSON corrompido vira lista vazia; versão futura é recusada.
  check(planosDeJson(null).isEmpty, 'nulo vira vazio');
  check(planosDeJson('{quebrado').isEmpty, 'texto quebrado vira vazio');
  check(planosDeJson('{"versao":1,"planos":"x"}').isEmpty,
      'planos sem lista vira vazio');
  check(planosDeJson('[1,2,3]').isEmpty, 'itens inválidos são pulados');
  check(
      planosDeJson('{"versao":99,"planos":[]}').isEmpty,
      'versão futura do arquivo é recusada');
  const misto = '{"versao":1,"planos":[{"id":"","pedido":"x"},'
      '{"id":"ok","pedido":"p","estado":"em_curso","quandoMs":1000,'
      '"passos":[{"ordem":1,"ferramenta":"briefing.resumo",'
      '"parametros":{}}]}]}';
  check(planosDeJson(misto).length == 1,
      'plano inválido na lista é pulado e o válido fica');
  check(PlanoPersistente.deJson(const {'id': 'x', 'pedido': 'y'}) == null,
      'plano sem passos é inválido');
  check(PlanoPersistente.deJson(const {'id': 'x', 'pedido': '', 'passos': []}) ==
          null,
      'plano sem pedido é inválido');

  // JSON ida e volta de um plano completo.
  final mapa = andando.paraJson();
  final voltou = PlanoPersistente.deJson(mapa);
  check(voltou != null, 'plano volta do mapa');
  check(voltou!.paraJson().toString() == mapa.toString(),
      'JSON ida e volta preserva o conteúdo');

  // 7C ligado à conversa: laço de agente vira plano guardado com recibos.
  final chamada1 = ChamadaFerramenta(
    ferramenta: 'palco.buscar',
    parametros: const {'tipo': 'imagem', 'consulta': 'motor'},
  );
  final chamada2 = ChamadaFerramenta(
    ferramenta: 'briefing.resumo',
  );
  final estadoOk = EstadoAgente(pedido: 'mostra fotos de motor e faz o resumo')
    ..registrar(PassoDoAgente(
      passo: PassoAgente.agir,
      descricao: 'buscar fotos de motor',
      ferramenta: 'palco.buscar',
      assinatura: 'palco.buscar',
      ok: true,
      observacao: 'ok',
      quandoMs: ms0,
      chamada: chamada1,
      recibo: reciboDeSucesso(chamada1, evidencia: '3 fotos', quando: t0),
    ))
    ..registrar(PassoDoAgente(
      passo: PassoAgente.agir,
      descricao: 'fazer o resumo do dia',
      ferramenta: 'briefing.resumo',
      assinatura: 'briefing.resumo',
      ok: true,
      observacao: 'ok',
      quandoMs: ms0,
      chamada: chamada2,
      recibo: reciboDeSucesso(chamada2, evidencia: 'resumo pronto', quando: t0),
    ));
  final resultadoOk = ResultadoDoLaco(
    estado: estadoOk,
    concluido: true,
    mensagem: 'Feito: fotos e resumo do dia.',
  );
  final planoOk = planoDeResultadoDoAgente(resultadoOk, agora: t0);
  check(planoOk != null, 'laço com ações vira plano');
  check(planoOk!.passos.length == 2, 'um passo por ação executada');
  check(planoOk.estado == EstadoTarefa.concluida, 'laço concluído vira plano concluído');
  check(planoOk.passos.every((p) => p.estado == EstadoPasso.concluido),
      'recibo ok conclui cada passo');
  check(planoOk.passos.first.ferramenta == 'palco.buscar' &&
          planoOk.passos.first.ordem == 1,
      'primeiro passo preserva ferramenta e ordem');
  check(planoOk.passos[1].parametros.isEmpty, 'parâmetros preservados');
  check(planoOk.passos.every((p) => p.recibo?.ok == true),
      'recibo de cada passo fica guardado');
  check(planoOk.pedido == 'mostra fotos de motor e faz o resumo',
      'plano guarda o pedido original');
  check(planoOk.resultado == resultadoOk.mensagem,
      'plano guarda a resposta honesta do laço');
  final voltouPlano = PlanoPersistente.deJson(planoOk.paraJson());
  check(voltouPlano != null && voltouPlano.passos.length == 2,
      'plano do laço sobrevive ao JSON');

  // Laço que bloqueia sem concluir vira plano falhou (nunca concluído).
  final estadoFalha = EstadoAgente(pedido: 'manda e-mail e cria evento')
    ..registrar(PassoDoAgente(
      passo: PassoAgente.agir,
      descricao: 'mandar e-mail',
      ferramenta: 'gmail.enviar',
      assinatura: 'gmail.enviar',
      quandoMs: ms0,
      chamada: ChamadaFerramenta(ferramenta: 'gmail.enviar'),
      recibo: reciboDeFalha(ChamadaFerramenta(ferramenta: 'gmail.enviar'),
          motivo: 'sem resposta do servidor', quando: t0),
    ));
  final resultadoFalha = ResultadoDoLaco(
    estado: estadoFalha,
    concluido: false,
    mensagem: 'Bloqueei: o envio falhou e não digo que foi feito.',
  );
  final planoFalha = planoDeResultadoDoAgente(resultadoFalha, agora: t0);
  check(planoFalha != null && planoFalha.estado == EstadoTarefa.falhou,
      'laço bloqueado vira plano falhou');
  check(planoFalha!.passos.single.estado == EstadoPasso.falhou,
      'passo com recibo de falha não vira concluído');
  check(!planoFalha.estado.retomavel, 'plano falhou não fica retomável');
  final avisoFalha = avisoDoPlano(planoFalha);
  check(avisoFalha == TipoAviso.bloqueio, 'plano falhou avisa bloqueio');

  // Laço parado por permissão pendente vira plano esperando permissão.
  final chamadaPend = ChamadaFerramenta(ferramenta: 'gmail.enviar');
  final estadoPend = EstadoAgente(pedido: 'manda e-mail e cria evento')
    ..registrar(PassoDoAgente(
      passo: PassoAgente.agir,
      descricao: 'mandar e-mail',
      ferramenta: 'gmail.enviar',
      assinatura: 'gmail.enviar',
      quandoMs: ms0,
      chamada: chamadaPend,
      recibo: reciboPendente(chamadaPend,
          pergunta: 'Confirma o envio do e-mail?', quando: t0),
    ));
  final resultadoPend = ResultadoDoLaco(
    estado: estadoPend,
    concluido: false,
    mensagem: 'Preciso de permissão: confirma o envio do e-mail?',
  );
  final planoPend = planoDeResultadoDoAgente(resultadoPend, agora: t0);
  check(planoPend != null &&
          planoPend.estado == EstadoTarefa.esperandoPermissao,
      'recibo pendente vira plano esperando permissão');
  check(planoPend!.passos.single.estado == EstadoPasso.aguardandoPermissao,
      'passo espera permissão');
  check(planoPend.passos.single.pergunta.contains('Confirma'),
      'pergunta de permissão fica no passo');
  check(avisoDoPlano(planoPend) == TipoAviso.decisao,
      'plano esperando permissão avisa decisão');
  check(planoPend.estado.retomavel, 'plano esperando permissão é retomável');
  check(planoDeResultadoDoAgente(
          ResultadoDoLaco(
              estado: EstadoAgente(pedido: 'oi'),
              concluido: false,
              mensagem: 'sem ações'),
          agora: t0) ==
      null, 'laço sem ação não gera plano');

  // “meus planos” e a resposta com o estado real.
  check(pedidoDeListarPlanos('meus planos'), 'reconhece “meus planos”');
  check(pedidoDeListarPlanos('quais planos eu tenho?'), 'reconhece “quais planos”');
  check(pedidoDeListarPlanos('lista os planos guardados'), 'reconhece “lista os planos”');
  check(pedidoDeListarPlanos('MEUS PLANOS'), 'maiúsculas também');
  check(!pedidoDeListarPlanos('planeja isso passo a passo'),
      '“planeja” não é lista de planos');
  check(!pedidoDeListarPlanos('como está o tempo?'), 'conversa não é lista');
  check(!pedidoDeListarPlanos('toca uma música'), 'comando não é lista');
  final respostaVazia = respostaDosPlanos(const []);
  check(respostaVazia.contains('Nenhum plano'), 'sem plano responde honesto');
  final resposta = respostaDosPlanos([planoOk, planoPend]);
  check(resposta.contains('2 planos'), 'resposta conta os planos');
  check(resposta.contains(planoOk.pedido), 'resposta mostra o pedido');
  check(resposta.contains('Concluída'), 'resposta mostra o estado concluído');
  check(resposta.contains('Esperando permissão'),
      'resposta mostra o estado esperando permissão');
  check(resposta.contains('em andamento'), 'resposta aponta plano aberto');

  if (erros == 0) {
    print('OK: plano persistente — JSON, retomada do passo certo, permissão '
        'pendente, vencimento, limite e aviso só em resultado/bloqueio/'
        'decisão (7C).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
