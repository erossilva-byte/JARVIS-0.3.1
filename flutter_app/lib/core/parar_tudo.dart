/// “Para tudo”: cancela fala, pausa a música e interrompe a automação — bloco 197.
///
/// O roteiro (Fase 4, botão “parar tudo”) pede um comando que cancela fala,
/// música e automação de uma vez. O léxico já tinha a intenção `parar` com a
/// frase “parar tudo”, mas nenhum executor a cumpria: “para a música” pausa só
/// a música, “para a automação” para só a tela, e “para tudo” caía na conversa.
///
/// Aqui fica a regra em Dart puro: quando o pedido é “para tudo”, o que será
/// tentado e a frase honesta do que parou ou falhou. Quem executa é
/// `services/tarefas_da_voz.dart`.
library;

import 'lexico.dart';

/// Reconhece o pedido global de parar.
///
/// Só casa com “para/parar/pare/cancela/cancelar/cancele tudo” (com ou sem
/// “por favor”/“agora”); “para a automação”, “para a música” e “para a ligação”
/// continuam com os executores específicos. Negação (“não para tudo”) fica de
/// fora.
bool pedidoDePararTudo(String texto) {
  final limpo = Lexico.limpar(texto);
  if (limpo.isEmpty) return false;
  if (RegExp(r'\b(nao|nem)\b').hasMatch(limpo)) return false;
  return RegExp(
    r'\b(?:para|parar|pare|cancela|cancelar|cancele)\s+tudo\b',
  ).hasMatch(limpo);
}

/// O que o “para tudo” vai tentar parar.
class PlanoDoParar {
  const PlanoDoParar({
    required this.fala,
    required this.musica,
    required this.automacao,
  });

  /// A fala é sempre interrompida: calar duas vozes é barato e vale mesmo
  /// quando ninguém está falando.
  factory PlanoDoParar.de({required bool musicaTocando}) => PlanoDoParar(
        fala: true,
        musica: musicaTocando,
        automacao: true,
      );

  final bool fala;
  final bool musica;
  final bool automacao;

  bool get vazio => !fala && !musica && !automacao;

  /// O que será tentado, na ordem em que a resposta cita.
  List<String> get alvos => [
        if (fala) 'fala',
        if (musica) 'música',
        if (automacao) 'automação',
      ];

  /// Resumo curto para o histórico do aparelho.
  String get resumo =>
      vazio ? 'nada estava rodando' : 'parar ${alvos.join(', ')}';
}

/// Frase honesta do que parou e do que não parou.
///
/// Nada é dado como parado sem a resposta de quem executou: o que falhou
/// aparece nomeado, e o `ok` do resultado só é verdadeiro quando tudo o que
/// foi pedido parou.
String relatarPararTudo(
  PlanoDoParar plano, {
  required bool falaOk,
  required bool musicaOk,
  required bool automacaoOk,
}) {
  if (plano.vazio) return 'Nada estava rodando para parar.';
  final parou = <String>[
    if (plano.fala && falaOk) 'fala',
    if (plano.musica && musicaOk) 'música',
    if (plano.automacao && automacaoOk) 'automação',
  ];
  final falhou = <String>[
    if (plano.fala && !falaOk) 'fala',
    if (plano.musica && !musicaOk) 'música',
    if (plano.automacao && !automacaoOk) 'automação',
  ];
  if (falhou.isEmpty) return 'Tudo parado: ${parou.join(', ')}.';
  if (parou.isEmpty) return 'Não consegui parar ${falhou.join(', ')}.';
  return 'Parei ${parou.join(', ')}; não consegui parar '
      '${falhou.join(', ')}.';
}
