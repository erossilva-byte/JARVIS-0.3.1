import 'package:flutter/services.dart';

import '../core/gmail.dart';
import '../core/google_resposta.dart';

/// Acesso ao Gmail pela ponte nativa (Fase 4).
///
/// A trava de envio existe aqui e na ponte: `enviar` sem `confirmado: true`
/// devolve erro sem chamar o Android.
class GmailService {
  GmailService({MethodChannel? canal})
      : _canal = canal ?? const MethodChannel('com.jarvis.nova/google');

  final MethodChannel _canal;

  Future<RespostaGoogle> _executar(
    AcaoGmail acao,
    Map<String, Object?> args, {
    required bool confirmado,
  }) async {
    if (!podeExecutarGmail(acao, confirmado: confirmado)) {
      return const RespostaGoogle.erro(
        'confirmacao_obrigatoria',
        'Enviar e-mail exige confirmação explícita.',
      );
    }
    try {
      final dados = await _canal.invokeMapMethod<Object?, Object?>('gmail', {
        'acao': acao.name,
        'args': args,
      });
      if (dados == null) {
        return const RespostaGoogle.erro(
            CodigoGoogle.invalido, 'A ponte do Gmail não respondeu.');
      }
      return RespostaGoogle.deJson({
        for (final e in dados.entries) '${e.key}': e.value,
      });
    } on MissingPluginException {
      return const RespostaGoogle.erro(
          CodigoGoogle.naoConfigurado, 'Ponte do Gmail indisponível neste aparelho.');
    } on PlatformException catch (erro) {
      return RespostaGoogle.erro(
          CodigoGoogle.desconhecido,
          erro.message ?? 'Falha da ponte do Gmail.');
    }
  }

  Future<RespostaGoogle> listar({
    String consulta = ConsultaGmail.importantes,
    int limite = 5,
  }) =>
      _executar(AcaoGmail.listar, {'consulta': consulta, 'limite': limite},
          confirmado: false);

  Future<RespostaGoogle> buscar(String consulta, {int limite = 5}) =>
      _executar(AcaoGmail.buscar, {'consulta': consulta, 'limite': limite},
          confirmado: false);

  Future<RespostaGoogle> ler(String id) =>
      _executar(AcaoGmail.ler, {'id': id}, confirmado: false);

  Future<RespostaGoogle> criarRascunho({
    required String para,
    required String assunto,
    required String corpo,
    String threadId = '',
    String respostaA = '',
  }) =>
      _executar(
        AcaoGmail.criarRascunho,
        {
          'para': para,
          'assunto': assunto,
          'corpo': corpo,
          'threadId': threadId,
          'respostaA': respostaA,
        },
        confirmado: false,
      );

  /// Cria a resposta como rascunho (reversível) ligada à conversa original.
  Future<RespostaGoogle> responder({
    required String para,
    required String assunto,
    required String corpo,
    String threadId = '',
    String respostaA = '',
  }) =>
      _executar(
        AcaoGmail.responder,
        {
          'para': para,
          'assunto': assunto,
          'corpo': corpo,
          'threadId': threadId,
          'respostaA': respostaA,
        },
        confirmado: false,
      );

  /// Só envia com `confirmado == true`.
  Future<RespostaGoogle> enviar({
    required String para,
    required String assunto,
    required String corpo,
    bool confirmado = false,
    String threadId = '',
    String respostaA = '',
  }) =>
      _executar(
        AcaoGmail.enviar,
        {
          'para': para,
          'assunto': assunto,
          'corpo': corpo,
          'threadId': threadId,
          'respostaA': respostaA,
          'confirmado': confirmado,
        },
        confirmado: confirmado,
      );

  Future<RespostaGoogle> arquivar(String id) =>
      _executar(AcaoGmail.arquivar, {'id': id}, confirmado: false);

  Future<RespostaGoogle> etiquetar(String id, String rotulo) =>
      _executar(AcaoGmail.etiquetar, {'id': id, 'rotulo': rotulo},
          confirmado: false);

  Future<RespostaGoogle> marcarLido(String id) =>
      _executar(AcaoGmail.marcarLido, {'id': id}, confirmado: false);
}
