/// Permissões do Android que o JARVIS precisa, em Dart puro.
///
/// Sem Flutter, sem rede e sem tocar no aparelho: este arquivo descreve quais
/// permissões existem, para que servem, o que acontece se forem negadas e
/// como montar um resumo honesto do que ainda falta. A pedida real fica no
/// serviço; aqui só a política e as mensagens.
library;

/// Estado de uma permissão, como o app entende depois de perguntar ao Android.
enum EstadoPermissao { naoPedida, concedida, negada, negadaParaSempre }

/// Uma permissão que o JARVIS pode precisar.
class PermissaoApp {
  const PermissaoApp({
    required this.chave,
    required this.nome,
    required this.finalidade,
    this.obrigatoria = false,
    this.alternativa = '',
  });

  /// Chave estável usada em código e em testes (ex.: 'microfone').
  final String chave;

  /// Nome curto mostrado à pessoa.
  final String nome;

  /// Para que serve, em uma frase.
  final String finalidade;

  /// Se true, a função principal não funciona sem ela.
  final bool obrigatoria;

  /// O que ainda dá para fazer se a pessoa negar.
  final String alternativa;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'chave': chave,
        'nome': nome,
        'finalidade': finalidade,
        'obrigatoria': obrigatoria,
        'alternativa': alternativa,
      };

  static PermissaoApp? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final chave = bruto['chave']?.toString().trim() ?? '';
    final nome = bruto['nome']?.toString().trim() ?? '';
    if (chave.isEmpty || nome.isEmpty) return null;
    return PermissaoApp(
      chave: chave,
      nome: nome,
      finalidade: bruto['finalidade']?.toString() ?? '',
      obrigatoria: bruto['obrigatoria'] == true,
      alternativa: bruto['alternativa']?.toString() ?? '',
    );
  }
}

/// Permissões conhecidas do JARVIS. A lista é fechada; crescer exige revisão.
const permissoesJarvis = <PermissaoApp>[
  PermissaoApp(
    chave: 'microfone',
    nome: 'Microfone',
    finalidade: 'Ouvir a palavra de ativação e a conversa por voz.',
    obrigatoria: true,
    alternativa: 'Sem microfone não há escuta; o chat por texto continua.',
  ),
  PermissaoApp(
    chave: 'contatos',
    nome: 'Contatos',
    finalidade: 'Achar telefone e e-mail de uma pessoa pelo nome.',
    obrigatoria: false,
    alternativa: 'Digite o número ou o e-mail diretamente.',
  ),
  PermissaoApp(
    chave: 'telefone',
    nome: 'Telefone',
    finalidade: 'Ligar direto sem passar pelo discador.',
    obrigatoria: false,
    alternativa: 'Abre o discador com o número pronto; basta tocar em ligar.',
  ),
  PermissaoApp(
    chave: 'camera',
    nome: 'Câmera',
    finalidade: 'Ler QR de pareamento e tirar foto para análise.',
    obrigatoria: false,
    alternativa: 'O QR pode ser digitado; a visão avisa a recusa.',
  ),
  PermissaoApp(
    chave: 'localizacao',
    nome: 'Localização',
    finalidade: 'Clima e rota no lugar onde você está.',
    obrigatoria: false,
    alternativa: 'Informe a cidade ou o endereço manualmente.',
  ),
  PermissaoApp(
    chave: 'notificacoes',
    nome: 'Notificações',
    finalidade: 'Avisar sobre o serviço em segundo plano e lembretes.',
    obrigatoria: false,
    alternativa: 'O serviço segue, mas sem avisos na barra de status.',
  ),
  PermissaoApp(
    chave: 'armazenamento',
    nome: 'Arquivos e mídia',
    finalidade: 'Anexar imagens e documentos escolhidos por você.',
    obrigatoria: false,
    alternativa: 'A escolha fica limitada ao seletor do sistema.',
  ),
  PermissaoApp(
    chave: 'sobreposicao',
    nome: 'Exibir sobre outros apps',
    finalidade: 'Mostrar o núcleo e o HUD flutuante por cima de tudo.',
    obrigatoria: false,
    alternativa: 'O app e o HUD na tela interna continuam funcionando.',
  ),
  PermissaoApp(
    chave: 'instalar',
    nome: 'Instalar apps desconhecidos',
    finalidade: 'Abrir o instalador da atualização baixada.',
    obrigatoria: false,
    alternativa: 'O APK não instala; o app diz o que liberar.',
  ),
  PermissaoApp(
    chave: 'biometria',
    nome: 'Biometria',
    finalidade: 'Desbloquear o app com digital ou rosto.',
    obrigatoria: false,
    alternativa: 'O bloqueio pode usar PIN.',
  ),
];

/// Encontra uma permissão conhecida pela chave.
PermissaoApp? permissaoPorChave(String chave) {
  final alvo = chave.trim().toLowerCase();
  for (final p in permissoesJarvis) {
    if (p.chave == alvo) return p;
  }
  return null;
}

/// Texto curto explicando por que a permissão é pedida, antes do diálogo do
/// Android.
String explicarPermissao(String chave) {
  final p = permissaoPorChave(chave);
  if (p == null) return 'Permissão desconhecida: $chave.';
  return '${p.nome}: ${p.finalidade}';
}

/// Mensagem honesta quando a permissão é negada.
String mensagemPermissaoNegada(String chave) {
  final p = permissaoPorChave(chave);
  if (p == null) return 'Permissão negada: $chave.';
  if (p.alternativa.trim().isEmpty) {
    return '${p.nome} negada. A função fica indisponível.';
  }
  return '${p.nome} negada. ${p.alternativa}';
}

/// Se a permissão é obrigatória para a função principal.
bool permissaoObrigatoria(String chave) =>
    permissaoPorChave(chave)?.obrigatoria ?? false;

/// Se dá para seguir sem a permissão.
bool podeContinuarSem(String chave) =>
    !(permissaoPorChave(chave)?.obrigatoria ?? false);

/// Lista as chaves que ainda não foram concedidas.
List<String> permissoesFaltando(Map<String, EstadoPermissao> estados) {
  final faltando = <String>[];
  for (final p in permissoesJarvis) {
    final estado = estados[p.chave] ?? EstadoPermissao.naoPedida;
    if (estado != EstadoPermissao.concedida) faltando.add(p.chave);
  }
  return faltando;
}

/// Lista as permissões obrigatórias que faltam.
List<String> permissoesObrigatoriasFaltando(
    Map<String, EstadoPermissao> estados) {
  final faltando = <String>[];
  for (final p in permissoesJarvis) {
    if (!p.obrigatoria) continue;
    final estado = estados[p.chave] ?? EstadoPermissao.naoPedida;
    if (estado != EstadoPermissao.concedida) faltando.add(p.chave);
  }
  return faltando;
}

/// Resumo em texto das permissões faltantes, para voz ou tela.
String resumoPermissoes(Map<String, EstadoPermissao> estados) {
  final faltando = permissoesFaltando(estados);
  if (faltando.isEmpty) return 'Todas as permissões conhecidas estão concedidas.';
  final nomes = faltando
      .map((c) => permissaoPorChave(c)?.nome ?? c)
      .join(', ');
  return 'Faltam ${faltando.length} permissão(ões): $nomes.';
}

/// Se o app pode seguir com o básico (microfone concedido).
bool appPodeOuvir(Map<String, EstadoPermissao> estados) =>
    (estados['microfone'] ?? EstadoPermissao.naoPedida) ==
    EstadoPermissao.concedida;

/// Quantas permissões estão concedidas.
int contarConcedidas(Map<String, EstadoPermissao> estados) {
  var n = 0;
  for (final p in permissoesJarvis) {
    if ((estados[p.chave] ?? EstadoPermissao.naoPedida) ==
        EstadoPermissao.concedida) {
      n++;
    }
  }
  return n;
}

/// Aliases para compatibilidade com outros nomes.
EstadoPermissao estadoPermissaoDe(Object? bruto) {
  final t = bruto?.toString().trim().toLowerCase() ?? '';
  return switch (t) {
    'concedida' || 'granted' || 'ok' => EstadoPermissao.concedida,
    'negada' || 'denied' => EstadoPermissao.negada,
    'negada_para_sempre' || 'negada permanentemente' || 'permanente' =>
      EstadoPermissao.negadaParaSempre,
    _ => EstadoPermissao.naoPedida,
  };
}

// Aliases de função.
String explicar(String chave) => explicarPermissao(chave);
String negada(String chave) => mensagemPermissaoNegada(chave);
List<String> faltando(Map<String, EstadoPermissao> e) => permissoesFaltando(e);
String resumo(Map<String, EstadoPermissao> e) => resumoPermissoes(e);
bool podeOuvir(Map<String, EstadoPermissao> e) => appPodeOuvir(e);
int concedidas(Map<String, EstadoPermissao> e) => contarConcedidas(e);
PermissaoApp? porChave(String c) => permissaoPorChave(c);
String mensagemPermissao(String chave) => explicarPermissao(chave);
String mensagemPermissaoNegadaAlias(String chave) => mensagemPermissaoNegada(chave);
String resumoPermissoesFaltantes(Map<String, EstadoPermissao> e) =>
    resumoPermissoes(e);
List<String> permissoesQueFaltam(Map<String, EstadoPermissao> e) =>
    permissoesFaltando(e);
bool microfoneConcedido(Map<String, EstadoPermissao> e) => appPodeOuvir(e);
int totalConcedidas(Map<String, EstadoPermissao> e) => contarConcedidas(e);