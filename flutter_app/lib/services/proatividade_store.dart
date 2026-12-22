import 'package:shared_preferences/shared_preferences.dart';

import '../core/proatividade.dart';

/// Armazenamento local do briefing diário e do estilo aprendido (Fase 5).
///
/// O briefing montado ou editado hoje fica guardado por dia; o estilo guarda
/// as correções explícitas do usuário e pode voltar ao padrão a qualquer hora.
class ProatividadeStore {
  ProatividadeStore(this._prefs);

  static const chaveBriefings = 'jarvis.briefing.diario.v1';
  static const chaveEstilo = 'jarvis.proatividade.estilo.v1';
  static const limiteBriefingsGuardados = 14;

  final SharedPreferences _prefs;

  static Future<ProatividadeStore> abrir() async =>
      ProatividadeStore(await SharedPreferences.getInstance());

  List<BriefingDiario> briefings() =>
      briefingsDeJson(_prefs.getString(chaveBriefings));

  List<BriefingDiario> briefingsDe(DateTime dia) => briefings()
      .where((b) =>
          b.data.year == dia.year &&
          b.data.month == dia.month &&
          b.data.day == dia.day)
      .toList();

  BriefingDiario? doDia(DateTime dia) {
    final lista = briefingsDe(dia);
    if (lista.isEmpty) return null;
    return lista.firstWhere((b) => b.editado, orElse: () => lista.first);
  }

  /// Salva o briefing do dia (substitui o mesmo dia) e mantém os recentes.
  Future<bool> salvarBriefing(BriefingDiario briefing) async {
    final dia = briefing.data;
    final outros = briefings()
        .where((b) =>
            !(b.data.year == dia.year &&
                b.data.month == dia.month &&
                b.data.day == dia.day))
        .toList();
    final lista = [...outros, briefing];
    lista.sort((a, b) => a.data.compareTo(b.data));
    final recentes = lista.length > limiteBriefingsGuardados
        ? lista.sublist(lista.length - limiteBriefingsGuardados)
        : lista;
    try {
      return await _prefs.setString(chaveBriefings, jsonDeBriefings(recentes));
    } catch (_) {
      return false;
    }
  }

  /// Substitui o briefing do dia por uma versão editada pelo usuário.
  Future<bool> editarBriefing(BriefingDiario novo) =>
      salvarBriefing(novo.copiarCom(editado: true));

  EstiloResposta estilo() => estiloDeJson(_prefs.getString(chaveEstilo));

  Future<bool> salvarEstilo(EstiloResposta estilo) async {
    try {
      return await _prefs.setString(chaveEstilo, jsonDeEstilo(estilo));
    } catch (_) {
      return false;
    }
  }
}
