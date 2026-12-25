import 'package:shared_preferences/shared_preferences.dart';

import '../core/aprender_tarefa.dart';
import '../core/aprendizado_erros.dart';
import 'habilidades_service.dart';

/// Guarda no aparelho o caderno de erros e as regras ensinadas pelo usuário.
///
/// O conteúdo é pequeno (só ação, causa e correção; sem telefone, caminho ou
/// texto de mensagem) e fica em `SharedPreferences`. Falha de armazenamento
/// nunca derruba a conversa: devolve caderno vazio e segue.
class AprendizadoService {
  AprendizadoService._();

  static const chaveCaderno = 'jarvis.aprendizado.erros.v1';

  static Future<CadernoDeErros> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return CadernoDeErros.deJson(prefs.getString(chaveCaderno) ?? '');
    } catch (_) {
      return CadernoDeErros();
    }
  }

  static Future<void> salvar(CadernoDeErros caderno) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chaveCaderno, caderno.paraJson());
    } catch (_) {
      // Sem armazenamento, a lição vale só para esta sessão: nada quebra.
    }
  }

  /// Registra o resultado de uma ação local: falha vira lição; sucesso marca a
  /// lição ativa daquela ação como superada.
  static Future<void> registrarResultado({
    required String acao,
    required bool ok,
    String mensagem = '',
  }) async {
    final nome = acao.trim();
    if (nome.isEmpty) return;
    final caderno = await carregar();
    if (ok) {
      caderno.registrarSucesso(acao: nome);
    } else {
      caderno.registrar(
        acao: nome,
        causa: mensagem.trim().isEmpty ? 'falhou sem detalhe' : mensagem,
      );
    }
    await salvar(caderno);
  }

  /// Guarda uma regra explícita (“quando eu pedir X, faça Y”).
  static Future<({CadernoDeErros caderno, RegraAprendida regra})>
      registrarCorrecao(CorrecaoAprendida correcao) async {
    final caderno = await carregar();
    final regra = caderno.registrarRegra(correcao.regra);
    await salvar(caderno);
    return (caderno: caderno, regra: regra);
  }

  /// Bloco curto de lições e regras para o prompt; vazio quando não há nada.
  static Future<String> blocoParaPrompt() async =>
      (await carregar()).blocoParaPrompt();
}

/// Resultado de aprender, listar ou esquecer tarefa pelo chat.
class ResultadoAprenderTarefa {
  const ResultadoAprenderTarefa({
    required this.ok,
    required this.mensagem,
    required this.acao,
  });

  final bool ok;
  final String mensagem;
  final String acao;
}

/// Atende no chat “aprenda a tarefa X: …”, “quais tarefas você aprendeu” e
/// “esqueça a tarefa X”. Devolve `null` quando a frase é outra coisa.
class AprenderTarefaService {
  AprenderTarefaService._();

  static Future<ResultadoAprenderTarefa?> executar(
    String texto, {
    HabilidadesService habilidades = const HabilidadesService(),
  }) async {
    final pedido = pedidoDeAprenderTarefa(texto);
    if (pedido != null) {
      final gravado = await habilidades.salvarAprendida(
          pedido.arquivo, markdownDaTarefa(pedido));
      if (!gravado.ok) {
        return ResultadoAprenderTarefa(
            ok: false, mensagem: gravado.mensagem, acao: pedido.resumo);
      }
      return ResultadoAprenderTarefa(
        ok: true,
        acao: pedido.resumo,
        mensagem: 'Tarefa aprendida: "${pedido.nome}" com '
            '${pedido.passos.length} passo${pedido.passos.length == 1 ? '' : 's'}. '
            'Para usá-la, fale o nome dela na conversa. Para apagar, diga '
            '“esqueça a tarefa ${pedido.nome}”. '
            '${gravado.mensagem}',
      );
    }
    final esquecer = pedidoDeEsquecerTarefa(texto);
    if (esquecer != null) {
      final apagado = await habilidades.removerAprendida(esquecer.arquivo);
      return ResultadoAprenderTarefa(
        ok: apagado.ok,
        mensagem: apagado.ok
            ? 'Tarefa esquecida: "${esquecer.nome}". ${apagado.mensagem}'
            : apagado.mensagem,
        acao: esquecer.resumo,
      );
    }
    if (pedidoDeListarTarefas(texto)) {
      final lidas = await habilidades.aprendidas();
      final nomes = lidas.map((h) => h.nome).toList(growable: false);
      return ResultadoAprenderTarefa(
        ok: true,
        mensagem: respostaListaTarefas(nomes),
        acao: 'listar tarefas aprendidas',
      );
    }
    return null;
  }
}
