/// Reconhecimento de voz no chat principal e idiomas suportados.
///
/// Dart puro: sem Flutter, sem rede e sem armazenamento. A escolha do idioma
/// fica em `reconhecimento_voz_service.dart` e a captura de áudio no aparelho.
library;

/// Um idioma disponível para o reconhecimento de voz.
class IdiomaReconhecimento {
  const IdiomaReconhecimento({
    required this.id,
    required this.nome,
    required this.locale,
    this.padrao = false,
  });

  /// Identificador curto (ex.: "pt-BR").
  final String id;

  /// Nome legível para a pessoa.
  final String nome;

  /// Locale usado pelo reconhecedor do aparelho.
  final String locale;

  /// `true` quando é o idioma padrão sugerido.
  final bool padrao;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'locale': locale,
        'padrao': padrao,
      };

  static IdiomaReconhecimento? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = (bruto['id'] ?? '').toString().trim();
    if (id.isEmpty) return null;
    final nome = (bruto['nome'] ?? id).toString().trim();
    final locale = (bruto['locale'] ?? id).toString().trim();
    final padrao = bruto['padrao'] == true;
    return IdiomaReconhecimento(
      id: id,
      nome: nome.isEmpty ? id : nome,
      locale: locale.isEmpty ? id : locale,
      padrao: padrao,
    );
  }
}

/// Idiomas oferecidos para o reconhecimento de voz (voz, fala, STT, speech).
const idiomasDeReconhecimento = <IdiomaReconhecimento>[
  IdiomaReconhecimento(
    id: 'pt-BR',
    nome: 'Português (Brasil)',
    locale: 'pt-BR',
    padrao: true,
  ),
  IdiomaReconhecimento(
    id: 'pt-PT',
    nome: 'Português (Portugal)',
    locale: 'pt-PT',
  ),
  IdiomaReconhecimento(
    id: 'en-US',
    nome: 'Inglês (Estados Unidos)',
    locale: 'en-US',
  ),
  IdiomaReconhecimento(
    id: 'en-GB',
    nome: 'Inglês (Reino Unido)',
    locale: 'en-GB',
  ),
  IdiomaReconhecimento(
    id: 'es-ES',
    nome: 'Espanhol (Espanha)',
    locale: 'es-ES',
  ),
  IdiomaReconhecimento(
    id: 'es-MX',
    nome: 'Espanhol (México)',
    locale: 'es-MX',
  ),
  IdiomaReconhecimento(
    id: 'fr-FR',
    nome: 'Francês (França)',
    locale: 'fr-FR',
  ),
  IdiomaReconhecimento(
    id: 'de-DE',
    nome: 'Alemão (Alemanha)',
    locale: 'de-DE',
  ),
  IdiomaReconhecimento(
    id: 'it-IT',
    nome: 'Italiano (Itália)',
    locale: 'it-IT',
  ),
];

/// Idioma padrão usado quando nada foi escolhido.
const idiomaPadraoReconhecimento = 'pt-BR';

/// Idiomas oferecidos (alias).
const idiomasDeVoz = idiomasDeReconhecimento;
const linguagensDeReconhecimento = idiomasDeReconhecimento;
const idiomasSuportados = idiomasDeReconhecimento;
const idiomasDeFala = idiomasDeReconhecimento;

/// Devolve o idioma pedido; id desconhecido ou vazio cai no padrão.
IdiomaReconhecimento idiomaDeReconhecimento(String? id) {
  final procurado = (id ?? '').trim();
  for (final idioma in idiomasDeReconhecimento) {
    if (idioma.id == procurado) return idioma;
  }
  for (final idioma in idiomasDeReconhecimento) {
    if (idioma.padrao) return idioma;
  }
  return idiomasDeReconhecimento.first;
}

/// Alias: idioma de voz/fala/STT/speech.
IdiomaReconhecimento idiomaDeVoz(String? id) => idiomaDeReconhecimento(id);
IdiomaReconhecimento linguagemDeReconhecimento(String? id) =>
    idiomaDeReconhecimento(id);
IdiomaReconhecimento idiomaDeFala(String? id) => idiomaDeReconhecimento(id);
IdiomaReconhecimento idiomaDeStt(String? id) => idiomaDeReconhecimento(id);
IdiomaReconhecimento idiomaDeSpeech(String? id) => idiomaDeReconhecimento(id);

/// `true` quando a transcrição tem texto útil (não vazia).
bool transcricaoValida(String texto) => texto.trim().isNotEmpty;

/// Alias: transcrição válida no chat/voz.
bool transcricaoValidaNoChat(String texto) => transcricaoValida(texto);
bool vozTranscritaValida(String texto) => transcricaoValida(texto);
bool falaTranscritaValida(String texto) => transcricaoValida(texto);

/// Normaliza a transcrição: remove espaços nas pontas e junta espaços
/// repetidos em um só.
String normalizarTranscricao(String texto) {
  final partes = texto.trim().split(RegExp(r'\s+'));
  return partes.where((p) => p.isNotEmpty).join(' ');
}

/// Alias: normalizar voz/fala/transcrição.
String normalizarVoz(String texto) => normalizarTranscricao(texto);
String normalizarFala(String texto) => normalizarTranscricao(texto);
String limparTranscricao(String texto) => normalizarTranscricao(texto);

/// Detecta pedido de voz/reconhecimento no chat principal.
///
/// A pessoa pode pedir para falar, ouvir, usar o microfone ou reconhecer a
/// voz. A comparação é feita em minúsculas e sem acentos aproximados.
bool pedidoDeVozNoChat(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  const gatilhos = <String>[
    'falar',
    'voz',
    'microfone',
    'ouvir',
    'reconhecer',
    'ditado',
    'transcrever',
    'stt',
    'speech',
  ];
  for (final g in gatilhos) {
    if (limpo.contains(g)) return true;
  }
  return false;
}

/// Alias: pedido de reconhecimento/fala/voz/microfone.
bool pedidoDeReconhecimentoNoChat(String texto) => pedidoDeVozNoChat(texto);
bool pedidoDeFalaNoChat(String texto) => pedidoDeVozNoChat(texto);
bool pedidoDeMicrofoneNoChat(String texto) => pedidoDeVozNoChat(texto);

/// Texto do botão/tooltip do microfone no chat.
const rotuloBotaoReconhecimentoVoz = 'Falar';

/// Chave do botão do microfone no chat (voz, reconhecimento, falar, stt).
const chaveBotaoReconhecimentoVoz =
    'microfone-no-chat reconhecer-voz-no-chat falar-no-chat ouvir-no-chat '
    'voz-no-chat stt-no-chat speech-no-chat';

/// Mensagem honesta quando o reconhecimento não está disponível.
const mensagemReconhecimentoIndisponivel =
    'O reconhecimento de voz não está disponível neste aparelho. '
    'Digite a mensagem.';

/// Mensagem honesta quando a transcrição veio vazia.
const mensagemTranscricaoVazia =
    'Não ouvi nada. Tente de novo ou digite a mensagem.';
