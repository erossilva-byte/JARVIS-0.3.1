import 'dart:convert';

/// Uma ferramenta que o provedor de IA pode chamar.
class FerramentaIa {
  const FerramentaIa({
    required this.nome,
    required this.descricao,
    required this.parametros,
    required this.executar,
  });

  final String nome;
  final String descricao;

  /// Esquema JSON dos parâmetros (formato OpenAI function).
  final Map<String, Object?> parametros;

  /// Executa a ferramenta com os argumentos e devolve um texto.
  final Future<String> Function(Map<String, dynamic> args) executar;

  Map<String, Object?> paraOpenAi() => <String, Object?>{
        'type': 'function',
        'function': <String, Object?>{
          'name': nome,
          'description': descricao,
          'parameters': parametros,
        },
      };
}

/// Serviço que monta a lista de ferramentas do app e executa as chamadas.
class FerramentasIaService {
  FerramentasIaService({this.agenda, this.email, this.documentos});

  /// Hooks opcionais para as ações reais. Se null, a ferramenta devolve
  /// uma mensagem honesta de que não está ligada.
  final Future<String> Function(String acao, Map<String, dynamic> args)? agenda;
  final Future<String> Function(String acao, Map<String, dynamic> args)? email;
  final Future<String> Function(String acao, Map<String, dynamic> args)? documentos;

  List<FerramentaIa> listar() => [
        FerramentaIa(
          nome: 'agenda_criar',
          descricao: 'Cria um compromisso na agenda do aparelho.',
          parametros: <String, Object?>{
            'type': 'object',
            'properties': <String, Object?>{
              'titulo': <String, Object?>{'type': 'string'},
              'data': <String, Object?>{'type': 'string'},
              'hora': <String, Object?>{'type': 'string'},
            },
            'required': ['titulo'],
          },
          executar: (args) async {
            if (agenda == null) {
              return 'Agenda não ligada a este assistente.';
            }
            return agenda!('criar', args);
          },
        ),
        FerramentaIa(
          nome: 'email_enviar',
          descricao: 'Envia um e-mail (apenas após confirmação do usuário).',
          parametros: <String, Object?>{
            'type': 'object',
            'properties': <String, Object?>{
              'para': <String, Object?>{'type': 'string'},
              'assunto': <String, Object?>{'type': 'string'},
              'corpo': <String, Object?>{'type': 'string'},
            },
            'required': ['para', 'assunto'],
          },
          executar: (args) async {
            if (email == null) {
              return 'E-mail não ligado a este assistente.';
            }
            return email!('enviar', args);
          },
        ),
        FerramentaIa(
          nome: 'documento_resumir',
          descricao: 'Resume um documento local anexado.',
          parametros: <String, Object?>{
            'type': 'object',
            'properties': <String, Object?>{
              'caminho': <String, Object?>{'type': 'string'},
            },
            'required': ['caminho'],
          },
          executar: (args) async {
            if (documentos == null) {
              return 'Documentos não ligados a este assistente.';
            }
            return documentos!('resumir', args);
          },
        ),
      ];

  Future<String> executar(String nome, Map<String, dynamic> args) async {
    for (final f in listar()) {
      if (f.nome == nome) return f.executar(args);
    }
    return 'Ferramenta desconhecida: $nome';
  }

  List<Map<String, Object?>> paraOpenAi() =>
      listar().map((f) => f.paraOpenAi()).toList();

  static Map<String, dynamic> decodificarArgs(String bruto) {
    try {
      final obj = jsonDecode(bruto);
      if (obj is Map<String, dynamic>) return obj;
      if (obj is Map) return Map<String, dynamic>.from(obj);
    } catch (_) {}
    return <String, dynamic>{};
  }
}