import 'package:shared_preferences/shared_preferences.dart';

import '../core/memoria_conversa.dart';

/// Memória das conversas, no aparelho.
///
/// `shared_preferences` é o mesmo armazenamento das notas: nada sai do celular
/// e nada vai para a nuvem. A poda (idade e limite) acontece na leitura e na
/// escrita, então a memória não cresce para sempre nem lembra de ano passado.
class MemoriaConversaStore {
  MemoriaConversaStore(this._prefs);

  static const chave = 'jarvis.conversa.v1';

  final SharedPreferences _prefs;

  static Future<MemoriaConversaStore> abrir() async =>
      MemoriaConversaStore(await SharedPreferences.getInstance());

  /// Trocas vivas, da mais recente para a mais antiga.
  List<TrocaDeConversa> listar({DateTime? agora}) {
    final trocas = podarTrocas(trocasDeJson(_prefs.getString(chave)),
        agora: agora);
    trocas.sort((a, b) => b.em.compareTo(a.em));
    return trocas;
  }

  /// Guarda a troca. A mesma pergunta repetida no mesmo minuto não duplica.
  Future<bool> registrar({
    required String pergunta,
    required String resposta,
    DateTime? em,
  }) async {
    final textoPergunta = pergunta.trim();
    final textoResposta = resposta.trim();
    if (textoPergunta.isEmpty && textoResposta.isEmpty) return false;
    final troca = TrocaDeConversa(
      em: em ?? DateTime.now(),
      pergunta: textoPergunta,
      resposta: textoResposta,
    );
    final trocas = podarTrocas(
      trocasDeJson(_prefs.getString(chave)),
      agora: troca.em,
    ).where((t) => t.id != troca.id).toList()
      ..insert(0, troca);
    return _gravar(podarTrocas(trocas, agora: troca.em));
  }

  /// Bloco de contexto para o provedor; vazio quando não há assunto em comum.
  String contexto(String consulta, {int orcamento = 1200}) =>
      contextoDeConversa(listar(), consulta, orcamento: orcamento);

  /// Apaga o que o pedido atinge e devolve quantas saíram.
  Future<int> esquecer(String pedido, {DateTime? agora}) async {
    final agora2 = agora ?? DateTime.now();
    final trocas = listar(agora: agora2);
    final alvo = trocasAEsquecer(trocas, pedido, agora: agora2)
        .map((t) => t.id)
        .toSet();
    if (alvo.isEmpty) return 0;
    final restantes = trocas.where((t) => !alvo.contains(t.id)).toList();
    await _gravar(restantes);
    return alvo.length;
  }

  Future<void> limpar() => _prefs.remove(chave);

  Future<bool> _gravar(List<TrocaDeConversa> trocas) =>
      _prefs.setString(chave, jsonDeTrocas(trocas));
}
