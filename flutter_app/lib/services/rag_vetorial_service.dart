import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/rag_vetorial.dart';

/// Mantém um índice vetorial simples (TF-IDF) sobre textos da memória.
class RagVetorialService {
  RagVetorialService({SharedPreferences? prefs}) : _prefs = prefs;

  static const chaveIndice = 'jarvis.rag.indice';

  final SharedPreferences? _prefs;
  List<ChunkMemoria> _indice = const [];

  List<ChunkMemoria> get indice => _indice;

  Future<SharedPreferences> _instancia() async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<void> carregar() async {
    try {
      final prefs = await _instancia();
      final bruto = prefs.getString(chaveIndice);
      if (bruto == null || bruto.trim().isEmpty) {
        _indice = const [];
        return;
      }
      final lista = jsonDecode(bruto);
      if (lista is! List) {
        _indice = const [];
        return;
      }
      final saida = <ChunkMemoria>[];
      for (final item in lista) {
        final c = ChunkMemoria.deMapa(item);
        if (c != null) saida.add(c);
      }
      _indice = List.unmodifiable(saida);
    } catch (_) {
      _indice = const [];
    }
  }

  Future<bool> salvar() async {
    try {
      final prefs = await _instancia();
      final dados = _indice.map((c) => c.paraMapa()).toList();
      return await prefs.setString(chaveIndice, jsonEncode(dados));
    } catch (_) {
      return false;
    }
  }

  void indexar(List<({String id, String texto, String origem})> entradas) {
    _indice = indexarChunksRag(entradas);
  }

  void adicionar(ChunkMemoria chunk) {
    _indice = List.unmodifiable([..._indice, chunk]);
  }

  void limpar() {
    _indice = const [];
  }

  List<ResultadoBuscaSemantica> buscar(String consulta, {int topK = 5}) {
    return buscarSemanticamenteRag(consulta, _indice, topK: topK);
  }
}