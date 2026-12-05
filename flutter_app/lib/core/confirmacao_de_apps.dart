/// O que o app de música e o de mapa mostraram depois do pedido.
///
/// Dart puro, como o resto do núcleo. Tocar uma faixa e abrir uma rota são
/// ações que acontecem **dentro** de outro app: o Android só diz que o link
/// foi entregue. A prova é outra — a sessão de mídia dizendo o que toca, ou a
/// tela do mapa mostrando o destino. Este arquivo transforma essa prova em
/// "confirmado" ou em uma frase honesta de "mandei, confira".
///
/// A comparação de faixa é a mesma de `confereFaixa` em
/// `android/JarvisAparelho.kt`, que é quem ouve a sessão de mídia.
library;

import 'acessibilidade.dart';
import 'rota_voz.dart';
import 'tela_assistida.dart';

/// Pacotes dos apps de mapa.
const pacotesDeMapa = <String>[
  'com.waze',
  'com.google.android.apps.maps',
];

/// Textos que só aparecem com uma rota em andamento.
const sinaisDeNavegacao = <String>[
  'rota',
  'navegando',
  'km',
  'min',
  'chegada',
  'destino',
  'partida',
  'iniciar',
  'comecar',
];

const _semAcentoDe = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _semAcentoPara = 'aaaaaeeeeiiiiooooouuuuc';

String _semAcento(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _semAcentoDe.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _semAcentoPara[indice]);
  }
  return saida.toString();
}

String _limpar(String texto) =>
    _semAcento(texto).replaceAll(RegExp(r'\s+'), ' ').trim();

/// Título normalizado para comparar: sem acento, sem pontuação, minúsculo.
String normalizarFaixa(String texto) => _limpar(
      _semAcento(texto).replaceAll(RegExp(r'[^a-z0-9]+'), ' '),
    );

/// O título (ou o artista) corresponde ao que foi pedido?
///
/// Três degraus, do mais forte ao mais frouxo: igual, um contido no outro, ou
/// todas as palavras do pedido aparecendo em título + artista.
bool faixasConferem({
  required String pedido,
  required String titulo,
  String artista = '',
}) {
  final alvo = normalizarFaixa(pedido);
  final achado = normalizarFaixa(titulo);
  if (alvo.isEmpty || achado.isEmpty) return false;
  if (achado == alvo || achado.contains(alvo) || alvo.contains(achado)) {
    return true;
  }
  final conjunto = '$achado ${normalizarFaixa(artista)}'.trim();
  return alvo.split(' ')
      .where((palavra) => palavra.isNotEmpty)
      .every(conjunto.contains);
}

/// O que a sessão de mídia disse sobre a faixa pedida.
class ConfirmacaoDeFaixa {
  const ConfirmacaoDeFaixa({
    required this.confirmada,
    this.motivo = '',
    this.titulo = '',
    this.artista = '',
  });

  final bool confirmada;

  /// `tocando`, `outra_faixa`, `em_pausa` ou `sem_sessao`.
  final String motivo;
  final String titulo;
  final String artista;
}

/// A faixa pedida está tocando?
ConfirmacaoDeFaixa confirmarFaixa({
  required String pedido,
  required String titulo,
  required String artista,
  required bool tocando,
}) {
  final nome = titulo.trim();
  if (nome.isEmpty) {
    return const ConfirmacaoDeFaixa(confirmada: false, motivo: 'sem_sessao');
  }
  if (!tocando) {
    return ConfirmacaoDeFaixa(
        confirmada: false, motivo: 'em_pausa', titulo: nome, artista: artista);
  }
  if (pedido.trim().isEmpty ||
      faixasConferem(pedido: pedido, titulo: nome, artista: artista)) {
    return ConfirmacaoDeFaixa(
        confirmada: true, motivo: 'tocando', titulo: nome, artista: artista);
  }
  return ConfirmacaoDeFaixa(
      confirmada: false, motivo: 'outra_faixa', titulo: nome, artista: artista);
}

/// A frase falada da música: sem confirmação, ela não diz "tocando".
String fraseDaFaixa({
  required String pedido,
  required ConfirmacaoDeFaixa confirmacao,
  required String base,
}) {
  final toca = confirmacao.titulo.isEmpty
      ? ''
      : '"${confirmacao.titulo}"'
          '${confirmacao.artista.trim().isEmpty ? '' : ', ${confirmacao.artista}'}';
  return switch (confirmacao.motivo) {
    'tocando' => 'Tocando $toca no Spotify.',
    'outra_faixa' => 'Mandei tocar "$pedido", mas o Spotify está em $toca.',
    'em_pausa' => 'O Spotify está com pausa em $toca, não tocando.',
    _ => '$base, mas nenhuma sessão do Spotify apareceu para eu conferir.',
  };
}

/// O que a tela do mapa mostrou sobre a rota.
class ConfirmacaoDeRota {
  const ConfirmacaoDeRota({required this.confirmada, this.motivo = ''});

  final bool confirmada;

  /// `destino_na_tela`, `rota_na_tela`, `sem_leitura`, `sem_sinal` ou
  /// `fora_do_mapa`.
  final String motivo;
}

bool _ehAppDeMapa(String pacote) {
  final limpo = _limpar(pacote);
  return pacotesDeMapa.any((p) => limpo == p || limpo.startsWith('$p.'));
}

/// A rota abriu? Destino na tela vence; sinal de navegação (km, min, rota)
/// confirma o app certo; outro app aberto não confirma nada.
ConfirmacaoDeRota confirmarRota({required String destino, required TelaVista? tela}) {
  if (tela == null) {
    return const ConfirmacaoDeRota(confirmada: false, motivo: 'sem_leitura');
  }
  if (!_ehAppDeMapa(tela.pacote)) {
    return const ConfirmacaoDeRota(confirmada: false, motivo: 'fora_do_mapa');
  }
  final textos = tela.textos.map(_limpar).toList(growable: false);
  final palavras = normalizarFaixa(destino)
      .split(' ')
      .where((palavra) => palavra.length >= 4)
      .toList(growable: false);
  if (palavras.isNotEmpty &&
      palavras.any((palavra) => textos.any((texto) => texto.contains(palavra)))) {
    return const ConfirmacaoDeRota(confirmada: true, motivo: 'destino_na_tela');
  }
  if (textos.any(
      (texto) => sinaisDeNavegacao.any((sinal) => texto.contains(sinal)))) {
    return const ConfirmacaoDeRota(confirmada: true, motivo: 'rota_na_tela');
  }
  return const ConfirmacaoDeRota(confirmada: false, motivo: 'sem_sinal');
}

/// A frase falada da rota.
String fraseDaRota({
  required RotaPedida rota,
  required ConfirmacaoDeRota confirmacao,
}) {
  final onde = 'no ${rota.app.rotulo}';
  return switch (confirmacao.motivo) {
    'destino_na_tela' =>
      'Rota para ${rota.destino} aberta $onde — vi o destino na tela.',
    'rota_na_tela' => 'Rota para ${rota.destino} aberta $onde.',
    'sem_leitura' => 'Mandei a rota para ${rota.destino} $onde, mas não '
        'consegui conferir a tela: o serviço de acessibilidade não deu leitura.',
    'fora_do_mapa' => 'Mandei a rota para ${rota.destino}, mas a tela que li '
        'não é a do ${rota.app.rotulo}. Confira no aparelho.',
    _ => 'Mandei a rota para ${rota.destino} $onde, mas a tela não mostrou a '
        'rota. Confira no app.',
  };
}

/// Confere o contrato sozinho: lista vazia significa que está tudo no lugar.
List<String> problemasDaConfirmacaoDeApps() {
  final problemas = <String>[];
  if (pacotesDeMapa.isEmpty || sinaisDeNavegacao.isEmpty) {
    problemas.add('as listas de mapa e de navegação não podem ficar vazias');
  }
  if (pacotesDeMapa.any((p) => p != p.toLowerCase().trim() || p.isEmpty)) {
    problemas.add('há pacote de mapa fora do padrão (minúsculo, sem espaço)');
  }
  if (!faixasConferem(pedido: 'Legião Urbana', titulo: 'Tempo Perdido',
      artista: 'Legião Urbana')) {
    problemas.add('o artista não pode ser ignorado na conferência da faixa');
  }
  if (faixasConferem(pedido: 'Legião Urbana', titulo: 'Outra Coisa',
      artista: 'Outro Artista')) {
    problemas.add('faixa diferente não pode ser confirmada');
  }
  if (confirmarFaixa(
          pedido: 'Tempo Perdido', titulo: 'Tempo Perdido', artista: '', tocando: false)
      .confirmada) {
    problemas.add('música em pausa não pode contar como tocando');
  }
  final telaDoMapa = TelaVista.deElementos(
    pacote: 'com.google.android.apps.maps',
    elementos: const [
      ElementoDeTela(texto: 'Rua das Flores, 100'),
      ElementoDeTela(texto: '12 min · 4,2 km'),
    ],
  );
  if (!confirmarRota(destino: 'Rua das Flores', tela: telaDoMapa).confirmada) {
    problemas.add('a tela do mapa com o destino não confirmou a rota');
  }
  final outraTela = TelaVista.deElementos(
    pacote: 'com.whatsapp',
    elementos: const [ElementoDeTela(texto: 'Conversas')],
  );
  if (confirmarRota(destino: 'Rua das Flores', tela: outraTela).confirmada) {
    problemas.add('uma tela que não é de mapa confirmou rota');
  }
  return problemas;
}
