import 'package:flutter/services.dart';

import '../core/conjunto_empacotado.dart';
import '../core/persona.dart';

/// Lê os conjuntos empacotados no APK.
///
/// O texto vem do `rootBundle`; esta classe só cuida do caminho, do cache e do
/// erro. Falha de leitura devolve lista vazia — quem chama cai para o conjunto
/// fixo do núcleo, em vez de gravar linhas inventadas.
class ConjuntosEmpacotados {
  ConjuntosEmpacotados({Future<String> Function(String caminho)? ler})
      : _ler = ler ?? rootBundle.loadString;

  /// Instância usada pela tela e pelo serviço de modo.
  static final ConjuntosEmpacotados instancia = ConjuntosEmpacotados();

  final Future<String> Function(String caminho) _ler;
  final Map<Persona, List<String>> _cache = {};

  /// Linhas de uma persona, já limpas; vazio quando o arquivo falta.
  Future<List<String>> linhasDe(Persona persona) async {
    final guardadas = _cache[persona];
    if (guardadas != null) return guardadas;
    List<String> linhas;
    try {
      final texto = await _ler(ConjuntoEmpacotado.caminhoDe(persona));
      linhas = ConjuntoEmpacotado.linhasDoTexto(texto);
    } catch (_) {
      linhas = const [];
    }
    _cache[persona] = linhas;
    return linhas;
  }

  /// O arquivo da persona existe e tem linha válida?
  Future<bool> existe(Persona persona) async =>
      (await linhasDe(persona)).isNotEmpty;

  /// Esquece o cache; útil no teste e depois de uma atualização.
  void limparCache() => _cache.clear();
}
