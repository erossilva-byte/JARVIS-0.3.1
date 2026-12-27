/// Cofre de chaves do PC — Dart puro.
library;

const List<String> nomesValidosCofreChaves = <String>['groq', 'openrouter', 'cerebras', 'mistral', 'gemini'];

typedef CofreLerArquivo = Map<String, Object?> Function();
typedef CofreGravarArquivo = void Function(Map<String, Object?> dados);

class CofreChaves {
  final String arquivo;
  final Object? safeStorage; // must provide isEncryptionAvailable, encryptString, decryptString
  final CofreLerArquivo _lerArquivo;
  final CofreGravarArquivo _gravarArquivo;

  CofreChaves({
    String? dirDados,
    this.safeStorage,
    CofreLerArquivo? lerArquivo,
    CofreGravarArquivo? gravarArquivo,
  })  : arquivo = '${dirDados ?? ''}/jarvis-secrets.json',
        _lerArquivo = lerArquivo ?? (() => <String, Object?>{}),
        _gravarArquivo = gravarArquivo ?? ((d) {}) {
    // store in-memory default if no callbacks: handled via closure capturing a map
  }

  // Factory with in-memory storage
  static CofreChaves emMemoria({Object? safeStorage}) {
    final dados = <String, Object?>{};
    return CofreChaves(
      dirDados: '',
      safeStorage: safeStorage,
      lerArquivo: () => Map<String, Object?>.from(dados),
      gravarArquivo: (d) {
        dados.clear();
        dados.addAll(d);
      },
    );
  }

  bool _disponivel() {
    final ss = safeStorage;
    if (ss == null) return false;
    try {
      final isEnc = (ss as dynamic).isEncryptionAvailable;
      if (isEnc is! Function || isEnc() != true) return false;
      if ((ss as dynamic).encryptString is! Function) return false;
      if ((ss as dynamic).decryptString is! Function) return false;
      return true;
    } catch (_) {
      return false;
    }
  }

  bool disponivel() => _disponivel();

  bool _nomeValido(Object? nome) => nomesValidosCofreChaves.contains((nome ?? '').toString());

  Map<String, Object?> listar() {
    Map<String, Object?> dados;
    try {
      dados = _lerArquivo();
    } catch (_) {
      return <String, Object?>{'ok': false, 'disponivel': disponivel(), 'nomes': <String>[], 'erro': 'O cofre local está ilegível. Nenhuma chave foi substituída.'};
    }
    final nomes = (dados as Map).keys.where(_nomeValido).map((e) => e.toString()).toList()..sort();
    return <String, Object?>{'ok': true, 'disponivel': disponivel(), 'nomes': nomes};
  }

  Map<String, Object?> guardar(Map<String, Object?> d) {
    if (!_disponivel()) {
      return <String, Object?>{'ok': false, 'erro': 'O armazenamento criptografado do sistema não está disponível; a chave não foi salva. O cofre não guarda chave de provedor em texto puro.'};
    }
    final nome = d['nome'];
    if (!_nomeValido(nome)) return <String, Object?>{'ok': false, 'erro': 'Nome de chave inválido.'};
    Map<String, Object?> atual;
    try {
      atual = _lerArquivo();
    } catch (_) {
      return <String, Object?>{'ok': false, 'erro': 'O cofre local está ilegível. Nenhuma chave foi substituída.'};
    }
    final valor = (d['valor'] ?? '').toString();
    if (valor.isEmpty) {
      atual.remove(nome);
    } else {
      try {
        final cifrado = (safeStorage as dynamic).encryptString(valor);
        atual[nome.toString()] = cifrado.toString();
      } catch (_) {
        return <String, Object?>{'ok': false, 'erro': 'O sistema não conseguiu cifrar esta chave.'};
      }
    }
    try {
      _gravarArquivo(atual);
    } catch (e) {
      return <String, Object?>{'ok': false, 'erro': 'Não foi possível gravar o cofre: $e'};
    }
    return <String, Object?>{'ok': true};
  }

  Map<String, Object?> ler(Map<String, Object?> d) {
    if (!_disponivel()) {
      return <String, Object?>{'ok': false, 'erro': 'O armazenamento criptografado do sistema não está disponível; a chave não foi salva. O cofre não guarda chave de provedor em texto puro.'};
    }
    final nome = d['nome'];
    if (!_nomeValido(nome)) return <String, Object?>{'ok': false, 'erro': 'Nome de chave inválido.'};
    Map<String, Object?> atual;
    try {
      atual = _lerArquivo();
    } catch (_) {
      return <String, Object?>{'ok': false, 'erro': 'O cofre local está ilegível. Nenhuma chave foi substituída.'};
    }
    final cifrado = atual[nome.toString()];
    if (cifrado == null || cifrado.toString().isEmpty) {
      return <String, Object?>{'ok': true, 'valor': ''};
    }
    try {
      final valor = (safeStorage as dynamic).decryptString(cifrado.toString());
      return <String, Object?>{'ok': true, 'valor': valor};
    } catch (_) {
      return <String, Object?>{'ok': false, 'erro': 'O sistema não conseguiu abrir esta chave; ela não foi alterada.'};
    }
  }

  Map<String, Object?> apagar(Map<String, Object?> d) {
    final nome = d['nome'];
    if (!_nomeValido(nome)) return <String, Object?>{'ok': false, 'erro': 'Nome de chave inválido.'};
    Map<String, Object?> atual;
    try {
      atual = _lerArquivo();
    } catch (_) {
      return <String, Object?>{'ok': false, 'erro': 'O cofre local está ilegível. Nenhuma chave foi substituída.'};
    }
    if (atual[nome.toString()] == null) return <String, Object?>{'ok': true, 'removida': false};
    atual.remove(nome.toString());
    try {
      _gravarArquivo(atual);
    } catch (e) {
      return <String, Object?>{'ok': false, 'erro': 'Não foi possível gravar o cofre: $e'};
    }
    return <String, Object?>{'ok': true, 'removida': true};
  }
}

CofreChaves criarCofreChaves({String? dirDados, Object? safeStorage, CofreLerArquivo? lerArquivo, CofreGravarArquivo? gravarArquivo}) {
  if (lerArquivo == null && gravarArquivo == null && dirDados == null) {
    return CofreChaves.emMemoria(safeStorage: safeStorage);
  }
  return CofreChaves(dirDados: dirDados, safeStorage: safeStorage, lerArquivo: lerArquivo, gravarArquivo: gravarArquivo);
}
