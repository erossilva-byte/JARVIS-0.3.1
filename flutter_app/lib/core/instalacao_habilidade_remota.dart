/// Instalação de habilidades remotas (Markdown), em Dart puro.
///
/// Sem Flutter, sem rede: este arquivo valida o conteúdo Markdown de uma
/// habilidade, extrai a URL, detecta o pedido de instalação e mantém o registro
/// local (lista de habilidades instaladas). O download e o salvamento ficam no
/// serviço.
library;

import 'habilidades.dart';

/// Uma habilidade instalada remotamente.
class HabilidadeRemota {
  const HabilidadeRemota({
    required this.id,
    required this.url,
    required this.nome,
    this.descricao = '',
    this.instaladoEm,
    this.verificado = false,
    this.hash = '',
  });

  final String id;
  final String url;
  final String nome;
  final String descricao;
  final DateTime? instaladoEm;
  final bool verificado;
  final String hash;

  HabilidadeRemota copiarCom({
    String? id,
    String? url,
    String? nome,
    String? descricao,
    DateTime? instaladoEm,
    bool? verificado,
    String? hash,
    bool limparData = false,
  }) =>
      HabilidadeRemota(
        id: id ?? this.id,
        url: url ?? this.url,
        nome: nome ?? this.nome,
        descricao: descricao ?? this.descricao,
        instaladoEm: limparData ? null : (instaladoEm ?? this.instaladoEm),
        verificado: verificado ?? this.verificado,
        hash: hash ?? this.hash,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'url': url,
        'nome': nome,
        'descricao': descricao,
        'instaladoEm': instaladoEm?.toIso8601String(),
        'verificado': verificado,
        'hash': hash,
      };

  static HabilidadeRemota? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id']?.toString().trim() ?? '';
    final url = bruto['url']?.toString().trim() ?? '';
    final nome = bruto['nome']?.toString().trim() ?? '';
    if (id.isEmpty || url.isEmpty || nome.isEmpty) return null;
    return HabilidadeRemota(
      id: id,
      url: url,
      nome: nome,
      descricao: bruto['descricao']?.toString() ?? '',
      instaladoEm: DateTime.tryParse(bruto['instaladoEm']?.toString() ?? ''),
      verificado: bruto['verificado'] == true,
      hash: bruto['hash']?.toString() ?? '',
    );
  }
}

/// Verifica se o conteúdo Markdown é uma habilidade válida (pode ser lida).
bool verificarConteudoHabilidade(String bruto) {
  if (bruto.trim().isEmpty) return false;
  final h = lerHabilidade(bruto, origem: 'remoto.md');
  return h != null;
}

/// Converte o conteúdo remoto em uma Habilidade (ou null se inválido).
Habilidade? habilidadeDeConteudoRemoto(String bruto) =>
    lerHabilidade(bruto, origem: 'remoto.md');

/// Extrai a primeira URL http(s) do texto.
String? extrairUrlHabilidade(String texto) {
  final m = RegExp(r'https?://[^ \t\r\n]+').firstMatch(texto.trim());
  if (m == null) return null;
  var url = m.group(0)!;
  // remove pontuação final comum
  while (url.endsWith('.') || url.endsWith(',') || url.endsWith(')')) {
    url = url.substring(0, url.length - 1);
  }
  return url.isEmpty ? null : url;
}

/// Detecta pedido de instalação de habilidade remota.
bool pedidoDeInstalacaoHabilidade(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  final falaInstalar = RegExp(r'\b(instalar|baixar|importar|adicionar)\b').hasMatch(limpo);
  final falaHabilidade = RegExp(r'\b(habilidade|skill|procedimento)\b').hasMatch(limpo);
  final temUrl = extrairUrlHabilidade(texto) != null;
  return falaInstalar && (falaHabilidade || temUrl);
}

/// Gera um id estável a partir da URL.
String idDeUrl(String url) {
  final limpa = url.trim().toLowerCase();
  // hash simples (djb2) para não depender de crypto.
  var h = 5381;
  for (final c in limpa.codeUnits) {
    h = ((h << 5) + h + c) & 0x7fffffff;
  }
  return 'remoto-$h';
}

/// Adiciona uma habilidade remota ao registro (evita duplicata por id/url).
List<HabilidadeRemota> registrarHabilidadeRemota(
    List<HabilidadeRemota> lista, HabilidadeRemota nova) {
  if (lista.any((h) => h.id == nova.id || h.url == nova.url)) {
    return List.of(lista);
  }
  return [...lista, nova];
}

/// Remove uma habilidade remota pelo id.
List<HabilidadeRemota> removerHabilidadeRemota(
    List<HabilidadeRemota> lista, String id) =>
    lista.where((h) => h.id != id.trim()).toList();

/// Busca por id.
HabilidadeRemota? buscarHabilidadeRemota(List<HabilidadeRemota> lista, String id) {
  final alvo = id.trim();
  for (final h in lista) {
    if (h.id == alvo) return h;
  }
  return null;
}

/// Resumo em texto do registro.
String resumoHabilidadesRemotas(List<HabilidadeRemota> lista) {
  if (lista.isEmpty) return 'Nenhuma habilidade remota instalada.';
  final linhas = <String>['Habilidades remotas (${lista.length}):'];
  for (final h in lista) {
    final marca = h.verificado ? ' [verificada]' : ' [não verificada]';
    linhas.add('• ${h.nome}$marca — ${h.url}');
  }
  return linhas.join('\n');
}

/// Mensagem honesta quando a URL é inválida.
const mensagemUrlHabilidadeInvalida =
    'Não encontrei uma URL válida (http/https) para a habilidade.';

/// Mensagem honesta quando o conteúdo não é uma habilidade válida.
const mensagemHabilidadeRemotaInvalida =
    'O conteúdo baixado não é uma habilidade válida em Markdown.';

// Aliases.
bool verificar(String bruto) => verificarConteudoHabilidade(bruto);
Habilidade? converter(String bruto) => habilidadeDeConteudoRemoto(bruto);
String? urlDe(String t) => extrairUrlHabilidade(t);
bool pedido(String t) => pedidoDeInstalacaoHabilidade(t);
String idDe(String u) => idDeUrl(u);
List<HabilidadeRemota> registrar(List<HabilidadeRemota> l, HabilidadeRemota n) =>
    registrarHabilidadeRemota(l, n);
List<HabilidadeRemota> remover(List<HabilidadeRemota> l, String id) =>
    removerHabilidadeRemota(l, id);
HabilidadeRemota? buscar(List<HabilidadeRemota> l, String id) =>
    buscarHabilidadeRemota(l, id);
String resumo(List<HabilidadeRemota> l) => resumoHabilidadesRemotas(l);