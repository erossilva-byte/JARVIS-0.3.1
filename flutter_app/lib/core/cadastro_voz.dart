/// Cadastro de voz do usuário, em Dart puro.
///
/// Sem Flutter, sem rede e sem áudio: este arquivo modela o perfil de voz
/// cadastrado, as amostras coletadas, a ativação e a verificação simples por
/// semelhança. A captura real do microfone e o armazenamento ficam nos
/// serviços.
library;

/// Um perfil de voz cadastrado.
class PerfilVoz {
  const PerfilVoz({
    required this.id,
    required this.nome,
    this.amostras = const [],
    this.ativo = false,
    this.cadastradoEm,
  });

  final String id;
  final String nome;
  final List<String> amostras;
  final bool ativo;
  final DateTime? cadastradoEm;

  int get totalAmostras => amostras.length;

  bool get cadastrado => amostras.isNotEmpty;

  PerfilVoz copiarCom({
    String? id,
    String? nome,
    List<String>? amostras,
    bool? ativo,
    DateTime? cadastradoEm,
    bool limparCadastro = false,
  }) =>
      PerfilVoz(
        id: id ?? this.id,
        nome: nome ?? this.nome,
        amostras: amostras ?? this.amostras,
        ativo: ativo ?? this.ativo,
        cadastradoEm: limparCadastro ? null : (cadastradoEm ?? this.cadastradoEm),
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'amostras': amostras.toList(),
        'ativo': ativo,
        'cadastradoEm': cadastradoEm?.toIso8601String(),
      };

  static PerfilVoz? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id']?.toString().trim() ?? '';
    final nome = bruto['nome']?.toString().trim() ?? '';
    if (id.isEmpty || nome.isEmpty) return null;
    final amostras = <String>[];
    final lista = bruto['amostras'];
    if (lista is List) {
      for (final a in lista) {
        if (a is String && a.trim().isNotEmpty) amostras.add(a.trim());
      }
    }
    return PerfilVoz(
      id: id,
      nome: nome,
      amostras: List.unmodifiable(amostras),
      ativo: bruto['ativo'] == true,
      cadastradoEm: DateTime.tryParse(bruto['cadastradoEm']?.toString() ?? ''),
    );
  }
}

/// Número mínimo de amostras para considerar o cadastro válido.
const minimoAmostrasCadastroVoz = 3;

/// Número máximo de amostras guardadas por perfil.
const maximoAmostrasCadastroVoz = 10;

/// Adiciona uma amostra ao perfil, respeitando o limite.
PerfilVoz adicionarAmostra(PerfilVoz perfil, String amostra) {
  final limpa = amostra.trim();
  if (limpa.isEmpty) return perfil;
  if (perfil.amostras.length >= maximoAmostrasCadastroVoz) return perfil;
  return perfil.copiarCom(amostras: [...perfil.amostras, limpa]);
}

/// Remove uma amostra pelo índice.
PerfilVoz removerAmostra(PerfilVoz perfil, int indice) {
  if (indice < 0 || indice >= perfil.amostras.length) return perfil;
  final nova = [...perfil.amostras]..removeAt(indice);
  return perfil.copiarCom(amostras: nova);
}

/// Se o cadastro tem amostras suficientes.
bool cadastroVozValido(PerfilVoz perfil) =>
    perfil.amostras.length >= minimoAmostrasCadastroVoz;

/// Marca o perfil como cadastrado (define data).
PerfilVoz concluirCadastro(PerfilVoz perfil, {DateTime? agora}) {
  if (!cadastroVozValido(perfil)) return perfil;
  return perfil.copiarCom(cadastradoEm: agora ?? DateTime.now());
}

/// Ativa um perfil (desativa os outros na lista).
List<PerfilVoz> ativarPerfilVoz(List<PerfilVoz> perfis, String id) {
  final alvo = id.trim();
  return perfis
      .map((p) => p.copiarCom(ativo: p.id == alvo))
      .toList();
}

/// Perfil ativo (ou null).
PerfilVoz? perfilVozAtivo(List<PerfilVoz> perfis) {
  for (final p in perfis) {
    if (p.ativo) return p;
  }
  return null;
}

/// Encontra perfil por id.
PerfilVoz? perfilVozPorId(List<PerfilVoz> perfis, String id) {
  final alvo = id.trim();
  for (final p in perfis) {
    if (p.id == alvo) return p;
  }
  return null;
}

/// Adiciona um perfil, evitando duplicata por id.
List<PerfilVoz> adicionarPerfilVoz(List<PerfilVoz> perfis, PerfilVoz novo) {
  if (perfis.any((p) => p.id == novo.id)) return List.of(perfis);
  return [...perfis, novo];
}

/// Remove um perfil pelo id.
List<PerfilVoz> removerPerfilVoz(List<PerfilVoz> perfis, String id) =>
    perfis.where((p) => p.id != id.trim()).toList();

/// Verificação simples: conta quantas amostras são "parecidas" com o texto
/// capturado. Quanto mais amostras casarem, maior a confiança (0..1).
double confiancaVoz(PerfilVoz perfil, String capturado) {
  if (perfil.amostras.isEmpty) return 0.0;
  final texto = capturado.trim().toLowerCase();
  if (texto.isEmpty) return 0.0;
  var casou = 0;
  for (final a in perfil.amostras) {
    if (a.trim().toLowerCase() == texto) casou++;
  }
  return casou / perfil.amostras.length;
}

/// Se a verificação passa (confiança >= limiar).
bool vozVerificada(PerfilVoz perfil, String capturado, {double limiar = 0.6}) =>
    confiancaVoz(perfil, capturado) >= limiar;

/// Resumo em texto do cadastro.
String resumoCadastroVoz(List<PerfilVoz> perfis) {
  if (perfis.isEmpty) return 'Nenhum perfil de voz cadastrado.';
  final ativo = perfilVozAtivo(perfis);
  final linhas = <String>['Perfis de voz (${perfis.length}):'];
  for (final p in perfis) {
    final marca = p.ativo ? ' [ativo]' : '';
    final estado = p.cadastrado ? 'cadastrado' : 'incompleto';
    linhas.add('• ${p.nome} — $estado (${p.totalAmostras} amostras)$marca');
  }
  if (ativo != null) linhas.add('Perfil ativo: ${ativo.nome}.');
  return linhas.join('\n');
}

/// Mensagem honesta quando não há perfil ativo.
String mensagemSemPerfilVoz() =>
    'Nenhuma voz cadastrada. Cadastre sua voz antes de usar o reconhecimento.';

/// Mensagem de progresso do cadastro.
String mensagemProgressoCadastro(PerfilVoz perfil) {
  final faltam = (minimoAmostrasCadastroVoz - perfil.amostras.length)
      .clamp(0, minimoAmostrasCadastroVoz);
  if (faltam == 0) return 'Cadastro completo. Você pode ativar o perfil.';
  return 'Faltam $faltam amostra(s) para concluir o cadastro.';
}

/// Detecta pedido de cadastro de voz.
bool pedidoDeCadastroVoz(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  final falaCadastro = RegExp(r'\b(cadastrar|cadastro|registrar|registro|ensinar)\b')
      .hasMatch(limpo);
  final falaVoz = RegExp(r'\b(voz|minha voz|reconhecer)\b').hasMatch(limpo);
  return falaCadastro && falaVoz;
}

/// Alias da classe.
typedef CadastroDeVoz = PerfilVoz;
typedef PerfilDeVoz = PerfilVoz;
typedef VoiceProfile = PerfilVoz;

// Aliases de função.
PerfilVoz addAmostra(PerfilVoz p, String a) => adicionarAmostra(p, a);
PerfilVoz removeAmostra(PerfilVoz p, int i) => removerAmostra(p, i);
bool valido(PerfilVoz p) => cadastroVozValido(p);
PerfilVoz concluir(PerfilVoz p, {DateTime? agora}) =>
    concluirCadastro(p, agora: agora);
List<PerfilVoz> ativar(List<PerfilVoz> ps, String id) =>
    ativarPerfilVoz(ps, id);
PerfilVoz? ativo(List<PerfilVoz> ps) => perfilVozAtivo(ps);
PerfilVoz? porId(List<PerfilVoz> ps, String id) => perfilVozPorId(ps, id);
List<PerfilVoz> adicionar(List<PerfilVoz> ps, PerfilVoz n) =>
    adicionarPerfilVoz(ps, n);
List<PerfilVoz> remover(List<PerfilVoz> ps, String id) =>
    removerPerfilVoz(ps, id);
double confianca(PerfilVoz p, String c) => confiancaVoz(p, c);
bool verificado(PerfilVoz p, String c, {double limiar = 0.6}) =>
    vozVerificada(p, c, limiar: limiar);
String resumo(List<PerfilVoz> ps) => resumoCadastroVoz(ps);
bool pedido(String t) => pedidoDeCadastroVoz(t);
String progresso(PerfilVoz p) => mensagemProgressoCadastro(p);