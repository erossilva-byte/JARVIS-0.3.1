/// Chip (SIM) na ligação — roteiro, Fase 1, item 4.2.
///
/// O roteiro pede: “escolher chip quando há dois SIMs”. Até aqui a ligação
/// usava sempre o chip padrão do aparelho, e a frase “liga para a Ana no chip
/// 2” virava uma procura pelo contato “Ana no chip 2”.
///
/// Este arquivo só entende a frase: qual chip foi pedido e como fica o texto
/// sem a marca do chip. Quem escolhe a conta de telefone e disca é o Android
/// (`JarvisAparelho.kt`); aqui não há canal, nem permissão, nem relógio.
///
/// Regras:
/// 1. só existem chip 1 e chip 2; outro número é recusado, nunca “aproximado”;
/// 2. sem marca de chip, o pedido fica como sempre foi: chip padrão;
/// 3. a marca do chip sai do texto antes de procurar o contato.
library;

/// O chip pedido na frase e o texto sem ele.
class PedidoDeChip {
  const PedidoDeChip({this.sim, this.erro = '', required this.semChip});

  /// Chip pedido: 1 ou 2; nulo quando a frase não escolheu nenhum.
  final int? sim;

  /// Motivo da recusa; vazio quando o pedido é válido.
  final String erro;

  /// A frase sem “no chip 2” e afins, para o contato ser achado pelo nome certo.
  final String semChip;

  /// O chip pedido não existe neste app.
  bool get invalido => erro.isNotEmpty;

  /// Nenhum chip citado: o caminho de sempre.
  static const nenhum = PedidoDeChip(semChip: '');
}

/// Palavras aceitas para o chip 1 e para o chip 2.
const _simDoUm = {'1', 'um', 'primeiro', 'primeira'};
const _simDoDois = {'2', 'dois', 'duas', 'segundo', 'segunda'};

/// “no chip 2”, “sim 1”, “pelo cartão dois” — a marca vem depois da palavra.
///
/// O conector faz parte da marca: sem ele, “no” e “pelo” sobravam no nome do
/// contato e a procura falhava.
final _depois = RegExp(
    r'\b(?:(?:no|na|do|da|pelo|pela|com o|com a|usando o|usando a)\s+)?'
    r'(?:chip|sim|cart[aã]o)\s+([a-z0-9]+)',
    caseSensitive: false);

/// Números fora da faixa: recusa em vez de cair no chip padrão.
const _numerosForaDaFaixa = {
  'zero',
  'tres',
  'quatro',
  'cinco',
  'seis',
  'sete',
  'oito',
  'nove',
  'dez',
};

/// “pelo segundo chip”, “no primeiro sim” — a marca vem antes da palavra.
final _antes = RegExp(
    r'\b(?:pelo|pela|no|na|do|da|com o|com a|usando o|usando a)\s+'
    r'(primeiro|segundo|um|dois)\s+(?:chip|sim|cart[aã]o)',
    caseSensitive: false);

/// Quantos chips o app aceita escolher.
const chipsAceitos = 2;

/// Nome curto do chip, para a fala e para o histórico.
String nomeDoChip(int sim) => 'chip $sim';

/// A frase dita quando o chip pedido não existe.
String erroDeChip(String dito) =>
    'Este app só escolhe o chip 1 e o chip 2, e você pediu "$dito". '
    'Nada foi discado.';

/// Lê o chip da frase e devolve o texto sem a marca dele.
///
/// Sem marca de chip, devolve [PedidoDeChip.nenhum] com o texto original.
PedidoDeChip lerChip(String texto) {
  final achado = _depois.firstMatch(texto) ?? _antes.firstMatch(texto);
  if (achado == null) return PedidoDeChip(semChip: texto);
  final dito = achado.group(1) ?? '';
  final semMarca = texto
      .replaceRange(achado.start, achado.end, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final palavra = _semAcento(dito.toLowerCase()).trim();
  if (_simDoUm.contains(palavra)) {
    return PedidoDeChip(sim: 1, semChip: semMarca);
  }
  if (_simDoDois.contains(palavra)) {
    return PedidoDeChip(sim: 2, semChip: semMarca);
  }
  // Só número fora da faixa é recusa. “Chip do wifi” não é escolha de chip:
  // o texto fica inteiro e quem decide é o resto da interpretação.
  if (RegExp(r'^\d+$').hasMatch(palavra) || _numerosForaDaFaixa.contains(palavra)) {
    return PedidoDeChip(erro: erroDeChip(dito), semChip: semMarca);
  }
  return PedidoDeChip(semChip: texto);
}

const _de = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _semAcento(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _para[indice]);
  }
  return saida.toString();
}
