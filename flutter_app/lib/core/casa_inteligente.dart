/// Casa inteligente (ESP32 e Home Assistant) — núcleo puro.
///
/// Sem Flutter, sem rede e sem armazenamento. Este arquivo reconhece pedidos
/// de ligar, desligar e consultar dispositivos da casa, e monta um comando
/// estruturado. A execução real (HTTP/MQTT) fica no serviço.
library;

/// Ação sobre a casa.
enum AcaoCasaInteligente { ligar, desligar, status, listar }

/// Comando estruturado de casa inteligente.
class ComandoCasaInteligente {
  const ComandoCasaInteligente({
    required this.acao,
    this.alvo = '',
  });

  final AcaoCasaInteligente acao;
  final String alvo;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'acao': acao.name,
        'alvo': alvo,
      };

  static ComandoCasaInteligente? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final acaoTexto = bruto['acao']?.toString().trim().toLowerCase() ?? '';
    final acao = switch (acaoTexto) {
      'ligar' => AcaoCasaInteligente.ligar,
      'desligar' => AcaoCasaInteligente.desligar,
      'status' => AcaoCasaInteligente.status,
      'listar' => AcaoCasaInteligente.listar,
      _ => null,
    };
    if (acao == null) return null;
    return ComandoCasaInteligente(
      acao: acao,
      alvo: bruto['alvo']?.toString().trim() ?? '',
    );
  }
}

String _norm(String t) => t.trim().toLowerCase();

/// Detecta se o texto é um comando de casa inteligente.
bool ehComandoCasaInteligente(String texto) =>
    interpretarComandoCasaInteligente(texto) != null;

/// Interpreta o texto como comando de casa inteligente.
ComandoCasaInteligente? interpretarComandoCasaInteligente(String texto) {
  final limpo = _norm(texto);
  if (limpo.isEmpty) return null;

  // Listar dispositivos.
  if (RegExp(r'\b(listar dispositivos|dispositivos da casa|aparelhos da casa|quais (dispositivos|aparelhos))\b')
      .hasMatch(limpo)) {
    return const ComandoCasaInteligente(acao: AcaoCasaInteligente.listar);
  }

  // Status.
  if (RegExp(r'\b(como está a casa|situação da casa|status da casa|status casa)\b')
      .hasMatch(limpo)) {
    return const ComandoCasaInteligente(acao: AcaoCasaInteligente.status);
  }

  // Desligar.
  final desligar = RegExp(
          r'\b(desliga|desligar|apaga|apagar|desativar|desative)\b\s*(?:a|o|as|os)?\s*(.*)')
      .firstMatch(limpo);
  if (desligar != null) {
    final alvo = (desligar.group(2) ?? '').trim();
    if (alvo.isNotEmpty) {
      return ComandoCasaInteligente(
          acao: AcaoCasaInteligente.desligar, alvo: alvo);
    }
  }

  // Ligar.
  final ligar = RegExp(
          r'\b(liga|ligar|acende|acender|ativar|ative)\b\s*(?:a|o|as|os)?\s*(.*)')
      .firstMatch(limpo);
  if (ligar != null) {
    final alvo = (ligar.group(2) ?? '').trim();
    if (alvo.isNotEmpty) {
      return ComandoCasaInteligente(
          acao: AcaoCasaInteligente.ligar, alvo: alvo);
    }
  }

  return null;
}

/// Resumo legível do comando.
String resumoComandoCasaInteligente(ComandoCasaInteligente c) {
  switch (c.acao) {
    case AcaoCasaInteligente.ligar:
      return 'Ligar “${c.alvo}”.';
    case AcaoCasaInteligente.desligar:
      return 'Desligar “${c.alvo}”.';
    case AcaoCasaInteligente.status:
      return 'Status da casa.';
    case AcaoCasaInteligente.listar:
      return 'Listar dispositivos.';
  }
}

// Aliases.
bool ehComandoCasa(String texto) => ehComandoCasaInteligente(texto);
ComandoCasaInteligente? interpretarCasa(String t) =>
    interpretarComandoCasaInteligente(t);
String resumoCasa(ComandoCasaInteligente c) =>
    resumoComandoCasaInteligente(c);