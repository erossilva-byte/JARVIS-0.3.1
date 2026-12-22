import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/agenda.dart';
import 'tarefas_store.dart' show ResultadoAgenda;

/// Armazenamento local da agenda: compromissos e registro de ações.
///
/// Usa `SharedPreferences` porque são dados de organização do próprio usuário.
/// Falha de gravação vira erro explicado — nunca um “salvo” inventado.
class AgendaStore {
  AgendaStore(this._prefs, {DateTime Function()? agora})
      : _agora = agora ?? DateTime.now;

  static const chave = 'jarvis.agenda.v1';
  static const chaveAcoes = 'jarvis.agenda.acoes.v1';

  final SharedPreferences _prefs;
  final DateTime Function() _agora;

  int _sequencia = 0;

  static Future<AgendaStore> abrir() async =>
      AgendaStore(await SharedPreferences.getInstance());

  DateTime get agora => _agora();

  List<Compromisso> listar() => compromissosDeJson(_prefs.getString(chave));

  /// Compromissos com início em [inicio, fim).
  List<Compromisso> entre(DateTime inicio, DateTime fim) => listar()
      .where((c) => !c.inicio.isBefore(inicio) && c.inicio.isBefore(fim))
      .toList();

  Compromisso? porId(String id) {
    for (final c in listar()) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Registro de ações, do mais recente para o mais antigo.
  List<RegistroAcao> acoes() {
    final lista = registrosDeJson(_prefs.getString(chaveAcoes));
    return lista.reversed.toList();
  }

  Future<ResultadoAgenda<Compromisso>> salvarCompromisso(
      Compromisso dados) async {
    final quando = _agora();
    final existente = dados.id.isEmpty ? null : porId(dados.id);
    final titulo = dados.titulo.replaceAll(RegExp(r'\s+'), ' ').trim();
    final participantes = <String>[];
    for (final bruto in dados.participantes) {
      final nome = bruto.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (nome.isNotEmpty && !participantes.contains(nome)) {
        participantes.add(nome);
      }
    }
    final ficha = Compromisso(
      id: dados.id.isEmpty
          ? 'c_${quando.microsecondsSinceEpoch}_${_sequencia++}'
          : dados.id,
      titulo: titulo,
      inicio: dados.inicio,
      duracaoMinutos: dados.duracaoMinutos,
      participantes: participantes,
      local: dados.local.trim(),
      notas: dados.notas.trim(),
      criadoEm: existente?.criadoEm ?? quando,
      atualizadoEm: quando,
    );
    final erro = validarCompromisso(ficha);
    if (erro != null) return ResultadoAgenda.falha(erro);

    final lista = listar();
    if (existente == null && lista.length >= limiteCompromissos) {
      return const ResultadoAgenda.falha(
          'Limite de $limiteCompromissos compromissos. Apague algum antes de criar outro.');
    }
    final proxima = existente == null
        ? [...lista, ficha]
        : lista.map((c) => c.id == ficha.id ? ficha : c).toList();
    final payload = jsonDeCompromissos(proxima);
    if (!_cabe(chave, payload)) {
      return const ResultadoAgenda.falha(
          'A agenda passou do limite de 128 kB. Apague compromissos antigos.');
    }
    try {
      final gravou = await _prefs.setString(chave, payload);
      if (!gravou) {
        return const ResultadoAgenda.falha(
            'O Android não confirmou a gravação do compromisso.');
      }
    } catch (_) {
      return const ResultadoAgenda.falha(
          'Não foi possível gravar o compromisso neste aparelho.');
    }
    return ResultadoAgenda.ok(ficha);
  }

  Future<ResultadoAgenda<Compromisso>> remarcar(
    String id,
    DateTime novoInicio, {
    int? duracaoMinutos,
  }) async {
    final atual = porId(id);
    if (atual == null) {
      return const ResultadoAgenda.falha('Compromisso não encontrado.');
    }
    return salvarCompromisso(atual.copiarCom(
      inicio: novoInicio,
      duracaoMinutos: duracaoMinutos ?? atual.duracaoMinutos,
      atualizadoEm: _agora(),
    ));
  }

  Future<bool> cancelar(String id) async {
    if (id.isEmpty) return false;
    final lista = listar();
    final proxima = lista.where((c) => c.id != id).toList();
    if (proxima.length == lista.length) return false;
    try {
      return await _prefs.setString(chave, jsonDeCompromissos(proxima));
    } catch (_) {
      return false;
    }
  }

  /// Guarda uma linha do registro de ações (leitura, preparo, confirmação,
  /// execução ou cancelamento). Mantém os últimos [limiteRegistrosAcao].
  Future<bool> registrar({
    required String tipo,
    required String descricao,
    required String situacao,
    String detalhe = '',
  }) async {
    final quando = _agora();
    final registro = RegistroAcao(
      id: 'r_${quando.microsecondsSinceEpoch}_${_sequencia++}',
      quando: quando,
      tipo: tipo,
      descricao: descricao,
      situacao: situacao,
      detalhe: detalhe,
    );
    final lista = [
      ...registrosDeJson(_prefs.getString(chaveAcoes)),
      registro,
    ];
    final limitada = lista.length > limiteRegistrosAcao
        ? lista.sublist(lista.length - limiteRegistrosAcao)
        : lista;
    try {
      return await _prefs.setString(chaveAcoes, jsonDeRegistros(limitada));
    } catch (_) {
      return false;
    }
  }

  bool _cabe(String chaveNova, String payload) {
    var total = 0;
    for (final k in const [chave, chaveAcoes]) {
      final atual = k == chaveNova ? payload : (_prefs.getString(k) ?? '');
      total += utf8.encode(atual).length;
      if (total > limiteBytesAgenda) return false;
    }
    return true;
  }
}
