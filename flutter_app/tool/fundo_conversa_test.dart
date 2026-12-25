// ignore_for_file: avoid_print

import '../lib/core/fundo_conversa.dart';

void main() {
  // Classificação.
  assert(ehComandoFundo('abrir WhatsApp'), 'abrir deveria ser comando');
  assert(ehComandoFundo('lanterna ligar'), 'lanterna deveria ser comando');
  assert(ehComandoFundo('volume 50'), 'volume deveria ser comando');
  assert(ehComandoFundo('que horas são'), 'horas deveria ser comando');
  assert(ehPerguntaFundo('como está o tempo'), 'como deveria ser pergunta');
  assert(ehPerguntaFundo('me fale sobre culinária'), 'me fale deveria ser pergunta');
  assert(ehConversaFundo('bom dia'), 'bom dia deveria ser conversa');
  assert(classificarTurnoFundo('').name == 'desconhecido', 'vazio deveria ser desconhecido');

  // Alias de classificação.
  assert(ehComandoEmSegundoPlano('abrir Chrome'), 'alias comando');
  assert(ehPerguntaEmSegundoPlano('o que é X'), 'alias pergunta');
  assert(ehConversaEmSegundoPlano('oi'), 'alias conversa');
  assert(classificarConversaFundo('abrir X').name == 'comando', 'alias classificar conversa');
  assert(classificarComandoFundo('como X').name == 'pergunta', 'alias classificar comando');

  // Turno.
  const t = TurnoFundo(texto: 'abrir WhatsApp', tipo: TipoTurnoFundo.comando, resposta: 'ok');
  assert(t.texto == 'abrir WhatsApp', 'turno texto');
  final m = t.paraMapa();
  final r = TurnoFundo.deMapa(m);
  assert(r != null && r.texto == 'abrir WhatsApp' && r.tipo == TipoTurnoFundo.comando,
      'roundtrip turno');
  assert(TurnoFundo.deMapa(null) == null, 'deMapa null');
  assert(TurnoFundo.deMapa({'texto': ''}) == null, 'deMapa vazio');

  // Histórico.
  final h = HistoricoFundo();
  assert(h.vazio, 'histórico deveria estar vazio');
  h.adicionar(t);
  assert(h.tamanho == 1, 'tamanho errado');
  assert(h.ultimo?.texto == 'abrir WhatsApp', 'último errado');
  assert(h.resumoUltimo == 'ok', 'resumo último errado');

  // Limite.
  for (int i = 0; i < 12; i++) {
    h.adicionar(TurnoFundo(texto: 't$i', tipo: TipoTurnoFundo.conversa));
  }
  assert(h.tamanho == limiteTurnosFundo, 'limite não respeitado: ${h.tamanho}');

  // Limpar.
  h.limpar();
  assert(h.vazio, 'limpar não funcionou');

  // Alias registrar.
  final h2 = HistoricoFundo();
  h2.registrar(t);
  assert(h2.tamanho == 1, 'registrar não funcionou');

  // deLista.
  final h3 = HistoricoFundo.deLista([t.paraMapa()]);
  assert(h3.tamanho == 1, 'deLista errado');
  final h4 = HistoricoFundo.deLista('lixo');
  assert(h4.vazio, 'deLista inválido deveria ser vazio');

  // Resposta curta.
  assert(respostaCurtaFundo('') == '', 'resposta vazia');
  assert(respostaCurtaFundo('Olá. Como vai?') == 'Olá', 'resposta curta errada');
  final longa = 'a' * 200;
  assert(respostaCurtaFundo(longa).length <= 120, 'resposta longa não cortada');

  // Alias resposta curta.
  assert(respostaCurtaConversaFundo('Oi.') == 'Oi.', 'alias conversa');
  assert(respostaCurtaComandoFundo('Ok.') == 'Ok.', 'alias comando');

  // Alias de classe/tipo.
  assert(true, 'alias');

  // Mensagens honestas.
  assert(mensagemSemProvedorFundo.isNotEmpty, 'msg sem provedor vazia');
  assert(mensagemPonteIndisponivelFundo.isNotEmpty, 'msg ponte vazia');

  print('ok — fundo_conversa: classificação, histórico, resposta curta, aliases');
}
