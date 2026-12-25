/// Verificação de segurança do aparelho, em Dart puro.
///
/// Sem Flutter, sem rede e sem tocar no aparelho: este arquivo recebe o que o
/// Android informou (PIN, biometria, depuração USB, root, criptografia etc.) e
/// monta um relatório honesto com nível de risco e recomendações. A leitura
/// real dos sinais fica no serviço.
library;

/// Nível de risco do aparelho.
enum NivelSegurancaAparelho { seguro, atencao, risco }

/// Um item verificado na checagem de segurança.
class ItemSegurancaAparelho {
  const ItemSegurancaAparelho({
    required this.chave,
    required this.nome,
    required this.ok,
    this.detalhe = '',
    this.recomendacao = '',
  });

  final String chave;
  final String nome;
  final bool ok;
  final String detalhe;
  final String recomendacao;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'chave': chave,
        'nome': nome,
        'ok': ok,
        'detalhe': detalhe,
        'recomendacao': recomendacao,
      };

  static ItemSegurancaAparelho? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final chave = bruto['chave']?.toString().trim() ?? '';
    final nome = bruto['nome']?.toString().trim() ?? '';
    if (chave.isEmpty || nome.isEmpty) return null;
    return ItemSegurancaAparelho(
      chave: chave,
      nome: nome,
      ok: bruto['ok'] == true,
      detalhe: bruto['detalhe']?.toString() ?? '',
      recomendacao: bruto['recomendacao']?.toString() ?? '',
    );
  }
}

/// Relatório final da verificação de segurança do aparelho.
class RelatorioSegurancaAparelho {
  const RelatorioSegurancaAparelho({
    required this.nivel,
    required this.itens,
    required this.mensagem,
  });

  final NivelSegurancaAparelho nivel;
  final List<ItemSegurancaAparelho> itens;
  final String mensagem;

  int get total => itens.length;
  int get okCount => itens.where((i) => i.ok).length;
  int get falhas => itens.where((i) => !i.ok).length;

  bool get seguro => nivel == NivelSegurancaAparelho.seguro;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'nivel': nivel.name,
        'itens': itens.map((i) => i.paraMapa()).toList(),
        'mensagem': mensagem,
      };

  static RelatorioSegurancaAparelho? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final nivelTexto = bruto['nivel']?.toString().trim().toLowerCase() ?? '';
    final nivel = switch (nivelTexto) {
      'seguro' => NivelSegurancaAparelho.seguro,
      'atencao' => NivelSegurancaAparelho.atencao,
      'risco' => NivelSegurancaAparelho.risco,
      _ => null,
    };
    if (nivel == null) return null;
    final itens = <ItemSegurancaAparelho>[];
    final lista = bruto['itens'];
    if (lista is List) {
      for (final item in lista) {
        final parsed = ItemSegurancaAparelho.deMapa(item);
        if (parsed != null) itens.add(parsed);
      }
    }
    return RelatorioSegurancaAparelho(
      nivel: nivel,
      itens: List.unmodifiable(itens),
      mensagem: bruto['mensagem']?.toString() ?? '',
    );
  }
}

/// Lê um sinal booleano de um mapa, com padrão seguro (false).
bool _sinal(Map<String, Object?> dados, String chave) => dados[chave] == true;

/// Monta um item a partir de um sinal: ok = sinal true.
ItemSegurancaAparelho _item({
  required String chave,
  required String nome,
  required bool ok,
  required String detalheOk,
  required String detalheFalha,
  required String recomendacao,
}) =>
    ItemSegurancaAparelho(
      chave: chave,
      nome: nome,
      ok: ok,
      detalhe: ok ? detalheOk : detalheFalha,
      recomendacao: ok ? '' : recomendacao,
    );

/// Verifica a segurança do aparelho a partir dos sinais informados.
///
/// Sinais esperados (todos opcionais, ausência vira "não informado"):
/// - `pinAtivo`, `biometriaDisponivel`, `telaBloqueio`, `criptografia`,
///   `depuracaoUsb`, `root`, `appsDesconhecidos`, `atualizacaoPendente`.
RelatorioSegurancaAparelho verificarSegurancaAparelho(
    Map<String, Object?> sinais) {
  final itens = <ItemSegurancaAparelho>[];

  final pinAtivo = _sinal(sinais, 'pinAtivo');
  itens.add(_item(
    chave: 'pin',
    nome: 'PIN ou senha de bloqueio',
    ok: pinAtivo,
    detalheOk: 'O aparelho tem bloqueio por PIN ou senha.',
    detalheFalha: 'Sem PIN ou senha, qualquer um abre o aparelho.',
    recomendacao: 'Defina um PIN de pelo menos 4 dígitos nas configurações.',
  ));

  final biometria = _sinal(sinais, 'biometriaDisponivel');
  itens.add(_item(
    chave: 'biometria',
    nome: 'Biometria disponível',
    ok: biometria,
    detalheOk: 'Biometria disponível para desbloqueio.',
    detalheFalha: 'Sem biometria; o PIN continua valendo.',
    recomendacao: 'Cadastre uma digital ou rosto se o aparelho oferecer.',
  ));

  final telaBloqueio = _sinal(sinais, 'telaBloqueio');
  itens.add(_item(
    chave: 'telaBloqueio',
    nome: 'Tela de bloqueio ativa',
    ok: telaBloqueio,
    detalheOk: 'A tela de bloqueio está ativa.',
    detalheFalha: 'A tela de bloqueio está desativada.',
    recomendacao: 'Ative a tela de bloqueio nas configurações do Android.',
  ));

  final criptografia = _sinal(sinais, 'criptografia');
  itens.add(_item(
    chave: 'criptografia',
    nome: 'Criptografia do armazenamento',
    ok: criptografia,
    detalheOk: 'O armazenamento está criptografado.',
    detalheFalha: 'O armazenamento não está criptografado.',
    recomendacao: 'Ative a criptografia nas configurações de segurança.',
  ));

  final depuracao = _sinal(sinais, 'depuracaoUsb');
  // depuração USB ligada é risco: ok = false quando ligada.
  itens.add(_item(
    chave: 'depuracaoUsb',
    nome: 'Depuração USB desligada',
    ok: !depuracao,
    detalheOk: 'A depuração USB está desligada.',
    detalheFalha: 'A depuração USB está ligada.',
    recomendacao: 'Desligue a depuração USB fora do desenvolvimento.',
  ));

  final root = _sinal(sinais, 'root');
  itens.add(_item(
    chave: 'root',
    nome: 'Aparelho sem root',
    ok: !root,
    detalheOk: 'O aparelho não parece ter root.',
    detalheFalha: 'O aparelho parece ter root.',
    recomendacao: 'Root expõe dados; evite em aparelho pessoal.',
  ));

  final appsDesconhecidos = _sinal(sinais, 'appsDesconhecidos');
  itens.add(_item(
    chave: 'appsDesconhecidos',
    nome: 'Fontes desconhecidas desligadas',
    ok: !appsDesconhecidos,
    detalheOk: 'A instalação de fontes desconhecidas está desligada.',
    detalheFalha: 'A instalação de fontes desconhecidas está ligada.',
    recomendacao: 'Desligue fontes desconhecidas após instalar o app.',
  ));

  final atualizacao = _sinal(sinais, 'atualizacaoPendente');
  itens.add(_item(
    chave: 'atualizacao',
    nome: 'Sistema atualizado',
    ok: !atualizacao,
    detalheOk: 'O sistema parece atualizado.',
    detalheFalha: 'Há atualização pendente do sistema.',
    recomendacao: 'Atualize o sistema quando possível.',
  ));

  // Nível: risco se falhas críticas (pin ou root ou depuração); atencao se 1-2;
  // seguro se nenhuma.
  final falhasCriticas = itens
      .where((i) =>
          !i.ok &&
          (i.chave == 'pin' ||
              i.chave == 'root' ||
              i.chave == 'depuracaoUsb'))
      .length;
  final totalFalhas = itens.where((i) => !i.ok).length;
  final nivel = falhasCriticas > 0
      ? NivelSegurancaAparelho.risco
      : (totalFalhas > 0
          ? NivelSegurancaAparelho.atencao
          : NivelSegurancaAparelho.seguro);

  final mensagem = switch (nivel) {
    NivelSegurancaAparelho.seguro =>
      'Aparelho em bom estado de segurança.',
    NivelSegurancaAparelho.atencao =>
      'Aparelho com $totalFalhas ponto(s) de atenção.',
    NivelSegurancaAparelho.risco =>
      'Aparelho com risco: $totalFalhas problema(s) crítico(s).',
  };

  return RelatorioSegurancaAparelho(
    nivel: nivel,
    itens: List.unmodifiable(itens),
    mensagem: mensagem,
  );
}

/// Mensagem curta do nível de segurança.
String rotuloNivelSeguranca(NivelSegurancaAparelho nivel) => switch (nivel) {
      NivelSegurancaAparelho.seguro => 'Seguro',
      NivelSegurancaAparelho.atencao => 'Atenção',
      NivelSegurancaAparelho.risco => 'Risco',
    };

/// Recomendações (só as que faltam).
List<String> recomendacoesSeguranca(RelatorioSegurancaAparelho relatorio) =>
    relatorio.itens
        .where((i) => !i.ok && i.recomendacao.trim().isNotEmpty)
        .map((i) => i.recomendacao)
        .toList();

/// Aliases.
RelatorioSegurancaAparelho checarSeguranca(Map<String, Object?> s) =>
    verificarSegurancaAparelho(s);
RelatorioSegurancaAparelho verificar(Map<String, Object?> s) =>
    verificarSegurancaAparelho(s);
RelatorioSegurancaAparelho avaliarSeguranca(Map<String, Object?> s) =>
    verificarSegurancaAparelho(s);
NivelSegurancaAparelho nivelDe(RelatorioSegurancaAparelho r) => r.nivel;
List<String> recomendacoes(RelatorioSegurancaAparelho r) =>
    recomendacoesSeguranca(r);
String rotulo(NivelSegurancaAparelho n) => rotuloNivelSeguranca(n);
String mensagem(RelatorioSegurancaAparelho r) => r.mensagem;