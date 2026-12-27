import '../core/memoria.dart';
import '../core/rotinas.dart';
import '../core/sync_aplicar.dart';
import '../core/sync_pacote.dart';
import 'memoria_store.dart';
import 'rotinas_store.dart';

/// Sincronização de memória e rotinas entre o PC pareado e o celular (C4).
///
/// O transporte é o canal HTTPS do pareamento: o PC chama `POST /jarvis/sync`
/// no celular, que verifica o pacote recebido, concilia as notas/rotinas com as
/// locais (nada é apagado; vence a mais recente) e devolve o pacote do próprio
/// aparelho. O segredo HMAC é o token de leitura do pareamento, compartilhado
/// pelos dois lados.
class SyncPcService {
  SyncPcService({
    required this.memoriaStore,
    required this.rotinasStore,
    required this.segredo,
    this.origem = 'celular',
    this.destino = 'pc',
  });

  final MemoriaStore memoriaStore;
  final RotinasStore rotinasStore;
  final String segredo;
  final String origem;
  final String destino;

  /// Converte as notas locais para o formato do pacote.
  List<Map<String, Object?>> _notasParaPacote() {
    return memoriaStore.listar().map((nota) {
      return <String, Object?>{
        'id': nota.id,
        'titulo': nota.titulo,
        'texto': nota.texto,
        'tema': nota.tema,
        'tags': nota.tags,
        'importancia': nota.importancia,
        'criadaEm': nota.criadaEm.millisecondsSinceEpoch,
        'atualizadaEm': nota.atualizadaEm.millisecondsSinceEpoch,
        'usos': nota.usos,
        'caminho': nota.caminho ?? '',
        'hashSincronizado': nota.hashSincronizado ?? '',
        'extras': nota.extras,
      };
    }).toList();
  }

  /// Converte as rotinas locais para o formato do pacote.
  List<Map<String, Object?>> _rotinasParaPacote() {
    return rotinasStore.listar().map((rotina) {
      return <String, Object?>{
        'id': rotina.id,
        'nome': rotina.nome,
        'hora': rotina.hora,
        'minuto': rotina.minuto,
        'dias': rotina.dias,
        'ativa': rotina.ativa,
        'ultimaEm': rotina.ultimaEm?.millisecondsSinceEpoch,
        'passos': rotina.passos
            .map((p) => <String, Object?>{'tipo': p.tipo.chave, 'texto': p.texto})
            .toList(),
      };
    }).toList();
  }

  /// Monta o pacote local assinado, pronto para enviar.
  Map<String, Object?> montarPacoteLocal() {
    return criarPacote(<String, Object?>{
      'origem': origem,
      'destino': destino,
      'memoria': _notasParaPacote(),
      'rotinas': _rotinasParaPacote(),
    }, segredo);
  }

  NotaMemoria _notaDeMapa(Map<String, Object?> m) {
    return NotaMemoria(
      id: (m['id'] ?? '').toString(),
      titulo: (m['titulo'] ?? '').toString(),
      texto: (m['texto'] ?? '').toString(),
      tema: (m['tema'] ?? 'contextos').toString(),
      tags: (m['tags'] is List)
          ? (m['tags'] as List).map((t) => t.toString()).toList()
          : <String>[],
      importancia: (m['importancia'] is num) ? (m['importancia'] as num).toInt() : 1,
      criadaEm: DateTime.fromMillisecondsSinceEpoch(
          (m['criadaEm'] is num) ? (m['criadaEm'] as num).toInt() : 0),
      atualizadaEm: DateTime.fromMillisecondsSinceEpoch(
          (m['atualizadaEm'] is num) ? (m['atualizadaEm'] as num).toInt() : 0),
      usos: (m['usos'] is num) ? (m['usos'] as num).toInt() : 0,
      caminho: (m['caminho'] ?? '').toString().isEmpty ? null : (m['caminho'] ?? '').toString(),
      hashSincronizado: (m['hashSincronizado'] ?? '').toString(),
      extras: (m['extras'] is Map)
          ? Map<String, String>.from((m['extras'] as Map).map((k, v) => MapEntry(k.toString(), v.toString())))
          : null,
    );
  }

  Rotina _rotinaDeMapa(Map<String, Object?> r) {
    final passos = <PassoRotina>[];
    if (r['passos'] is List) {
      for (final p in r['passos'] as List) {
        if (p is! Map) continue;
        final pm = Map<String, Object?>.from(p);
        passos.add(PassoRotina(
          PassoDaRotina.porChave((pm['tipo'] ?? 'falar').toString()),
          (pm['texto'] ?? '').toString(),
        ));
      }
    }
    return Rotina(
      id: (r['id'] is num) ? (r['id'] as num).toInt() : 0,
      nome: (r['nome'] ?? '').toString(),
      hora: (r['hora'] is num) ? (r['hora'] as num).toInt() : 0,
      minuto: (r['minuto'] is num) ? (r['minuto'] as num).toInt() : 0,
      dias: (r['dias'] is List) ? (r['dias'] as List).map((d) => (d as num).toInt()).toList() : <int>[],
      passos: passos,
      ativa: r['ativa'] != false,
      ultimaEm: (r['ultimaEm'] is num)
          ? DateTime.fromMillisecondsSinceEpoch((r['ultimaEm'] as num).toInt())
          : null,
    );
  }

  /// Aplica um pacote recebido (já verificado) às lojas locais, conciliando
  /// com o que já existe: nota/rotina mais recente vence e nada é apagado.
  Future<void> aplicarPacote(Map<String, Object?> pacote) async {
    final payload = pacote['payload'] is Map
        ? Map<String, Object?>.from(pacote['payload'] as Map)
        : pacote;
    final resultado = aplicarPayloadSync(<String, Object?>{
      'memoria': _notasParaPacote(),
      'rotinas': _rotinasParaPacote(),
    }, payload);
    if (!resultado.ok) return;
    for (final m in resultado.memoria) {
      await memoriaStore.salvar(_notaDeMapa(m));
    }
    for (final r in resultado.rotinas) {
      await rotinasStore.salvar(_rotinaDeMapa(r));
    }
  }

  /// Trata um pacote recebido do PC: verifica, aplica e devolve o pacote local.
  /// Devolve `{'ok': false, 'erro': ...}` quando a verificação falha.
  Future<Map<String, Object?>> tratarPacoteRecebido(Map<String, Object?> pacoteRecebido) async {
    final verificacao = verificarPacote(
      pacoteRecebido,
      segredo,
      origem: 'pc',
      destino: origem,
    );
    if (!verificacao.ok) {
      return <String, Object?>{'ok': false, 'erro': verificacao.erro, 'codigo': verificacao.codigo};
    }
    await aplicarPacote(verificacao.payload!);
    final local = montarPacoteLocal();
    return <String, Object?>{'ok': true, 'pacote': local};
  }
}
