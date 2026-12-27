/// Plataforma — Dart puro (partes sem DOM/Capacitor).
library;

String classificarPlataformaPlataforma({
  bool nativePlatform = false,
  String plataformaNativa = '',
  String userAgent = '',
  bool desktop = false,
}) {
  final ehIOS = nativePlatform && (plataformaNativa == 'ios' || RegExp(r'iPhone|iPad|iPod', caseSensitive: false).hasMatch(userAgent));
  final ehAndroid = nativePlatform && !ehIOS;
  if (ehAndroid) return 'android';
  if (ehIOS) return 'ios';
  if (desktop) return 'desktop';
  return 'web';
}

String nomePlataformaPlataforma(String tipo) {
  switch (tipo) {
    case 'android': return 'Android';
    case 'ios': return 'iOS';
    case 'desktop': return 'Computador';
    default: return 'Navegador';
  }
}

Map<String, bool> capacidadesPlataformaPlataforma(String tipo) {
  final ehAndroid = tipo == 'android';
  final desktop = tipo == 'desktop';
  final web = tipo == 'web';
  return <String, bool>{
    'vozNativa': ehAndroid,
    'segundoPlano': ehAndroid,
    'camera': ehAndroid || true, // navegador oferece getUserMedia; assumimos true por padrão
    'arquivos': desktop,
    'sistema': desktop || ehAndroid,
    'atualizadorApk': ehAndroid,
    'notificacoes': ehAndroid,
    'tecladoAtalhos': desktop || web,
  };
}

String classificarTelaPlataforma(int largura) {
  if (largura >= 1024) return 'ampla';
  if (largura >= 640) return 'media';
  return 'compacta';
}
