/// Cadastro de voz do usuário, em Dart puro.
///
/// Sem Flutter, sem rede e sem áudio: este arquivo modela o perfil de voz
/// cadastrado, as amostras coletadas (texto de compatibilidade e vetores de
/// features biométricos) e a verificação por similaridade. A captura real do
/// microfone e o armazenamento ficam nos serviços.
library;

import 'voz_motor.dart';

/// Um perfil de voz cadastrado.
class PerfilVoz {
  const PerfilVoz({
    required this.id,
    required this.nome,
    this.pessoaId = '',
    this.amostras = const [],
    this.vetores = const [],
    this.vetor,
    this.ativo = false,
    this.cadastradoEm,
  });

  final String id;
  final String nome;
  /// Id opcional da ficha de pessoa associada (PessoasStore). Vazio quando é só um perfil de voz.
  final String pessoaId;
  /// Frases guiadas (compatibilidade com versões antigas baseadas em texto).
  final List<String> amostras;
  /// Vetores de features biométricas (um por amostra capturada). Sem áudio bruto.
  final List<List<double>> vetores;
  /// Vetor médio consolidado do perfil (null até haver amostras suficientes).
  final List<double>? vetor;
  final bool ativo;
  final DateTime? cadastradoEm;

  int get totalAmostras => vetores.isNotEmpty ? vetores.length : amostras.length;

  bool get cadastrado => (vetores.isNotEmpty && vetor != null) || amostras.isNotEmpty;

  bool get biometrico => vetores.isNotEmpty && vetor != null;

  PerfilVoz copiarCom({
    String? id,
    String? nome,
    String? pessoaId,
    List<String>? amostras,
    List<List<double>>? vetores,
    List<double>? vetor,
    bool? ativo,
    DateTime? cadastradoEm,
  }) =>
      PerfilVoz(
        id: id ?? this.id,
        nome: nome ?? this.nome,
        pessoaId: pessoaId ?? this.pessoaId,
        amostras: amostras ?? this.amostras,
        vetores: vetores ?? this.vetores,
        vetor: vetor ?? this.vetor,
        ativo: ativo ?? this.ativo,
        cadastradoEm: cadastradoEm ?? this.cadastradoEm,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'pessoaId': pessoaId,
        'amostras': amostras.toList(),
        'vetores': vetores.map((v) => v.toList()).toList(),
        'vetor': vetor?.toList(),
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
    final vetores = <List<double>>[];
    final listaV = bruto['vetores'];
    if (listaV is List) {
      for (final v in listaV) {
        if (v is List) {
          final vec = <double>[];
          for (final x in v) {
            final n = (x is num) ? x.toDouble() : double.tryParse(x.toString());
            if (n != null) vec.add(n);
          }
          if (vec.isNotEmpty) vetores.add(List.unmodifiable(vec));
        }
      }
    }
    List<double>? vetor;
    final vbruto = bruto['vetor'];
    if (vbruto is List) {
      final vec = <double>[];
      for (final x in vbruto) {
        final n = (x is num) ? x.toDouble() : double.tryParse(x.toString());
        if (n != null) vec.add(n);
      }
      if (vec.isNotEmpty) vetor = List.unmodifiable(vec);
    }
    return PerfilVoz(
      id: id,
      nome: nome,
      pessoaId: bruto['pessoaId']?.toString().trim() ?? '',
      amostras: List.unmodifiable(amostras),
      vetores: List.unmodifiable(vetores),
      vetor: vetor,
      ativo: bruto['ativo'] == true,
      cadastradoEm: DateTime.tryParse(bruto['cadastradoEm']?.toString() ?? ''),
    );
  }
}

/// Número mínimo de amostras para considerar o cadastro válido.
const minimoAmostrasCadastroVoz = 3;

/// Número máximo de amostras guardadas por perfil.
const maximoAmostrasCadastroVoz = 10;

/// Número máximo de perfis de voz (pessoas diferentes ou várias vozes da mesma pessoa).
const maximoPerfisVoz = 20;

/// Adiciona uma amostra (texto) ao perfil, respeitando o limite.
PerfilVoz adicionarAmostra(PerfilVoz perfil, String amostra) {
  final limpa = amostra.trim();
  if (limpa.isEmpty) return perfil;
  if (perfil.amostras.length >= maximoAmostrasCadastroVoz) return perfil;
  return perfil.copiarCom(amostras: [...perfil.amostras, limpa]);
}

/// Adiciona uma amostra biométrica (vetor de features) ao perfil.
PerfilVoz adicionarAmostraVetor(PerfilVoz perfil, List<double> vetor) {
  if (vetor.isEmpty) return perfil;
  if (perfil.vetores.length >= maximoAmostrasCadastroVoz) return perfil;
  final novos = [...perfil.vetores, List<double>.from(vetor)];
  // Recalcula o vetor médio consolidado.
  final mesclado = _mesclarVetores(novos);
  return perfil.copiarCom(vetores: novos, vetor: mesclado);
}

List<double>? _mesclarVetores(List<List<double>> vetores) {
  final validos = vetores.where((v) => v.isNotEmpty).toList();
  if (validos.isEmpty) return null;
  final dim = validos.first.length;
  if (validos.any((v) => v.length != dim)) return validos.last;
  final media = List<double>.filled(dim, 0.0);
  for (final v in validos) {
    for (var i = 0; i < dim; i++) {
      media[i] += v[i] / validos.length;
    }
  }
  return List.unmodifiable(media);
}

/// Se o cadastro tem amostras suficientes.
bool cadastroVozValido(PerfilVoz perfil) =>
    perfil.vetores.length >= minimoAmostrasCadastroVoz ||
    perfil.amostras.length >= minimoAmostrasCadastroVoz;

/// Marca o perfil como cadastrado (define data).
PerfilVoz concluirCadastro(PerfilVoz perfil, {DateTime? agora}) {
  if (!cadastroVozValido(perfil)) return perfil;
  return perfil.copiarCom(cadastradoEm: agora ?? DateTime.now());
}

/// Ativa um perfil (desativa os outros na lista).
List<PerfilVoz> ativarPerfilVoz(List<PerfilVoz> perfis, String id) {
  final alvo = id.trim();
  return perfis.map((p) => p.copiarCom(ativo: p.id == alvo)).toList();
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

/// Verificação por texto (compatibilidade).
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

bool vozVerificada(PerfilVoz perfil, String capturado, {double limiar = 0.6}) =>
    confiancaVoz(perfil, capturado) >= limiar;

/// Encontra perfil pelo nome (sem diferenciar maiúsculas/minúsculas).
PerfilVoz? perfilVozPorNome(List<PerfilVoz> perfis, String nome) {
  final alvo = nome.trim().toLowerCase();
  if (alvo.isEmpty) return null;
  for (final p in perfis) {
    if (p.nome.trim().toLowerCase() == alvo) return p;
  }
  return null;
}

/// Identifica o locutor entre vários perfis e devolve o resultado completo,
/// inclusive `estado`: `compativel`, `inconclusivo`, `diferente` ou `sem-perfil`.
///
/// Um perfil pode ter o vetor médio (`vetor`) e/ou várias vozes (`vetores`):
/// a comparação usa a voz mais parecida.
Map<String, dynamic> identificarLocutorDetalhado(List<PerfilVoz> perfis, List<double> capturado,
    {double limiar = 0.72, double margem = 0.06}) {
  final lista = perfis
      .where((p) => p.vetor != null || p.vetores.isNotEmpty)
      .map((p) => <String, dynamic>{
            'id': p.id,
            'nome': p.nome,
            if (p.pessoaId.isNotEmpty) 'pessoaId': p.pessoaId,
            'v': p.vetor,
            if (p.vetores.isNotEmpty) 'vozes': p.vetores,
          })
      .toList();
  if (lista.isEmpty || capturado.isEmpty) {
    return {
      'estado': 'sem-perfil',
      'id': null,
      'nome': null,
      'similaridade': 0.0,
      'motivos': ['Nenhum perfil vocal cadastrado.'],
    };
  }
  return identificarVoz(lista, {'v': capturado}, limiar: limiar, margem: margem);
}

/// Compatibilidade: devolve o mapa do resultado (ou null quando não há perfis).
Map<String, dynamic>? identificarLocutor(List<PerfilVoz> perfis, List<double> capturado,
    {double limiar = 0.72, double margem = 0.06}) {
  final temPerfil = perfis.any((p) => p.vetor != null || p.vetores.isNotEmpty);
  if (!temPerfil || capturado.isEmpty) return null;
  return identificarLocutorDetalhado(perfis, capturado, limiar: limiar, margem: margem);
}

/// Diagnóstico para o cadastro: a voz gravada já ficou parecida com outro perfil?
/// Ignora o próprio perfil (`ignorarId`) e nunca bloqueia sozinho.
Map<String, dynamic> diagnosticarCadastroPerfilVoz(List<PerfilVoz> perfis, List<double> capturado,
    {String ignorarId = '', double limiar = 0.72, double? margem}) {
  final lista = perfis
      .where((p) => p.id != ignorarId && (p.vetor != null || p.vetores.isNotEmpty))
      .map((p) => <String, dynamic>{
            'id': p.id,
            'nome': p.nome,
            'v': p.vetor,
            if (p.vetores.isNotEmpty) 'vozes': p.vetores,
          })
      .toList();
  return diagnosticarCadastroVoz(lista, {'v': capturado}, limiar: limiar, margem: margem);
}

/// Resumo em texto do cadastro.
String resumoCadastroVoz(List<PerfilVoz> perfis) {
  if (perfis.isEmpty) return 'Nenhum perfil de voz cadastrado.';
  final ativo = perfilVozAtivo(perfis);
  final linhas = <String>['Perfis de voz (${perfis.length}):'];
  for (final p in perfis) {
    final marca = p.ativo ? ' [ativo]' : '';
    final estado = p.biometrico
        ? 'biométrico (${p.vetores.length} amostras)'
        : (p.cadastrado ? 'cadastrado' : 'incompleto');
    linhas.add('• ${p.nome} — $estado$marca');
  }
  if (ativo != null) linhas.add('Perfil ativo: ${ativo.nome}.');
  final nomes = <String, int>{};
  for (final p in perfis) {
    final chave = p.nome.trim().toLowerCase();
    nomes[chave] = (nomes[chave] ?? 0) + 1;
  }
  final repetidos = nomes.entries.where((e) => e.value > 1).map((e) => e.key).toList();
  if (repetidos.isNotEmpty) {
    linhas.add('Atenção: há perfis com o mesmo nome (${repetidos.join(', ')}). Use nomes diferentes para não confundir a identificação.');
  }
  return linhas.join('\n');
}

/// Mensagem honesta quando não há perfil ativo.
String mensagemSemPerfilVoz() =>
    'Nenhuma voz cadastrada. Cadastre sua voz antes de usar o reconhecimento.';

/// Mensagem de progresso do cadastro.
String mensagemProgressoCadastro(PerfilVoz perfil) {
  final base = perfil.vetores.isNotEmpty ? perfil.vetores.length : perfil.amostras.length;
  final faltam = (minimoAmostrasCadastroVoz - base).clamp(0, minimoAmostrasCadastroVoz);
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
bool valido(PerfilVoz p) => cadastroVozValido(p);
PerfilVoz concluir(PerfilVoz p, {DateTime? agora}) => concluirCadastro(p, agora: agora);
List<PerfilVoz> ativar(List<PerfilVoz> ps, String id) => ativarPerfilVoz(ps, id);
PerfilVoz? ativo(List<PerfilVoz> ps) => perfilVozAtivo(ps);
PerfilVoz? porId(List<PerfilVoz> ps, String id) => perfilVozPorId(ps, id);
List<PerfilVoz> adicionar(List<PerfilVoz> ps, PerfilVoz n) => adicionarPerfilVoz(ps, n);
List<PerfilVoz> remover(List<PerfilVoz> ps, String id) => removerPerfilVoz(ps, id);
double confianca(PerfilVoz p, String c) => confiancaVoz(p, c);
bool verificado(PerfilVoz p, String c, {double limiar = 0.6}) => vozVerificada(p, c, limiar: limiar);
String resumo(List<PerfilVoz> ps) => resumoCadastroVoz(ps);
bool pedido(String t) => pedidoDeCadastroVoz(t);
String progresso(PerfilVoz p) => mensagemProgressoCadastro(p);
