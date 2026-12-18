/// Luz da casa — decidir antes de acender (bloco 174).
///
/// O roteiro (Fase 1, item 4.6) diz: “ligar a luz” nunca deve virar lanterna
/// silenciosamente; é preciso perguntar uma vez entre lanterna, lâmpada smart e
/// rotina, e memorizar. Até aqui “liga a luz” não era entendido por ninguém:
/// caía na conversa.
///
/// Este arquivo decide **o que** fazer; não fala com o Android nem com a rede.
/// - “liga a lanterna” e “luz do celular” são explícitos: vão para a lanterna.
/// - “liga a luz”, “acende a luz da sala” dependem da escolha gravada.
/// - Sem escolha, a resposta é a pergunta, com as duas opções e o que fica
///   memorizado.
///
/// A lâmpada da casa é **Shelly por HTTP local** (a API mais simples de provar
/// sem nuvem). Hue e Tuya não são suportados aqui, e a tela diz isso.
///
/// Dart puro: testável sem emulador e sem rede.
library;

/// O que a pessoa escolheu para “a luz”.
enum EscolhaDeLuz {
  /// Ninguém escolheu ainda: perguntar e memorizar.
  perguntar('perguntar', 'Perguntar na primeira vez'),

  /// Lanterna do celular.
  lanterna('lanterna', 'Lanterna do celular'),

  /// Lâmpada da casa, por HTTP local (Shelly).
  lampada('lampada', 'Lâmpada da casa (Shelly)');

  const EscolhaDeLuz(this.chave, this.rotulo);

  final String chave;
  final String rotulo;

  /// Nome gravado; desconhecido cai em [perguntar], nunca em lanterna.
  static EscolhaDeLuz porChave(String? valor) {
    final alvo = (valor ?? '').trim().toLowerCase();
    for (final escolha in values) {
      if (escolha.chave == alvo) return escolha;
    }
    return EscolhaDeLuz.perguntar;
  }

  /// Resposta curta da pessoa: “lanterna”, “lâmpada”, “celular”…
  static EscolhaDeLuz? daResposta(String texto) {
    final limpo = normalizarLuz(texto);
    if (limpo.isEmpty) return null;
    if (RegExp(r'\b(lanterna|celular|telefone)\b').hasMatch(limpo)) {
      return EscolhaDeLuz.lanterna;
    }
    if (RegExp(r'\b(lampada|lampadas|luz da casa|casa|shelly)\b')
        .hasMatch(limpo)) {
      return EscolhaDeLuz.lampada;
    }
    return null;
  }
}

/// Sem acento, minúsculas e espaço único.
String normalizarLuz(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// O que foi pedido sobre a luz.
class PedidoDeLuz {
  const PedidoDeLuz({
    required this.ligar,
    required this.explicitoDoCelular,
    this.ambiente = '',
  });

  final bool ligar;

  /// “lanterna”, “luz do celular”: não depende de escolha.
  final bool explicitoDoCelular;

  /// “sala”, “quarto”… vazio quando a pessoa não disse.
  final String ambiente;

  String get resumo =>
      '${ligar ? 'ligar' : 'desligar'} a luz'
      '${ambiente.isEmpty ? '' : ' da $ambiente'}';
}

const _ambientes = [
  'sala',
  'quarto',
  'cozinha',
  'banheiro',
  'escritorio',
  'varanda',
  'garagem',
];

/// Entende “liga/desliga a luz”; `null` quando a frase não é sobre luz.
///
/// Não aceita “acender a tela” nem “luz do painel”: o pedido precisa de um
/// verbo de luz e de uma palavra de luz. “Luz do celular” é lanterna explícita.
PedidoDeLuz? interpretarLuz(String texto) {
  final limpo = normalizarLuz(texto);
  if (limpo.isEmpty) return null;
  final pede = RegExp(
      r'\b(liga|ligar|ligue|acende|acender|acenda|desliga|desligar|desligue|apaga|apagar|apague)\b')
      .firstMatch(limpo);
  if (pede == null) return null;
  final falaDeLuz = RegExp(
      r'\b(luz|luzes|lampada|lampadas|luminaria|iluminacao|lanterna)\b')
      .hasMatch(limpo);
  if (!falaDeLuz) return null;
  // “luz da tela”, “luz do painel” e “luz de notificação” não são a casa.
  if (RegExp(r'\b(tela|painel|notificacao|teclado|flash)\b').hasMatch(limpo)) {
    return null;
  }
  final desligar = RegExp(
          r'\b(desliga|desligar|desligue|apaga|apagar|apague)\b')
      .hasMatch(limpo);
  final celular = RegExp(r'\b(lanterna|celular|telefone)\b').hasMatch(limpo);
  var ambiente = '';
  for (final nome in _ambientes) {
    if (RegExp('\\b$nome\\b').hasMatch(limpo)) {
      ambiente = nome;
      break;
    }
  }
  return PedidoDeLuz(
    ligar: !desligar,
    explicitoDoCelular: celular,
    ambiente: ambiente,
  );
}

/// Para onde o pedido vai.
enum DestinoDaLuz { lanterna, lampada, perguntar }

/// A decisão para um pedido, dada a escolha gravada.
class DecisaoDeLuz {
  const DecisaoDeLuz(this.destino, {this.ambiente = '', this.ligar = true});

  final DestinoDaLuz destino;
  final String ambiente;
  final bool ligar;
}

/// Decide sem tocar em nada. Pedido explícito do celular vence a escolha.
DecisaoDeLuz decidirLuz(PedidoDeLuz pedido, EscolhaDeLuz escolha) {
  if (pedido.explicitoDoCelular) {
    return DecisaoDeLuz(DestinoDaLuz.lanterna,
        ambiente: pedido.ambiente, ligar: pedido.ligar);
  }
  return switch (escolha) {
    EscolhaDeLuz.lanterna => DecisaoDeLuz(DestinoDaLuz.lanterna,
        ambiente: pedido.ambiente, ligar: pedido.ligar),
    EscolhaDeLuz.lampada => DecisaoDeLuz(DestinoDaLuz.lampada,
        ambiente: pedido.ambiente, ligar: pedido.ligar),
    EscolhaDeLuz.perguntar =>
      DecisaoDeLuz(DestinoDaLuz.perguntar, ligar: pedido.ligar),
  };
}

/// Pergunta da primeira vez, com o que fica memorizado.
const perguntaDeLuz = 'Você quer a lanterna do celular ou a lâmpada da casa? '
    'Diga “lanterna” ou “lâmpada”, e eu memorizo essa escolha.';

/// Endereço da Shelly: `http://<host>/relay/0?turn=on|off`.
///
/// Aceita IP local, `host:porta` e nome simples (`shelly-sala`). Recusa
/// endereço público, caminho e usuário: a lâmpada é da rede de casa.
Uri? enderecoDaShelly(String host, {required bool ligar, int indice = 0}) {
  final bruto = host.trim().toLowerCase();
  if (bruto.isEmpty) return null;
  if (bruto.contains('/') || bruto.contains('@') || bruto.contains(' ')) {
    return null;
  }
  if (indice < 0 || indice > 3) return null;
  final partes = bruto.split(':');
  if (partes.length > 2) return null;
  final nome = partes[0];
  final porta = partes.length == 2 ? int.tryParse(partes[1]) : 80;
  if (porta == null || porta < 1 || porta > 65535) return null;
  final ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$')
      .firstMatch(nome);
  if (ipv4 != null) {
    final numeros = [for (var i = 1; i <= 4; i++) int.parse(ipv4.group(i)!)];
    if (numeros.any((n) => n > 255)) return null;
    final local = numeros[0] == 10 ||
        numeros[0] == 127 ||
        (numeros[0] == 192 && numeros[1] == 168) ||
        (numeros[0] == 172 && numeros[1] >= 16 && numeros[1] <= 31) ||
        (numeros[0] == 169 && numeros[1] == 254) ||
        (numeros[0] == 100 && numeros[1] >= 64 && numeros[1] <= 127);
    if (!local) return null;
  } else if (!RegExp(r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?$').hasMatch(nome)) {
    return null;
  }
  return Uri.parse(
      'http://$nome:$porta/relay/$indice?turn=${ligar ? 'on' : 'off'}');
}

/// Lê a resposta da Shelly. `null` quando o corpo não diz nada útil.
///
/// A Shelly devolve `{"ison":true,...}`; qualquer corpo sem `ison` é aceito
/// quando o HTTP foi 2xx e devolve `null` (o serviço decide o que dizer).
bool? estadoDaShelly(int status, String corpo) {
  if (status < 200 || status >= 300) return null;
  final achado = RegExp(r'"ison"\s*:\s*(true|false)').firstMatch(corpo);
  if (achado == null) return null;
  return achado.group(1) == 'true';
}
