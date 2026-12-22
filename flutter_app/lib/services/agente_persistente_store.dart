import 'package:shared_preferences/shared_preferences.dart';

import '../core/agente_persistente.dart';

/// Armazenamento local dos planos persistentes (Fase 4).
///
/// Usa `SharedPreferences`: são dados de organização do próprio usuário, não
/// segredos. O núcleo `core/agente_persistente.dart` decide estados e
/// tentativas; aqui só se grava e se relê o JSON. Falha de gravação devolve
/// `false` — a tela mostra o erro em vez de fingir que salvou.
class AgentePersistenteStore {
  AgentePersistenteStore(this._prefs, {DateTime Function()? agora})
      : _agora = agora ?? DateTime.now;

  static const chave = 'jarvis.planos.persistentes.v1';

  final SharedPreferences _prefs;
  final DateTime Function() _agora;

  DateTime get agora => _agora();

  static Future<AgentePersistenteStore> abrir() async =>
      AgentePersistenteStore(await SharedPreferences.getInstance());

  List<PlanoPersistente> listar() =>
      ordenarPlanos(planosDeJson(_prefs.getString(chave)));

  PlanoPersistente? porId(String id) {
    for (final plano in listar()) {
      if (plano.id == id) return plano;
    }
    return null;
  }

  Future<bool> salvar(PlanoPersistente plano) async {
    if (validarPlano(plano) != null) return false;
    final lista = listar();
    final existe = lista.any((p) => p.id == plano.id);
    if (!existe && lista.length >= limitePlanosPersistentes) return false;
    final proxima = existe
        ? lista.map((p) => p.id == plano.id ? plano : p).toList()
        : [...lista, plano];
    try {
      return await _prefs.setString(chave, jsonDePlanos(proxima));
    } catch (_) {
      return false;
    }
  }

  Future<bool> remover(String id) async {
    final lista = listar()..removeWhere((p) => p.id == id);
    try {
      return await _prefs.setString(chave, jsonDePlanos(lista));
    } catch (_) {
      return false;
    }
  }

  /// Botão de parar tudo: para cada plano ativo, mantendo o histórico e o
  /// ponto onde parou. Devolve quantos planos foram parados.
  Future<int> pararTodos() async {
    final quando = _agora();
    final lista = listar();
    var parados = 0;
    final proxima = lista.map((plano) {
      if (plano.parado || plano.estado.terminado) return plano;
      parados++;
      return pararTudo(plano, agora: quando);
    }).toList();
    if (parados == 0) return 0;
    try {
      final gravou = await _prefs.setString(chave, jsonDePlanos(proxima));
      return gravou ? parados : 0;
    } catch (_) {
      return 0;
    }
  }
}
