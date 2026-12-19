import 'package:shared_preferences/shared_preferences.dart';

import '../core/hotword_portugues.dart';
import '../core/hotword_ultron.dart';
import '../core/persona.dart';

/// Quais frases acordam o JARVIS, escolhidas pela pessoa.
///
/// É preferência, não segredo: fica nas preferências do app, sem cofre. Além
/// dos identificadores, gravamos as linhas tokenizadas em
/// [chaveHotwordLinhas] porque o serviço Android, com o app fechado, não tem
/// Flutter para consultar a tabela — ele lê essa chave direto de
/// `FlutterSharedPreferences` (prefixo `flutter.`).
abstract interface class PreferenciasHotword {
  Future<Set<String>> carregar();
  Future<Set<String>> gravar(Set<String> ids);
  Future<Set<String>> restaurarPadrao();
}

const chaveHotwordAtivos = 'jarvis.hotword.ativos';
const chaveHotwordLinhas = 'jarvis.hotword.linhas';
const chaveHotwordAtivosUltron = 'jarvis.hotword.ativos.ultron';
const chaveHotwordLinhasUltron = 'jarvis.hotword.linhas.ultron';
const chaveHotwordVersaoUltron = 'jarvis.hotword.versao.ultron';

/// Versão da tabela de fábrica do ULTRON gravada no aparelho.
///
/// A 2 acrescentou “Autron”/“Outron” (sem o L) e as frases de tratamento com
/// elas. Quem já tinha a lista antiga recebe só as frases novas, sem perder
/// as escolhas que fez.
const versaoHotwordUltron = '2';

/// Frases novas da versão 2 da tabela do ULTRON.
const novosPadraoUltronVersao2 = <String>{
  'autron',
  'outron',
  'ei-autron',
  'ola-autron',
};

class HotwordStore implements PreferenciasHotword {
  HotwordStore({this.persona = Persona.jarvis});

  /// Persona do conjunto: JARVIS ou ULTRON. Escolhe as chaves e o padrão.
  final Persona persona;

  bool get _ultron => persona == Persona.ultron;

  String get _chaveAtivos =>
      _ultron ? chaveHotwordAtivosUltron : chaveHotwordAtivos;
  String get _chaveLinhas =>
      _ultron ? chaveHotwordLinhasUltron : chaveHotwordLinhas;

  Set<String> get _padrao =>
      _ultron ? HotwordUltron.idsPadrao : HotwordPortugues.idsPadrao;

  Set<String> _seguras(Iterable<String> ids) =>
      _ultron ? HotwordUltron.seguras(ids) : HotwordPortugues.seguras(ids);

  List<String> _linhas(Set<String> ids) =>
      _ultron ? HotwordUltron.linhas(ids) : HotwordPortugues.linhas(ids);

  @override
  Future<Set<String>> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = prefs.getStringList(_chaveAtivos);
      if (ids == null) return _padrao;
      final seguras = _seguras(ids);
      // Lista vazia significa “voltar ao conjunto dos assets” no motor; a tela
      // não deixa chegar a zero. Valor que não reconhecemos nenhum
      // identificador também cai no padrão, para nunca deixar a escuta muda.
      if (seguras.isEmpty) return _padrao;
      return seguras;
    } catch (_) {
      return _padrao;
    }
  }

  @override
  Future<Set<String>> gravar(Set<String> ids) async {
    final seguras = _seguras(ids);
    final prefs = await SharedPreferences.getInstance();
    final linhas = _linhas(seguras);
    await prefs.setStringList(_chaveAtivos, seguras.toList()..sort());
    // Linhas vazias precisam apagar a chave: o motor volta ao keywords.txt dos
    // assets quando não recebe nada.
    if (linhas.isEmpty) {
      await prefs.remove(_chaveLinhas);
    } else {
      await prefs.setString(_chaveLinhas, linhas.join('\n'));
    }
    return seguras;
  }

  @override
  Future<Set<String>> restaurarPadrao() => gravar(_padrao);

  /// Garante que as linhas do conjunto atual existam no aparelho.
  ///
  /// O serviço Android lê as linhas direto das preferências, inclusive com o
  /// app fechado. Sem esta gravação inicial, trocar para o ULTRON deixava a
  /// chave dele vazia e o detector continuava com as frases do JARVIS.
  Future<Set<String>> garantirGravado() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var ids = await carregar();
      // Tabela antiga do ULTRON: acrescenta as frases novas de fábrica uma vez
      // e regrava as linhas, para o serviço Android ouvir “Autron” sem a
      // pessoa precisar mexer na tela.
      if (_ultron &&
          prefs.getString(chaveHotwordVersaoUltron) != versaoHotwordUltron) {
        final existia = prefs.getStringList(_chaveAtivos) != null;
        if (existia) {
          ids = _seguras({...ids, ...novosPadraoUltronVersao2});
        }
        final gravadas = await gravar(ids);
        await prefs.setString(chaveHotwordVersaoUltron, versaoHotwordUltron);
        return gravadas;
      }
      // Regrava quando a chave ainda não existe ou quando as linhas gravadas
      // não são as da tabela atual: uma versão antiga deixou linhas com token
      // inexistente (ou sem as variações novas), e o motor descartaria tudo.
      if (prefs.getString(_chaveLinhas) != _linhas(ids).join('\n')) {
        return await gravar(ids);
      }
      return ids;
    } catch (_) {
      // Sem preferências, a tela ainda grava quando a pessoa mexer.
      return carregar();
    }
  }
}

/// Loja do conjunto do ULTRON (mesmo padrão, chaves próprias).
class HotwordStoreUltron extends HotwordStore {
  HotwordStoreUltron() : super(persona: Persona.ultron);
}
