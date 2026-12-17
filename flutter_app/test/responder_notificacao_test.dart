import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/acoes_da_pilula.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/responder_notificacao.dart';
import 'package:jarvis_nova/services/acoes_da_pilula_service.dart';
import 'package:jarvis_nova/services/aparelho_service.dart';
import 'package:jarvis_nova/services/tarefas_da_voz.dart';

/// Aparelho falso: anota a resposta pedida e devolve o que o teste mandar.
class _AparelhoFalso extends AparelhoService {
  _AparelhoFalso({this.ok = true, this.mensagem = '', this.lanca = false});

  final bool ok;
  final String mensagem;
  final bool lanca;

  final respostas = <Map<String, Object?>>[];

  @override
  Future<ResultadoAparelho> responderNotificacao({
    required String texto,
    String chave = '',
    String? pacote,
  }) async {
    respostas.add({'texto': texto, 'chave': chave, 'pacote': pacote});
    if (lanca) {
      throw const AparelhoIndisponivel(
          'Este aparelho não tem a ponte do Jarvis para os recursos do Android.');
    }
    return ResultadoAparelho(
      ok: ok,
      mensagem: mensagem.isEmpty
          ? (ok
              ? 'Resposta enviada pelo campo da notificação de WhatsApp.'
              : 'Nenhuma mensagem com campo de resposta disponível agora.')
          : mensagem,
    );
  }
}

NotificacaoAparelho _notificacao(String app, String chave,
        {bool respondivel = true}) =>
    NotificacaoAparelho(
      app: app,
      titulo: app,
      texto: 'oi',
      hora: DateTime(2026, 12, 16, 10),
      chave: chave,
      pacote: app.toLowerCase(),
      respondivel: respondivel,
    );

void main() {
  group('voz: responder pela última notificação', () {
    test('“responde a última dizendo que…” envia o texto pela última', () async {
      final falso = _AparelhoFalso();
      final resposta = await TarefasDaVoz(aparelho: falso)
          .executar('responde a última dizendo que já vou');

      expect(resposta, isNotNull);
      expect(resposta!.ok, isTrue);
      expect(falso.respostas.single['texto'], 'já vou');
      expect(falso.respostas.single['chave'], '');
      expect(falso.respostas.single['pacote'], isNull);
      expect(resposta.mensagem, contains('Resposta enviada'));
    });

    test('app citado vira pacote na resposta', () async {
      final falso = _AparelhoFalso();
      final resposta = await TarefasDaVoz(aparelho: falso)
          .executar('responde a última no whatsapp dizendo que chego em 10');

      expect(resposta!.ok, isTrue);
      expect(falso.respostas.single['texto'], 'chego em 10');
      expect(falso.respostas.single['pacote'], 'com.whatsapp');
    });

    test('sem texto nada é enviado e a resposta pede o texto', () async {
      final falso = _AparelhoFalso();
      final resposta =
          await TarefasDaVoz(aparelho: falso).executar('responde a última');

      expect(resposta!.ok, isFalse);
      expect(resposta.mensagem, faltaTextoParaResponder);
      expect(falso.respostas, isEmpty);
    });

    test('recusa do Android vira a resposta dele, sem inventar sucesso',
        () async {
      final falso = _AparelhoFalso(
          ok: false,
          mensagem:
              'Nenhuma mensagem com campo de resposta disponível agora.');
      final resposta = await TarefasDaVoz(aparelho: falso)
          .executar('responde a última dizendo que já vou');

      expect(resposta!.ok, isFalse);
      expect(resposta.mensagem, contains('Nenhuma mensagem'));
    });

    test('sem ponte Android a falha diz o motivo', () async {
      final falso = _AparelhoFalso(lanca: true);
      final resposta = await TarefasDaVoz(aparelho: falso)
          .executar('responde a última dizendo que já vou');

      expect(resposta!.ok, isFalse);
      expect(resposta.mensagem, contains('não tem a ponte do Jarvis'));
    });
  });

  group('pílula: botão Responder', () {
    AcoesDaPilulaService servico({
      required Future<List<NotificacaoAparelho>> Function() ler,
      List<String>? faladas,
    }) =>
        AcoesDaPilulaService(
          executarComando: (_) async => null,
          executarTarefa: (_) async => null,
          falar: (texto) async {
            faladas?.add(texto);
            return true;
          },
          lerComandos: () async => null,
          lerMidia: () async => const ResultadoAparelho(ok: true, mensagem: ''),
          lerNotificacoes: ler,
        );

    test('com notificação respondível relata o app e fala a frase', () async {
      final faladas = <String>[];
      final resultado = await servico(
        ler: () async => [
          _notificacao('YouTube', 'v', respondivel: false),
          _notificacao('WhatsApp', 'w'),
        ],
        faladas: faladas,
      ).receber('responderUltima');

      expect(resultado!.tipo, TipoDeAcaoDaPilula.responderUltima);
      expect(resultado.ok, isTrue);
      expect(resultado.mensagem, contains('WhatsApp'));
      expect(resultado.mensagem, contains('Abri o aparelho'));
      expect(faladas.single, resultado.mensagem);
      expect(resultado.falou, isTrue);
    });

    test('sem notificação respondível diz a verdade e fala', () async {
      final faladas = <String>[];
      final resultado = await servico(
        ler: () async => [_notificacao('YouTube', 'v', respondivel: false)],
        faladas: faladas,
      ).receber('responderUltima');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, semNotificacaoParaResponder);
      expect(faladas.single, semNotificacaoParaResponder);
    });

    test('falha ao ler notificações vira frase honesta', () async {
      final resultado = await servico(
        ler: () async => throw Exception('sem canal'),
      ).receber('responderUltima');

      expect(resultado!.ok, isFalse);
      expect(resultado.mensagem, falhaAoLerNotificacoes);
    });
  });
}
