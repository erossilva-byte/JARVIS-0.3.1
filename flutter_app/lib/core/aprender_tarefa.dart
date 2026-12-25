/// Aprender tarefas novas pelo chat: o usuário ensina um procedimento numa
/// frase (“aprenda a tarefa X: passo 1; passo 2”) e ele vira uma habilidade em
/// Markdown na pasta local do app, lida pelo `HabilidadesService`.
///
/// Nada de execução escondida: a tarefa aprendida entra no pedido ao provedor
/// de IA quando o nome dela aparece na conversa, como qualquer habilidade em
/// Markdown. Sem provedor, ela fica guardada e visível na tela Habilidades.
library;

const limitePassosTarefa = 12;
const limiteCaracteresPasso = 240;
const limiteNomeTarefa = 60;
const prefixoArquivoAprendida = 'aprendida-';

/// Tarefa ensinada pelo usuário no chat.
class PedidoAprenderTarefa {
  const PedidoAprenderTarefa({required this.nome, required this.passos});

  final String nome;
  final List<String> passos;

  /// Nome do arquivo na pasta local de habilidades (sem `.md`).
  String get arquivo => arquivoDaTarefa(nome);

  /// Resumo curto para o histórico de execuções.
  String get resumo => 'aprender tarefa $nome';
}

/// Pedido para apagar uma tarefa aprendida pelo chat.
class PedidoEsquecerTarefa {
  const PedidoEsquecerTarefa(this.nome);

  final String nome;
  String get arquivo => arquivoDaTarefa(nome);
  String get resumo => 'esquecer tarefa $nome';
}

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

String _limpo(String texto) => texto.replaceAll(RegExp(r'\s+'), ' ').trim();

/// Nome de arquivo seguro e estável para a tarefa: “Revisar texto” vira
/// `aprendida-revisar-texto`. Sem acento, sem espaço e sem caminho.
String arquivoDaTarefa(String nome) {
  final base = _semAcento(nome)
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final curto = base.length > 48 ? base.substring(0, 48) : base;
  return '$prefixoArquivoAprendida${curto.isEmpty ? 'tarefa' : curto}';
}

/// Gatilhos que fazem a tarefa entrar na conversa quando o nome é citado.
List<String> gatilhosDaTarefa(String nome) {
  final n = _limpo(nome);
  if (n.isEmpty) return const [];
  return [n];
}

/// Markdown da tarefa no mesmo formato das habilidades do cofre
/// (`frontmatter` com nome, descrição, gatilhos e origem + passos numerados).
String markdownDaTarefa(PedidoAprenderTarefa pedido) {
  final passos = <String>[];
  for (var i = 0; i < pedido.passos.length; i++) {
    passos.add('${i + 1}. ${pedido.passos[i]}');
  }
  return '---\n'
      'nome: ${pedido.nome}\n'
      'descricao: Tarefa ensinada por você no chat.\n'
      'gatilhos: ${gatilhosDaTarefa(pedido.nome).join(', ')}\n'
      'origem: aprendida\n'
      '---\n\n'
      '${passos.join('\n')}\n';
}

/// Tira numeração, marcadores e “passo N:” do começo de cada passo.
String _limparPasso(String bruto) {
  var passo = bruto
      .replaceAll(
          RegExp(r'^\s*(?:[-*•]|\d+\s*[.)]|passo\s+\d+\s*[:.)\-])\s*',
              caseSensitive: false),
          '')
      .trim();
  if (passo.length > limiteCaracteresPasso) {
    passo = '${passo.substring(0, limiteCaracteresPasso).trimRight()}…';
  }
  return passo;
}

List<String> _dividirPassos(String bruto) {
  // Separadores explícitos: linha nova, ponto e vírgula, seta ou “passo N:”.
  // O texto corrido não é cortado em “depois”/“então” para não quebrar um
  // passo que já é uma frase só.
  final normalizado = bruto
      .replaceAll('\r', '\n')
      .replaceAll(RegExp(r'\s*(?:→|->)\s*'), '\n')
      .replaceAll(RegExp(r';\s*'), '\n')
      .replaceAll(RegExp(r'\s*[;]\s*'), '\n');
  final partes = <String>[];
  for (final linha in normalizado.split('\n')) {
    // “passo 1: abrir; passo 2: digitar” também vira dois passos.
    for (final pedaco in linha
        .split(RegExp(r'(?=\bpasso\s+\d+\s*[:.\-])', caseSensitive: false))) {
      final limpo = _limparPasso(pedaco);
      if (limpo.isNotEmpty) partes.add(limpo);
    }
  }
  return partes;
}

/// Lê o pedido de aprender tarefa. Devolve `null` quando a frase não é isso.
///
/// Formas aceitas (com acento ou sem, caixa livre):
/// - “aprenda a tarefa Revisar texto: leia tudo; corrija; resuma”
/// - “aprender tarefa X: passo 1. passo 2.”
/// - “ensine o procedimento X: …”
/// - “nova tarefa X: …”
///
/// Exige o verbo explícito e um separador (`:` ou `-`) entre o nome e os
/// passos: conversa comum nunca vira tarefa.
PedidoAprenderTarefa? pedidoDeAprenderTarefa(String texto) {
  // Quebras de linha são preservadas: cada linha é um passo. Só os espaços
  // dentro de cada linha são simplificados.
  final base = texto
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .map(_limpo)
      .join('\n')
      .trim();
  if (base.isEmpty) return null;
  final minusculo = _semAcento(base);
  final verbo = RegExp(
      r'^(?:aprenda|aprende|aprender|ensine|ensina|me ensine|me ensina)\s+(?:a\s+|o\s+)?(?:tarefa|habilidade|procedimento)\s+|^(?:nova|novo)\s+(?:tarefa|habilidade|procedimento)\s+',
      caseSensitive: false);
  final achado = verbo.firstMatch(minusculo);
  if (achado == null) return null;
  final resto = base.substring(achado.end).trim();
  if (resto.isEmpty) return null;
  // Separa nome e passos no primeiro “:”, “ - ” ou quebra de linha (o nome
  // não pode engolir os passos).
  final separador = RegExp(r'\s*[:]\s*|\s+[-–—]\s+|\n\s*').firstMatch(resto);
  if (separador == null) return null;
  var nome = resto.substring(0, separador.start).replaceAll('\n', ' ').trim();
  final corpo = resto.substring(separador.end).trim();
  if (nome.isEmpty || corpo.isEmpty) return null;
  nome = nome.replaceAll(RegExp(r'[.!?]+$'), '').trim();
  if (nome.length > limiteNomeTarefa) {
    nome = nome.substring(0, limiteNomeTarefa).trim();
  }
  if (nome.isEmpty) return null;
  final passos = _dividirPassos(corpo).take(limitePassosTarefa).toList();
  if (passos.isEmpty) return null;
  return PedidoAprenderTarefa(nome: nome, passos: passos);
}

/// “esqueça a tarefa X”, “esquecer tarefa X”, “apague a tarefa X”,
/// “remova a habilidade X”. Só casa com verbo + tarefa/habilidade.
PedidoEsquecerTarefa? pedidoDeEsquecerTarefa(String texto) {
  final base = _limpo(texto);
  if (base.isEmpty) return null;
  final minusculo = _semAcento(base);
  final verbo = RegExp(
      r'^(?:esqueca|esquecer|apague|apaga|apagar|remova|remove|remover|delete|deletar)\s+(?:a\s+|o\s+)?(?:tarefa|habilidade|procedimento)\s+(.+)$',
      caseSensitive: false);
  final achado = verbo.firstMatch(minusculo);
  if (achado == null) return null;
  // Pega o nome com os acentos originais (o tamanho é o mesmo sem acento).
  var nome = base
      .substring(base.length - achado.group(1)!.length)
      .replaceAll(RegExp(r'[.!?]+$'), '')
      .trim();
  if (nome.isEmpty) return null;
  if (nome.length > limiteNomeTarefa) {
    nome = nome.substring(0, limiteNomeTarefa).trim();
  }
  return PedidoEsquecerTarefa(nome);
}

/// “quais tarefas você aprendeu”, “lista as tarefas aprendidas”,
/// “o que você aprendeu de tarefas”. Frase comum (“o que aprendeu hoje?”) não casa.
bool pedidoDeListarTarefas(String texto) {
  final t = _semAcento(_limpo(texto));
  if (t.isEmpty || t.length > 120) return false;
  if (!t.contains('tarefa') &&
      !t.contains('habilidade') &&
      !t.contains('procedimento')) {
    return false;
  }
  return RegExp(
          r'(?:quais|que|lista|liste|mostra|mostre|ver)\b.*\b(?:aprendeu|aprendidas|aprendidos|aprendi|ensinadas)\b|\b(?:aprendeu|aprendidas)\b.*\b(?:tarefas|habilidades|procedimentos)\b',
          caseSensitive: false)
      .hasMatch(t);
}

/// Resposta local para a lista de tarefas aprendidas.
String respostaListaTarefas(List<String> nomes) {
  if (nomes.isEmpty) {
    return 'Você ainda não me ensinou nenhuma tarefa. Para ensinar, diga: '
        '“aprenda a tarefa Revisar texto: leia tudo; corrija o texto; resuma”.';
  }
  final lista = nomes.take(20).map((n) => '• $n').join('\n');
  return 'Tarefas que você me ensinou (${nomes.length}):\n$lista';
}
