/// Proteção SSRF para busca web (bloco 7D da Fase 7).
///
/// Antes de qualquer `GET`, o endereço passa por [motivoUrlBloqueada]: só
/// http/https públicos passam. Localhost, redes privadas, link-local, faixas
/// reservadas, IPv6 local, domínios `.local`/`.internal`, credenciais na URL e
/// esquemas perigosos (`file:`, `javascript:`, `data:`) são recusados com
/// motivo. O mesmo vale para cada salto de redirecionamento.
///
/// Dart puro: sem Flutter, sem rede e sem disco.
library;

/// Tamanho máximo aceito de uma página baixada (2 MB).
const limiteBytesPagina = 2 * 1024 * 1024;

/// Quantas páginas/fontes a busca pode usar.
const limiteTextos = 5;

/// O endereço pode ser buscado? (true só para http/https públicos)
bool urlPermitidaParaBusca(String url) => motivoUrlBloqueada(url) == null;

/// Motivo pelo qual o endereço é recusado; `null` quando pode seguir.
String? motivoUrlBloqueada(String url) {
  final limpo = url.trim();
  if (limpo.isEmpty) return 'endereço vazio';
  if (limpo.contains(' ') || limpo.contains('\n')) return 'endereço inválido';
  final uri = Uri.tryParse(limpo);
  if (uri == null) return 'endereço inválido';
  final esquema = uri.scheme.toLowerCase();
  if (esquema != 'http' && esquema != 'https') {
    return 'só http ou https são aceitos';
  }
  if (uri.userInfo.isNotEmpty) {
    return 'endereço com credenciais na URL é bloqueado';
  }
  var host = uri.host.toLowerCase();
  while (host.endsWith('.')) {
    host = host.substring(0, host.length - 1);
  }
  if (host.isEmpty) return 'endereço sem host';
  if (host == 'localhost' ||
      host.endsWith('.localhost') ||
      host.endsWith('.local') ||
      host.endsWith('.internal') ||
      host == 'internal' ||
      host.endsWith('.home.arpa')) {
    return 'endereço local é bloqueado';
  }
  if (host.contains(':')) return _motivoIpv6(host);
  // IPv4 em formato decimal, octal ou hexadecimal também é numérico.
  if (RegExp(r'^[0-9]+$').hasMatch(host)) {
    return 'endereço numérico é bloqueado';
  }
  if (RegExp(r'^0x[0-9a-f]+$').hasMatch(host)) {
    return 'endereço numérico é bloqueado';
  }
  final partes = host.split('.');
  if (partes.length == 4 &&
      partes.every((p) {
        if (p.isEmpty || p.length > 3) return false;
        if (!RegExp(r'^\d+$').hasMatch(p)) return false;
        final n = int.parse(p);
        return n >= 0 && n <= 255;
      })) {
    return _motivoIpv4([for (final p in partes) int.parse(p)]);
  }
  if (RegExp(r'^(0x[0-9a-f]+|\d+)(\.|$)').hasMatch(host)) {
    return 'endereço numérico é bloqueado';
  }
  if (partes.length < 2) return 'host sem domínio público';
  if (partes.any((p) => p.isEmpty)) return 'host inválido';
  if (!RegExp(r'^[a-z0-9.-]+$').hasMatch(host)) return 'host inválido';
  return null;
}

String? _motivoIpv4(List<int> o) {
  final a = o[0], b = o[1], c = o[2];
  if (a == 0) return 'endereço reservado é bloqueado';
  if (a == 10) return 'endereço de rede interna é bloqueado';
  if (a == 127) return 'endereço de loopback é bloqueado';
  if (a == 100 && b >= 64 && b <= 127) {
    return 'endereço de rede interna é bloqueado';
  }
  if (a == 169 && b == 254) {
    return 'endereço de link-local é bloqueado';
  }
  if (a == 172 && b >= 16 && b <= 31) {
    return 'endereço de rede interna é bloqueado';
  }
  if (a == 192 && b == 168) return 'endereço de rede interna é bloqueado';
  if (a == 192 && b == 0 && (c == 0 || c == 2)) {
    return 'endereço reservado é bloqueado';
  }
  if (a == 198 && (b == 18 || b == 19)) {
    return 'endereço de rede interna é bloqueado';
  }
  if (a == 198 && b == 51 && c == 100) {
    return 'endereço reservado é bloqueado';
  }
  if (a == 203 && b == 0 && c == 113) {
    return 'endereço reservado é bloqueado';
  }
  if (a >= 224) return 'endereço reservado é bloqueado';
  if (o[3] == 0 || o[3] == 255) return 'endereço reservado é bloqueado';
  return null;
}

String? _motivoIpv6(String host) {
  if (!RegExp(r'^[0-9a-f:]+$').hasMatch(host)) return 'host inválido';
  if (host == '::1' || host == '::') return 'endereço de loopback é bloqueado';
  if (host.startsWith('fe8') ||
      host.startsWith('fe9') ||
      host.startsWith('fea') ||
      host.startsWith('feb')) {
    return 'endereço de link-local é bloqueado';
  }
  if (host.startsWith('fc') || host.startsWith('fd')) {
    return 'endereço de rede interna é bloqueado';
  }
  if (host.startsWith('ff')) return 'endereço reservado é bloqueado';
  if (host.startsWith('::ffff:')) {
    final v4 = host.substring('::ffff:'.length);
    final partes = v4.split('.');
    if (partes.length == 4) {
      final nums = <int>[];
      for (final p in partes) {
        final n = int.tryParse(p);
        if (n == null || n < 0 || n > 255) {
          return 'endereço reservado é bloqueado';
        }
        nums.add(n);
      }
      return _motivoIpv4(nums);
    }
    // ::ffff:7f00:1 (hex) cobre loopback e redes privadas.
    if (v4.isNotEmpty) {
      final partesHex = v4.split(':');
      if (partesHex.length >= 2) {
        final a = int.tryParse(partesHex[0], radix: 16) ?? 0;
        final b = int.tryParse(partesHex[1], radix: 16) ?? 0;
        if (a == 0x7f00 || a == 0x0a00 || a == 0xa9fe) {
          return 'endereço de rede interna é bloqueado';
        }
        if (a == 0xc0a8 || (a >= 0xac10 && a <= 0xac1f)) {
          return 'endereço de rede interna é bloqueado';
        }
        if (a == 0 && (b < 2)) return 'endereço reservado é bloqueado';
      }
    }
  }
  if (host.startsWith('::')) return 'endereço reservado é bloqueado';
  return null;
}

/// Motivo pelo qual o redirecionamento é recusado; `null` quando pode seguir.
///
/// O destino passa pela mesma checagem da URL inicial — redirecionar para
/// `http://192.168.0.1` ou `http://localhost` é bloqueado como qualquer outro
/// endereço interno.
String? motivoRedirecionamentoBloqueado(String de, String para) {
  final origem = motivoUrlBloqueada(de);
  if (origem != null) return origem;
  return motivoUrlBloqueada(para);
}

/// O redirecionamento de [de] para [para] é seguro?
bool redirecionamentoSeguro(String de, String para) =>
    motivoRedirecionamentoBloqueado(de, para) == null;
