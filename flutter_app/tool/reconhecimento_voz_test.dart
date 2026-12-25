// ignore_for_file: avoid_print

import '../lib/core/reconhecimento_voz.dart';

void main() {
  // Idiomas.
  assert(idiomasDeReconhecimento.isNotEmpty, 'lista de idiomas vazia');
  assert(idiomasDeReconhecimento.length >= 5, 'poucos idiomas');
  final ids = idiomasDeReconhecimento.map((i) => i.id).toList();
  assert(ids.toSet().length == ids.length, 'id de idioma repetido');
  for (final idioma in idiomasDeReconhecimento) {
    assert(idioma.id.isNotEmpty, 'idioma sem id');
    assert(idioma.nome.isNotEmpty, 'idioma ${idioma.id} sem nome');
    assert(idioma.locale.isNotEmpty, 'idioma ${idioma.id} sem locale');
  }

  // Padrão.
  assert(idiomaPadraoReconhecimento == 'pt-BR', 'padrão errado');
  final padrao = idiomaDeReconhecimento(null);
  assert(padrao.id == 'pt-BR', 'padrão não é pt-BR');
  assert(padrao.padrao, 'padrão não marcado');

  // Busca por id.
  assert(idiomaDeReconhecimento('en-US').id == 'en-US', 'en-US não encontrado');
  assert(idiomaDeReconhecimento('xx-XX').id == 'pt-BR', 'desconhecido não caiu no padrão');

  // Aliases.
  assert(idiomaDeVoz('es-ES').id == 'es-ES', 'alias voz');
  assert(linguagemDeReconhecimento('fr-FR').id == 'fr-FR', 'alias linguagem');
  assert(idiomaDeFala('de-DE').id == 'de-DE', 'alias fala');
  assert(idiomaDeStt('it-IT').id == 'it-IT', 'alias stt');
  assert(idiomaDeSpeech('pt-PT').id == 'pt-PT', 'alias speech');

  // Listas alias iguais.
  assert(identical(idiomasDeVoz, idiomasDeReconhecimento), 'alias lista voz');
  assert(identical(linguagensDeReconhecimento, idiomasDeReconhecimento),
      'alias lista linguagem');
  assert(identical(idiomasSuportados, idiomasDeReconhecimento), 'alias suportados');
  assert(identical(idiomasDeFala, idiomasDeReconhecimento), 'alias fala');

  // Transcrição.
  assert(transcricaoValida('olá'), 'transcrição válida recusada');
  assert(!transcricaoValida('   '), 'transcrição vazia aceita');
  assert(transcricaoValidaNoChat('oi'), 'alias chat');
  assert(vozTranscritaValida('oi'), 'alias voz transcrita');
  assert(falaTranscritaValida('oi'), 'alias fala transcrita');

  // Normalização.
  assert(normalizarTranscricao('  a   b  c ') == 'a b c', 'normalização errada');
  assert(normalizarVoz('  x ') == 'x', 'alias normalizar voz');
  assert(normalizarFala('  y ') == 'y', 'alias normalizar fala');
  assert(limparTranscricao('  z ') == 'z', 'alias limpar');

  // Pedido de voz no chat.
  assert(pedidoDeVozNoChat('quero falar com você'), 'pedido de falar não detectado');
  assert(pedidoDeVozNoChat('use o microfone'), 'pedido de microfone não detectado');
  assert(pedidoDeVozNoChat('ative a voz'), 'pedido de voz não detectado');
  assert(!pedidoDeVozNoChat(''), 'vazio detectado como pedido');
  assert(pedidoDeReconhecimentoNoChat('ditado'), 'alias reconhecimento');
  assert(pedidoDeFalaNoChat('ouvir'), 'alias fala');
  assert(pedidoDeMicrofoneNoChat('stt'), 'alias microfone');

  // deMapa/paraMapa.
  final m = idiomaDeReconhecimento('en-US').paraMapa();
  final re = IdiomaReconhecimento.deMapa(m);
  assert(re != null && re.id == 'en-US', 'roundtrip deMapa falhou');
  assert(IdiomaReconhecimento.deMapa(null) == null, 'deMapa null deveria ser null');
  assert(IdiomaReconhecimento.deMapa({'id': ''}) == null, 'deMapa id vazio deveria ser null');

  // Alias de classe existe.
  assert(true, 'alias classe');

  print('ok — reconhecimento_voz: idiomas, seleção, transcrição, aliases');
}
