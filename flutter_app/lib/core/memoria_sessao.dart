/// Resumo de sessão da memória local (bloco 7F da Fase 7).
///
/// Transforma trocas de conversa em uma nota curta — assuntos, período e
/// perguntas — para o que foi falado continuar encontrável depois. Regras:
///
/// - **sessão curta não vira resumo**: menos de [minimoTrocasParaResumo] trocas
///   devolvem `null`; nada é inventado;
/// - **mesma sessão não duplica**: o id sai do primeiro e do último horário,
///   então resumir de novo o mesmo trecho devolve a mesma nota;
/// - **sem assunto, sem resumo**: se nenhuma palavra útil aparecer, não cria
///   nota vazia;
/// - **resumo antigo sai primeiro**: [podarResumosDeSessao] mantém os últimos
///   [maximoResumosDeSessao], sem tocar nas demais notas.
///
/// Dart puro: sem Flutter, sem rede, sem banco.
library;

import 'memoria.dart';
import 'memoria_busca.dart' show normalizar;
import 'memoria_conversa.dart';

/// Origem gravada nas notas de resumo de sessão.
const origemResumoSessao = 'resumo-sessao';

/// Mínimo de trocas para uma sessão ganhar resumo.
const minimoTrocasParaResumo = 3;

/// Quantas trocas novas disparam um resumo depois do último.
const trocasNovasPorResumo = 4;

/// Quantas notas de resumo de sessão ficam guardadas.
const maximoResumosDeSessao = 5;

bool ehResumoDeSessao(NotaMemoria nota) =>
    nota.extras['origem'] == origemResumoSessao;

bool ehNotaDeFato(NotaMemoria nota) =>
    nota.extras['origem'] == 'fato-automatico' ||
    nota.extras['origem'] == 'fato-backup';

String _dois(int valor) => valor.toString().padLeft(2, '0');

String _dataHora(DateTime quando) =>
    '${_dois(quando.day)}/${_dois(quando.month)}/${quando.year} '
    '${_dois(quando.hour)}:${_dois(quando.minute)}';

String _hora(DateTime quando) =>
    '${_dois(quando.hour)}:${_dois(quando.minute)}';

String _curto(String texto, {int limite = 90}) {
  final limpo = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (limpo.length <= limite) return limpo;
  return '${limpo.substring(0, limite).trimRight()}…';
}

final _semAssunto = <String>{
  'que', 'com', 'para', 'como', 'qual', 'quais', 'quando', 'onde', 'porque',
  'voce', 'pode', 'sobre', 'isso', 'isto', 'aqui', 'mais', 'depois', 'antes',
  'agora', 'hoje', 'ontem', 'amanha', 'sim', 'nao', 'tem', 'ter', 'faz',
  'fazer', 'quero', 'preciso', 'jarvis', 'ultron', 'obrigado', 'obrigada',
  'favor', 'entao', 'tambem', 'muito', 'tudo', 'nada', 'esta', 'estao',
};

/// Palavras de assunto mais repetidas nas trocas (até [maximo]).
List<String> assuntosDaSessao(List<TrocaDeConversa> trocas, {int maximo = 5}) {
  final contagem = <String, int>{};
  for (final troca in trocas) {
    final texto = normalizar('${troca.pergunta} ${troca.resposta}');
    for (final palavra in texto.split(' ')) {
      if (palavra.length < 4 || _semAssunto.contains(palavra)) continue;
      contagem[palavra] = (contagem[palavra] ?? 0) + 1;
    }
  }
  final ordenadas = contagem.entries
      .where((e) => e.value >= 2 || contagem.length <= 4)
      .toList()
    ..sort((a, b) {
      final porConta = b.value.compareTo(a.value);
      if (porConta != 0) return porConta;
      return a.key.compareTo(b.key);
    });
  return ordenadas.take(maximo).map((e) => e.key).toList(growable: false);
}

/// Resumo de sessão pronto para gravar, ou `null` quando não há o que resumir.
NotaMemoria? resumoDeSessao(
  List<TrocaDeConversa> trocas, {
  DateTime? agora,
  int minimoTrocas = minimoTrocasParaResumo,
}) {
  if (trocas.length < minimoTrocas) return null;
  final quando = agora ?? DateTime.now();
  final ordenadas = List<TrocaDeConversa>.of(trocas)
    ..sort((a, b) => a.em.compareTo(b.em));
  final primeira = ordenadas.first;
  final ultima = ordenadas.last;
  final assuntos = assuntosDaSessao(ordenadas);
  if (assuntos.isEmpty) return null;

  final perguntas = <String>[];
  for (final troca in ordenadas) {
    final pergunta = _curto(troca.pergunta);
    if (pergunta.isEmpty) continue;
    if (perguntas.contains(pergunta)) continue;
    perguntas.add(pergunta);
    if (perguntas.length >= 3) break;
  }

  final mesmoDia = primeira.em.year == ultima.em.year &&
      primeira.em.month == ultima.em.month &&
      primeira.em.day == ultima.em.day;
  final periodo = mesmoDia
      ? 'Sessão de ${_dataHora(primeira.em).split(' ').first}, das '
          '${_hora(primeira.em)} às ${_hora(ultima.em)}'
      : 'Sessão de ${_dataHora(primeira.em)} às ${_dataHora(ultima.em)}';
  final linhas = <String>[
    '$periodo, com ${ordenadas.length} '
        '${ordenadas.length == 1 ? 'troca' : 'trocas'}.',
    'Assuntos: ${assuntos.join(', ')}.',
    if (perguntas.isNotEmpty)
      'Perguntas: ${perguntas.map((p) => '“$p”').join('; ')}.',
  ];
  final id =
      'sessao-${primeira.em.millisecondsSinceEpoch}-${ultima.em.millisecondsSinceEpoch}';
  return NotaMemoria(
    id: id,
    titulo: 'Resumo da sessão — ${_dois(ultima.em.day)}/${_dois(ultima.em.month)} '
        '${_hora(ultima.em)}',
    texto: linhas.join('\n'),
    tema: 'contextos',
    tags: const ['resumo-sessao'],
    importancia: 1,
    criadaEm: quando,
    atualizadaEm: quando,
    extras: {
      'origem': origemResumoSessao,
      'ateMs': '${ultima.em.millisecondsSinceEpoch}',
      'deMs': '${primeira.em.millisecondsSinceEpoch}',
      'trocas': '${ordenadas.length}',
    },
  );
}

/// O horário (ms) da última troca já coberta pelo resumo mais recente.
int ultimoResumoAteMs(List<NotaMemoria> notas) {
  var ate = 0;
  for (final nota in notas) {
    if (!ehResumoDeSessao(nota)) continue;
    final valor = int.tryParse(nota.extras['ateMs'] ?? '') ?? 0;
    if (valor > ate) ate = valor;
  }
  return ate;
}

/// Vale a pena criar um resumo agora?
///
/// Sim quando ainda não há resumo e a sessão já tem [minimoTrocas], ou quando
/// há pelo menos [novasPorResumo] trocas depois do último resumo.
bool precisaDeResumoSessao(
  List<TrocaDeConversa> trocas,
  List<NotaMemoria> notas, {
  int minimoTrocas = minimoTrocasParaResumo,
  int novasPorResumo = trocasNovasPorResumo,
}) {
  if (trocas.isEmpty) return false;
  final ate = ultimoResumoAteMs(notas);
  if (ate <= 0) return trocas.length >= minimoTrocas;
  final novas =
      trocas.where((t) => t.em.millisecondsSinceEpoch > ate).length;
  return novas >= novasPorResumo;
}

/// Trocas ainda não cobertas pelo último resumo.
List<TrocaDeConversa> trocasDepoisDoResumo(
  List<TrocaDeConversa> trocas,
  List<NotaMemoria> notas,
) {
  final ate = ultimoResumoAteMs(notas);
  if (ate <= 0) return List<TrocaDeConversa>.of(trocas);
  return trocas
      .where((t) => t.em.millisecondsSinceEpoch > ate)
      .toList(growable: false);
}

/// Tira os resumos de sessão mais antigos quando passam de [maximo].
///
/// Notas que não são resumo de sessão nunca são removidas aqui.
List<NotaMemoria> podarResumosDeSessao(
  List<NotaMemoria> notas, {
  int maximo = maximoResumosDeSessao,
}) {
  final resumos = notas.where(ehResumoDeSessao).toList()
    ..sort((a, b) => b.atualizadaEm.compareTo(a.atualizadaEm));
  final manter = resumos.take(maximo).map((n) => n.id).toSet();
  return notas
      .where((n) => !ehResumoDeSessao(n) || manter.contains(n.id))
      .toList(growable: false);
}
