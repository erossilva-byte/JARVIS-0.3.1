/// Anúncio de pareamento na rede local — regras puras, sem Flutter.
///
/// O PC precisava digitar o IP do celular. Aqui o celular passa a dizer “estou
/// aqui”: enquanto o pareamento está aberto, ele manda um datagrama UDP na rede
/// local com nome, porta, versão e a impressão do certificado. O PC escuta na
/// porta [portaDescoberta], mostra o que achou e confere a impressão no
/// handshake TLS — o anúncio só economiza digitação, não autentica ninguém.
///
/// Por que UDP em broadcast e não mDNS: o mesmo efeito para uma rede doméstica,
/// com código que dá para testar sem depender de serviço do sistema. Se um dia
/// a rede bloquear broadcast, o IP digitado continua funcionando.
library;

import 'dart:convert';

/// Porta do canal de anúncio. Separada das portas de serviço de propósito.
const portaDescoberta = 47602;

/// Tipo de anúncio do celular. O PC ignora qualquer outro.
const tipoAnuncioPareamento = 'pareamento';

/// Validade de um anúncio recebido no PC.
const validadeAnuncioSegundos = 20;

/// Tamanho máximo aceito de um datagrama — anúncio é curto, e pacote grande é
/// ruído (ou tentativa de estourar memória).
const tamanhoMaximoAnuncio = 512;

/// Um celular que se anunciou na rede.
class AnuncioDePareamento {
  const AnuncioDePareamento({
    required this.nome,
    required this.porta,
    required this.impressao,
    this.versao = '',
    this.protocolo = 1,
  });

  final String nome;

  /// Porta HTTPS do canal do celular.
  final int porta;

  /// SHA-256 do certificado do celular, hexadecimal minúsculo.
  final String impressao;

  final String versao;
  final int protocolo;

  /// Código curto para conferir na tela: `A1B2-C3`.
  String get codigoCurto {
    if (impressao.length < 6) return '';
    return '${impressao.substring(0, 3)}-${impressao.substring(3, 6)}'
        .toUpperCase();
  }

  Map<String, Object?> paraMapa() => {
        'servico': 'jarvis',
        'tipo': tipoAnuncioPareamento,
        'protocolo': protocolo,
        'nome': nome,
        'porta': porta,
        'versao': versao,
        'impressao': impressao,
        'tls': true,
      };

  String paraTexto() => jsonEncode(paraMapa());

  /// Leitura tolerante: qualquer campo torto devolve `null`, e quem chamou
  /// simplesmente ignora o datagrama.
  static AnuncioDePareamento? deTexto(String texto) {
    if (texto.isEmpty || texto.length > tamanhoMaximoAnuncio) return null;
    Object? bruto;
    try {
      bruto = jsonDecode(texto);
    } on FormatException {
      return null;
    }
    if (bruto is! Map) return null;
    if ((bruto['servico'] ?? '') != 'jarvis') return null;
    if ((bruto['tipo'] ?? '') != tipoAnuncioPareamento) return null;
    final nome = (bruto['nome'] ?? '').toString().trim();
    final porta = bruto['porta'];
    final impressao =
        (bruto['impressao'] ?? '').toString().trim().toLowerCase();
    if (nome.isEmpty || nome.length > 80) return null;
    if (porta is! num || porta.toInt() < 1024 || porta.toInt() > 65535) {
      return null;
    }
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(impressao)) return null;
    final protocolo = bruto['protocolo'];
    return AnuncioDePareamento(
      nome: nome,
      porta: porta.toInt(),
      impressao: impressao,
      versao: (bruto['versao'] ?? '').toString(),
      protocolo: protocolo is num ? protocolo.toInt() : 1,
    );
  }
}

/// Um anúncio recebido, com a hora em que chegou (relógio injetado).
class AnuncioRecebido {
  const AnuncioRecebido({
    required this.anuncio,
    required this.endereco,
    required this.recebidoEm,
  });

  final AnuncioDePareamento anuncio;

  /// IP de origem do datagrama — é ele que o PC usa para conectar.
  final String endereco;
  final DateTime recebidoEm;

  bool venceu(DateTime agora) =>
      agora.difference(recebidoEm) >
      const Duration(seconds: validadeAnuncioSegundos);

  Map<String, Object?> paraMapa() => {
        'nome': anuncio.nome,
        'endereco': endereco,
        'porta': anuncio.porta,
        'versao': anuncio.versao,
        'impressao': anuncio.impressao,
        'codigoCurto': anuncio.codigoCurto,
      };
}
