/// Modo confiante do toque na tela (roteiro, Fase 1, item 4.7).
///
/// Até o bloco 174 todo toque pedia o "sim" antes de sair — inclusive os que só
/// navegam, como "toque em Abrir" ou "toque em Próxima". O roteiro pede o
/// contrário para o risco baixo: dentro de apps conhecidos, executar e relatar,
/// com uma única confirmação no fim.
///
/// A regra é estreita de propósito. O modo confiante só executa quando **todas**
/// as condições valem:
///
/// 1. o interruptor está ligado e a automação de tela foi consentida;
/// 2. a tela foi lida e não está protegida;
/// 3. o app está na lista de apps conhecidos;
/// 4. o alvo está na tela agora;
/// 5. o alvo não tem aviso de risco (enviar, apagar, pagar…).
///
/// Qualquer condição que falhe volta a perguntar. E o relato só diz que deu
/// certo se a tela mudou depois do toque: o modo confiante encurta a pergunta,
/// não a honestidade.
///
/// Dart puro: sem Flutter, sem Android e sem relógio. Quem lê e toca é o
/// serviço; aqui só se decide.
library;

import 'tela_assistida.dart' show TelaVista, riscoDaAcao;

/// Apps em que um toque de navegação é previsível.
///
/// A lista é curta de propósito: é o que já foi visto em uso, não o catálogo da
/// Play Store. App fora dela continua perguntando, mesmo com o modo ligado.
const _nomesDosApps = <String, String>{
  'com.whatsapp': 'WhatsApp',
  'org.telegram.messenger': 'Telegram',
  'com.google.android.apps.messaging': 'Mensagens',
  'com.android.mms': 'Mensagens',
  'com.google.android.gm': 'Gmail',
  'com.google.android.apps.maps': 'Maps',
  'com.waze': 'Waze',
  'com.spotify.music': 'Spotify',
  'com.google.android.youtube': 'YouTube',
  'com.android.chrome': 'Chrome',
  'com.google.android.apps.photos': 'Fotos',
  'com.android.settings': 'Ajustes',
  'com.google.android.deskclock': 'Relógio',
  'com.android.calendar': 'Calendário',
  'com.google.android.calendar': 'Calendário',
};

/// Pacotes que o modo confiante reconhece.
const appsConhecidos = <String>{
  'com.whatsapp',
  'org.telegram.messenger',
  'com.google.android.apps.messaging',
  'com.android.mms',
  'com.google.android.gm',
  'com.google.android.apps.maps',
  'com.waze',
  'com.spotify.music',
  'com.google.android.youtube',
  'com.android.chrome',
  'com.google.android.apps.photos',
  'com.android.settings',
  'com.google.android.deskclock',
  'com.android.calendar',
  'com.google.android.calendar',
};

/// Nome falado do app; vazio quando o pacote é desconhecido.
String nomeDoApp(String pacote) =>
    _nomesDosApps[pacote.trim().toLowerCase()] ?? '';

/// O que fazer com um pedido de toque.
enum DecisaoDoToque {
  /// Tocar agora, conferir a tela e relatar — sem a pergunta do "sim".
  executar,

  /// Perguntar como sempre; o "sim" continua valendo por 90 segundos.
  perguntar,
}

/// A decisão do modo confiante, com o motivo quando ela é perguntar.
class ModoConfiante {
  const ModoConfiante({required this.ligado});

  final bool ligado;

  /// Decide um toque. Nada aqui executa nem lê a tela.
  DecisaoDoToque decidir({
    required TelaVista? tela,
    required String alvo,
    bool consentido = true,
  }) {
    if (!ligado) return DecisaoDoToque.perguntar;
    if (!consentido) return DecisaoDoToque.perguntar;
    final vista = tela;
    if (vista == null) return DecisaoDoToque.perguntar;
    if (vista.protegida) return DecisaoDoToque.perguntar;
    if (nomeDoApp(vista.pacote).isEmpty) return DecisaoDoToque.perguntar;
    final pedido = alvo.trim().toLowerCase();
    if (pedido.isEmpty) return DecisaoDoToque.perguntar;
    if (riscoDaAcao(alvo).isNotEmpty) return DecisaoDoToque.perguntar;
    final naTela =
        vista.acoes.any((acao) => acao.alvo.trim().toLowerCase() == pedido);
    if (!naTela) return DecisaoDoToque.perguntar;
    return DecisaoDoToque.executar;
  }

  /// O que dizer depois do toque. Só afirma sucesso quando a tela mudou.
  ///
  /// [mudou] é a comparação da impressão da tela antes e depois; leitura
  /// impossível conta como "não mudou", porque nesse caso não se viu nada.
  String relato({
    required String alvo,
    required String pacote,
    required bool mudou,
  }) {
    final onde = nomeDoApp(pacote);
    final lugar = onde.isEmpty ? 'na tela' : 'no $onde';
    if (mudou) {
      return 'Toquei em "$alvo" $lugar e a tela mudou, então o toque valeu. '
          'Não perguntei antes porque o modo confiante só dispensa a pergunta '
          'em toques de navegação.';
    }
    return 'Toquei em "$alvo" $lugar, mas a tela não mudou depois do toque, '
        'então não posso dizer que deu certo. O modo confiante dispensa a '
        'pergunta, não a conferência.';
  }

  /// Por que a pergunta continua, em uma frase; vazio quando vai executar.
  String motivoDaPergunta({
    required TelaVista? tela,
    required String alvo,
    bool consentido = true,
  }) {
    if (decidir(tela: tela, alvo: alvo, consentido: consentido) ==
        DecisaoDoToque.executar) {
      return '';
    }
    if (!ligado) return 'O modo confiante está desligado.';
    if (!consentido) return 'A automação de tela não está autorizada neste app.';
    final vista = tela;
    if (vista == null) return 'Não consegui ler a tela.';
    if (vista.protegida) return 'Esta tela não entrega texto legível.';
    if (nomeDoApp(vista.pacote).isEmpty) {
      return 'Este app não está na lista dos apps conhecidos.';
    }
    if (riscoDaAcao(alvo).isNotEmpty) {
      return 'Esse toque tem risco: ${riscoDaAcao(alvo)}';
    }
    if (alvo.trim().isEmpty) return 'O alvo do toque está vazio.';
    return 'Esse texto não está entre os botões desta tela.';
  }
}
