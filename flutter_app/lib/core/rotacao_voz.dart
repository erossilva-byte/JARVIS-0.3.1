/// Duas chaves de voz, duas cotas — e nenhuma delas vaza para a tela.
///
/// O roteiro da Fase 5 pede o modelo do ULTRON: uma chave **principal**
/// (`vozExterna`) e uma **secundária** (`vozExternaUltron`). Se a secundária
/// estiver vazia, o ULTRON usa a principal e economiza chave; se estiver
/// preenchida, cada persona tem a sua cota. Em erro de cota (402/429) o app
/// tenta a outra chave **antes** de cair para a voz do aparelho, e relata qual
/// foi usada.
///
/// Aqui só mora a regra: ordem de tentativa, quando pular para a próxima e a
/// chave do cache. Quem lê o cofre e fala com a rede é
/// `services/voz_externa_service.dart`.
library;

import 'persona.dart';

/// Quais chaves existem no cofre, sem carregar o valor delas.
class ChavesDeVoz {
  const ChavesDeVoz({this.principal = false, this.secundaria = false});

  /// Nome da chave principal no armazenamento seguro.
  static const String nomePrincipal = 'vozExterna';

  /// Nome da chave secundária (ULTRON) no armazenamento seguro.
  static const String nomeSecundaria = 'vozExternaUltron';

  final bool principal;
  final bool secundaria;

  bool get alguma => principal || secundaria;

  /// Ordem de tentativa para a persona.
  ///
  /// O ULTRON tenta a própria chave primeiro e a principal depois; o JARVIS
  /// não herda a chave do ULTRON — a cota dele é dele.
  List<String> ordem(Persona persona) {
    if (persona == Persona.jarvis) {
      return principal ? const [nomePrincipal] : const [];
    }
    return [
      if (secundaria) nomeSecundaria,
      if (principal) nomePrincipal,
    ];
  }

  bool temChavePara(Persona persona) => ordem(persona).isNotEmpty;

  /// Rótulo legível para o relatório da tela.
  static String rotulo(String chave) {
    if (chave == RotacaoDeVoz.cache) return 'cache da persona';
    if (chave == nomeSecundaria) return 'chave secundária (ULTRON)';
    if (chave == nomePrincipal) return 'chave principal';
    return chave;
  }
}

/// Tentativas de chave numa única frase, na ordem, com o motivo de cada pulo.
///
/// Uma instância vale para uma geração de áudio: começa na primeira chave e só
/// avança quando o serviço responde erro de cota.
class RotacaoDeVoz {
  RotacaoDeVoz({
    required this.chaves,
    required this.persona,
  });

  final ChavesDeVoz chaves;
  final Persona persona;

  /// Identifica um áudio que veio do cache, sem chave nova na rede.
  static const String cache = 'cache';

  int _indice = 0;

  List<String> get ordem => chaves.ordem(persona);

  /// Chave a tentar agora; `null` quando todas já foram tentadas.
  String? get chaveAtual => _indice < ordem.length ? ordem[_indice] : null;

  bool get esgotou => chaveAtual == null;

  /// Quantas tentativas já foram feitas.
  int get tentativas => _indice;

  /// Quantas ainda restam (incluindo a atual).
  int get restantes => (ordem.length - _indice).clamp(0, ordem.length);

  /// Pula para a próxima chave. Devolve `true` se ainda há alguma para tentar.
  bool proxima() {
    if (_indice < ordem.length) _indice++;
    return !esgotou;
  }

  void reiniciar() => _indice = 0;

  /// 402 (pagamento/cota) e 429 (limite) justificam trocar de chave; 401/403
  /// são credencial errada e não melhoram na outra chave.
  static bool erroDeCota(int status) => status == 402 || status == 429;

  /// Frase honesta de qual chave falou, para a tela poder dizer.
  String relatorio(String chave) {
    final tentativa = ordem.indexOf(chave) + 1;
    if (tentativa <= 0) return 'A voz externa não usou chave.';
    final qual = ChavesDeVoz.rotulo(chave);
    if (tentativa == 1) return 'A voz externa falou com a $qual.';
    return 'A voz externa falou com a $qual depois de ${tentativa - 1} '
        'tentativa(s) sem cota.';
  }
}

/// Chave de cache por persona, ID e texto.
///
/// O cache já era por ID; incluir a persona impede que a mesma frase dita ao
/// JARVIS volte com a voz do ULTRON quando os IDs forem iguais (ULTRON sem ID
/// próprio usa o principal).
String chaveDeCacheDaFala({
  required Persona persona,
  required String idVoz,
  required String texto,
}) =>
    '${persona.name}|$idVoz|$texto';
