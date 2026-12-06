/// O que a tela mostrou depois de uma ação que já saiu.
///
/// Dart puro, como o resto do núcleo. Abrir a ligação e tocar em Enviar são
/// ações que o Android confirma **fazendo**: a única prova de que a chamada
/// começou é a tela do telefone mudar. Este arquivo lê essa tela já entendida
/// (`TelaVista`) e decide se dá para dizer "chamando" ou se o certo é dizer
/// "disquei, mas não confirmei".
///
/// A mesma lista de pacotes e de sinais vive em `android/JarvisConfirmacao.kt`,
/// porque o segundo plano precisa conferir sem Flutter; o teste
/// `confirmacao_paridade_test.dart` falha se as duas divergirem.
library;

import 'acessibilidade.dart';
import 'tela_assistida.dart';

/// Pacotes que, na tela, são o telefone: discador, chamada em curso e a tela
/// de chamada do próprio sistema.
const pacotesDeChamada = <String>[
  'com.android.dialer',
  'com.google.android.dialer',
  'com.android.incallui',
  'com.android.server.telecom',
  'com.android.phone',
  'com.samsung.android.dialer',
  'com.samsung.android.incallui',
  'com.miui.phone',
  'com.oneplus.dialer',
  'com.oplus.dialer',
  'com.huawei.contacts',
];

/// Textos que só aparecem quando a chamada está de fato acontecendo.
const sinaisDeChamada = <String>[
  'chamando',
  'discando',
  'a chamar',
  'calling',
  'dialing',
  'ligando',
  'encerrar chamada',
  'end call',
  'desligar chamada',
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

/// O pacote é o do telefone?
bool ehDiscador(String pacote) {
  final limpo = _limpar(pacote);
  if (limpo.isEmpty) return false;
  return pacotesDeChamada.any((p) => limpo == p || limpo.startsWith('$p.'));
}

/// O que a leitura disse sobre a chamada.
class ConfirmacaoDeChamada {
  const ConfirmacaoDeChamada({required this.confirmado, this.motivo = ''});

  final bool confirmado;

  /// `confirmado`, `sem_leitura`, `sem_sinal` ou `fora_do_discador`.
  final String motivo;
}

/// A chamada começou, segundo a tela?
///
/// Sinal sozinho já vale (algumas ROMs mostram "Chamando" numa janela que não
/// é a do discador); sem sinal, não vale torcer: o motivo diz o que faltou.
ConfirmacaoDeChamada confirmarChamada(TelaVista? tela) {
  if (tela == null) {
    return const ConfirmacaoDeChamada(confirmado: false, motivo: 'sem_leitura');
  }
  final textos = tela.textos.map(_limpar).toList(growable: false);
  final temSinal = textos.any(
    (texto) => sinaisDeChamada.any((sinal) => texto.contains(sinal)),
  );
  if (temSinal) {
    return const ConfirmacaoDeChamada(confirmado: true, motivo: 'confirmado');
  }
  return ConfirmacaoDeChamada(
    confirmado: false,
    motivo: ehDiscador(tela.pacote) ? 'sem_sinal' : 'fora_do_discador',
  );
}

/// A frase falada depois de mandar a ligação.
///
/// Nunca diz "chamando" sem confirmação: quando a leitura não veio, a frase
/// diz que discou e manda conferir no telefone.
String fraseDaChamada({
  required String destino,
  required String numero,
  required ConfirmacaoDeChamada confirmacao,
}) {
  final quem = numero.trim().isEmpty ? destino : '$destino ($numero)';
  if (confirmacao.confirmado) {
    return 'Chamando $quem — confirmei no app de telefone.';
  }
  return switch (confirmacao.motivo) {
    'sem_leitura' => 'Disquei para $quem, mas não consegui conferir a tela: '
        'o serviço de acessibilidade não deu leitura. Confira no telefone.',
    'fora_do_discador' => 'Disquei para $quem, mas a tela que li não é a do '
        'telefone. Confira no aparelho.',
    _ => 'Disquei para $quem, mas a tela não mostrou a chamada. Confira no '
        'telefone.',
  };
}

/// Confere o contrato sozinho: lista vazia significa que está tudo no lugar.
List<String> problemasDaConfirmacao() {
  final problemas = <String>[];
  if (pacotesDeChamada.isEmpty) {
    problemas.add('a lista de pacotes de telefone está vazia');
  }
  if (pacotesDeChamada.toSet().length != pacotesDeChamada.length) {
    problemas.add(' há pacote de telefone repetido');
  }
  if (pacotesDeChamada.any((p) => p != p.toLowerCase().trim() || p.isEmpty)) {
    problemas.add('há pacote de telefone fora do padrão (minúsculo, sem espaço)');
  }
  if (sinaisDeChamada.isEmpty) {
    problemas.add('a lista de sinais de chamada está vazia');
  }
  if (sinaisDeChamada.any((s) => s != _limpar(s) || s.isEmpty)) {
    problemas.add('há sinal de chamada sem normalizar');
  }
  if (ehDiscador('')) {
    problemas.add('pacote vazio não pode ser o telefone');
  }
  if (!ehDiscador(pacotesDeChamada.first)) {
    problemas.add('o primeiro pacote de telefone não é reconhecido');
  }
  if (confirmarChamada(null).confirmado) {
    problemas.add('sem leitura nenhuma não dá para confirmar chamada');
  }
  final discador = TelaVista.deElementos(
    pacote: pacotesDeChamada.first,
    elementos: const [
      ElementoDeTela(texto: 'Ana'),
      ElementoDeTela(texto: 'Encerrar chamada'),
    ],
  );
  if (!confirmarChamada(discador).confirmado) {
    problemas.add('a tela do telefone com "Encerrar chamada" não confirmou');
  }
  final outra = TelaVista.deElementos(
    pacote: 'com.whatsapp',
    elementos: const [ElementoDeTela(texto: 'Conversas')],
  );
  if (confirmarChamada(outra).confirmado) {
    problemas.add('uma tela que não é de chamada confirmou sozinha');
  }
  final frase = fraseDaChamada(
    destino: 'Ana',
    numero: '11999998888',
    confirmacao: confirmarChamada(discador),
  );
  if (!frase.contains('Chamando') || !frase.contains('11999998888')) {
    problemas.add('a frase da chamada confirmada não diz para quem ligou');
  }
  return problemas;
}
