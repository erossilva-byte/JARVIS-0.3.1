/// Visão da tela: o que a leitura encontrou, o que dá para fazer e o que é
/// arriscado.
///
/// Dart puro, como o resto do núcleo: sem Flutter, sem rede e sem tocar em
/// nada. Transformar a árvore lida em "entendimento" aqui é o que permite
/// testar sem aparelho — e o que deixa explícito que entender a tela não é
/// agir nela. Quem age é `AcessibilidadeService`, e só depois do "sim".
library;

import 'acessibilidade.dart';

/// Risco conhecido de um alvo, pelo texto do botão.
///
/// Não é adivinhação de intenção: são verbos que, na prática, concluem algo que
/// não volta atrás. O app não bloqueia esses toques — avisa antes, em voz alta,
/// e a confirmação continua sendo uma só.
const _riscos = <String, String>{
  'enviar': 'A mensagem sai na hora e não dá para retirar do aparelho de quem recebe.',
  'apagar': 'O que for apagado não volta.',
  'excluir': 'O que for excluído não volta.',
  'deletar': 'O que for apagado não volta.',
  'remover': 'O que for removido não volta.',
  'pagar': 'É dinheiro: confira o valor antes de eu tocar.',
  'comprar': 'É uma compra: confira o valor antes de eu tocar.',
  'transferir': 'É uma transferência de dinheiro.',
  'confirmar': 'Confirmar aqui costuma concluir a operação.',
  'aceitar': 'Aceitar costuma valer para sempre.',
  'bloquear': 'Bloquear muda o que a outra pessoa pode fazer.',
  'denunciar': 'Denúncia é registrada e não dá para retirar.',
  'ligar': 'A ligação começa a chamar na hora.',
  'desligar': 'Desligar corta o que está acontecendo agora.',
};

const _semAcentoDe = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _semAcentoPara = 'aaaaaeeeeiiiiooooouuuuc';

String _semAcento(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _semAcentoDe.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _semAcentoPara[indice]);
  }
  return saida.toString();
}

String _limpar(String texto) =>
    _semAcento(texto).replaceAll(RegExp(r'\s+'), ' ').trim();

/// Aviso do risco do alvo; vazio quando o toque é só navegação.
String riscoDaAcao(String alvo) => _riscos[_limpar(alvo)] ?? '';

/// O que a tela oferece agora.
class AcaoNaTela {
  const AcaoNaTela({required this.alvo, this.destrutiva = false});

  /// Texto exato do elemento — é ele que vai para o Android no toque.
  final String alvo;

  /// Conclui algo que não volta atrás (enviar, apagar, pagar…).
  final bool destrutiva;

  /// Frase do risco; vazia quando não há.
  String get aviso => destrutiva ? riscoDaAcao(alvo) : '';
}

/// A tela lida, já organizada: o que ela mostra, o que permite fazer e uma
/// impressão digital do conteúdo.
///
/// A impressão existe por um motivo concreto: entre a pergunta "posso tocar?"
/// e o "sim" pode passar tempo, e a tela pode ter mudado. Tocar no texto certo
/// numa tela diferente é como se aperta o botão errado.
class TelaVista {
  const TelaVista({
    required this.pacote,
    required this.titulo,
    required this.impressao,
    required this.textos,
    required this.acoes,
    required this.quantidade,
    required this.limitada,
  });

  final String pacote;
  final String titulo;
  final String impressao;
  final List<String> textos;
  final List<AcaoNaTela> acoes;
  final int quantidade;
  final bool limitada;

  /// Nada legível: o app protege a tela ou a janela não tem texto.
  bool get protegida => textos.isEmpty;

  bool get temAcoes => acoes.isNotEmpty;

  /// Alvos destrutivos, para o aviso na confirmação.
  List<AcaoNaTela> get arriscadas =>
      acoes.where((acao) => acao.destrutiva).toList(growable: false);

  factory TelaVista.deElementos({
    required String pacote,
    required List<ElementoDeTela> elementos,
    bool limitada = false,
  }) {
    final vistos = <String>{};
    final textos = <String>[];
    final acoes = <AcaoNaTela>[];
    final alvos = <String>{};
    for (final elemento in elementos) {
      final texto = elemento.texto.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (texto.isNotEmpty && vistos.add(texto.toLowerCase())) textos.add(texto);
      // Campo de texto não é alvo: o app não toca em campo nem digita nada.
      if (!elemento.clicavel || elemento.campo) continue;
      if (texto.isEmpty || texto.length > 60) continue;
      if (!alvos.add(texto.toLowerCase())) continue;
      acoes.add(AcaoNaTela(alvo: texto, destrutiva: riscoDaAcao(texto).isNotEmpty));
    }
    final titulo = textos.firstWhere(
      (texto) => texto.toLowerCase() != 'campo de texto',
      orElse: () => '',
    );
    return TelaVista(
      pacote: pacote,
      titulo: titulo,
      impressao: impressaoDaTela(pacote: pacote, elementos: elementos),
      textos: List.unmodifiable(textos),
      acoes: List.unmodifiable(acoes),
      quantidade: elementos.length,
      limitada: limitada,
    );
  }
}

/// FNV-1a 32 bits sobre o texto normalizado, na ordem da árvore.
///
/// Não é criptografia: serve só para dizer "esta tela é a mesma de antes".
/// Ordem e repetição contam, porque uma mensagem nova no topo muda a tela.
String impressaoDaTela({
  required String pacote,
  required List<ElementoDeTela> elementos,
}) {
  var hash = 0x811c9dc5;
  void comer(String texto) {
    for (final unidade in texto.codeUnits) {
      hash ^= unidade;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
  }

  comer(_limpar(pacote));
  comer('|');
  comer(elementos.length.toString());
  for (final elemento in elementos) {
    comer('|');
    comer(_limpar(elemento.texto));
    comer(elemento.clicavel ? 'c' : '-');
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

/// Ações que fazem sentido propor agora, com o pedido do usuário na frente.
///
/// "Tocar em Enviar" propõe "Enviar" primeiro; sem pedido, vale a ordem da
/// tela. O limite é curto de propósito: a resposta é falada, não é uma lista.
List<AcaoNaTela> acoesPropostas(
  TelaVista tela, {
  String pedido = '',
  int limite = 3,
}) {
  if (tela.acoes.isEmpty || limite <= 0) return const [];
  final palavras = _limpar(pedido)
      .split(' ')
      .where((palavra) => palavra.length >= 4)
      .toList(growable: false);
  final escolhidas = <AcaoNaTela>[];
  final usadas = <String>{};
  if (palavras.isNotEmpty) {
    for (final acao in tela.acoes) {
      final alvo = _limpar(acao.alvo);
      if (palavras.any(alvo.contains)) {
        if (usadas.add(alvo)) escolhidas.add(acao);
        if (escolhidas.length >= limite) return escolhidas;
      }
    }
  }
  for (final acao in tela.acoes) {
    if (escolhidas.length >= limite) break;
    if (usadas.add(_limpar(acao.alvo))) escolhidas.add(acao);
  }
  return escolhidas;
}

/// A frase dos toques possíveis. Nada aqui executa nada.
String propostaEmFrase(List<AcaoNaTela> acoes) {
  if (acoes.isEmpty) return '';
  final nomes = acoes.map((acao) => '"${acao.alvo}"').join(', ');
  return 'Posso tocar em $nomes — diga "tocar em ${acoes.first.alvo}" '
      'e eu pergunto antes de tocar.';
}

/// Quando a tela não entrega texto, o caminho honesto é outro: a visão, com um
/// print que o próprio usuário anexa. O app não tira print sozinho.
const fraseDeVisaoSemTela =
    'Não encontrei texto legível nesta tela — apps de banco e alguns de '
    'mensagem bloqueiam a leitura. Se quiser, tire um print e anexe no chat: eu '
    'olho a imagem pela visão, digo só o que aparece e não toco em nada sem o '
    'seu "sim".';

/// O que a leitura entendeu, em uma frase falada.
String resumoDaTelaVista(TelaVista tela, {int amostra = 5}) {
  if (tela.protegida) return fraseDeVisaoSemTela;
  final onde = tela.pacote.trim().isEmpty ? 'na tela atual' : 'em ${tela.pacote}';
  final plural = tela.quantidade == 1 ? 'elemento' : 'elementos';
  final titulo = tela.titulo.trim().isEmpty ? '' : 'Tela "${tela.titulo}". ';
  final vistos = tela.textos
      .take(amostra)
      .map((texto) => texto.length > 40 ? '${texto.substring(0, 40)}…' : texto)
      .join(' · ');
  final base = '$titulo'
      'Li ${tela.quantidade} $plural $onde: $vistos.';
  final limite = tela.limitada
      ? ' A leitura parou no limite de $limiteNosTela elementos.'
      : '';
  final proposta = tela.temAcoes
      ? ' ${propostaEmFrase(acoesPropostas(tela))}'
      : ' Não encontrei botão tocável nesta tela.';
  return '$base$limite$proposta';
}
