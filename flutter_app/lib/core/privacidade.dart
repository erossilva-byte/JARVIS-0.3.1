/// Auditoria de privacidade da ativação — Dart puro.
library;

String formatarBytesPrivacidade(Object? n) {
  double v;
  if (n is num) {
    v = n.toDouble();
  } else {
    v = double.tryParse(n?.toString() ?? '') ?? double.nan;
  }
  if (!v.isFinite || v < 0) return '—';
  if (v < 1024) return '${v.toInt()} B';
  if (v < 1024 * 1024) {
    return '${(v / 1024).toStringAsFixed(1).replaceAll('.', ',')} KB';
  }
  return '${(v / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
}

String resumoPrivacidade(Map<String, Object?>? e) {
  final x = e ?? <String, Object?>{};
  double? bytes;
  final b = x['redeBytesDesdeInicio'];
  if (b is num) {
    bytes = b.toDouble();
  } else {
    final p = double.tryParse(b?.toString() ?? '');
    if (p != null) bytes = p;
  }
  final partes = <String>[];
  if (bytes == null || !bytes.isFinite || bytes < 0) {
    partes.add('Tráfego de rede: o Android não informou o contador nesta versão — não dá para afirmar zero por aqui.');
  } else if (bytes == 0) {
    partes.add('Nenhum byte de rede saiu do app desde que o serviço iniciou.');
  } else {
    partes.add('Saíram ${formatarBytesPrivacidade(bytes)} do app desde que o serviço iniciou; é o tráfego total do app, não prova sozinho o que era.');
  }
  partes.add('A ativação é local (sherpa-onnx): o microfone é usado só para detectar a palavra e o áudio não é enviado antes dela.');
  if (x['escutando'] == true) {
    partes.add('A escuta está ativa agora e nenhuma captura virou envio.');
  }
  return partes.join(' ');
}
