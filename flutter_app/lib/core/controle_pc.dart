/// Controle do computador pelo celular — regras puras, sem Flutter.
///
/// O pareamento (bloco 127) deu ao PC um token para **ler** o status do
/// celular. Este bloco entrega a direção contrária: o celular recebe, na hora
/// do pareamento, uma credencial do PC e passa a pedir **ações da lista
/// fechada** em `POST /jarvis/controle`.
///
/// Três regras que não se afrouxam:
///
/// - **lista fechada**: ação ou argumento fora de [acoesDoPc] é recusado antes
///   de qualquer rede, e o PC recusa de novo do lado dele;
/// - **ação perigosa pede confirmação no PC**: [AcaoDoPc.perigosa] não executa
///   direto — o PC devolve `pendente` e só faz depois que alguém aceita na
///   janela;
/// - **um pedido, uma execução**: envelope com `id` de uso único e prazo de
///   [janelaDoControleSegundos].
///
/// O canal é **HTTPS com impressão presa** (bloco 145): a credencial traz o
/// certificado do PC, e o celular recusa qualquer certificado diferente. O que
/// continua fora: ação que não esteja na lista. A lista cresce por bloco, com
/// teste para cada ação nova.
library;

import 'dart:math';

/// Porta do servidor de controle que o PC abre na rede local.
const portaControlePc = 47601;

/// Protocolo falado nas duas direções do canal.
const protocoloDoControle = 'jarvis/2';

/// Folga entre o relógio do celular e o do PC, em segundos.
const janelaDoControleSegundos = 60;

/// Por quanto tempo o PC lembra um `id` para não repetir a ação.
const validadeDoNonceControleSegundos = 300;

/// Teto de comandos aceitos por minuto no PC.
const comandosDeControlePorMinuto = 20;

/// Quanto tempo o PC espera alguém aceitar uma ação perigosa.
const segundosDeConfirmacao = 30;

/// Tamanho máximo do corpo aceito pelo PC na rota de controle.
const tamanhoMaximoDoControle = 4096;

/// Uma ação que o celular pode pedir ao computador.
class AcaoDoPc {
  const AcaoDoPc({
    required this.chave,
    required this.rotulo,
    required this.detalhe,
    this.argumentos = const <String, String>{},
    this.perigosa = false,
  });

  /// Nome que viaja no envelope (`acao`).
  final String chave;

  /// Nome para a tela.
  final String rotulo;

  /// O que a ação faz, em uma frase — inclusive o que ela não faz.
  final String detalhe;

  /// Valores aceitos em `argumentos.argumento`; vazio quer dizer “sem
  /// argumento”.
  final Map<String, String> argumentos;

  /// Ação que só executa depois de alguém aceitar no PC.
  final bool perigosa;

  bool get levaArgumento => argumentos.isNotEmpty;

  /// Lista dos valores aceitos, na ordem em que aparecem.
  List<String> get valores => argumentos.keys.toList(growable: false);
}

/// A lista fechada, na ordem em que a tela mostra.
///
/// Ação nova entra aqui **e** no espelho do PC
/// (`platforms/desktop/controle.js`); o contrato do bloco 144 compara as duas
/// listas para os dois lados não divergirem.
const acoesDoPc = <AcaoDoPc>[
  AcaoDoPc(
    chave: 'midia',
    rotulo: 'Mídia',
    detalhe: 'Tocar, pausar, passar ou voltar a faixa no programa que estiver '
        'tocando no PC.',
    argumentos: {
      'tocar': 'Tocar',
      'pausar': 'Pausar',
      'proxima': 'Próxima',
      'anterior': 'Anterior',
    },
  ),
  AcaoDoPc(
    chave: 'volume',
    rotulo: 'Volume',
    detalhe: 'Sobe, desce ou silencia o som do computador.',
    argumentos: {
      'aumentar': 'Aumentar',
      'diminuir': 'Diminuir',
      'mudo': 'Silenciar',
    },
  ),
  AcaoDoPc(
    chave: 'abrir_programa',
    rotulo: 'Abrir programa',
    detalhe: 'Abre um dos programas que o PC já conhece. Não aceita caminho '
        'nem nome livre.',
    argumentos: {
      'navegador': 'Navegador',
      'explorador': 'Explorador de arquivos',
      'calculadora': 'Calculadora',
    },
  ),
  AcaoDoPc(
    chave: 'bloquear_tela',
    rotulo: 'Bloquear a tela',
    detalhe: 'Bloqueia a sessão do computador. Para voltar, é preciso a senha '
        'do PC.',
  ),
  AcaoDoPc(
    chave: 'dormir',
    rotulo: 'Dormir',
    detalhe: 'Suspende o computador. O PC pede confirmação na tela antes.',
    perigosa: true,
  ),
  AcaoDoPc(
    chave: 'desligar',
    rotulo: 'Desligar',
    detalhe: 'Desliga o computador; programas abertos serão encerrados. O PC '
        'pede confirmação na tela antes.',
    perigosa: true,
  ),
];

/// Ação pelo nome; desconhecida devolve `null` (nunca um padrão).
AcaoDoPc? acaoDoPc(String chave) {
  for (final acao in acoesDoPc) {
    if (acao.chave == chave.trim()) return acao;
  }
  return null;
}

/// Credencial que o PC entrega no pareamento para receber comandos.
///
/// Inclui a impressão do certificado TLS do PC: sem ela o celular não sabe a
/// quem está falando, e o canal de controle não abre. Pareamento antigo (sem
/// este campo) continua só de leitura — é melhor pedir para parear de novo do
/// que mandar um comando de desligar sem saber quem recebe.
class CredencialDeControle {
  const CredencialDeControle({
    required this.porta,
    required this.token,
    required this.certificado,
  });

  final int porta;

  /// 32 bytes em hexadecimal.
  final String token;

  /// SHA-256 do certificado do PC, em hexadecimal minúsculo.
  final String certificado;

  String get cabecalho => 'Bearer $token';

  /// O canal de controle é seguro quando a impressão está presa.
  bool get canalSeguro => RegExp(r'^[0-9a-f]{64}$').hasMatch(certificado);

  /// Código curto para conferir com a tela do PC: `A1B2-C3`.
  String get codigoCurto {
    if (!canalSeguro) return '';
    return '${certificado.substring(0, 3)}-${certificado.substring(3, 6)}'
        .toUpperCase();
  }

  Map<String, Object?> paraMapa() => {
        'porta': porta,
        'token': token,
        'certificado': certificado,
      };
}

/// Lê o bloco `controle` do corpo do pareamento.
///
/// Campo torto devolve `null` e o celular segue sem controle — pareamento de
/// leitura continua funcionando, o que não pode é aceitar porta ou token
/// estranhos e depois não saber por que falhou.
CredencialDeControle? credencialDeControleDe(Object? bloco) {
  if (bloco is! Map) return null;
  final porta = bloco['porta'];
  final token = (bloco['token'] ?? '').toString().trim().toLowerCase();
  if (porta is! num) return null;
  final numero = porta.toInt();
  if (numero < 1024 || numero > 65535) return null;
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(token)) return null;
  final certificado =
      (bloco['certificado'] ?? '').toString().trim().toLowerCase();
  // Sem impressão do certificado não há como saber com quem se fala: o bloco
  // inteiro é recusado, e a tela pede pareamento novo.
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(certificado)) return null;
  return CredencialDeControle(
    porta: numero,
    token: token,
    certificado: certificado,
  );
}

/// `id` do pedido: 16 bytes em hexadecimal, como o PC espera.
String idDeControle(Random aleatorio) {
  final bytes = List<int>.generate(16, (_) => aleatorio.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// Envelope pronto para enviar ao PC.
///
/// Recusa aqui — antes da rede — ação desconhecida, argumento fora da lista,
/// ação sem argumento com argumento, e `id` malformado. Quem chamar com pedido
/// torto recebe [ArgumentError] com o motivo em português.
Map<String, Object?> pedidoDeControle({
  required String acao,
  String argumento = '',
  required DateTime agora,
  required String id,
}) {
  final escolhida = acaoDoPc(acao);
  if (escolhida == null) {
    throw ArgumentError('Ação desconhecida: “$acao”.');
  }
  if (!RegExp(r'^[0-9a-f]{32,64}$').hasMatch(id)) {
    throw ArgumentError('Identificador de comando inválido.');
  }
  final limpo = argumento.trim();
  if (escolhida.levaArgumento) {
    if (!escolhida.argumentos.containsKey(limpo)) {
      throw ArgumentError(
          'Para “${escolhida.chave}” o PC aceita: ${escolhida.valores.join(', ')}.');
    }
  } else if (limpo.isNotEmpty) {
    throw ArgumentError('A ação “${escolhida.chave}” não leva argumento.');
  }
  return {
    'protocolo': protocoloDoControle,
    'id': id,
    'emitidoEm': agora.toUtc().toIso8601String(),
    'acao': escolhida.chave,
    'argumentos': escolhida.levaArgumento ? {'argumento': limpo} : const <String, Object?>{},
  };
}

/// Estado de um pedido: aguardando confirmação no PC ou já resolvido.
enum EstadoDoControle { executado, aguardando, recusado, expirado, falhou }

/// Resposta do PC, já lida — sem `Map` solto pela tela.
class RespostaDeControle {
  const RespostaDeControle({
    required this.estado,
    this.id = '',
    this.resultado = '',
    this.erro = '',
  });

  final EstadoDoControle estado;
  final String id;

  /// O que o PC diz que fez, quando fez.
  final String resultado;

  /// Motivo da recusa, em português, quando não fez.
  final String erro;

  bool get ok => estado == EstadoDoControle.executado;
  bool get pendente => estado == EstadoDoControle.aguardando;
  bool get resolvida =>
      estado != EstadoDoControle.aguardando;

  /// Mensagem única para a tela — nunca “ok” sem resultado.
  String get mensagem {
    switch (estado) {
      case EstadoDoControle.executado:
        return resultado.isEmpty ? 'O PC executou a ação.' : resultado;
      case EstadoDoControle.aguardando:
        return 'O PC pediu confirmação na tela. Aceite lá para a ação acontecer.';
      case EstadoDoControle.recusado:
        return erro.isEmpty ? 'O PC recusou a ação.' : erro;
      case EstadoDoControle.expirado:
        return erro.isEmpty
            ? 'Ninguém confirmou no PC em $segundosDeConfirmacao s. A ação não foi feita.'
            : erro;
      case EstadoDoControle.falhou:
        return erro.isEmpty ? 'Não consegui falar com o PC.' : erro;
    }
  }
}

/// Lê a resposta de `POST /jarvis/controle` ou de `GET /jarvis/controle/<id>`.
///
/// Um `200` só vale como executado quando o corpo diz `ok: true`: corpo
/// estranho vira falha explicada, nunca sucesso inventado.
RespostaDeControle lerRespostaDeControle(int status, Object? corpo) {
  final mapa = corpo is Map ? Map<String, Object?>.from(corpo) : const <String, Object?>{};
  final id = (mapa['id'] ?? '').toString();
  final resultado = (mapa['resultado'] ?? '').toString();

  if (status == 202 || mapa['pendente'] == true) {
    return RespostaDeControle(
      estado: EstadoDoControle.aguardando,
      id: id,
      resultado: resultado,
    );
  }
  if (status == 200 && mapa['ok'] == true) {
    return RespostaDeControle(
      estado: EstadoDoControle.executado,
      id: id,
      resultado: resultado,
    );
  }
  final estado = (mapa['estado'] ?? '').toString();
  final erro = (mapa['erro'] ?? mapa['motivo'] ?? '').toString();
  if (status == 200 && estado == 'aceito') {
    return RespostaDeControle(
      estado: EstadoDoControle.executado,
      id: id,
      resultado: resultado,
    );
  }
  if (estado == 'recusado') {
    return RespostaDeControle(
      estado: EstadoDoControle.recusado,
      id: id,
      erro: erro.isEmpty ? 'A pessoa recusou no PC.' : erro,
    );
  }
  if (estado == 'expirado') {
    return RespostaDeControle(
      estado: EstadoDoControle.expirado,
      id: id,
      erro: erro,
    );
  }
  if (estado == 'aguardando') {
    return RespostaDeControle(estado: EstadoDoControle.aguardando, id: id);
  }
  if (status == 401) {
    return RespostaDeControle(
      estado: EstadoDoControle.recusado,
      id: id,
      erro: 'O PC não reconhece mais este celular. Esqueça o pareamento nos dois '
          'lados e pareie de novo.',
    );
  }
  if (status == 403) {
    return RespostaDeControle(
      estado: EstadoDoControle.recusado,
      id: id,
      erro: 'O PC recusou a conexão: só a rede local é aceita.',
    );
  }
  if (status == 429) {
    return RespostaDeControle(
      estado: EstadoDoControle.recusado,
      id: id,
      erro: erro.isEmpty
          ? 'Ações demais em pouco tempo. Espere alguns segundos.'
          : erro,
    );
  }
  return RespostaDeControle(
    estado: EstadoDoControle.falhou,
    id: id,
    erro: erro.isEmpty
        ? 'O PC respondeu HTTP $status sem explicar o motivo.'
        : erro,
  );
}
