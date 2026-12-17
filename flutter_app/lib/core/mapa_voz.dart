/// O mapa da voz: o que o JARVIS abre e faz quando você fala.
///
/// Sai da mesma tabela que o app usa para abrir as telas, então não há lista
/// paralela para envelhecer: acrescentar uma tela em `TelaJarvis` já a coloca
/// aqui. A pergunta “quais telas você abre?” é respondida no aparelho, sem
/// provedor de IA.
library;

import 'lexico.dart';
import 'modo_tatico.dart';
import 'pedido_abrir.dart';
import 'texto_vivo.dart';

class CategoriaDaVoz {
  const CategoriaDaVoz(this.titulo, this.itens, {this.nota = ''});

  final String titulo;
  final List<String> itens;

  /// Frase que explica o alcance da categoria.
  final String nota;
}

/// Caminhos que respondem por voz sem serem intenção do léxico.
///
/// Só fica aqui o que não é pedido de ação do dicionário: ensinar o apelido é
/// memória, não verbo. O resto do catálogo nasce de [Lexico.exemplo], para não
/// existir uma segunda lista de verbos envelhecendo ao lado da primeira.
const _foraDoLexico = <String>[
  'o apelido do Murilo é Murilin',
];

/// Caminhos que não são tela do app, gerados do dicionário único (Fase 2).
///
/// Com um modo tático, só entram as intenções cujo grupo o modo libera.
List<String> caminhosDaVoz({ModoTatico? modo}) {
  final ativo = modo ?? ModoTaticoAtivo.modo;
  return [
    for (final intencao in Lexico.ordemDePrioridade)
      if (ativo.permite(grupoDaIntencao(intencao)) &&
          Lexico.exemploDe(intencao).isNotEmpty)
        Lexico.exemploDe(intencao),
    if (ativo.permite(GrupoDeFerramentas.memoria)) ..._foraDoLexico,
  ];
}

/// Catálogo pronto para a tela do mapa da voz, já filtrado pelo modo tático.
List<CategoriaDaVoz> mapaDaVoz({ModoTatico? modo}) {
  final ativo = modo ?? ModoTaticoAtivo.modo;
  final telas = [
    for (final tela in TelaJarvis.values)
      if (ativo.permite(grupoDaTela(tela))) 'abre ${tela.rotulo}',
  ];
  final ocultas = TelaJarvis.values.length - telas.length;
  return [
    CategoriaDaVoz(
      comPersona('Telas do JARVIS'),
      telas,
      nota: '${telas.length} telas abrem pelo nome, com o app aberto ou fechado.'
          '${ocultas == 0 ? '' : ' Modo ${ativo.nome}: $ocultas tela(s) fora '
              'do filtro.'}',
    ),
    CategoriaDaVoz(
      'Apps, mensagens e aparelho',
      caminhosDaVoz(modo: ativo),
      nota: 'Abrir app já na ação, mensagem, ligação, música e comandos do '
          'celular. Apelido de contato também se ensina falando.'
          '${ativo == ModoTatico.livre ? '' : ' No modo ${ativo.nome}, só os '
              'caminhos liberados aparecem aqui.'}',
    ),
  ];
}

/// Quantas telas o mapa cobre hoje.
int get totalDeTelasPorVoz => TelaJarvis.values.length;

String _semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString();
}

String _limpo(String texto) =>
    _semAcento(texto).replaceAll(RegExp(r'\s+'), ' ').trim();

final _pedeLista = RegExp(
    r'\b(quais|que|lista|listar|mostra|mostrar|mostre|ver|existe|existem)\b');
final _assunto = RegExp(r'\b(tela|telas|comando|comandos|voz|fala|funcao|funcoes)\b');

/// Resposta falada para “quais telas você abre?”; `null` quando não é pergunta
/// de mapa.
String? respostaMapaDaVoz(String texto) {
  final limpo = _limpo(texto);
  if (limpo.isEmpty) return null;
  // “abre o mapa da voz” é comando de abrir tela, não pergunta.
  if (RegExp(r'^\s*(abre|abrir|exibe|exibir|mostra|mostrar)\b').hasMatch(limpo) &&
      limpo.contains('mapa da voz')) {
    return null;
  }
  if (!_pedeLista.hasMatch(limpo) || !_assunto.hasMatch(limpo)) return null;
  if (limpo.contains('como ') && !limpo.contains('quais')) return null;
  final modo = ModoTaticoAtivo.modo;
  if (modo != ModoTatico.livre) {
    final visiveis =
        TelaJarvis.values.where((tela) => modo.permite(grupoDaTela(tela))).length;
    return 'No modo ${modo.nome}, abro $visiveis de $totalDeTelasPorVoz telas por '
        'voz e só os caminhos liberados. As ações do aparelho continuam '
        'valendo. Para liberar tudo, diga: troca para o modo Livre.';
  }
  return 'Consigo abrir $totalDeTelasPorVoz telas por voz, de “abre a memória” a '
      '“abre as configurações”. Também abro apps já na conversa, mando mensagem, '
      'ligo, controlo música e o aparelho, e aprendo apelido de contato. '
      'Para ver a lista completa, diga: abre o mapa da voz.';
}
