/// Exemplos ilustrados de circuitos e programação, em Dart puro.
///
/// Sem Flutter, sem rede: este arquivo guarda um catálogo pequeno de exemplos
/// com descrição e ilustração em texto (ASCII), busca por termo e detecção de
/// pedido. A exibição real fica na interface.
library;

/// Categoria de um exemplo ilustrado.
enum CategoriaExemplo { circuito, programacao }

/// Um exemplo ilustrado.
class ExemploIlustrado {
  const ExemploIlustrado({
    required this.id,
    required this.categoria,
    required this.titulo,
    required this.descricao,
    this.ilustracao = '',
    this.codigo = '',
    this.tags = const [],
    this.nivel = 'básico',
  });

  final String id;
  final CategoriaExemplo categoria;
  final String titulo;
  final String descricao;
  final String ilustracao;
  final String codigo;
  final List<String> tags;
  final String nivel;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'categoria': categoria.name,
        'titulo': titulo,
        'descricao': descricao,
        'ilustracao': ilustracao,
        'codigo': codigo,
        'tags': tags.toList(),
        'nivel': nivel,
      };

  static ExemploIlustrado? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id']?.toString().trim() ?? '';
    final titulo = bruto['titulo']?.toString().trim() ?? '';
    if (id.isEmpty || titulo.isEmpty) return null;
    final catTexto = bruto['categoria']?.toString().trim().toLowerCase() ?? '';
    final categoria = catTexto == 'programacao'
        ? CategoriaExemplo.programacao
        : CategoriaExemplo.circuito;
    final tags = <String>[];
    final lista = bruto['tags'];
    if (lista is List) {
      for (final t in lista) {
        if (t is String && t.trim().isNotEmpty) tags.add(t.trim());
      }
    }
    return ExemploIlustrado(
      id: id,
      categoria: categoria,
      titulo: titulo,
      descricao: bruto['descricao']?.toString() ?? '',
      ilustracao: bruto['ilustracao']?.toString() ?? '',
      codigo: bruto['codigo']?.toString() ?? '',
      tags: List.unmodifiable(tags),
      nivel: bruto['nivel']?.toString().trim().isNotEmpty == true
          ? bruto['nivel'].toString().trim()
          : 'básico',
    );
  }
}

/// Catálogo de exemplos ilustrados.
const exemplosIlustrados = <ExemploIlustrado>[
  ExemploIlustrado(
    id: 'circuito-divisor-tensao',
    categoria: CategoriaExemplo.circuito,
    titulo: 'Divisor de tensão',
    descricao: 'Dois resistores em série dividem a tensão de entrada.',
    ilustracao: 'Vin o--R1--+--R2--o GND\n        |\n        +-- Vout',
    tags: ['resistor', 'tensao', 'divisor'],
    nivel: 'básico',
  ),
  ExemploIlustrado(
    id: 'circuito-led-resistor',
    categoria: CategoriaExemplo.circuito,
    titulo: 'LED com resistor limitador',
    descricao: 'Resistor em série com LED para limitar a corrente.',
    ilustracao: 'V+ o--R--|>|--o GND',
    tags: ['led', 'resistor', 'corrente'],
    nivel: 'básico',
  ),
  ExemploIlustrado(
    id: 'circuito-partida-direta',
    categoria: CategoriaExemplo.circuito,
    titulo: 'Partida direta de motor',
    descricao: 'Contator fecha a alimentação do motor diretamente.',
    ilustracao: 'Rede o--K1--Motor\n  |     |\n  +-- (bobina K1)',
    tags: ['motor', 'contator', 'partida'],
    nivel: 'intermediário',
  ),
  ExemploIlustrado(
    id: 'prog-blink-led',
    categoria: CategoriaExemplo.programacao,
    titulo: 'Piscar LED (blink)',
    descricao: 'Liga e desliga um LED a cada segundo.',
    codigo: 'void loop() {\n  digitalWrite(LED, HIGH);\n  delay(1000);\n  digitalWrite(LED, LOW);\n  delay(1000);\n}',
    tags: ['led', 'loop', 'arduino'],
    nivel: 'básico',
  ),
  ExemploIlustrado(
    id: 'prog-contador',
    categoria: CategoriaExemplo.programacao,
    titulo: 'Contador simples',
    descricao: 'Conta de 0 a 9 em um display.',
    codigo: 'for (int i = 0; i < 10; i++) {\n  mostrar(i);\n  delay(500);\n}',
    tags: ['loop', 'contador'],
    nivel: 'básico',
  ),
];

/// Filtra exemplos por categoria.
List<ExemploIlustrado> exemplosPorCategoria(CategoriaExemplo categoria) =>
    exemplosIlustrados.where((e) => e.categoria == categoria).toList();

/// Busca exemplos por termo (título, descrição, tags).
List<ExemploIlustrado> buscarExemplos(String termo) {
  final limpo = termo.trim().toLowerCase();
  if (limpo.isEmpty) return List.of(exemplosIlustrados);
  return exemplosIlustrados.where((e) {
    if (e.titulo.toLowerCase().contains(limpo)) return true;
    if (e.descricao.toLowerCase().contains(limpo)) return true;
    return e.tags.any((t) => t.toLowerCase().contains(limpo));
  }).toList();
}

/// Encontra um exemplo pelo id.
ExemploIlustrado? exemploPorId(String id) {
  final alvo = id.trim();
  for (final e in exemplosIlustrados) {
    if (e.id == alvo) return e;
  }
  return null;
}

/// Encontra exemplos por tag.
List<ExemploIlustrado> exemplosPorTag(String tag) {
  final alvo = tag.trim().toLowerCase();
  if (alvo.isEmpty) return const [];
  return exemplosIlustrados
      .where((e) => e.tags.any((t) => t.toLowerCase() == alvo))
      .toList();
}

/// Resumo em texto do catálogo.
String resumoExemplos() {
  final circuitos = exemplosPorCategoria(CategoriaExemplo.circuito).length;
  final programas = exemplosPorCategoria(CategoriaExemplo.programacao).length;
  return 'Exemplos ilustrados: $circuitos de circuito e $programas de programação.';
}

/// Detecta pedido de exemplo ilustrado.
bool ehPedidoDeExemplo(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  final falaExemplo = RegExp(r'\b(exemplo|exemplos|ilustra|mostra|mostre)\b')
      .hasMatch(limpo);
  final falaTema = RegExp(r'\b(circuito|programacao|programação|codigo|código)\b')
      .hasMatch(limpo);
  return falaExemplo && falaTema;
}

/// Responde a um pedido de exemplo: devolve o primeiro compatível.
String responderExemplo(String texto) {
  final termo = texto.trim();
  final resultados = buscarExemplos(termo);
  if (resultados.isEmpty) {
    return 'Não encontrei um exemplo ilustrado para “$termo”.';
  }
  final e = resultados.first;
  final ilust = e.ilustracao.trim().isEmpty ? '' : '\n${e.ilustracao}';
  final cod = e.codigo.trim().isEmpty ? '' : '\n${e.codigo}';
  return '${e.titulo}: ${e.descricao}$ilust$cod';
}

/// Rótulo da categoria.
String rotuloCategoria(CategoriaExemplo c) => switch (c) {
      CategoriaExemplo.circuito => 'Circuito',
      CategoriaExemplo.programacao => 'Programação',
    };

// Aliases.
List<ExemploIlustrado> exemplosCircuito() =>
    exemplosPorCategoria(CategoriaExemplo.circuito);
List<ExemploIlustrado> exemplosProgramacao() =>
    exemplosPorCategoria(CategoriaExemplo.programacao);
List<ExemploIlustrado> buscar(String t) => buscarExemplos(t);
ExemploIlustrado? porId(String id) => exemploPorId(id);
List<ExemploIlustrado> porTag(String tag) => exemplosPorTag(tag);
String resumo() => resumoExemplos();
bool ehPedido(String t) => ehPedidoDeExemplo(t);
String responder(String t) => responderExemplo(t);
String rotulo(CategoriaExemplo c) => rotuloCategoria(c);
List<ExemploIlustrado> todos() => List.of(exemplosIlustrados);
int total() => exemplosIlustrados.length;