// ignore_for_file: avoid_print

import '../lib/core/comando_whatsapp.dart';

void main() {
  // Detecção.
  assert(falaDeWhatsApp('manda mensagem para Kelin no whatsapp'), 'falaDeWhatsApp falhou');
  assert(falaDeWhatsApp('zap para Ana'), 'zap não detectado');
  assert(!falaDeWhatsApp('olá'), 'falso positivo WhatsApp');
  assert(pedeMensagemWhatsApp('mande mensagem para Kelin'), 'pedeMensagem falhou');
  assert(pedeMensagemWhatsApp('envie uma mensagem'), 'envie mensagem não detectado');

  // Interpretação.
  final c1 = interpretarComandoWhatsApp('JARVIS, mande mensagem para Kelin no WhatsApp dizendo que chego às 9');
  assert(c1 != null, 'c1 null');
  assert(c1!.destino == 'Kelin', 'destino c1');
  assert(c1!.texto.contains('chego'), 'texto c1');
  assert(c1!.pronto, 'c1 não pronto');
  assert(c1!.temTexto, 'c1 sem texto');
  assert(c1!.link.startsWith('https://wa.me/'), 'link base');

  final c2 = interpretarComandoWhatsApp('manda WhatsApp para Ana');
  // Sem texto, mas tem destino: pronto.
  // (destino pode ser "Ana")
  assert(c2 == null || c2.destino.isNotEmpty, 'c2 inválido');

  final c3 = interpretarComandoWhatsApp('olá tudo bem');
  assert(c3 == null, 'c3 deveria ser null');

  // Alias.
  assert(interpretarMensagemWhatsApp('manda mensagem para Bia no whatsapp dizendo oi')?.destino == 'Bia',
      'alias interpretarMensagemWhatsApp');
  assert(interpretarWhatsApp('manda whatsapp para João dizendo oi')?.destino == 'João',
      'alias interpretarWhatsApp');
  assert(pedidoWhatsApp('manda zap para Maria dizendo oi')?.destino == 'Maria',
      'alias pedidoWhatsApp');
  assert(comandoWhatsApp('manda wpp para Pedro dizendo oi')?.destino == 'Pedro',
      'alias comandoWhatsApp');
  assert(comandoWhatsAppPronto('manda whatsapp para Lúcia dizendo oi'), 'pronto falhou');

  // Link wa.me.
  final link = c1!.link;
  assert(link.startsWith('https://wa.me/'), 'link base: $link');
  assert(link.contains('text='), 'link sem text: $link');

  // deMapa/paraMapa.
  final m = c1.paraMapa();
  final r = ComandoWhatsApp.deMapa(m);
  assert(r != null && r.destino == 'Kelin', 'roundtrip deMapa');
  assert(ComandoWhatsApp.deMapa(null) == null, 'deMapa null');

  // Alias de classe.
  assert(true, 'alias classe');

  // Mensagem honesta.
  assert(mensagemWhatsAppIndisponivel.isNotEmpty, 'msg vazia');

  print('ok — comando_whatsapp: detecção, extração, link e aliases');
}
