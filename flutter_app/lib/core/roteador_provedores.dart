/// Quarentena de provedores de IA — regra pura, sem Flutter e sem rede.
///
/// Quando um provedor falha por cota (429), chave recusada (401/403), servidor
/// instável (5xx) ou rede, ele entra em pausa por um tempo curto. A ordem de
/// tentativa passa a preferir os provedores saudáveis e deixa o pausado por
/// último, sem nunca removê-lo da fila: se todos estiverem em pausa, o app
/// ainda tenta o que sai da pausa primeiro, em vez de ficar sem resposta.
library;

/// Tempo de pausa por tipo de falha.
const duracaoQuarentenaChave = Duration(minutes: 30);
const duracaoQuarentenaCota = Duration(minutes: 10);
const duracaoQuarentenaServidor = Duration(minutes: 3);
const duracaoQuarentenaRede = Duration(minutes: 1);

/// O Zero-Key (serviço público) tem limite de uma resposta a cada 45 segundos;
/// a pausa dele acompanha esse limite em vez dos 10 minutos de cota com chave.
const duracaoQuarentenaZeroKey = Duration(seconds: 45);

/// Motivo legível da pausa — vai para a tela e para o diagnóstico.
String motivoDaQuarentena({int? status, bool rede = false}) {
  if (rede) return 'sem conexão com o provedor';
  return switch (status) {
    401 || 403 => 'chave recusada',
    429 => 'limite de requisições ou cota',
    final codigo when codigo != null && codigo >= 500 =>
      'serviço instável',
    _ => 'falha na resposta',
  };
}

/// Duração da pausa para a falha informada, ou `null` quando a falha não pede
/// pausa (por exemplo 400 ou 404 — modelo errado não melhora esperando).
Duration? duracaoDaQuarentena({
  int? status,
  bool rede = false,
  bool semChave = false,
}) {
  if (rede) {
    return semChave ? duracaoQuarentenaZeroKey : duracaoQuarentenaRede;
  }
  if (status == null) return null;
  if (status == 401 || status == 403) return duracaoQuarentenaChave;
  if (status == 429) {
    return semChave ? duracaoQuarentenaZeroKey : duracaoQuarentenaCota;
  }
  if (status >= 500) {
    return semChave ? duracaoQuarentenaZeroKey : duracaoQuarentenaServidor;
  }
  return null;
}

/// Guarda até quando cada provedor está em pausa e por quê.
class QuarentenaDeProvedores {
  QuarentenaDeProvedores({DateTime Function()? agora})
      : _agora = agora ?? DateTime.now;

  final DateTime Function() _agora;
  final Map<String, DateTime> _ate = <String, DateTime>{};
  final Map<String, String> _motivos = <String, String>{};
  final Map<String, int> _falhas = <String, int>{};

  /// `true` enquanto a pausa do provedor não venceu.
  bool emQuarentena(String id, {DateTime? agora}) {
    final fim = _ate[id];
    if (fim == null) return false;
    final relogio = agora ?? _agora();
    if (fim.isAfter(relogio)) return true;
    _ate.remove(id);
    _motivos.remove(id);
    return false;
  }

  /// Tempo restante de pausa; zero quando o provedor está livre.
  Duration restante(String id, {DateTime? agora}) {
    if (!emQuarentena(id, agora: agora)) return Duration.zero;
    final relogio = agora ?? _agora();
    final diferenca = _ate[id]!.difference(relogio);
    return diferenca.isNegative ? Duration.zero : diferenca;
  }

  /// Motivo da pausa atual, ou `null` quando o provedor está livre.
  String? motivo(String id, {DateTime? agora}) {
    if (!emQuarentena(id, agora: agora)) return null;
    return _motivos[id];
  }

  /// Quantas falhas seguidas desde o último sucesso ou limpeza manual.
  int falhasSeguidas(String id) => _falhas[id] ?? 0;

  /// Anota uma falha. [status] é o HTTP; [rede] cobre tempo esgotado e falha
  /// de conexão. Devolve `true` quando o provedor entrou em pausa.
  bool anotarFalha(
    String id, {
    int? status,
    bool rede = false,
    bool semChave = false,
    DateTime? agora,
  }) {
    _falhas[id] = (_falhas[id] ?? 0) + 1;
    final duracao = duracaoDaQuarentena(
      status: status,
      rede: rede,
      semChave: semChave,
    );
    if (duracao == null) return false;
    final relogio = agora ?? _agora();
    final fim = relogio.add(duracao);
    // Uma pausa já maior não é encurtada por uma falha mais leve.
    final atual = _ate[id];
    if (atual == null || fim.isAfter(atual)) _ate[id] = fim;
    _motivos[id] = motivoDaQuarentena(status: status, rede: rede);
    return true;
  }

  /// Um sucesso zera a pausa e a contagem de falhas seguidas.
  void anotarSucesso(String id) {
    _ate.remove(id);
    _motivos.remove(id);
    _falhas.remove(id);
  }

  /// Limpa a pausa sem apagar o histórico de falhas — usado ao trocar a chave.
  void limparPausa(String id) {
    _ate.remove(id);
    _motivos.remove(id);
  }

  /// Ordena os ids configurados: saudáveis primeiro na ordem original, depois
  /// os que estão em pausa (do que sai mais cedo para o que sai mais tarde).
  /// [preferido] fica na frente do seu grupo quando presente na lista.
  List<String> ordenar(
    List<String> idsConfigurados, {
    DateTime? agora,
    String? preferido,
  }) {
    final relogio = agora ?? _agora();
    final saudaveis = <String>[];
    final pausados = <String>[];
    for (final id in idsConfigurados) {
      if (emQuarentena(id, agora: relogio)) {
        pausados.add(id);
      } else {
        saudaveis.add(id);
      }
    }
    List<String> moverParaFrente(List<String> lista) {
      if (preferido == null || !lista.remove(preferido)) return lista;
      lista.insert(0, preferido);
      return lista;
    }

    moverParaFrente(saudaveis);
    pausados.sort((a, b) => _ate[a]!.compareTo(_ate[b]!));
    moverParaFrente(pausados);
    return <String>[...saudaveis, ...pausados];
  }
}
