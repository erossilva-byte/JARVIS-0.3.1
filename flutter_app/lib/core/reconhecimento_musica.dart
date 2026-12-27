/// Reconhecimento de música — Dart puro.
library;

class ReconhecedorMusica {
  final Object? Function(List<double> amostra)? fetcher;
  final Map<String, Object?> _cache = <String, Object?>{};
  String estado = 'ocioso';
  Object? ultimo;

  ReconhecedorMusica({this.fetcher});

  String _chaveCache(List<double> amostra) {
    final a = amostra;
    return '${a.length}:${a.take(5).map((x) => x.toStringAsFixed(3)).join(',')}';
  }

  Future<Object?> identificar(List<double> amostra) async {
    final k = _chaveCache(amostra);
    if (_cache.containsKey(k)) {
      ultimo = _cache[k];
      estado = (ultimo != null) ? 'identificado' : 'desconhecido';
      return ultimo;
    }
    if (fetcher == null) {
      estado = 'sem-provedor';
      return null;
    }
    estado = 'ouvindo';
    try {
      final res = await Future.value(fetcher!(amostra));
      final r = res;
      _cache[k] = r;
      ultimo = r;
      estado = 'identificado';
      return r;
    } catch (_) {
      estado = 'erro';
      return null;
    }
  }

  void resetar() {
    estado = 'ocioso';
    ultimo = null;
  }

  bool temCache(List<double> amostra) => _cache.containsKey(_chaveCache(amostra));
}

ReconhecedorMusica criarReconhecedorMusica({Object? Function(List<double> amostra)? fetcher}) =>
    ReconhecedorMusica(fetcher: fetcher);

class ProvedorHttpMusica {
  final String url;
  final String chave;
  final Object? Function(String url, Map<String, Object?> opcoes)? fetcher;
  final String campo;
  final String cabecalho;
  final String prefixo;
  final int timeoutMs;

  ProvedorHttpMusica({
    String? url,
    String? chave,
    this.fetcher,
    String? campo,
    String? cabecalho,
    String? prefixo,
    int? timeoutMs,
  })  : url = (url ?? '').trim(),
        chave = (chave ?? '').trim(),
        campo = (campo ?? 'audio').trim(),
        cabecalho = (cabecalho ?? 'Authorization').trim(),
        prefixo = prefixo ?? 'Bearer ',
        timeoutMs = (timeoutMs != null && timeoutMs > 0) ? timeoutMs : 20000;

  bool urlValida() {
    if (!RegExp(r'^https://', caseSensitive: false).hasMatch(url) || url.length > 500) return false;
    if (RegExp(r'^https://[^/@]+@', caseSensitive: false).hasMatch(url)) return false;
    return true;
  }

  bool configurado() => urlValida() && chave.isNotEmpty && fetcher != null;

  Future<Map<String, Object?>?> identificar(Object? amostra) async {
    if (!configurado() || amostra == null) return null;
    try {
      final res = await Future.value(fetcher!(url, <String, Object?>{
        'method': 'POST',
        'headers': <String, String>{cabecalho: '$prefixo$chave'},
        'body': amostra,
      }));
      if (res is! Map) return null;
      // assume res is parsed JSON
      final json = res;
      final resultado = (json['resultado'] is Map) ? json['resultado'] as Map : json;
      final titulo = ((resultado['titulo'] ?? resultado['title'] ?? '')).toString().trim();
      final artista = ((resultado['artista'] ?? resultado['artist'] ?? '')).toString().trim();
      if (titulo.isEmpty) return null;
      return <String, Object?>{'titulo': titulo.substring(0, titulo.length > 200 ? 200 : titulo.length), 'artista': artista.substring(0, artista.length > 200 ? 200 : artista.length)};
    } catch (_) {
      return null;
    }
  }
}

ProvedorHttpMusica criarProvedorHttpMusica({
  String? url,
  String? chave,
  Object? Function(String url, Map<String, Object?> opcoes)? fetcher,
  String? campo,
  String? cabecalho,
  String? prefixo,
  int? timeoutMs,
}) =>
    ProvedorHttpMusica(url: url, chave: chave, fetcher: fetcher, campo: campo, cabecalho: cabecalho, prefixo: prefixo, timeoutMs: timeoutMs);

class FluxoMusica {
  final Object? provedor; // must have identificar
  final Future<Object?> Function()? capturar;
  final void Function(String tipo, String msg) registrar;
  String estado = 'ocioso';
  bool _executando = false;

  FluxoMusica({this.provedor, this.capturar, void Function(String, String)? registrar})
      : registrar = registrar ?? ((t, m) {});

  Future<Map<String, Object?>> executar() async {
    if (_executando) {
      return <String, Object?>{'ok': false, 'motivo': 'ocupado', 'fala': 'Já estou ouvindo para reconhecer a música.'};
    }
    if (provedor == null || provedor is! Map || (provedor as Map)['identificar'] is! Function) {
      estado = 'sem-provedor';
      registrar('voz', 'reconhecimento de música sem provedor configurado');
      return <String, Object?>{
        'ok': false,
        'motivo': 'sem-provedor',
        'fala': 'Não tenho provedor de música configurado. Configure o reconhecimento de música em Ajustes para eu identificar o trecho.',
      };
    }
    if (capturar == null) {
      estado = 'erro';
      return <String, Object?>{'ok': false, 'motivo': 'captura', 'fala': 'Não consigo gravar áudio neste ambiente para identificar a música.'};
    }
    _executando = true;
    estado = 'ouvindo';
    try {
      final amostra = await capturar!();
      if (amostra == null) {
        estado = 'erro';
        registrar('voz', 'reconhecimento de música: captura vazia');
        return <String, Object?>{'ok': false, 'motivo': 'captura', 'fala': 'Não consegui gravar um trecho de áudio para identificar a música.'};
      }
      final r = await Future.value((provedor as Map)['identificar'](amostra));
      if ((r is Map && r['titulo'] == null)) {
        estado = 'desconhecido';
        registrar('voz', 'reconhecimento de música: trecho não reconhecido');
        return <String, Object?>{'ok': false, 'motivo': 'desconhecido', 'fala': 'Não reconheci a música.'};
      }
      final rm = r as Map;
      final titulo = (rm['titulo'] ?? '').toString().trim();
      final artista = (rm['artista'] ?? '').toString().trim();
      if (titulo.isEmpty) {
        estado = 'desconhecido';
        return <String, Object?>{'ok': false, 'motivo': 'desconhecido', 'fala': 'Não reconheci a música.'};
      }
      estado = 'identificado';
      registrar('voz', 'música reconhecida: $titulo${artista.isNotEmpty ? ' — $artista' : ''}');
      return <String, Object?>{
        'ok': true,
        'motivo': 'identificado',
        'resultado': <String, Object?>{'titulo': titulo, 'artista': artista},
        'fala': 'É $titulo${artista.isNotEmpty ? ', de $artista' : ''}.',
      };
    } catch (e) {
      estado = 'erro';
      registrar('erro', 'reconhecimento de música: $e');
      return <String, Object?>{'ok': false, 'motivo': 'erro', 'fala': 'Não consegui identificar a música agora.'};
    } finally {
      _executando = false;
    }
  }
}

FluxoMusica criarFluxoMusicaMusica({Object? provedor, Future<Object?> Function()? capturar, void Function(String, String)? registrar}) =>
    FluxoMusica(provedor: provedor, capturar: capturar, registrar: registrar);
