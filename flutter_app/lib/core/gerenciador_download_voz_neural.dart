/// Gerenciador de download dos modelos de voz neural, em Dart puro.
///
/// Sem Flutter e sem rede: este arquivo modela a fila, o progresso e o estado
/// de cada download (67–132 MB), com retry e resumo. A execução real fica no
/// serviço, que conversa com a ponte nativa.
library;

/// Estado de um download.
enum EstadoDownloadVoz {
  ocioso,
  baixando,
  concluido,
  erro,
  cancelado,
}

/// Progresso de um download de modelo de voz.
class ProgressoDownloadVoz {
  const ProgressoDownloadVoz({
    required this.modeloId,
    this.recebido = 0,
    this.total = 0,
    this.porcentagem = 0,
    this.estado = EstadoDownloadVoz.ocioso,
    this.erro = '',
    this.tentativas = 0,
  });

  final String modeloId;
  final int recebido;
  final int total;
  final int porcentagem;
  final EstadoDownloadVoz estado;
  final String erro;
  final int tentativas;

  bool get emAndamento => estado == EstadoDownloadVoz.baixando;
  bool get concluido => estado == EstadoDownloadVoz.concluido;
  bool get falhou => estado == EstadoDownloadVoz.erro;

  ProgressoDownloadVoz copiarCom({
    String? modeloId,
    int? recebido,
    int? total,
    int? porcentagem,
    EstadoDownloadVoz? estado,
    String? erro,
    int? tentativas,
  }) =>
      ProgressoDownloadVoz(
        modeloId: modeloId ?? this.modeloId,
        recebido: recebido ?? this.recebido,
        total: total ?? this.total,
        porcentagem: porcentagem ?? this.porcentagem,
        estado: estado ?? this.estado,
        erro: erro ?? this.erro,
        tentativas: tentativas ?? this.tentativas,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'modeloId': modeloId,
        'recebido': recebido,
        'total': total,
        'porcentagem': porcentagem,
        'estado': estado.name,
        'erro': erro,
        'tentativas': tentativas,
      };

  static ProgressoDownloadVoz? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['modeloId']?.toString().trim() ?? '';
    if (id.isEmpty) return null;
    EstadoDownloadVoz estado = EstadoDownloadVoz.ocioso;
    final nomeEstado = bruto['estado']?.toString().trim().toLowerCase() ?? '';
    switch (nomeEstado) {
      case 'baixando':
        estado = EstadoDownloadVoz.baixando;
        break;
      case 'concluido':
        estado = EstadoDownloadVoz.concluido;
        break;
      case 'erro':
        estado = EstadoDownloadVoz.erro;
        break;
      case 'cancelado':
        estado = EstadoDownloadVoz.cancelado;
        break;
      default:
        estado = EstadoDownloadVoz.ocioso;
    }
    return ProgressoDownloadVoz(
      modeloId: id,
      recebido: bruto['recebido'] is num ? (bruto['recebido'] as num).toInt() : 0,
      total: bruto['total'] is num ? (bruto['total'] as num).toInt() : 0,
      porcentagem:
          bruto['porcentagem'] is num ? (bruto['porcentagem'] as num).toInt() : 0,
      estado: estado,
      erro: bruto['erro']?.toString() ?? '',
      tentativas: bruto['tentativas'] is num ? (bruto['tentativas'] as num).toInt() : 0,
    );
  }
}

/// Fila de downloads.
class FilaDownloadVoz {
  const FilaDownloadVoz({
    this.ids = const [],
    this.indiceAtual = 0,
    this.maxTentativas = 3,
  });

  final List<String> ids;
  final int indiceAtual;
  final int maxTentativas;

  bool get vazia => ids.isEmpty;
  bool get terminou => indiceAtual >= ids.length;
  String? get atual => terminou ? null : ids[indiceAtual];

  FilaDownloadVoz copiarCom({
    List<String>? ids,
    int? indiceAtual,
    int? maxTentativas,
  }) =>
      FilaDownloadVoz(
        ids: ids ?? this.ids,
        indiceAtual: indiceAtual ?? this.indiceAtual,
        maxTentativas: maxTentativas ?? this.maxTentativas,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'ids': ids.toList(),
        'indiceAtual': indiceAtual,
        'maxTentativas': maxTentativas,
      };

  static FilaDownloadVoz? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final ids = <String>[];
    final lista = bruto['ids'];
    if (lista is List) {
      for (final i in lista) {
        if (i is String && i.trim().isNotEmpty) ids.add(i.trim());
      }
    }
    return FilaDownloadVoz(
      ids: List.unmodifiable(ids),
      indiceAtual: bruto['indiceAtual'] is num
          ? (bruto['indiceAtual'] as num).toInt()
          : 0,
      maxTentativas: bruto['maxTentativas'] is num
          ? (bruto['maxTentativas'] as num).toInt()
          : 3,
    );
  }
}

/// Cria uma fila a partir de uma lista de ids.
FilaDownloadVoz criarFilaDownloadVoz(List<String> ids, {int maxTentativas = 3}) {
  final limpos = ids.map((i) => i.trim()).where((i) => i.isNotEmpty).toList();
  return FilaDownloadVoz(ids: List.unmodifiable(limpos), maxTentativas: maxTentativas);
}

/// Avança a fila para o próximo item.
FilaDownloadVoz avancarFilaDownloadVoz(FilaDownloadVoz fila) =>
    fila.copiarCom(indiceAtual: fila.indiceAtual + 1);

/// Inicia o download de um modelo.
ProgressoDownloadVoz iniciarDownloadVoz(String modeloId) => ProgressoDownloadVoz(
      modeloId: modeloId,
      estado: EstadoDownloadVoz.baixando,
    );

/// Atualiza o progresso com dados do canal nativo.
ProgressoDownloadVoz atualizarProgressoVoz(
  ProgressoDownloadVoz atual,
  int recebido,
  int total,
) {
  final pct = total > 0 ? ((recebido / total) * 100).round().clamp(0, 100) : atual.porcentagem;
  return atual.copiarCom(
    recebido: recebido,
    total: total > 0 ? total : atual.total,
    porcentagem: pct,
    estado: EstadoDownloadVoz.baixando,
  );
}

/// Marca como concluído.
ProgressoDownloadVoz concluirDownloadVoz(ProgressoDownloadVoz atual) =>
    atual.copiarCom(
      estado: EstadoDownloadVoz.concluido,
      porcentagem: 100,
    );

/// Marca como erro, incrementando tentativas.
ProgressoDownloadVoz falharDownloadVoz(
  ProgressoDownloadVoz atual,
  String motivo,
) =>
    atual.copiarCom(
      estado: EstadoDownloadVoz.erro,
      erro: motivo,
      tentativas: atual.tentativas + 1,
    );

/// Cancela o download.
ProgressoDownloadVoz cancelarDownloadVoz(ProgressoDownloadVoz atual) =>
    atual.copiarCom(estado: EstadoDownloadVoz.cancelado);

/// Se pode tentar novamente (tentativas < max).
bool podeTentarNovamente(ProgressoDownloadVoz p, int maxTentativas) =>
    p.falhou && p.tentativas < maxTentativas;

/// Resumo em texto da fila/progresso.
String resumoDownloadVoz(FilaDownloadVoz fila, Map<String, ProgressoDownloadVoz> progressos) {
  if (fila.vazia) return 'Nenhum download na fila.';
  final linhas = <String>['Fila de downloads (${fila.ids.length}):'];
  for (final id in fila.ids) {
    final p = progressos[id];
    if (p == null) {
      linhas.add('• $id — pendente');
    } else {
      final estado = switch (p.estado) {
        EstadoDownloadVoz.ocioso => 'ocioso',
        EstadoDownloadVoz.baixando => 'baixando ${p.porcentagem}%',
        EstadoDownloadVoz.concluido => 'concluído',
        EstadoDownloadVoz.erro => 'erro: ${p.erro}',
        EstadoDownloadVoz.cancelado => 'cancelado',
      };
      linhas.add('• $id — $estado');
    }
  }
  if (!fila.terminou && fila.atual != null) {
    linhas.add('Atual: ${fila.atual}.');
  }
  return linhas.join('\n');
}

/// Mensagem honesta quando o modelo não existe.
const mensagemModeloVozNaoEncontrado =
    'Modelo de voz neural não encontrado.';

/// Mensagem honesta quando não há espaço.
const mensagemSemEspacoVoz =
    'Sem espaço suficiente para baixar o modelo de voz (67–132 MB).';

// Aliases.
EstadoDownloadVoz estadoDe(String n) {
  switch (n) {
    case 'baixando':
      return EstadoDownloadVoz.baixando;
    case 'concluido':
      return EstadoDownloadVoz.concluido;
    case 'erro':
      return EstadoDownloadVoz.erro;
    case 'cancelado':
      return EstadoDownloadVoz.cancelado;
    default:
      return EstadoDownloadVoz.ocioso;
  }
}

FilaDownloadVoz fila(List<String> ids, {int maxTentativas = 3}) =>
    criarFilaDownloadVoz(ids, maxTentativas: maxTentativas);
ProgressoDownloadVoz iniciar(String id) => iniciarDownloadVoz(id);
ProgressoDownloadVoz atualizar(ProgressoDownloadVoz p, int r, int t) =>
    atualizarProgressoVoz(p, r, t);
ProgressoDownloadVoz concluir(ProgressoDownloadVoz p) => concluirDownloadVoz(p);
ProgressoDownloadVoz falhar(ProgressoDownloadVoz p, String m) =>
    falharDownloadVoz(p, m);
ProgressoDownloadVoz cancelar(ProgressoDownloadVoz p) => cancelarDownloadVoz(p);
bool tentar(ProgressoDownloadVoz p, int max) => podeTentarNovamente(p, max);
String resumo(FilaDownloadVoz f, Map<String, ProgressoDownloadVoz> pr) =>
    resumoDownloadVoz(f, pr);