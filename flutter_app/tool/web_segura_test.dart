// Teste puro do bloco 7D: proteção SSRF (URL inicial e redirecionamento).
// Rodar: dart --enable-asserts tool/web_segura_test.dart
import '../lib/core/web_segura.dart' as seg;

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Endereços públicos aceitos.
  for (final url in const [
    'https://pt.wikipedia.org/wiki/Energia_solar',
    'https://example.org/pagina?x=1#topo',
    'http://exemplo.com.br/',
    'https://sub.dominio.com:8443/caminho',
    'https://8.8.8.8/',
    'https://[2606:4700:4700::1111]/',
  ]) {
    check(seg.urlPermitidaParaBusca(url), 'público aceito: $url');
  }

  // Endereços internos, reservados e esquemas perigosos: todos recusados.
  const bloqueados = <String>[
    'http://localhost/',
    'http://localhost:8080/admin',
    'https://app.localhost/',
    'http://servidor.local/',
    'http://site.internal/',
    'http://intranet/',
    'http://127.0.0.1/',
    'http://127.10.20.30/',
    'http://10.0.0.1/',
    'http://172.16.0.1/',
    'http://172.31.255.254/',
    'http://192.168.0.1/',
    'http://192.168.1.1/admin',
    'http://169.254.169.254/latest/meta-data/',
    'http://0.0.0.0/',
    'http://100.64.0.1/',
    'http://198.18.0.1/',
    'http://198.51.100.7/',
    'http://203.0.113.5/',
    'http://224.0.0.1/',
    'http://255.255.255.255/',
    'http://8.8.8.0/',
    'http://[::1]/',
    'http://[::]/',
    'http://[fc00::1]/',
    'http://[fd12:3456::1]/',
    'http://[fe80::1]/',
    'http://[::ffff:127.0.0.1]/',
    'http://[::ffff:192.168.0.1]/',
    'http://[::ffff:10.0.0.1]/',
    'http://[::ffff:7f00:1]/',
    'http://2130706433/',
    'http://0x7f000001/',
    'file:///etc/passwd',
    'javascript:alert(1)',
    'data:text/html,<b>oi</b>',
    'ftp://exemplo.com/arquivo',
    'gopher://exemplo.com/',
    'https://usuario:senha@exemplo.com/',
    'https://exemplo.com@127.0.0.1/',
    'http://exemplo.com:80@192.168.0.1/',
    '',
    'exemplo.com/sem-esquema',
    'http://exemplo.com com espaço/',
  ];
  for (final url in bloqueados) {
    check(!seg.urlPermitidaParaBusca(url), 'bloqueado: "$url"');
    final motivo = seg.motivoUrlBloqueada(url);
    check(motivo != null && motivo.trim().isNotEmpty,
        'bloqueado com motivo: "$url"');
  }

  // Redirecionamento: só segue se o destino for público.
  check(
      seg.redirecionamentoSeguro(
          'https://pt.wikipedia.org/wiki/A', 'https://pt.wikipedia.org/wiki/B'),
      'redirect público é seguro');
  check(
      !seg.redirecionamentoSeguro(
          'https://pt.wikipedia.org/wiki/A', 'http://192.168.0.1/'),
      'redirect para IP interno é recusado');
  check(
      !seg.redirecionamentoSeguro(
          'https://pt.wikipedia.org/wiki/A', 'http://localhost:8080/'),
      'redirect para localhost é recusado');
  check(
      !seg.redirecionamentoSeguro(
          'https://pt.wikipedia.org/wiki/A', 'http://169.254.169.254/'),
      'redirect para link-local é recusado');
  check(
      !seg.redirecionamentoSeguro(
          'https://pt.wikipedia.org/wiki/A', 'file:///etc/passwd'),
      'redirect para file: é recusado');
  check(
      seg.motivoRedirecionamentoBloqueado(
              'https://pt.wikipedia.org/wiki/A', 'http://[::1]/') !=
          null,
      'redirect IPv6 local tem motivo');
  check(
      !seg.redirecionamentoSeguro('http://10.0.0.1/', 'https://exemplo.com/'),
      'origem já bloqueada também recusa o salto');

  // Constantes do bloco.
  check(seg.limiteBytesPagina == 2 * 1024 * 1024, 'limite de 2 MB');
  check(seg.limiteTextos == 5, 'limite de 5 textos');

  if (erros == 0) {
    print('OK: web segura — URL pública aceita, interna/reservada e '
        'redirecionamento bloqueados (7D).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
