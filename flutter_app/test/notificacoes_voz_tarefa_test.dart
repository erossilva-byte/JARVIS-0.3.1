import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/resumo_tatico.dart';
import 'package:jarvis_nova/services/aparelho_service.dart';
import 'package:jarvis_nova/services/resumo_ia_service.dart';
import 'package:jarvis_nova/services/tarefas_da_voz.dart';

class FakeAparelho extends AparelhoService {
  FakeAparelho(this.lista, {this.acesso = true});

  final List<NotificacaoAparelho> lista;
  final bool acesso;
  String? textoEnviado;
  String? chaveUsada;
  int leituras = 0;

  @override
  Future<bool> temAcessoNotificacoes() async => acesso;

  @override
  Future<List<NotificacaoAparelho>> notificacoes({int limite = 30}) async {
    leituras++;
    return lista;
  }

  @override
  Future<ResultadoAparelho> responderNotificacao({
    required String texto,
    String chave = '',
    String? pacote,
  }) async {
    textoEnviado = texto;
    chaveUsada = chave;
    return ResultadoAparelho(
      ok: true,
      mensagem: 'Resposta enviada pelo campo da notificação do $pacote.',
    );
  }
}

NotificacaoAparelho _msg(
  String app,
  String titulo,
  String texto, {
  bool responde = true,
  String chave = '',
}) =>
    NotificacaoAparelho(
      app: app,
      titulo: titulo,
      texto: texto,
      hora: DateTime(2026, 12, 6, 10, 30),
      pacote: 'pacote.${app.toLowerCase()}',
      chave: chave.isEmpty ? 'chave-$app' : chave,
      respondivel: responde,
    );

void main() {
  test('“leia minhas notificações” devolve a fala com o que chegou', () async {
    final aparelho = FakeAparelho([
      _msg('WhatsApp', 'Mãe', 'me liga quando puder'),
      _msg('Telegram', 'Bruno', 'cheguei'),
    ]);
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final tarefa = await tarefas.executar('leia minhas notificações');

    expect(tarefa, isNotNull);
    expect(tarefa!.ok, isTrue);
    expect(tarefa.acao, 'ler as notificações');
    expect(tarefa.mensagem, contains('2 notificações'));
    expect(tarefa.mensagem, contains('me liga quando puder'));
    expect(aparelho.leituras, 1);
  });

  test('“resuma o que chegou” fala o resumo da IA', () async {
    final aparelho = FakeAparelho([_msg('WhatsApp', 'Mãe', 'urgente')]);
    var pedidos = 0;
    final tarefas = TarefasDaVoz(
      aparelho: aparelho,
      resumirNotificacoes: (lista) async {
        pedidos++;
        return const ResultadoResumo(
          provedor: 'Groq',
          resumo: ResumoTatico(
            resumo: 'Uma mensagem urgente da sua mãe.',
            urgentes: ['WhatsApp: Mãe'],
            respostas: [
              SugestaoResposta(app: 'WhatsApp', texto: 'Já te ligo.'),
            ],
          ),
        );
      },
    );

    final tarefa = await tarefas.executar('resuma minhas mensagens');

    expect(pedidos, 1);
    expect(tarefa!.ok, isTrue);
    expect(tarefa.acao, 'resumir as notificações');
    expect(tarefa.mensagem, contains('Uma mensagem urgente'));
    expect(tarefa.mensagem, contains('Já te ligo'));
  });

  test('sem provedor, o resumo local é falado com o motivo', () async {
    final aparelho = FakeAparelho([
      _msg('WhatsApp', 'Mãe', 'pague o boleto hoje'),
    ]);
    final tarefas = TarefasDaVoz(
      aparelho: aparelho,
      resumirNotificacoes: (lista) async => const ResultadoResumo(
        erro: 'Nenhum provedor de IA configurado.',
        resumo: ResumoTatico(
          resumo: '1 notificação com sinal de urgência.',
          daIa: false,
        ),
      ),
    );

    final tarefa = await tarefas.executar('resuma as notificações');

    expect(tarefa!.ok, isTrue);
    expect(tarefa.mensagem, contains('sinal de urgência'));
    expect(tarefa.mensagem, contains('Nenhum provedor de IA configurado.'));
  });

  test('responder usa o campo da notificação da pessoa certa', () async {
    final aparelho = FakeAparelho([
      _msg('Telegram', 'Bruno', 'oi'),
      _msg('WhatsApp', 'João', 'chegou o boleto', chave: 'chave-do-joao'),
    ]);
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final tarefa = await tarefas.executar(
      'responde para o João que estou chegando',
    );

    expect(tarefa!.ok, isTrue);
    expect(aparelho.textoEnviado, 'estou chegando');
    expect(aparelho.chaveUsada, 'chave-do-joao');
    expect(tarefa.mensagem, contains('estou chegando'));
  });

  test(
    'sem notificação respondível, o motivo é dito sem fingir envio',
    () async {
      final aparelho = FakeAparelho([
        _msg('WhatsApp', 'João', 'chegou o boleto', responde: false),
      ]);
      final tarefas = TarefasDaVoz(aparelho: aparelho);

      final tarefa = await tarefas.executar(
        'responde para o João que chego já',
      );

      expect(tarefa!.ok, isFalse);
      expect(tarefa.mensagem, contains('Nenhuma notificação'));
      expect(aparelho.textoEnviado, isNull);
    },
  );

  test('sem acesso autorizado, explica o caminho em vez de ler', () async {
    final aparelho = FakeAparelho([
      _msg('WhatsApp', 'Mãe', 'oi'),
    ], acesso: false);
    final tarefas = TarefasDaVoz(aparelho: aparelho);

    final tarefa = await tarefas.executar('leia minhas notificações');

    expect(tarefa!.ok, isFalse);
    expect(tarefa.mensagem, contains('autorize o acesso a notificações'));
    expect(aparelho.leituras, 0);
  });
}
