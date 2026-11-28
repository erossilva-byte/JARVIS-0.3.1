import 'plano_fala.dart';

/// Estado do aparelho que a fala consulta a cada resposta.
///
/// Sem isso, “economia” só existiria no papel: [FalaJarvis] precisa saber se a
/// rede é móvel e como está a bateria no momento de falar. A tela atualiza este
/// retrato de vez em quando (é leitura barata) e o plano usa o último valor.
class EstadoVoz {
  const EstadoVoz._();

  /// Último retrato conhecido. O padrão não muda o comportamento antigo.
  static EstadoDaVoz atual = const EstadoDaVoz();

  /// O microfone está captando agora: a fala espera, para não se auto-ativar.
  static bool microfoneAberto = false;

  /// Última leitura, para não consultar o Android a cada frase.
  static DateTime? _lido;

  static void reiniciarParaTeste() {
    atual = const EstadoDaVoz();
    microfoneAberto = false;
    _lido = null;
  }

  /// Liga/desliga “falar só o essencial”.
  static void definirEssencial(bool ligado) {
    atual = atual.copiarCom(modoEssencial: ligado);
  }

  /// Registra o que já se sabe, sem consultar nada.
  static void aplicar(EstadoDaVoz estado) => atual = estado;

  /// Atualiza bateria, carga e tipo de rede.
  ///
  /// [ler] devolve `(bateria, carregando, rede)`; fora do Android ela falha com
  /// [Object] e o estado anterior continua valendo — sem economia inventada.
  static Future<void> atualizar({
    required Future<(int?, bool, String)> Function() ler,
    Duration validade = const Duration(minutes: 2),
  }) async {
    final agora = DateTime.now();
    final ultima = _lido;
    if (ultima != null && agora.difference(ultima) < validade) return;
    _lido = agora;
    try {
      final (bateria, carregando, rede) = await ler();
      atual = atual.copiarCom(
        bateria: bateria ?? atual.bateria,
        carregando: carregando,
        redeMovel: ehRedeMovel(rede),
      );
    } catch (_) {
      // Desktop, teste ou canal ausente: segue com o último retrato.
    }
  }

  /// Reconhece rede móvel pelos nomes que o Android devolve.
  ///
  /// “Wi-Fi” nunca conta; “4G”, “5G”, “LTE”, “móvel” e os nomes de operadora
  /// (`MOBILE`, `CELLULAR`) contam.
  static bool ehRedeMovel(String rede) {
    final texto = rede.toLowerCase();
    if (texto.isEmpty) return false;
    if (texto.contains('wifi') || texto.contains('wi-fi')) return false;
    for (final marca in const [
      'móvel',
      'movel',
      'mobile',
      'celular',
      'cellular',
      '4g',
      '5g',
      'lte',
      'hspa',
      'edge',
      'umts',
    ]) {
      if (texto.contains(marca)) return true;
    }
    return false;
  }
}
