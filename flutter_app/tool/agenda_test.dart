import 'package:jarvis_nova/core/agenda.dart';

T _ok<T>(T? valor, String mensagem) {
  assert(valor != null, mensagem);
  return valor as T;
}

void main() {
  // Quarta-feira, 16/12/2026, 10h.
  final agora = DateTime(2026, 12, 16, 10, 0);

  // 1. Criar: título, participantes, data/hora e padrão de horário.
  final reuniao = _ok(
    pedidoDeAgenda('marque reunião com Maria na terça às 15h', agora: agora),
    'criar reunião não reconhecido',
  );
  assert(reuniao.tipo == TipoPedidoAgenda.criar, 'tipo errado para criar');
  assert(reuniao.titulo == 'Reunião', 'título errado: ${reuniao.titulo}');
  assert(reuniao.participantes.join(',') == 'Maria',
      'participantes errados: ${reuniao.participantes}');
  assert(reuniao.quando == DateTime(2026, 12, 22, 15, 0),
      'terça às 15h errada: ${reuniao.quando}');
  assert(reuniao.temHora, 'deveria marcar temHora');

  final consulta = _ok(
    pedidoDeAgenda('agende uma consulta médica amanhã às 9h', agora: agora),
    'consulta não reconhecida',
  );
  assert(consulta.titulo == 'Consulta médica',
      'título da consulta: ${consulta.titulo}');
  assert(consulta.quando == DateTime(2026, 12, 17, 9, 0),
      'amanhã às 9h errado: ${consulta.quando}');

  final duasPessoas = _ok(
    pedidoDeAgenda('marque reunião com Maria e João na sexta às 10h',
        agora: agora),
    'reunião com duas pessoas não reconhecida',
  );
  assert(duasPessoas.participantes.join(',') == 'Maria,João',
      'participantes: ${duasPessoas.participantes}');
  assert(duasPessoas.quando == DateTime(2026, 12, 18, 10, 0),
      'sexta às 10h errada: ${duasPessoas.quando}');

  final semHora = _ok(
    pedidoDeAgenda('agende consulta com o dentista na segunda', agora: agora),
    'compromisso sem hora não reconhecido',
  );
  assert(!semHora.temHora, 'sem hora não deveria marcar temHora');
  assert(semHora.quando == DateTime(2026, 12, 21, 9, 0),
      'segunda às 9h padrão errado: ${semHora.quando}');
  assert(
      descreverQuando(semHora.quando!, referencia: agora, temHora: false)
          .contains('sem horário citado'),
      'resumo sem hora não avisa o padrão');

  final dataExplicita = _ok(
    pedidoDeAgenda('marque consulta dia 25/12 às 14h30', agora: agora),
    'data explícita não reconhecida',
  );
  assert(dataExplicita.quando == DateTime(2026, 12, 25, 14, 30),
      'data explícita errada: ${dataExplicita.quando}');

  // 2. Remarcar e cancelar.
  final remarcar = _ok(
    pedidoDeAgenda('remarque a reunião com Maria para sexta às 9h',
        agora: agora),
    'remarcar não reconhecido',
  );
  assert(remarcar.tipo == TipoPedidoAgenda.remarcar, 'tipo errado para remarcar');
  assert(remarcar.quando == DateTime(2026, 12, 18, 9, 0),
      'novo horário errado: ${remarcar.quando}');

  final cancelar = _ok(
    pedidoDeAgenda('cancele a reunião com Maria', agora: agora),
    'cancelar não reconhecido',
  );
  assert(cancelar.tipo == TipoPedidoAgenda.cancelar,
      'tipo errado para cancelar');

  // 3. Consultar: hoje, amanhã, dia da semana e próximos dias.
  final amanha = _ok(
    pedidoDeAgenda('o que tenho amanhã?', agora: agora),
    'consulta de amanhã não reconhecida',
  );
  assert(amanha.tipo == TipoPedidoAgenda.consultar, 'tipo errado na consulta');
  assert(amanha.rotuloPeriodo == 'amanhã', 'período: ${amanha.rotuloPeriodo}');
  assert(amanha.quando == DateTime(2026, 12, 17), 'início errado');
  assert(amanha.ate == DateTime(2026, 12, 18), 'fim errado');

  final minha = _ok(
    pedidoDeAgenda('minha agenda', agora: agora),
    '“minha agenda” não reconhecida',
  );
  assert(minha.tipo == TipoPedidoAgenda.consultar, 'tipo errado em minha agenda');
  assert(minha.rotuloPeriodo == 'próximos 7 dias',
      'período padrão: ${minha.rotuloPeriodo}');

  final sexta = _ok(
    pedidoDeAgenda('tenho reunião na sexta?', agora: agora),
    'consulta de sexta não reconhecida',
  );
  assert(sexta.tipo == TipoPedidoAgenda.consultar, 'tipo errado na sexta');
  assert(sexta.rotuloPeriodo == 'sexta', 'período: ${sexta.rotuloPeriodo}');
  assert(sexta.quando == DateTime(2026, 12, 18), 'sexta errada');

  // 4. Não sequestra lembrete, tarefa, abrir tela, poema nem clima.
  assert(
      pedidoDeAgenda('me lembre de ligar para Maria amanhã às 9h',
              agora: agora) ==
          null,
      'lembrete virou compromisso');
  assert(
      pedidoDeAgenda('marque uma tarefa: comprar pão amanhã', agora: agora) ==
          null,
      'tarefa virou compromisso');
  assert(pedidoDeAgenda('abre a agenda de amanhã', agora: agora) == null,
      'abrir a agenda virou criação');
  assert(pedidoDeAgenda('qual a previsão do tempo amanhã?', agora: agora) ==
      null, 'clima virou agenda');

  // 5. Seleção do compromisso citado.
  final lista = [
    Compromisso(
      id: 'c1',
      titulo: 'Reunião com Maria',
      inicio: DateTime(2026, 12, 22, 15, 0),
      participantes: const ['Maria'],
      criadoEm: agora,
      atualizadoEm: agora,
    ),
    Compromisso(
      id: 'c2',
      titulo: 'Consulta médica',
      inicio: DateTime(2026, 12, 17, 9, 0),
      participantes: const ['Dra. Ana'],
      criadoEm: agora,
      atualizadoEm: agora,
    ),
  ];
  final porParticipante = _ok(
    selecionarCompromisso(
        'remarque a reunião com Maria para sexta às 9h', lista,
        agora: agora),
    'seleção por participante não achou',
  );
  assert(porParticipante.id == 'c1', 'seleção por participante errou');
  final porTitulo = _ok(
    selecionarCompromisso('cancele a consulta médica', lista, agora: agora),
    'seleção por título não achou',
  );
  assert(porTitulo.id == 'c2', 'seleção por título errou');
  assert(selecionarCompromisso('cancele o compromisso', lista, agora: agora) ==
      null, 'sem pista e com dois compromissos não pode escolher sozinho');
  final unico = _ok(
    selecionarCompromisso('cancele o compromisso', [lista.first],
        agora: agora),
    'com um só compromisso deveria escolher',
  );
  assert(unico.id == 'c1', 'compromisso único errado');

  // 6. Listagem.
  assert(listarCompromissos(const [], periodo: 'amanhã', agora: agora) ==
      'Nenhum compromisso para amanhã.', 'vazio errado');
  final texto = listarCompromissos([lista.first], periodo: 'hoje', agora: agora);
  assert(texto.contains('Compromissos de hoje (1):'), 'cabeçalho: $texto');
  assert(texto.contains('Reunião com Maria — terça, 22/12 às 15h'),
      'linha do compromisso: $texto');
  assert(texto.contains('Com: Maria'), 'participantes ausentes: $texto');

  // 7. Rascunho de e-mail: resposta, endereço, assunto e corpo.
  final resposta = _ok(
    pedidoDeEmail(
        'Responda ao João dizendo que aceito a reunião de quinta às 10h'),
    'pedido de resposta não reconhecido',
  );
  assert(resposta.destinatario == 'João',
      'destinatário errado: ${resposta.destinatario}');
  assert(!resposta.temEmail, 'João não tem endereço ainda');
  assert(resposta.assunto == 'Resposta', 'assunto: ${resposta.assunto}');
  assert(resposta.corpo == 'Aceito a reunião de quinta às 10h.',
      'corpo: ${resposta.corpo}');

  final comEndereco = _ok(
    pedidoDeEmail(
        'responda para Maria@Exemplo.com sobre a proposta dizendo que vou revisar'),
    'endereço no pedido não reconhecido',
  );
  assert(comEndereco.temEmail, 'endereço não foi reconhecido');
  assert(comEndereco.email == 'maria@exemplo.com',
      'endereço errado: ${comEndereco.email}');
  assert(comEndereco.assunto == 'A proposta',
      'assunto “sobre”: ${comEndereco.assunto}');
  assert(comEndereco.corpo == 'Vou revisar.',
      'corpo errado: ${comEndereco.corpo}');

  final preparar = _ok(
    pedidoDeEmail(
        'prepare um e-mail para ana@empresa.com assunto: Reunião texto: Bom dia'),
    'e-mail com assunto/texto não reconhecido',
  );
  assert(preparar.destinatario == 'ana@empresa.com',
      'destinatário: ${preparar.destinatario}');
  assert(preparar.assunto == 'Reunião', 'assunto: ${preparar.assunto}');
  assert(preparar.corpo == 'Bom dia.', 'corpo: ${preparar.corpo}');
  assert(
      descreverRascunhoEmail(RascunhoEmail(
              destinatario: 'ana@empresa.com',
              email: 'ana@empresa.com',
              assunto: 'Reunião',
              corpo: 'Bom dia.'))
          .contains('Para: ana@empresa.com'),
      'resumo do rascunho errado');

  assert(pedidoDeEmail('escreva um poema sobre o mar') == null,
      'poema virou e-mail');
  assert(pedidoDeEmail('responda o que é fotossíntese') == null,
      'pergunta comum virou e-mail');

  // 8. Endereço a partir da ficha de pessoa.
  final email = emailDoDestinatario('João', [
    (nome: 'João Silva', apelido: '', contatos: 'João Silva <joao@exemplo.com>'),
  ]);
  assert(email == 'joao@exemplo.com', 'e-mail da ficha errado: $email');

  // 9. Confirmação curta.
  assert(respostaDeConfirmacao('sim') == true, 'sim não confirmou');
  assert(respostaDeConfirmacao('pode, por favor') == true,
      'pode não confirmou');
  assert(respostaDeConfirmacao('não') == false, 'não não cancelou');
  assert(respostaDeConfirmacao('cancelar') == false, 'cancelar não cancelou');
  assert(respostaDeConfirmacao('qual é a capital da França?') == null,
      'assunto novo virou confirmação');

  // 10. Modelos e JSON ida e volta.
  final salvo = compromissosDeJson(jsonDeCompromissos(lista));
  assert(salvo.length == 2, 'JSON perdeu compromisso');
  assert(salvo.first.id == 'c2', 'ordem por horário errada');
  final registros = registrosDeJson(jsonDeRegistros([
    RegistroAcao(
      id: 'r1',
      quando: agora,
      tipo: 'compromisso',
      descricao: 'Novo compromisso preparado',
      situacao: situacaoPreparada,
    ),
  ]));
  assert(registros.single.rotuloSituacao == 'preparada',
      'registro perdeu a situação');
  assert(
      validarCompromisso(Compromisso(
              id: '',
              titulo: ' ',
              inicio: agora,
              criadoEm: agora,
              atualizadoEm: agora)) !=
          null,
      'título vazio deveria reprovar');
}
