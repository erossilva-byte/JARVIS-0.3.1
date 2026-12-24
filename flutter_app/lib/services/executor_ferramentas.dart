/// Executor único de ferramentas (bloco 7A da Fase 7).
///
/// Recebe a rota decidida por `core/roteador.dart`, valida a chamada contra o
/// registro de `core/ferramentas.dart`, chama o serviço da família e sempre
/// fecha com um [ReciboFerramenta]: sucesso só com evidência, falha com motivo
/// e pedido de confirmação quando o risco exige.
///
/// As rotas das Fases 4 e 5 são executadas aqui mesmo (pelos serviços que já
/// existiam). As demais rotas só são executadas por um callback injetado; sem
/// ele, o recibo diz que nada foi executado — nunca inventa sucesso.
library;

import '../core/ferramentas.dart';
import '../core/ferramentas_fase4.dart';
import '../core/ferramentas_fase5.dart';
import '../core/roteador.dart';
import '../core/sandbox_codigo.dart';
import '../core/web_busca.dart';
import 'ferramentas_fase4_service.dart';
import 'ferramentas_fase5_service.dart';
import 'sandbox_codigo_service.dart';
import 'web_busca_service.dart';

/// Resultado de uma chamada de ferramenta: recibo + frase para a tela.
class ResultadoFerramenta {
  const ResultadoFerramenta({required this.recibo, required this.mensagem});

  final ReciboFerramenta recibo;
  final String mensagem;

  bool get ok => recibo.ok;

  bool get pendenteDeConfirmacao => recibo.pendenteDeConfirmacao;
}

/// Resposta de uma rota executada por callback (tela ou serviço do aparelho).
typedef RespostaDeRota = ({bool ok, String mensagem});

class ExecutorFerramentas {
  ExecutorFerramentas({
    FerramentasFase4Service? fase4,
    FerramentasFase5Service? fase5,
    this.executarRota,
    HistoricoDeRecibos? recibos,
    Map<String, FerramentaRegistro>? registro,
  })  : _fase4 = fase4 ?? FerramentasFase4Service(),
        _fase5 = fase5 ?? FerramentasFase5Service(),
        recibos = recibos ?? HistoricoDeRecibos(),
        _registro = registro ?? registroPadrao;

  final FerramentasFase4Service _fase4;
  final FerramentasFase5Service _fase5;
  final Map<String, FerramentaRegistro> _registro;

  /// Quem executa as rotas que não são das Fases 4/5 (tela, app, palco...).
  final Future<RespostaDeRota> Function(RotaRoteador rota)? executarRota;

  /// Últimos recibos, incluindo os de falha e os de confirmação pendente.
  final HistoricoDeRecibos recibos;

  ResultadoFerramenta _de(ReciboFerramenta recibo) {
    recibos.adicionar(recibo);
    return ResultadoFerramenta(recibo: recibo, mensagem: recibo.motivo);
  }

  Future<ResultadoFerramenta> _falha(
    ChamadaFerramenta chamada,
    String motivo, {
    DateTime? agora,
  }) async =>
      _de(reciboDeFalha(chamada, motivo: motivo, quando: agora));

  String _perguntaDeConfirmacao(RotaRoteador rota) {
    final comando = rota.comando;
    if (comando is ComandoFase4) return confirmacaoDaFerramenta(comando);
    if (comando is ComandoFase5) return confirmacaoDaFerramenta5(comando);
    return 'Confirmar ${rota.ferramenta.nome}?';
  }

  /// Executa a rota e devolve o recibo. Ação que pede confirmação só roda com
  /// [confirmado] verdadeiro; sem isso devolve recibo pendente.
  Future<ResultadoFerramenta> executar(
    RotaRoteador rota, {
    bool confirmado = false,
    DateTime? agora,
  }) async {
    final chamada = rota.chamada;
    final erro = validarChamada(chamada, registro: _registro);
    if (erro != null) return _falha(chamada, erro, agora: agora);

    if (rota.exigeConfirmacao && !confirmado) {
      return _de(reciboPendente(
        chamada,
        pergunta: _perguntaDeConfirmacao(rota),
        quando: agora,
      ));
    }

    try {
      switch (rota.origem) {
        case OrigemRota.fase4:
          final comando = rota.comando;
          if (comando is! ComandoFase4) {
            return _falha(chamada, 'comando da Fase 4 ausente na rota',
                agora: agora);
          }
          final resposta =
              await _fase4.executar(comando, confirmado: confirmado);
          if (!resposta.ok) {
            return _falha(
              chamada,
              resposta.erro.isEmpty
                  ? 'não deu para concluir ${comando.ferramenta.id}'
                  : resposta.erro,
              agora: agora,
            );
          }
          final dados = resposta.dados;
          if (dados is Map && dados['pendenteDeConfirmacao'] == true) {
            final pergunta = (dados['pergunta'] ?? '').toString();
            return _de(reciboPendente(
              chamada,
              pergunta: pergunta.isEmpty
                  ? 'Confirma a ação?'
                  : pergunta,
              quando: agora,
            ));
          }
          final frase = FerramentasFase4Service.fraseDaResposta(
              comando.ferramenta, resposta);
          if (frase.trim().isEmpty) {
            return _falha(chamada, 'a ferramenta não devolveu resultado',
                agora: agora);
          }
          return _de(reciboDeSucesso(
            chamada,
            evidencia: frase,
            dados: {'ferramenta': comando.ferramenta.id},
            quando: agora,
          ));

        case OrigemRota.fase5:
          final comando = rota.comando;
          if (comando is! ComandoFase5) {
            return _falha(chamada, 'comando da Fase 5 ausente na rota',
                agora: agora);
          }
          final mensagem = await _fase5.executar(comando);
          if (mensagem.trim().isEmpty) {
            return _falha(chamada, 'o briefing não devolveu resposta',
                agora: agora);
          }
          return _de(reciboDeSucesso(
            chamada,
            evidencia: mensagem,
            dados: {'ferramenta': comando.ferramenta.id},
            quando: agora,
          ));

        case OrigemRota.web:
          final consulta = (rota.parametros['consulta'] ?? '').toString();
          try {
            final fontes = await WebBuscaService().buscar(consulta);
            final resumo = montarResumoComFontes(consulta, fontes);
            if (fontes.isEmpty || resumo.trim().isEmpty) {
              return _falha(chamada, 'a busca web não trouxe fonte citável',
                  agora: agora);
            }
            return _de(reciboDeSucesso(
              chamada,
              evidencia: resumo,
              dados: {'fontes': fontes.length, 'consulta': consulta},
              quando: agora,
            ));
          } on WebBuscaException catch (erro) {
            return _falha(chamada, erro.message, agora: agora);
          }

        case OrigemRota.codigo:
          final linguagem = linguagemSandboxDe(
              (rota.parametros['linguagem'] ?? '').toString());
          final codigo = (rota.parametros['codigo'] ?? '').toString();
          if (linguagem == null) {
            return _falha(chamada, 'linguagem de sandbox desconhecida',
                agora: agora);
          }
          final resultado = await SandboxCodigoService.delegarDoAparelho(
              PedidoSandbox(linguagem: linguagem, codigo: codigo));
          if (!resultado.ok) {
            return _falha(
              chamada,
              resultado.erro.isEmpty
                  ? 'o sandbox não devolveu prova do que rodou'
                  : resultado.erro,
              agora: agora,
            );
          }
          final prova = resultado.evidencia;
          if (prova.trim().isEmpty) {
            return _falha(
              chamada,
              'o sandbox não devolveu saída nem registro de término',
              agora: agora,
            );
          }
          return _de(reciboDeSucesso(
            chamada,
            evidencia: prova,
            dados: {
              'linguagem': linguagem.id,
              'ms': resultado.ms,
              'codigoSaida': resultado.codigoSaida,
            },
            quando: agora,
          ));

        default:
          final executar = executarRota;
          if (executar == null) {
            return _falha(
              chamada,
              'a rota ${rota.origem.chave} ainda não é executada por este '
              'executor; nada foi feito',
              agora: agora,
            );
          }
          final resposta = await executar(rota);
          if (!resposta.ok) {
            return _falha(
              chamada,
              resposta.mensagem.isEmpty
                  ? 'a rota ${rota.origem.chave} não foi concluída'
                  : resposta.mensagem,
              agora: agora,
            );
          }
          if (resposta.mensagem.trim().isEmpty) {
            return _falha(chamada, 'a rota não devolveu resultado',
                agora: agora);
          }
          return _de(reciboDeSucesso(
            chamada,
            evidencia: resposta.mensagem,
            dados: {'ferramenta': rota.ferramenta.id},
            quando: agora,
          ));
      }
    } catch (erro) {
      return _falha(
        chamada,
        'não foi possível executar ${rota.ferramenta.id} '
        '(${erro.runtimeType})',
        agora: agora,
      );
    }
  }

  /// Atalho de texto: decide a rota e executa quando houver uma.
  Future<ResultadoFerramenta?> executarTexto(
    String texto, {
    bool confirmado = false,
    DateTime? agora,
  }) async {
    final rota = decidirRota(texto);
    if (rota == null) return null;
    return executar(rota, confirmado: confirmado, agora: agora);
  }
}
