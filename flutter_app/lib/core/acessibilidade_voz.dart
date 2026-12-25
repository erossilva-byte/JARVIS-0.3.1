/// Comandos de acessibilidade por voz, em Dart puro.
///
/// Sem Flutter, sem rede e sem tocar no aparelho: este arquivo reconhece
/// pedidos de leitura de tela, clique por texto, digitação, rolagem, espera,
/// voltar e ir para o início, e monta um comando estruturado. A execução real
/// fica no serviço de acessibilidade.
library;

/// Ação de acessibilidade reconhecida.
enum AcaoAcessibilidade {
  ler,
  clicar,
  digitar,
  rolar,
  esperar,
  voltar,
  inicio,
}

/// Direção da rolagem.
enum DirecaoRolagem { cima, baixo, esquerda, direita }

/// Comando de acessibilidade estruturado.
class ComandoAcessibilidade {
  const ComandoAcessibilidade({
    required this.acao,
    this.alvo = '',
    this.direcao = DirecaoRolagem.baixo,
    this.tempoMs = 0,
    this.texto = '',
  });

  final AcaoAcessibilidade acao;
  final String alvo;
  final DirecaoRolagem direcao;
  final int tempoMs;
  final String texto;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'acao': acao.name,
        'alvo': alvo,
        'direcao': direcao.name,
        'tempoMs': tempoMs,
        'texto': texto,
      };

  static ComandoAcessibilidade? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final acaoTexto = bruto['acao']?.toString().trim().toLowerCase() ?? '';
    final acao = switch (acaoTexto) {
      'ler' => AcaoAcessibilidade.ler,
      'clicar' => AcaoAcessibilidade.clicar,
      'digitar' => AcaoAcessibilidade.digitar,
      'rolar' => AcaoAcessibilidade.rolar,
      'esperar' => AcaoAcessibilidade.esperar,
      'voltar' => AcaoAcessibilidade.voltar,
      'inicio' => AcaoAcessibilidade.inicio,
      _ => null,
    };
    if (acao == null) return null;
    final dirTexto = bruto['direcao']?.toString().trim().toLowerCase() ?? '';
    final direcao = switch (dirTexto) {
      'cima' => DirecaoRolagem.cima,
      'esquerda' => DirecaoRolagem.esquerda,
      'direita' => DirecaoRolagem.direita,
      _ => DirecaoRolagem.baixo,
    };
    return ComandoAcessibilidade(
      acao: acao,
      alvo: bruto['alvo']?.toString() ?? '',
      direcao: direcao,
      tempoMs: bruto['tempoMs'] is num ? (bruto['tempoMs'] as num).toInt() : 0,
      texto: bruto['texto']?.toString() ?? '',
    );
  }
}

String _norm(String t) => t.trim().toLowerCase();

/// Detecta se o texto é um comando de acessibilidade.
bool ehComandoAcessibilidade(String texto) =>
    interpretarComandoAcessibilidade(texto) != null;

/// Interpreta o texto como comando de acessibilidade.
ComandoAcessibilidade? interpretarComandoAcessibilidade(String texto) {
  final limpo = _norm(texto);
  if (limpo.isEmpty) return null;

  // Ler a tela.
  if (RegExp(r'\b(leia|ler|le a tela|o que tem na tela|descreva a tela)\b')
      .hasMatch(limpo)) {
    return const ComandoAcessibilidade(acao: AcaoAcessibilidade.ler);
  }

  // Voltar.
  if (RegExp(r'\b(volta|voltar|voltar atras|anterior)\b').hasMatch(limpo)) {
    return const ComandoAcessibilidade(acao: AcaoAcessibilidade.voltar);
  }

  // Início / home.
  if (RegExp(r'\b(inicio|início|home|tela inicial|ir para o inicio)\b')
      .hasMatch(limpo)) {
    return const ComandoAcessibilidade(acao: AcaoAcessibilidade.inicio);
  }

  // Esperar.
  final espera = RegExp(r'\bespera(?:r)?\s*(\d+)?\b').firstMatch(limpo);
  if (espera != null && RegExp(r'\bespera').hasMatch(limpo)) {
    final ms = espera.group(1) != null
        ? int.tryParse(espera.group(1)!) ?? 0
        : 1000;
    return ComandoAcessibilidade(
        acao: AcaoAcessibilidade.esperar, tempoMs: ms > 0 ? ms : 1000);
  }

  // Rolar.
  final rolar = RegExp(r'\b(rola|rolar|scroll|desce|sobe)\b').firstMatch(limpo);
  if (rolar != null) {
    DirecaoRolagem dir = DirecaoRolagem.baixo;
    if (limpo.contains('cima') || limpo.contains('sobe')) {
      dir = DirecaoRolagem.cima;
    } else if (limpo.contains('esquerda')) {
      dir = DirecaoRolagem.esquerda;
    } else if (limpo.contains('direita')) {
      dir = DirecaoRolagem.direita;
    }
    return ComandoAcessibilidade(acao: AcaoAcessibilidade.rolar, direcao: dir);
  }

  // Clicar em texto.
  final clicar = RegExp(r'\b(clica|clicar|toque|tocar)\b\s*(?:em|no|na)?\s*(.*)')
      .firstMatch(limpo);
  if (clicar != null) {
    final alvo = (clicar.group(2) ?? '').trim();
    if (alvo.isNotEmpty) {
      return ComandoAcessibilidade(
          acao: AcaoAcessibilidade.clicar, alvo: alvo);
    }
  }

  // Digitar texto.
  final digitar = RegExp(r'\b(digita|digitar|escreve|escrever)\b\s*(.*)')
      .firstMatch(limpo);
  if (digitar != null) {
    final texto = (digitar.group(2) ?? '').trim();
    if (texto.isNotEmpty) {
      return ComandoAcessibilidade(
          acao: AcaoAcessibilidade.digitar, texto: texto);
    }
  }

  return null;
}

/// Rótulo legível da ação.
String rotuloAcaoAcessibilidade(AcaoAcessibilidade a) => switch (a) {
      AcaoAcessibilidade.ler => 'Ler a tela',
      AcaoAcessibilidade.clicar => 'Clicar',
      AcaoAcessibilidade.digitar => 'Digitar',
      AcaoAcessibilidade.rolar => 'Rolar',
      AcaoAcessibilidade.esperar => 'Esperar',
      AcaoAcessibilidade.voltar => 'Voltar',
      AcaoAcessibilidade.inicio => 'Ir para o início',
    };

/// Mensagem honesta quando a acessibilidade não está autorizada.
const mensagemAcessibilidadeNaoAutorizada =
    'A acessibilidade não está autorizada. Abra as configurações do Android e autorize o JARVIS.';

/// Mensagem honesta quando o comando não foi reconhecido.
const mensagemComandoAcessibilidadeInvalido =
    'Não entendi o comando de acessibilidade. Tente: ler a tela, clicar em OK, rolar para baixo, voltar.';

/// Resumo em texto do comando.
String resumoComandoAcessibilidade(ComandoAcessibilidade c) {
  return switch (c.acao) {
    AcaoAcessibilidade.ler => 'Ler a tela.',
    AcaoAcessibilidade.clicar => 'Clicar em “${c.alvo}”.',
    AcaoAcessibilidade.digitar => 'Digitar “${c.texto}”.',
    AcaoAcessibilidade.rolar =>
      'Rolar para ${c.direcao == DirecaoRolagem.cima ? 'cima' : c.direcao == DirecaoRolagem.baixo ? 'baixo' : c.direcao == DirecaoRolagem.esquerda ? 'esquerda' : 'direita'}.',
    AcaoAcessibilidade.esperar => 'Esperar ${c.tempoMs} ms.',
    AcaoAcessibilidade.voltar => 'Voltar.',
    AcaoAcessibilidade.inicio => 'Ir para o início.',
  };
}

// Aliases.
bool ehComandoAcess(String texto) => ehComandoAcessibilidade(texto);
ComandoAcessibilidade? interpretar(String t) => interpretarComandoAcessibilidade(t);
String rotulo(AcaoAcessibilidade a) => rotuloAcaoAcessibilidade(a);
String resumo(ComandoAcessibilidade c) => resumoComandoAcessibilidade(c);