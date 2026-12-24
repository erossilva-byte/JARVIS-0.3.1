/// Canais remotos: o mesmo cérebro e as mesmas ferramentas, longe do celular.
///
/// Dart puro, sem Flutter, sem rede e sem segredo em texto claro. Aqui mora o
/// envelope da mensagem, a lista fechada de canais suportados, a autorização
/// de quem pode falar com o assistente e o histórico compartilhado idempotente
/// entre celular e PC.
library;

import 'dart:convert';

/// Canais suportados. A lista é fechada; crescer exige revisão.
const canaisSuportados = <String>[
  'telegram',
  'whatsapp',
  'email',
  'sms',
];

bool canalSuportado(String canal) =>
    canaisSuportados.contains(canal.trim().toLowerCase());

/// Uma mensagem que chegou ou saiu por um canal remoto.
class MensagemDeCanal {
  const MensagemDeCanal({
    required this.id,
    required this.canal,
    required this.remetente,
    required this.texto,
    this.anexos = const <String>[],
    this.recebidoEm,
    this.respondida = false,
  });

  final String id;
  final String canal;
  final String remetente;
  final String texto;
  final List<String> anexos;
  final DateTime? recebidoEm;
  final bool respondida;

  bool get autorizada => remetente.trim().isNotEmpty;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'canal': canal,
        'remetente': remetente,
        'texto': texto,
        'anexos': anexos,
        'recebidoEm': recebidoEm?.toIso8601String(),
        'respondida': respondida,
      };

  factory MensagemDeCanal.deMapa(Map<String, Object?> mapa) => MensagemDeCanal(
        id: (mapa['id'] as String?) ?? '',
        canal: (mapa['canal'] as String?) ?? '',
        remetente: (mapa['remetente'] as String?) ?? '',
        texto: (mapa['texto'] as String?) ?? '',
        anexos: (mapa['anexos'] as List?)?.cast<String>() ?? const <String>[],
        recebidoEm: DateTime.tryParse((mapa['recebidoEm'] as String?) ?? ''),
        respondida: mapa['respondida'] == true,
      );

  /// Linha JSONL idempotente: o mesmo id não duplica o histórico.
  String paraJsonl() => jsonEncode(paraMapa());
}

/// Configuração de um canal remoto. O segredo nunca é impresso.
class ConfiguracaoCanal {
  const ConfiguracaoCanal({
    required this.canal,
    required this.identificador,
    this.segredo = '',
    this.permitidos = const <String>[],
  });

  final String canal;
  final String identificador;
  final String segredo;
  final List<String> permitidos;

  bool get configurado => identificador.trim().isNotEmpty;

  bool remetentePermitido(String remetente) =>
      permitidos.isEmpty || permitidos.contains(remetente.trim());

  /// Nunca expõe o segredo.
  Map<String, Object?> paraMapaSeguro() => <String, Object?>{
        'canal': canal,
        'identificador': identificador,
        'permitidos': permitidos,
      };
}

/// Configuração específica do Telegram (a primeira prioridade).
class ConfiguracaoTelegram extends ConfiguracaoCanal {
  const ConfiguracaoTelegram({
    required String token,
    required String chatId,
    List<String> permitidos = const <String>[],
  }) : super(
          canal: 'telegram',
          identificador: chatId,
          segredo: token,
          permitidos: permitidos,
        );

  String get token => segredo;
  String get chatId => identificador;
}

/// Interface de um canal remoto. A rede real fica no serviço.
abstract class CanalRemoto {
  String get nome;

  Future<bool> enviar(MensagemDeCanal mensagem);

  Future<List<MensagemDeCanal>> receber({int limite = 20});
}

/// Histórico compartilhado idempotente entre celular e PC.
class HistoricoCompartilhado {
  HistoricoCompartilhado({List<MensagemDeCanal>? mensagens})
      : _mensagens = List<MensagemDeCanal>.of(mensagens ?? const []);

  final List<MensagemDeCanal> _mensagens;

  List<MensagemDeCanal> get mensagens =>
      List<MensagemDeCanal>.unmodifiable(_mensagens);

  int get tamanho => _mensagens.length;

  /// Adiciona sem duplicar pelo id.
  bool adicionar(MensagemDeCanal mensagem) {
    if (_mensagens.any((m) => m.id == mensagem.id)) return false;
    _mensagens.add(mensagem);
    return true;
  }

  /// Lê linhas JSONL e ignora as quebradas.
  static List<MensagemDeCanal> deJsonl(String texto) {
    final resultado = <MensagemDeCanal>[];
    for (final linha in texto.split('\n')) {
      final limpa = linha.trim();
      if (limpa.isEmpty) continue;
      try {
        final mapa = jsonDecode(limpa) as Map<String, Object?>;
        resultado.add(MensagemDeCanal.deMapa(mapa));
      } catch (_) {
        // Linha quebrada não derruba o histórico.
      }
    }
    return resultado;
  }

  String paraJsonl() => _mensagens.map((m) => m.paraJsonl()).join('\n');
}

/// Reconhece um pedido de canal remoto no texto.
bool pedidoDeCanalRemoto(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  return limpo.startsWith('telegram:') ||
      limpo.startsWith('whatsapp:') ||
      limpo.startsWith('canal:') ||
      limpo.contains('manda no telegram') ||
      limpo.contains('envia no telegram');
}

/// Monta o envelope de uma mensagem para um canal remoto.
MensagemDeCanal mensagemDeCanal({
  required String id,
  required String canal,
  required String remetente,
  required String texto,
  List<String> anexos = const <String>[],
  DateTime? recebidoEm,
}) =>
    MensagemDeCanal(
      id: id,
      canal: canal,
      remetente: remetente,
      texto: texto,
      anexos: anexos,
      recebidoEm: recebidoEm ?? DateTime.now(),
    );

/// Limite de anexos por mensagem, para não lotar o canal.
const limiteAnexosCanal = 5;

/// Limite de caracteres por mensagem de canal.
const limiteCaracteresCanal = 4000;
