/// Contas de usuário do JARVIS (várias contas), em Dart puro.
///
/// Sem Flutter, sem rede e sem cofre: este arquivo modela a lista de contas
/// conhecidas, a conta ativa, a troca entre elas e a detecção de duplicatas.
/// A persistência e o login real ficam nos serviços.
library;

/// Tipo de conta conhecida.
enum TipoConta { local, google, microsoft, outra }

/// Uma conta conhecida do JARVIS.
class ContaUsuario {
  const ContaUsuario({
    required this.id,
    required this.nome,
    this.email = '',
    this.tipo = TipoConta.local,
    this.ativa = false,
    this.conectadaEm,
  });

  final String id;
  final String nome;
  final String email;
  final TipoConta tipo;
  final bool ativa;
  final DateTime? conectadaEm;

  String get rotulo => email.trim().isEmpty ? nome : '$nome <$email>';

  ContaUsuario copiarCom({
    String? id,
    String? nome,
    String? email,
    TipoConta? tipo,
    bool? ativa,
    DateTime? conectadaEm,
    bool limparConexao = false,
  }) =>
      ContaUsuario(
        id: id ?? this.id,
        nome: nome ?? this.nome,
        email: email ?? this.email,
        tipo: tipo ?? this.tipo,
        ativa: ativa ?? this.ativa,
        conectadaEm: limparConexao ? null : (conectadaEm ?? this.conectadaEm),
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'email': email,
        'tipo': tipo.name,
        'ativa': ativa,
        'conectadaEm': conectadaEm?.toIso8601String(),
      };

  static ContaUsuario? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id']?.toString().trim() ?? '';
    final nome = bruto['nome']?.toString().trim() ?? '';
    if (id.isEmpty || nome.isEmpty) return null;
    final tipoTexto = bruto['tipo']?.toString().trim().toLowerCase() ?? '';
    final tipo = switch (tipoTexto) {
      'google' => TipoConta.google,
      'microsoft' => TipoConta.microsoft,
      'local' => TipoConta.local,
      _ => TipoConta.outra,
    };
    return ContaUsuario(
      id: id,
      nome: nome,
      email: bruto['email']?.toString().trim() ?? '',
      tipo: tipo,
      ativa: bruto['ativa'] == true,
      conectadaEm: DateTime.tryParse(bruto['conectadaEm']?.toString() ?? ''),
    );
  }
}

/// Normaliza e-mail para comparação.
String _emailNormalizado(String email) => email.trim().toLowerCase();

/// Normaliza nome para comparação.
String _nomeNormalizado(String nome) =>
    nome.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Encontra a conta ativa (a primeira marcada como ativa; se nenhuma, null).
ContaUsuario? contaAtiva(List<ContaUsuario> contas) {
  for (final c in contas) {
    if (c.ativa) return c;
  }
  return null;
}

/// Encontra conta por id.
ContaUsuario? contaPorId(List<ContaUsuario> contas, String id) {
  final alvo = id.trim();
  for (final c in contas) {
    if (c.id == alvo) return c;
  }
  return null;
}

/// Encontra conta por e-mail.
ContaUsuario? contaPorEmail(List<ContaUsuario> contas, String email) {
  final alvo = _emailNormalizado(email);
  if (alvo.isEmpty) return null;
  for (final c in contas) {
    if (_emailNormalizado(c.email) == alvo) return c;
  }
  return null;
}

/// Adiciona uma conta, evitando duplicata por id ou e-mail.
List<ContaUsuario> adicionarConta(
    List<ContaUsuario> contas, ContaUsuario nova) {
  if (contas.any((c) => c.id == nova.id)) return List.of(contas);
  if (nova.email.trim().isNotEmpty &&
      contas.any((c) =>
          _emailNormalizado(c.email) == _emailNormalizado(nova.email))) {
    return List.of(contas);
  }
  return [...contas, nova];
}

/// Remove uma conta pelo id.
List<ContaUsuario> removerConta(List<ContaUsuario> contas, String id) =>
    contas.where((c) => c.id != id.trim()).toList();

/// Troca a conta ativa: desmarca as outras e marca a escolhida.
List<ContaUsuario> trocarContaAtiva(List<ContaUsuario> contas, String id) {
  final alvo = id.trim();
  return contas
      .map((c) => c.copiarCom(ativa: c.id == alvo))
      .toList();
}

/// Se a lista tem mais de uma conta.
bool temVariasContas(List<ContaUsuario> contas) => contas.length > 1;

/// Conta com o mesmo e-mail ou nome normalizado.
List<ContaUsuario> contasDuplicadas(List<ContaUsuario> contas) {
  final vistas = <String>{};
  final duplicadas = <ContaUsuario>[];
  for (final c in contas) {
    final chave = c.email.trim().isNotEmpty
        ? _emailNormalizado(c.email)
        : _nomeNormalizado(c.nome);
    if (vistas.contains(chave)) {
      duplicadas.add(c);
    } else {
      vistas.add(chave);
    }
  }
  return duplicadas;
}

/// Resumo em texto das contas.
String resumoContas(List<ContaUsuario> contas) {
  if (contas.isEmpty) return 'Nenhuma conta conhecida.';
  final ativa = contaAtiva(contas);
  final linhas = <String>['Contas (${contas.length}):'];
  for (final c in contas) {
    final marca = c.ativa ? ' [ativa]' : '';
    linhas.add('• ${c.rotulo}$marca');
  }
  if (ativa != null) {
    linhas.add('Conta ativa: ${ativa.rotulo}.');
  }
  return linhas.join('\n');
}

/// Mensagem honesta quando não há conta ativa.
String mensagemSemContaAtiva() =>
    'Nenhuma conta está ativa. Escolha uma conta antes de continuar.';

/// Mensagem quando se tenta remover a conta ativa.
String mensagemRemoverContaAtiva() =>
    'A conta ativa não pode ser removida sem antes trocar para outra.';

/// Remove conta com segurança: se for a ativa e houver outras, recusa.
List<ContaUsuario>? removerContaSeguro(
    List<ContaUsuario> contas, String id) {
  final alvo = id.trim();
  final conta = contaPorId(contas, alvo);
  if (conta == null) return null;
  if (conta.ativa && contas.length > 1) return null; // recusa
  return removerConta(contas, alvo);
}

/// Aliases.
ContaUsuario? ativa(List<ContaUsuario> c) => contaAtiva(c);
ContaUsuario? porId(List<ContaUsuario> c, String id) => contaPorId(c, id);
ContaUsuario? porEmail(List<ContaUsuario> c, String email) =>
    contaPorEmail(c, email);
List<ContaUsuario> adicionar(List<ContaUsuario> c, ContaUsuario n) =>
    adicionarConta(c, n);
List<ContaUsuario> remover(List<ContaUsuario> c, String id) =>
    removerConta(c, id);
List<ContaUsuario> trocar(List<ContaUsuario> c, String id) =>
    trocarContaAtiva(c, id);
bool varias(List<ContaUsuario> c) => temVariasContas(c);
String resumo(List<ContaUsuario> c) => resumoContas(c);
List<ContaUsuario> duplicadas(List<ContaUsuario> c) => contasDuplicadas(c);
ContaUsuario? findAtiva(List<ContaUsuario> c) => contaAtiva(c);
ContaUsuario? findPorId(List<ContaUsuario> c, String id) => contaPorId(c, id);
ContaUsuario? findPorEmail(List<ContaUsuario> c, String email) =>
    contaPorEmail(c, email);
List<ContaUsuario> addConta(List<ContaUsuario> c, ContaUsuario n) =>
    adicionarConta(c, n);
List<ContaUsuario> removeConta(List<ContaUsuario> c, String id) =>
    removerConta(c, id);
List<ContaUsuario> switchConta(List<ContaUsuario> c, String id) =>
    trocarContaAtiva(c, id);
bool hasVariasContas(List<ContaUsuario> c) => temVariasContas(c);
String resumoDeContas(List<ContaUsuario> c) => resumoContas(c);