/// Sincronização PC ↔ celular — Dart puro (partes sem rede).
library;

import 'sync_pacote.dart';
import 'sync_aplicar.dart';

String segredoDePareamento(Map<String, Object?>? registro) {
  return ((registro?['token'] ?? '')).toString().trim();
}

Map<String, Object?> montarPacoteLocal(Map<String, Object?>? dados, String segredo) {
  final base = Map<String, Object?>.from(dados ?? <String, Object?>{});
  base['origem'] = 'pc';
  base['destino'] = 'celular';
  return criarPacote(base, segredo);
}

Map<String, Object?> conciliarPayloadLocal(
  Map<String, Object?>? dadosLocais,
  Map<String, Object?> payload, {
  bool preferirRemotoEmEmpate = false,
}) {
  final r = aplicarPayloadSync(dadosLocais ?? <String, Object?>{'memoria': <Map<String, Object?>>[], 'rotinas': <Map<String, Object?>>[]}, payload, preferirRemotoEmEmpate: preferirRemotoEmEmpate);
  return <String, Object?>{
    'ok': r.ok,
    'codigo': r.codigo,
    'erro': r.erro,
    'memoria': r.memoria,
    'rotinas': r.rotinas,
    'licoes': r.licoes,
    'resumo': r.resumo,
    'conflitos': r.conflitos,
    'alterou': r.alterou,
  };
}

class ErroSyncPc implements Exception {
  ErroSyncPc(this.mensagem, {this.codigo});
  final String mensagem;
  final String? codigo;
  @override
  String toString() => codigo == null ? mensagem : '$codigo: $mensagem';
}

typedef BuscarHttps = Future<Map<String, Object?>> Function(String url, Map<String, Object?> opcoes);

Future<Map<String, Object?>> sincronizarComCelular(
  Map<String, Object?>? registro,
  Map<String, Object?>? dadosLocais, {
  Map<String, Object?>? opcoes,
  BuscarHttps? buscar,
}) async {
  final opts = opcoes ?? <String, Object?>{};
  final buscarFn = buscar;
  if (registro == null) throw ErroSyncPc('Nenhum celular pareado.', codigo: 'sem-pareamento');
  final segredo = segredoDePareamento(registro);
  if (segredo.isEmpty) throw ErroSyncPc('Pareamento sem token: não dá para assinar a sincronização.', codigo: 'segredo');
  final pacoteLocal = montarPacoteLocal(dadosLocais, segredo);
  final ip = (registro['ip'] ?? '').toString();
  final porta = registro['porta'];
  final url = 'https://$ip:$porta/jarvis/sync';
  if (buscarFn == null) throw ErroSyncPc('Buscar HTTPS não disponível.', codigo: 'sem-buscar');
  final resposta = await buscarFn(url, <String, Object?>{
    'method': 'POST',
    'headers': <String, String>{'Content-Type': 'application/json'},
    'body': {'pacote': pacoteLocal},
    'tempoLimiteMs': 10000,
    'impressaoEsperada': (registro['impressao'] ?? '').toString(),
  });
  Map<String, Object?> corpo = <String, Object?>{};
  try {
    final c = resposta['corpo'];
    if (c is Map) corpo = Map<String, Object?>.from(c);
  } catch (_) {}
  final ok = resposta['ok'] == true;
  final status = resposta['status'];
  if (!ok || corpo['ok'] != true) {
    throw ErroSyncPc(
      (corpo['erro'] ?? 'O celular recusou a sincronização (HTTP $status).').toString(),
      codigo: 'sync',
    );
  }
  final pacoteRecebido = corpo['pacote'];
  if (pacoteRecebido is! Map) {
    throw ErroSyncPc('Pacote recebido do celular não confere: ausente', codigo: 'sync');
  }
  final verificado = verificarPacote(Map<String, Object?>.from(pacoteRecebido), segredo, agora: DateTime.now().millisecondsSinceEpoch, origem: 'celular', destino: 'pc');
  if (verificado.ok != true) {
    throw ErroSyncPc('Pacote recebido do celular não confere: ${verificado.erro}', codigo: verificado.codigo.toString());
  }
  final resultado = <String, Object?>{
    'enviado': pacoteLocal,
    'recebido': verificado.payload,
    'resumo': verificado.resumo,
  };
  final local = opts['local'];
  if (local is Map) {
    final conciliado = conciliarPayloadLocal(Map<String, Object?>.from(local), Map<String, Object?>.from(verificado.payload as Map), preferirRemotoEmEmpate: opts['preferirRemotoEmEmpate'] == true);
    if (conciliado['ok'] != true) {
      throw ErroSyncPc('Não consegui conciliar o pacote recebido: ${conciliado['erro']}', codigo: (conciliado['codigo'] ?? '').toString());
    }
    resultado['conciliado'] = conciliado;
  }
  return resultado;
}
