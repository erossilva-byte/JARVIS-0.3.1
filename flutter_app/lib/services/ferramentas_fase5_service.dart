import '../core/briefing.dart';
import '../core/ferramentas_fase5.dart';
import 'briefing_service.dart';

/// Executa os comandos de voz do briefing (Fase 5).
///
/// “Resumo do dia” gera e fala o resumo agora; “desligar aviso de e-mail”
/// desliga só a seção pedida; “silenciar os avisos hoje” silencia até a
/// meia-noite seguinte. Tudo é reversível em Ajustes ▸ Avisar ao abrir.
class FerramentasFase5Service {
  FerramentasFase5Service({BriefingService? briefing})
      : _briefing = briefing ?? BriefingService();

  final BriefingService _briefing;

  Future<String> executar(ComandoFase5 comando) async {
    switch (comando.ferramenta) {
      case FerramentaFase5.resumoDoDia:
        final resultado = await _briefing.gerar(forcar: true);
        final briefing = resultado.briefing;
        if (briefing == null) {
          return 'Não consegui montar o resumo do dia agora.';
        }
        return falaCurta(briefing);
      case FerramentaFase5.desligarAvisoEmail:
        final secao = comando.secao ?? SecaoBriefing.emails;
        final atual = await _briefing.config();
        if (!atual.secaoAtiva(secao)) {
          return 'O aviso de ${secao.rotulo.toLowerCase()} já estava desligado.';
        }
        await _briefing.desligarSecao(secao);
        return 'Pronto: o aviso de ${secao.rotulo.toLowerCase()} do briefing '
            'ficou desligado. As outras seções continuam ligadas. Dá para '
            'religar em Ajustes ▸ Avisar ao abrir.';
      case FerramentaFase5.silenciarHoje:
        await _briefing.silenciarHoje();
        return 'Pronto: silenciei o aviso do briefing pelo resto de hoje.';
    }
  }

  /// Atalho de texto: interpreta e executa quando reconhecer o comando.
  Future<String?> executarTexto(String texto) async {
    final comando = interpretarComandoFase5(texto);
    if (comando == null) return null;
    return executar(comando);
  }

  /// `true` quando o texto é um comando da Fase 5.
  static bool reconhece(String texto) =>
      interpretarComandoFase5(texto) != null;
}
