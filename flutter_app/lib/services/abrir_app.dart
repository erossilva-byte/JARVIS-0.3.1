import '../core/execucao.dart';
import '../core/pedido_app.dart';
import 'aparelho_service.dart';

/// Resultado de abrir um app já numa ação pedida por texto ou voz.
class ResultadoAppAcao {
  const ResultadoAppAcao({
    required this.ok,
    required this.mensagem,
    required this.acao,
    this.caminho = '',
  });

  final bool ok;
  final String mensagem;
  final String acao;

  /// Etapas cumpridas da abertura (preparar → … → relatar), com o ponto de
  /// parada quando falhou.
  final String caminho;
}

/// Abre o app de terceiro já na conversa, no rascunho, na busca ou na rota.
///
/// A regra de fala vem do núcleo puro ([pedidoAppComAcao]); aqui só se chama o
/// Android e se traduz a resposta. Devolve `null` quando o texto não é um
/// pedido deste tipo, para a conversa continuar o caminho dela.
class AbrirAppComAcao {
  AbrirAppComAcao._();

  static Future<ResultadoAppAcao?> executar(
    String texto, {
    AparelhoService? aparelho,
  }) async {
    final pedido = pedidoAppComAcao(texto);
    if (pedido == null) return null;
    final execucao = Execucao(
      PlanoDeExecucao.abrirApp(nome: pedido.app.rotulo, alvo: pedido.alvo),
      pedido: texto.trim(),
    )..concluir(Etapa.preparar);
    try {
      final resposta = await (aparelho ?? AparelhoService())
          .abrirComAcao(pedido);
      if (resposta.ok) {
        execucao.concluirTudo();
      } else {
        execucao.falharEm(resposta.mensagem.trim().isEmpty
            ? 'O Android não confirmou a abertura do ${pedido.app.rotulo}.'
            : resposta.mensagem);
      }
      return ResultadoAppAcao(
        ok: resposta.ok,
        mensagem: resposta.mensagem.trim().isEmpty
            ? 'O Android não confirmou a abertura do ${pedido.app.rotulo}.'
            : resposta.mensagem,
        acao: pedido.resumo,
        caminho: execucao.caminho,
      );
    } on AparelhoIndisponivel catch (erro) {
      execucao.falharEm(erro.mensagem);
      return ResultadoAppAcao(
        ok: false,
        mensagem: erro.mensagem,
        acao: pedido.resumo,
        caminho: execucao.caminho,
      );
    } catch (_) {
      execucao.falharEm('não foi possível abrir ${pedido.app.rotulo} agora');
      return ResultadoAppAcao(
        ok: false,
        acao: pedido.resumo,
        mensagem: 'Não foi possível abrir ${pedido.app.rotulo} agora.',
        caminho: execucao.caminho,
      );
    }
  }
}
