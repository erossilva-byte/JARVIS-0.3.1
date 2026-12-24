/// Serviço do laço de agente (bloco 7B da Fase 7).
///
/// É a casca do laço puro (`core/laco_agente.dart`) no app: liga o provedor
/// de IA como planejador e o executor único do bloco 7A como quem age. O
/// provedor é chamado **só** para decidir o próximo passo, com a lista fechada
/// de ferramentas do registro; toda ação volta como [ReciboFerramenta].
///
/// Sem provedor configurado, o laço não inventa passo: bloqueia com aviso
/// honesto. Conclusão só com recibo `ok` de todas as ações.
library;

import '../core/ferramentas.dart';
import '../core/laco_agente.dart';
import '../core/roteador.dart';
import 'executor_ferramentas.dart';

/// Quem responde ao planejamento: recebe as mensagens e devolve o texto do
/// provedor (que deve conter um JSON de ação ou de conclusão).
typedef RespondedorDoPlanejador = Future<String> Function(
    List<Map<String, String>> mensagens);

/// Quem executa a chamada escolhida e devolve o recibo.
typedef ExecutorDeChamada = Future<ReciboFerramenta> Function(
    ChamadaFerramenta chamada);

/// Resultado final do laço: estado completo, recibo e frase para a conversa.
class ResultadoAgente {
  const ResultadoAgente({
    required this.estado,
    required this.concluido,
    required this.mensagem,
  });

  final EstadoAgente estado;
  final bool concluido;
  final String mensagem;

  List<ReciboFerramenta> get recibos => estado.recibos;

  int get acoes => estado.acoes;

  /// Recibo da última ação executada, se houver.
  ReciboFerramenta? get reciboFinal => estado.ultimoRecibo;
}

class AgenteService {
  AgenteService({
    this.responder,
    ExecutorDeChamada? executar,
    LimiteDoLaco? limite,
    HistoricoDeRecibos? recibos,
    List<FerramentaRegistro>? ferramentas,
  })  : _executar = executar ?? executarComRoteador,
        limite = limite ?? const LimiteDoLaco(),
        recibos = recibos ?? HistoricoDeRecibos(),
        _ferramentas = ferramentas ?? catalogoFerramentas();

  /// Planejador por provedor de IA; nulo bloqueia com aviso honesto.
  final RespondedorDoPlanejador? responder;

  final ExecutorDeChamada _executar;
  final LimiteDoLaco limite;
  final HistoricoDeRecibos recibos;
  final List<FerramentaRegistro> _ferramentas;

  /// Executor padrão: usa o roteador único e o executor do bloco 7A quando a
  /// chamada corresponde a uma rota reconhecida no pedido; fora disso, devolve
  /// recibo de falha — nada é inventado.
  static Future<ReciboFerramenta> executarComRoteador(
      ChamadaFerramenta chamada) async {
    final rota = decidirRota(chamada.textoOriginal);
    if (rota != null && rota.ferramenta.id == chamada.ferramenta) {
      final resultado = await ExecutorFerramentas().executar(rota);
      return resultado.recibo;
    }
    final erro = validarChamada(chamada);
    if (erro != null) return reciboDeFalha(chamada, motivo: erro);
    return reciboDeFalha(
      chamada,
      motivo: 'a ferramenta ${chamada.ferramenta} não tem rota reconhecida '
          'neste pedido; nada foi executado',
    );
  }

  /// Roda o laço até concluir ou bloquear e guarda os recibos no histórico.
  /// Não lança por falha do provedor ou da ferramenta: isso vira bloqueio.
  Future<ResultadoAgente> executar(String pedido) async {
    final resultado = await executarLacoDeAgente(
      pedido: pedido,
      responder: responder,
      executar: _executar,
      limite: limite,
      ferramentas: _ferramentas,
    );
    for (final recibo in resultado.recibos) {
      recibos.adicionar(recibo);
    }
    return ResultadoAgente(
      estado: resultado.estado,
      concluido: resultado.concluido,
      mensagem: resultado.mensagem,
    );
  }
}
