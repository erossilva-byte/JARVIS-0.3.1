import 'package:shared_preferences/shared_preferences.dart';

import '../core/plano_persistente.dart';

/// Armazenamento dos planos persistentes no aparelho (bloco 7C).
///
/// Uma chave só, `jarvis.planos.v1`, com JSON versionado e até [limitePlanos]
/// planos (o mais antigo sai primeiro). Fica fora do backup, como briefing e
/// cache: plano guarda pedido e resultado de ações do aparelho.
///
/// Nada aqui fala com a rede. Texto corrompido vira lista vazia em vez de
/// derrubar a abertura do app (a leitura mora em `core/plano_persistente.dart`).
class PlanosStore {
  PlanosStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<PlanosStore> abrir() async =>
      PlanosStore(await SharedPreferences.getInstance());

  /// Planos guardados, mais recente primeiro.
  List<PlanoPersistente> listar() => planosDeJson(_prefs.getString(chavePlanos));

  PlanoPersistente? porId(String id) {
    for (final plano in listar()) {
      if (plano.id == id) return plano;
    }
    return null;
  }

  /// Grava o plano (substitui o mesmo id) respeitando o limite de 10.
  Future<bool> salvar(PlanoPersistente plano) {
    final atuais = listar();
    final nova = adicionarPlano(atuais, plano);
    return _prefs.setString(chavePlanos, planosParaJson(nova));
  }

  /// Grava a lista inteira (usada para podar vencidos ou limpar).
  Future<bool> salvarTodos(List<PlanoPersistente> planos) =>
      _prefs.setString(chavePlanos, planosParaJson(planos));

  /// Apaga um plano pelo id.
  Future<bool> apagar(String id) {
    final restantes = [
      for (final p in listar())
        if (p.id != id) p,
    ];
    return _prefs.setString(chavePlanos, planosParaJson(restantes));
  }

  /// Planos que podem andar na abertura: em curso, esperando permissão ou
  /// pendentes, ainda dentro da validade.
  List<PlanoPersistente> listarRetomaveis({
    DateTime? agora,
    Duration validade = validadePlano,
  }) {
    final quando = agora ?? DateTime.now();
    return [
      for (final p in listar())
        if ((p.estado.retomavel || p.estado == EstadoTarefa.pendente) &&
            !p.planoVencido(agora: quando, validade: validade))
          p,
    ];
  }

  /// Decide a retomada de um plano e grava o estado novo (em curso, vencido ou
  /// esperando permissão). Devolve `null` quando o plano não existe.
  Future<RetomadaDoPlano?> retomar(
    String id, {
    DateTime? agora,
    Duration validade = validadePlano,
  }) async {
    final plano = porId(id);
    if (plano == null) return null;
    final decisao = plano.retomarDe(agora ?? DateTime.now(), validade: validade);
    final atualizado = decisao.plano;
    if (atualizado.estado != plano.estado ||
        atualizado.resultado != plano.resultado ||
        atualizado.quandoMs != plano.quandoMs) {
      await salvar(atualizado);
    }
    return decisao;
  }

  /// Apaga todos os planos guardados.
  Future<void> limpar() async {
    await _prefs.remove(chavePlanos);
  }
}
