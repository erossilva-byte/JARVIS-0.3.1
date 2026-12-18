import 'package:shared_preferences/shared_preferences.dart';

import '../core/hotword_por_modo.dart';
import '../core/persona.dart';
import 'conjuntos_empacotados.dart';
import 'kws_bridge.dart';

/// Grava o conjunto de ativação do modo e manda o detector rearmar.
///
/// A troca de persona muda a palavra que acorda o assistente. Se o conjunto não
/// for regravado e o detector não religar, o ULTRON continua acordando com
/// "Jarvis" (ou fica surdo). Este serviço fecha esse laço: escreve as linhas do
/// modo em vigor, garante a chave da persona e pede `aplicarHotword`.
///
/// Honestidade: sem ponte (desktop/teste) ou com o detector parado, devolve o
/// que conseguiu — gravar é uma coisa, rearmar é outra, e as duas são ditas.
class HotwordModoService {
  HotwordModoService({
    KwsGateway? gateway,
    Future<SharedPreferences> Function()? prefs,
    Set<String>? idsJarvis,
    ConjuntosEmpacotados? conjuntos,
  })  : _gateway = gateway ?? JarvisKwsBridge(),
        _prefs = prefs ?? SharedPreferences.getInstance,
        _idsJarvis = idsJarvis,
        _conjuntos = conjuntos ?? ConjuntosEmpacotados.instancia;

  final KwsGateway _gateway;
  final Future<SharedPreferences> Function() _prefs;
  final Set<String>? _idsJarvis;
  final ConjuntosEmpacotados _conjuntos;

  /// Grava o conjunto da persona em vigor e a chave do modo.
  ///
  /// Devolve `true` quando as linhas e a persona ficaram gravadas. No ULTRON,
  /// as linhas próprias vão para `jarvis.hotword.linhas.ultron`; o conjunto do
  /// JARVIS não é apagado, para a volta ser imediata.
  Future<bool> gravar(Persona persona) async {
    try {
      final prefs = await _prefs();
      // O arquivo empacotado manda; sem ele, o conjunto fixo do núcleo evita
      // deixar o detector surdo por causa de um asset faltando.
      final empacotadas = await _conjuntos.linhasDe(persona);
      final linhas = empacotadas.isNotEmpty
          ? empacotadas
          : HotwordDoModo.conjunto(persona).linhas;
      if (linhas.isEmpty) return false;
      await prefs.setString(
          HotwordDoModo.chaveLinhasDe(persona), linhas.join('\n'));
      await prefs.setString(HotwordDoModo.chaveDaPersona, persona.name);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Pede ao Android para religar o detector com o conjunto gravado.
  Future<bool> rearmar() async {
    try {
      await _gateway.aplicarHotword();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Caminho completo de uma troca: grava o conjunto e rearma.
  ///
  /// Devolve `(gravou, rearmou)` — quem chama pode dizer a verdade quando uma
  /// das duas partes falhou, em vez de prometer uma escuta que não existe.
  Future<({bool gravou, bool rearmou})> aplicar({Persona? persona}) async {
    final atual = persona ?? PersonaAtiva.atual;
    final gravou = await gravar(atual);
    if (!gravou) return (gravou: false, rearmou: false);
    final rearmou = await rearmar();
    return (gravou: true, rearmou: rearmou);
  }

  /// O conjunto do ULTRON já foi gravado neste aparelho?
  ///
  /// Sem gravação, o detector cai para o conjunto do JARVIS. Falha de
  /// preferência devolve `false`: melhor a tela avisar do possível do que
  /// prometer uma escuta que não foi confirmada.
  Future<bool> conjuntoUltronGravado() async {
    try {
      final prefs = await _prefs();
      final linhas = prefs.getString(HotwordDoModo.chaveLinhasUltron);
      if (linhas != null && linhas.trim().isNotEmpty) return true;
      // O conjunto empacotado já está no APK: o motor não cai para o JARVIS
      // mesmo antes da primeira gravação.
      return await _conjuntos.existe(Persona.ultron);
    } catch (_) {
      return false;
    }
  }

  /// Conjunto do modo em vigor, para a tela de ativação.
  ConjuntoDeAtivacao conjuntoAtual({Persona? persona}) =>
      HotwordDoModo.conjunto(persona ?? PersonaAtiva.atual);

  /// Ids do JARVIS usados nas linhas armadas (padrão quando não informado).
  Set<String> get idsJarvis => _idsJarvis ?? const <String>{};
}
