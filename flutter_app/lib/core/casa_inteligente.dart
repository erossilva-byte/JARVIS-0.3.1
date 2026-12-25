/// Casa inteligente (ESP32 e Home Assistant) — núcleo puro.
///
/// Sem Flutter, sem rede e sem armazenamento. Este arquivo reconhece pedidos
/// de ligar, desligar e consultar dispositivos da casa, e monta um comando
/// estruturado. A execução real (HTTP/MQTT) fica no serviço.
library;

/// Ação sobre a casa.
enum AcaoCasaInteligente { ligar, desligar, status, listar, descobrir }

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
      'descobrir' => AcaoCasaInteligente.descobrir,
      'discovery' => AcaoCasaInteligente.descobrir,
      'descoberta' => AcaoCasaInteligente.descobrir,
      _ => null,
    };
    if (acao == null) return null;
    return ComandoCasaInteligente(
      acao: acao,
      alvo: bruto['alvo']?.toString().trim() ?? '',
    );
  }
}

/// Dispositivo descoberto na casa.
class DispositivoCasa {
  const DispositivoCasa({
    required this.id,
    required this.nome,
    this.estado = '',
    this.protocolo = 'http',
    this.topicoMqtt = '',
  });

  final String id;
  final String nome;
  final String estado;
  final String protocolo;
  final String topicoMqtt;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'estado': estado,
        'protocolo': protocolo,
        'topicoMqtt': topicoMqtt,
      };

  static DispositivoCasa? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id']?.toString().trim() ?? '';
    if (id.isEmpty) return null;
    return DispositivoCasa(
      id: id,
      nome: bruto['nome']?.toString().trim() ?? id,
      estado: bruto['estado']?.toString().trim() ?? '',
      protocolo: bruto['protocolo']?.toString().trim() ?? 'http',
      topicoMqtt: bruto['topicoMqtt']?.toString().trim() ?? '',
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

  // Descoberta automática.
  if (RegExp(r'\b(descobrir|descoberta|discovery|auto.?discovery|encontrar dispositivos|procurar dispositivos)\b')
      .hasMatch(limpo)) {
    return const ComandoCasaInteligente(acao: AcaoCasaInteligente.descobrir);
  }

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

/// Converte a lista de estados do Home Assistant em dispositivos.
List<DispositivoCasa> descobrirDispositivosCasa(Object? bruto) {
  if (bruto is! List) return const [];
  final resultado = <DispositivoCasa>[];
  for (final item in bruto) {
    if (item is! Map) continue;
    final id = item['entity_id']?.toString().trim() ?? '';
    if (id.isEmpty) continue;
    final attrs = item['attributes'] is Map ? item['attributes'] as Map : const {};
    final nome = attrs['friendly_name']?.toString().trim();
    resultado.add(DispositivoCasa(
      id: id,
      nome: (nome != null && nome.isNotEmpty) ? nome : id,
      estado: item['state']?.toString().trim() ?? '',
      protocolo: 'homeassistant',
      topicoMqtt: 'homeassistant/${id.split('.').first}/$id/config',
    ));
  }
  return resultado;
}

/// Monta o tópico MQTT de descoberta para um dispositivo.
String topicoDescobertaMqtt(String componente, String id) =>
    'homeassistant/$componente/$id/config';

/// Monta o tópico MQTT de comando para um dispositivo.
String topicoComandoMqtt(String id) => 'cmnd/$id/POWER';

/// Monta o tópico MQTT de estado para um dispositivo.
String topicoEstadoMqtt(String id) => 'stat/$id/POWER';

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
    case AcaoCasaInteligente.descobrir:
      return 'Descobrir dispositivos automaticamente.';
  }
}

// Aliases.
bool ehComandoCasa(String texto) => ehComandoCasaInteligente(texto);
ComandoCasaInteligente? interpretarCasa(String t) =>
    interpretarComandoCasaInteligente(t);
String resumoCasa(ComandoCasaInteligente c) =>
    resumoComandoCasaInteligente(c);
List<DispositivoCasa> descobrirDispositivos(Object? bruto) =>
    descobrirDispositivosCasa(bruto);
List<DispositivoCasa> descobertaAutomatica(Object? bruto) =>
    descobrirDispositivosCasa(bruto);
List<DispositivoCasa> autoDiscovery(Object? bruto) =>
    descobrirDispositivosCasa(bruto);
String topicoMqtt(String componente, String id) =>
    topicoDescobertaMqtt(componente, id);
