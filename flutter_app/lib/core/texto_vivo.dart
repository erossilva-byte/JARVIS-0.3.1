/// Texto visível que acompanha a persona em vigor — Fase 5.3 do roteiro.
///
/// Em vez de cada tela repetir “JARVIS” ou testar o modo, o texto nasce com
/// “JARVIS” e passa por aqui na hora de mostrar: em modo ULTRON vira “ULTRON”.
/// Nomes que não são da persona ficam intactos: “JARVIS Nova” (nome do app no
/// Android), “JARVIS-Nova” (User-Agent), “JARVIS no celular” (nome do
/// certificado de pareamento) e o caminho “O JARVIS do PC” (o app do PC).
///
/// Dart puro: nada aqui depende de Flutter, de som ou de rede.
library;

import 'persona.dart';

/// Troca “JARVIS” e “J.A.R.V.I.S.” do texto pela persona em vigor.
String comPersona(String texto) {
  if (texto.isEmpty) return texto;
  var saida = texto
      .replaceAll('J.A.R.V.I.S. Nova', '\u0001NOVA2\u0001')
      .replaceAll('JARVIS Nova', '\u0001NOVA\u0001')
      .replaceAll('JARVIS-Nova', '\u0001UA\u0001')
      .replaceAll('JARVIS no celular', '\u0001CELULAR\u0001')
      .replaceAll('JARVIS do PC', '\u0001PCD\u0001');
  final persona = PersonaAtiva.atual;
  saida = saida
      .replaceAll('J.A.R.V.I.S.', persona.nome)
      .replaceAll('JARVIS', persona.curto);
  return saida
      .replaceAll('\u0001NOVA2\u0001', 'J.A.R.V.I.S. Nova')
      .replaceAll('\u0001NOVA\u0001', 'JARVIS Nova')
      .replaceAll('\u0001UA\u0001', 'JARVIS-Nova')
      .replaceAll('\u0001CELULAR\u0001', 'JARVIS no celular')
      .replaceAll('\u0001PCD\u0001', 'JARVIS do PC');
}
