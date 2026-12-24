/// Sandbox de código — modo restrito no celular e delegação ao PC pareado
/// (bloco 7E da Fase 7).
///
/// O roteiro pede “contêiner/processo isolado no PC; no celular, modo restrito
/// ou delegação ao PC pareado”. Este arquivo é Dart puro: decide o modo,
/// valida o pedido, reconhece o comando e lê a resposta do PC.
///
/// Regras que não se afrouxam:
///
/// - **o celular não roda código**: neste aparelho o único modo é
///   [ModoSandbox.restrito]. Nada é executado, compilado ou testado; a resposta
///   diz isso com todas as letras e só então explica como delegar;
/// - **lista fechada de linguagens**: só [linguagensSandbox]; outra linguagem é
///   recusada antes de qualquer rede;
/// - **limites**: [tamanhoMaximoCodigo] caracteres, prazo máximo de
///   [prazoMaximoSandboxSegundos] segundos e saída até [tamanhoMaximoSaida] —
///   o PC aplica os mesmos limites do lado dele
///   (`platforms/desktop/sandbox_codigo.js`);
/// - **sucesso só com prova**: `ok: true` do PC só vale com saída ou com o
///   registro de término do processo ([ResultadoSandbox.evidencia]).
library;

import 'dart:math';

/// Protocolo falado entre o celular e o PC no `POST /jarvis/sandbox`.
const protocoloSandbox = 'jarvis/sandbox/1';

/// Teto de código aceito, em caracteres (igual nos dois lados).
const tamanhoMaximoCodigo = 8000;

/// Teto de saída devolvida pelo PC, em caracteres (igual nos dois lados).
const tamanhoMaximoSaida = 4000;

/// Prazo padrão de execução no PC, em segundos.
const prazoSandboxSegundos = 10;

/// Prazo máximo aceito, em segundos.
const prazoMaximoSandboxSegundos = 30;

/// Por quanto tempo o PC lembra um `id` para não rodar o mesmo pedido duas vezes.
const validadeNonceSandboxSegundos = 300;

/// Onde o código roda — nunca no aparelho.
enum ModoSandbox {
  /// Celular: nada roda; a resposta declara a ausência e ensina a delegar.
  restrito('Restrito (celular, sem execução)', 'O celular não roda código'),

  /// PC pareado: processo separado, em pasta temporária, com prazo e teto.
  pc('PC pareado', 'O PC roda em processo separado com prazo e limites');

  const ModoSandbox(this.rotulo, this.detalhe);

  final String rotulo;
  final String detalhe;
}

/// Linguagem aceita no sandbox. Lista fechada: sem shell e sem texto livre.
class LinguagemSandbox {
  const LinguagemSandbox(this.id, this.nome, this.extensao);

  final String id;
  final String nome;
  final String extensao;
}

const linguagemSandboxPython =
    LinguagemSandbox('python', 'Python', 'py');
const linguagemSandboxJavascript =
    LinguagemSandbox('javascript', 'JavaScript', 'js');

const linguagensSandbox = <LinguagemSandbox>[
  linguagemSandboxPython,
  linguagemSandboxJavascript,
];

/// Linguagem pelo id, nome ou extensão; desconhecida devolve `null`.
LinguagemSandbox? linguagemSandboxDe(String bruto) {
  final chave = bruto.trim().toLowerCase();
  if (chave.isEmpty) return null;
  for (final linguagem in linguagensSandbox) {
    if (linguagem.id == chave ||
        linguagem.nome.toLowerCase() == chave ||
        linguagem.extensao == chave) {
      return linguagem;
    }
  }
  if (chave == 'node' || chave == 'nodejs') return linguagemSandboxJavascript;
  if (chave == 'python3') return linguagemSandboxPython;
  return null;
}

/// Pedido de sandbox: linguagem, código e prazo.
class PedidoSandbox {
  const PedidoSandbox({
    required this.linguagem,
    required this.codigo,
    this.prazoSegundos = prazoSandboxSegundos,
  });

  final LinguagemSandbox linguagem;
  final String codigo;
  final int prazoSegundos;
}

/// Recusa com o motivo, ou `null` quando o pedido pode seguir.
String? validarPedidoSandbox(PedidoSandbox pedido) {
  if (pedido.codigo.trim().isEmpty) {
    return 'Não há código para rodar. Escreva o código depois de “:”.';
  }
  if (pedido.codigo.length > tamanhoMaximoCodigo) {
    return 'O código tem ${pedido.codigo.length} caracteres; o limite é '
        '$tamanhoMaximoCodigo. Envie um trecho menor.';
  }
  if (pedido.codigo.contains('\u0000')) {
    return 'O código tem caractere nulo e foi recusado.';
  }
  if (linguagemSandboxDe(pedido.linguagem.id) == null) {
    return 'Linguagem não aceita: ${pedido.linguagem.id}. O sandbox aceita só '
        '${linguagensSandbox.map((l) => l.nome).join(' e ')}.';
  }
  if (pedido.prazoSegundos <= 0 ||
      pedido.prazoSegundos > prazoMaximoSandboxSegundos) {
    return 'O prazo precisa ficar entre 1 e $prazoMaximoSandboxSegundos '
        'segundos.';
  }
  return null;
}

/// Sinais de risco achados no código por leitura estática — só informam.
///
/// Não bloqueiam: quem decide é quem confirma o pedido. Servem para a resposta
/// do modo restrito e para a tela dizer o que o código parece fazer antes de
/// alguém mandar rodar no PC.
List<String> sinaisDeRiscoDoCodigo(String codigo) {
  final achados = <String>[];
  void marcar(RegExp padrao, String sinal) {
    if (padrao.hasMatch(codigo) && !achados.contains(sinal)) achados.add(sinal);
  }

  marcar(
    RegExp(r'(import\s+os|import\s+subprocess|subprocess\.|os\.system|'
        r'child_process|spawnSync|execSync)'),
    'mexe em processos do computador',
  );
  marcar(
    RegExp(r'(open\s*\(|fs\.(readFile|writeFile|unlink|rm)|shutil\.|'
        r'os\.remove|os\.unlink)'),
    'mexe em arquivos do computador',
  );
  marcar(
    RegExp(r'(socket|requests\.|import\s+requests|urllib|http\.client|'
        r'fetch\s*\(|XMLHttpRequest|net\.connect)'),
    'acessa a rede',
  );
  marcar(
    RegExp(r'(eval\s*\(|exec\s*\(|new\s+Function|vm\.runIn)'),
    'monta código na hora',
  );
  marcar(
    RegExp(r'(while\s*\(\s*true\s*\)|while\s+True\s*:|for\s*\(\s*;\s*;\s*\))'),
    'pode rodar sem parar',
  );
  return achados;
}

/// Resposta honesta do modo restrito do celular: nada rodou aqui.
String respostaDoModoRestrito(PedidoSandbox pedido,
    {List<String> sinais = const []}) {
  final partes = <String>[
    'O celular não roda ${pedido.linguagem.nome} nem outra linguagem: não há '
        'sandbox nem terminal neste aparelho. Nada rodou aqui.',
    if (sinais.isNotEmpty)
      'O código parece ${sinais.join('; ')}. No PC ele roda em processo '
          'separado, com prazo e limite de saída.',
    'Para delegar ao PC pareado, use “executa no sandbox: <código>” com o '
        'computador pareado e aceite a confirmação.',
  ];
  return partes.join(' ');
}

/// Resposta do PC já lida — sem `Map` solto pela tela.
class ResultadoSandbox {
  const ResultadoSandbox({
    required this.ok,
    this.linguagem = '',
    this.saida = '',
    this.erro = '',
    this.ms = 0,
    this.codigoSaida = 0,
  });

  factory ResultadoSandbox.falhou(String motivo, {String linguagem = ''}) =>
      ResultadoSandbox(ok: false, linguagem: linguagem, erro: motivo);

  final bool ok;
  final String linguagem;

  /// O que o processo mostrou na saída padrão.
  final String saida;

  /// Motivo da recusa ou o texto de erro do processo.
  final String erro;

  /// Duração da execução no PC, em milissegundos.
  final int ms;

  /// Código de término do processo.
  final int codigoSaida;

  /// Prova do que aconteceu: a saída ou o registro do término. Vazio quando o
  /// pedido falhou — aí não há sucesso para anunciar.
  String get evidencia {
    if (saida.trim().isNotEmpty) return saida.trim();
    if (!ok) return '';
    return 'o processo terminou com código $codigoSaida em $ms ms, sem saída';
  }

  Map<String, Object?> paraMapa() => {
        'ok': ok,
        'linguagem': linguagem,
        'saida': saida,
        'erro': erro,
        'ms': ms,
        'codigoSaida': codigoSaida,
      };
}

/// `id` do pedido: 16 bytes em hexadecimal, como o PC espera.
String idDeSandbox(Random aleatorio) {
  final bytes = List<int>.generate(16, (_) => aleatorio.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// Envelope pronto para enviar ao PC.
///
/// Recusa aqui — antes da rede — código vazio ou grande demais, linguagem fora
/// da lista fechada e `id` malformado. Pedido torto vira [ArgumentError].
Map<String, Object?> pedidoDeSandbox({
  required PedidoSandbox pedido,
  required DateTime agora,
  required String id,
}) {
  final erro = validarPedidoSandbox(pedido);
  if (erro != null) throw ArgumentError(erro);
  if (!RegExp(r'^[0-9a-f]{32,64}$').hasMatch(id)) {
    throw ArgumentError('Identificador de pedido de sandbox inválido.');
  }
  return {
    'protocolo': protocoloSandbox,
    'id': id,
    'emitidoEm': agora.toUtc().toIso8601String(),
    'linguagem': pedido.linguagem.id,
    'codigo': pedido.codigo,
    'prazoSegundos': pedido.prazoSegundos,
  };
}

final _pedidoNoSandbox = RegExp(
  r'^\s*(?:jarvis[,\s]+)?(?:executa|execute|executar|roda|rode|rodar|testa|'
  r'teste|testar)\s+'
  r'(?:(?:esse|este|o|um)\s+)?'
  r'(?:(?:c[oó]digo|script|programa)\s+)?'
  r'(?:(python3?|javascript|js|node)\s+)?'
  r'(?:no\s+|em\s+)?(?:sandbox|pc)\b'
  r'(?:\s+em\s+\d{1,2}\s*s(?:egundos?)?)?'
  r'\s*[:\-—]\s*([\s\S]+)$',
  caseSensitive: false,
);

/// Reconhece o pedido que traz código depois de “sandbox:” ou “pc:”.
///
/// Conversa sobre sandbox (“o que é sandbox?”) e pedido sem código devolvem
/// `null` — não viram rota nem executam nada.
PedidoSandbox? pedidoDeSandboxNoTexto(String texto) {
  final limpo = texto.trim();
  if (limpo.isEmpty) return null;
  final achado = _pedidoNoSandbox.firstMatch(limpo);
  if (achado == null) return null;
  final codigo = (achado.group(2) ?? '').trim();
  if (codigo.isEmpty) return null;
  final dica = (achado.group(1) ?? '').toLowerCase();
  final linguagem = linguagemSandboxDe(dica) ?? _linguagemPeloCodigo(codigo);
  final antes = limpo.substring(0, limpo.length - codigo.length);
  final prazo = RegExp(r'\bem\s+(\d{1,2})\s*s(?:egundos?)?\b',
          caseSensitive: false)
      .firstMatch(antes);
  final segundos = prazo == null
      ? prazoSandboxSegundos
      : (int.tryParse(prazo.group(1)!) ?? prazoSandboxSegundos)
          .clamp(1, prazoMaximoSandboxSegundos);
  return PedidoSandbox(
    linguagem: linguagem,
    codigo: codigo,
    prazoSegundos: segundos,
  );
}

LinguagemSandbox _linguagemPeloCodigo(String codigo) {
  final javascript = RegExp(
      r'(console\.log|=>|\bconst\s|\blet\s|\bvar\s|\bfunction\s|'
      r'require\s*\(|module\.exports)');
  if (javascript.hasMatch(codigo)) return linguagemSandboxJavascript;
  return linguagemSandboxPython;
}

/// Lê a resposta de `POST /jarvis/sandbox`.
///
/// `200` com `ok: true` só vale como sucesso quando há saída ou registro de
/// término (`codigoSaida`); corpo estranho vira falha explicada, nunca
/// sucesso inventado.
ResultadoSandbox lerRespostaDeSandbox(int status, Object? corpo) {
  final mapa = corpo is Map
      ? Map<String, Object?>.from(corpo)
      : const <String, Object?>{};
  final linguagem = (mapa['linguagem'] ?? '').toString();
  final saida = (mapa['saida'] ?? mapa['resultado'] ?? '').toString();
  final erro = (mapa['erro'] ?? mapa['motivo'] ?? '').toString();
  final ms = mapa['ms'] is num
      ? (mapa['ms'] as num).toInt()
      : int.tryParse('${mapa['ms'] ?? ''}') ?? 0;
  final temCodigoSaida = mapa['codigoSaida'] != null;
  final codigoSaida = mapa['codigoSaida'] is num
      ? (mapa['codigoSaida'] as num).toInt()
      : int.tryParse('${mapa['codigoSaida'] ?? ''}') ?? -1;

  if (status == 200 && mapa['ok'] == true) {
    if (saida.trim().isEmpty && !temCodigoSaida) {
      return ResultadoSandbox.falhou(
        'O PC respondeu sem saída nem registro de término.',
        linguagem: linguagem,
      );
    }
    return ResultadoSandbox(
      ok: true,
      linguagem: linguagem,
      saida: saida,
      erro: erro,
      ms: ms,
      codigoSaida: codigoSaida,
    );
  }
  if (status == 401) {
    return ResultadoSandbox.falhou(
      'O PC não reconhece mais este celular. Esqueça o pareamento nos dois '
      'lados e pareie de novo.',
      linguagem: linguagem,
    );
  }
  if (status == 403) {
    return ResultadoSandbox.falhou(
      'O PC recusou a conexão: só a rede local é aceita.',
      linguagem: linguagem,
    );
  }
  if (status == 429) {
    return ResultadoSandbox.falhou(
      erro.isEmpty
          ? 'Ações demais em pouco tempo. Espere alguns segundos.'
          : erro,
      linguagem: linguagem,
    );
  }
  if (status == 503) {
    return ResultadoSandbox.falhou(
      erro.isEmpty
          ? 'O PC não tem o sandbox de código configurado.'
          : erro,
      linguagem: linguagem,
    );
  }
  return ResultadoSandbox.falhou(
    erro.isEmpty
        ? 'O PC respondeu HTTP $status sem explicar o motivo.'
        : erro,
    linguagem: linguagem,
  );
}
