import 'package:shared_preferences/shared_preferences.dart';

import '../core/rotinas.dart';

/// Rotinas gravadas no aparelho.
///
/// O agendamento real fica no `AlarmManager` (via `AgendaService`); aqui fica
/// só a definição — nome, horário, dias e passos — para a rotina sobreviver ao
/// fechamento do app e ao reinício do aparelho, quando o alarme for reprogramado.
class RotinasStore {
  RotinasStore(this._prefs);

  static const chave = 'jarvis.rotinas.v1';

  final SharedPreferences _prefs;

  static Future<RotinasStore> abrir() async =>
      RotinasStore(await SharedPreferences.getInstance());

  List<Rotina> listar() {
    final rotinas = rotinasDeJson(_prefs.getString(chave))
      ..sort((a, b) {
        final porHora = a.hora.compareTo(b.hora);
        return porHora != 0 ? porHora : a.minuto.compareTo(b.minuto);
      });
    return rotinas;
  }

  Rotina? porNome(String nome) {
    final alvo = nome.trim().toLowerCase();
    if (alvo.isEmpty) return null;
    for (final rotina in listar()) {
      if (rotina.nome.toLowerCase() == alvo) return rotina;
      if (rotina.nome.toLowerCase().contains(alvo)) return rotina;
    }
    return null;
  }

  /// Próximo id livre; a faixa alta não colide com lembretes antigos.
  int proximoId() {
    final rotinas = listar();
    if (rotinas.isEmpty) return 1;
    final maior = rotinas.map((r) => r.id).reduce((a, b) => a > b ? a : b);
    return maior + 1;
  }

  Future<bool> salvar(Rotina rotina) async {
    final rotinas = listar();
    final indice = rotinas.indexWhere((r) => r.id == rotina.id);
    if (indice >= 0) {
      rotinas[indice] = rotina;
    } else {
      rotinas.add(rotina);
    }
    return _gravar(rotinas);
  }

  Future<bool> apagar(int id) async {
    final rotinas = listar()..removeWhere((r) => r.id == id);
    return _gravar(rotinas);
  }

  /// Marca que rodou; `vencida` usa isso para não repetir no mesmo dia.
  Future<bool> marcarExecutada(int id, {DateTime? em}) async {
    final rotinas = listar();
    final indice = rotinas.indexWhere((r) => r.id == id);
    if (indice < 0) return false;
    rotinas[indice] =
        rotinas[indice].copiarCom(ultimaEm: em ?? DateTime.now());
    return _gravar(rotinas);
  }

  Future<void> limpar() => _prefs.remove(chave);

  Future<bool> _gravar(List<Rotina> rotinas) =>
      _prefs.setString(chave, jsonDeRotinas(rotinas));
}
