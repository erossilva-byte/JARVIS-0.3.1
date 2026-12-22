import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/agente_trabalho.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/pesquisa_web.dart';
import 'package:jarvis_nova/core/tarefas.dart';
import 'package:jarvis_nova/services/agente_trabalho_page.dart';
import 'package:jarvis_nova/services/agente_trabalho_service.dart';
import 'package:jarvis_nova/services/agenda_service.dart';
import 'package:jarvis_nova/services/aparelho_service.dart';
import 'package:jarvis_nova/services/pesquisa_web_service.dart';
import 'package:jarvis_nova/services/tarefas_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AparelhoFalso extends AparelhoService {
  _AparelhoFalso({this.lista = const []});

  final List<NotificacaoAparelho> lista;
  int composicoes = 0;
  String ultimoDestinatario = '';

  @override
  Future<bool> temAcessoNotificacoes() async => true;

  @override
  Future<List<NotificacaoAparelho>> notificacoes({int limite = 30}) async =>
      lista.take(limite).toList();

  @override
  Future<ResultadoAparelho> comporEmail({
    required String destinatario,
    required String assunto,
    required String corpo,
    String? anexoCaminho,
    String? anexoMime,
  }) async {
    composicoes++;
    ultimoDestinatario = destinatario;
    return const ResultadoAparelho(
      ok: true,
      mensagem: 'E-mail preparado no app de e-mail. Confira e toque em Enviar.',
    );
  }
}

class _AgendaFalsa extends AgendaService {
  int agendados = 0;
  int cancelados = 0;

  @override
  Future<bool> agendar({
    required int id,
    required String titulo,
    required String texto,
    required DateTime quando,
    bool repetirDiario = false,
    Recorrencia repeticao = Recorrencia.umaVez,
  }) async {
    agendados++;
    return true;
  }

  @override
  Future<bool> cancelar(int id) async {
    cancelados++;
    return true;
  }
}

class _PesquisaFalsa extends PesquisaWebService {
  _PesquisaFalsa() : super(responder: (_) async => 'não usado');

  @override
  Future<ResultadoPesquisaWeb> responder(String texto) async {
    return const ResultadoPesquisaWeb(
      consulta: 'energia solar no Brasil',
      texto: 'A energia solar cresce no Brasil [1].',
      fontes: [
        FonteWeb(titulo: 'Exemplo', url: 'https://exemplo.com/solar')
      ],
      usouIa: true,
    );
  }
}

NotificacaoAparelho _notificacao({
  String app = 'Gmail',
  String titulo = '',
  String texto = '',
  String pacote = 'com.google.android.gm',
  int minuto = 0,
}) {
  return NotificacaoAparelho(
    app: app,
    titulo: titulo,
    texto: texto,
    hora: DateTime(2026, 12, 21, 9, minuto),
    pacote: pacote,
  );
}

void main() {
  final agora = DateTime(2026, 12, 21, 10);

  group('interpretar pedido de trabalho', () {
    test('tarefa com prazo, hora e prioridade alta', () {
      final pedido = interpretarPedidoDeTrabalho(
          'marcar tarefa: enviar relatório amanhã às 10h, prioridade alta',
          agora: agora);
      expect(pedido.tipo, TipoPedidoTrabalho.criarTarefa);
      expect(pedido.completo, isTrue);
      expect(pedido.titulo, 'enviar relatório');
      expect(pedido.prioridade, PrioridadeTarefa.alta);
      expect(pedido.prazo, DateTime(2026, 12, 22, 10));
    });

    test('tarefa para hoje sem hora usa o fim da tarde', () {
      final pedido = interpretarPedidoDeTrabalho(
          'criar tarefa: ligar para o cliente hoje', agora: agora);
      expect(pedido.titulo, 'ligar para o cliente');
      expect(pedido.prioridade, PrioridadeTarefa.normal);
      expect(pedido.prazo, DateTime(2026, 12, 21, 18));
    });

    test('tarefa que fala em e-mail continua sendo tarefa', () {
      final pedido = interpretarPedidoDeTrabalho(
          'marcar tarefa: enviar e-mail para o cliente amanhã',
          agora: agora);
      expect(pedido.tipo, TipoPedidoTrabalho.criarTarefa);
      expect(pedido.titulo, 'enviar e-mail para o cliente');
      expect(pedido.prazo, DateTime(2026, 12, 22, 9));
    });

    test('tarefa sem título diz o que faltou', () {
      final pedido =
          interpretarPedidoDeTrabalho('marcar tarefa', agora: agora);
      expect(pedido.tipo, TipoPedidoTrabalho.criarTarefa);
      expect(pedido.completo, isFalse);
      expect(pedido.faltando, contains('título da tarefa'));
    });

    test('e-mail completo extrai destinatário, assunto e corpo', () {
      final pedido = interpretarPedidoDeTrabalho(
          'enviar e-mail para equipe@empresa.com assunto: Reunião texto: '
          'Confirmo nossa reunião de amanhã às 10h.',
          agora: agora);
      expect(pedido.tipo, TipoPedidoTrabalho.prepararEmail);
      expect(pedido.completo, isTrue);
      expect(pedido.destinatario, 'equipe@empresa.com');
      expect(pedido.assunto, 'Reunião');
      expect(pedido.corpo, 'Confirmo nossa reunião de amanhã às 10h.');
    });

    test('e-mail sem endereço ou corpo não é dado como pronto', () {
      final semEndereco = interpretarPedidoDeTrabalho(
          'enviar e-mail assunto: Oi texto: Bom dia', agora: agora);
      expect(semEndereco.tipo, TipoPedidoTrabalho.prepararEmail);
      expect(semEndereco.faltando, contains('destinatário'));
      final semAssunto = interpretarPedidoDeTrabalho(
          'enviar e-mail para ana@empresa.com texto: Bom dia', agora: agora);
      expect(semAssunto.faltando, contains('assunto'));
      expect(semAssunto.destinatario, 'ana@empresa.com');
    });

    test('verificar e-mails importantes não vira envio', () {
      final pedido = interpretarPedidoDeTrabalho(
          'verificar e-mails importantes e notificações', agora: agora);
      expect(pedido.tipo, TipoPedidoTrabalho.resumirImportantes);
    });

    test('pedido livre cai em trabalho difícil', () {
      final pedido = interpretarPedidoDeTrabalho(
          'analise o contrato e proponha um plano de ação', agora: agora);
      expect(pedido.tipo, TipoPedidoTrabalho.executarTrabalho);
    });

    test('pesquisa explícita vira pesquisarWeb', () {
      final pedido = interpretarPedidoDeTrabalho(
          'pesquise sobre energia solar no Brasil e mostre as fontes',
          agora: agora);
      expect(pedido.tipo, TipoPedidoTrabalho.pesquisarWeb);
      expect(pedido.titulo, 'energia solar no Brasil');
      expect(pedido.completo, isTrue);
    });

    test('reconhece só pedidos explícitos para a voz', () {
      expect(ehPedidoDeAgenteDeTrabalho('marcar tarefa: pagar boleto'), isTrue);
      expect(
          ehPedidoDeAgenteDeTrabalho('verificar notificações importantes'),
          isTrue);
      expect(
          ehPedidoDeAgenteDeTrabalho(
              'enviar e-mail para ana@empresa.com assunto: Oi texto: Bom dia'),
          isTrue);
      expect(ehPedidoDeAgenteDeTrabalho('tocar música'), isFalse);
    });
  });

  group('análise de tarefa', () {
    Tarefa tarefa({
      String titulo = 'Tarefa',
      DateTime? prazo,
      PrioridadeTarefa prioridade = PrioridadeTarefa.normal,
      bool feita = false,
    }) {
      return Tarefa(
        id: 't1',
        titulo: titulo,
        prazo: prazo,
        prioridade: prioridade,
        criadaEm: agora.subtract(const Duration(days: 1)),
        feita: feita,
      );
    }

    test('atrasada vira alta e diz que está atrasada', () {
      final analise = analisarContextoTarefa(
          tarefa(prazo: agora.subtract(const Duration(hours: 30))),
          agora: agora);
      expect(analise.nivel, PrioridadeTarefa.alta);
      expect(analise.motivos.join(' '), contains('Atrasada'));
      expect(analise.proximoPasso, contains('Conclua agora'));
    });

    test('vence em menos de 24h tem prioridade alta', () {
      final analise = analisarContextoTarefa(
          tarefa(prazo: agora.add(const Duration(hours: 5))),
          agora: agora);
      expect(analise.nivel, PrioridadeTarefa.alta);
      expect(analise.motivos.join(' '), contains('Vence em 5 hora'));
    });

    test('sem prazo pede prazo', () {
      final analise = analisarContextoTarefa(tarefa(), agora: agora);
      expect(analise.motivos, contains('Sem prazo definido'));
      expect(analise.proximoPasso, contains('Defina um prazo'));
    });

    test('concluída não é urgente', () {
      final analise = analisarContextoTarefa(
          tarefa(
              prazo: agora.subtract(const Duration(days: 1)), feita: true),
          agora: agora);
      expect(analise.nivel, PrioridadeTarefa.baixa);
      expect(analise.motivos, contains('Tarefa concluída'));
    });
  });

  group('notificações e resumo', () {
    test('e-mail urgente entra e promoção fica de fora', () {
      final lista = [
        _notificacao(
            titulo: 'Cliente',
            texto: 'Contrato urgente vence hoje',
            minuto: 5),
        _notificacao(
            app: 'Shopee',
            titulo: 'Promoção',
            texto: 'Cupom de desconto com frete grátis',
            pacote: 'com.shopee',
            minuto: 8),
        _notificacao(
            app: 'Instagram',
            titulo: 'Ana curtiu sua foto',
            texto: 'curtida',
            pacote: 'com.instagram',
            minuto: 9),
        _notificacao(
            app: 'WhatsApp',
            titulo: 'João',
            texto: 'Ok, tudo bem',
            pacote: 'com.whatsapp',
            minuto: 10),
      ];
      final importantes = notificacoesImportantes(lista);
      expect(importantes, hasLength(1));
      expect(importantes.first.original.titulo, 'Cliente');
      expect(importantes.first.prioridade, PrioridadeTarefa.alta);
      expect(importantes.first.motivo, contains('e-mail'));
    });

    test('resumo ordena tarefas por urgência e conta atrasadas', () {
      final tarefas = [
        Tarefa(
          id: 'a',
          titulo: 'Baixa',
          prioridade: PrioridadeTarefa.baixa,
          criadaEm: agora,
        ),
        Tarefa(
          id: 'b',
          titulo: 'Atrasada',
          prazo: agora.subtract(const Duration(hours: 2)),
          prioridade: PrioridadeTarefa.normal,
          criadaEm: agora,
        ),
        Tarefa(
          id: 'c',
          titulo: 'Feita',
          prazo: agora.subtract(const Duration(days: 2)),
          feita: true,
          criadaEm: agora,
        ),
      ];
      final resumo = resumoDeTrabalho(tarefas, const [], agora: agora);
      expect(resumo.totalPendentes, 2);
      expect(resumo.atrasadas, 1);
      expect(resumo.tarefas.first.tarefa.titulo, 'Atrasada');
      expect(resumo.tarefas.first.analise.nivel, PrioridadeTarefa.alta);
    });
  });

  group('serviço do agente', () {
    late TarefasStore store;
    late _AparelhoFalso aparelho;
    late _AgendaFalsa agenda;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = TarefasStore(await SharedPreferences.getInstance(),
          agora: () => agora);
      aparelho = _AparelhoFalso(lista: [
        _notificacao(
            titulo: 'Cliente',
            texto: 'Pagamento urgente vence hoje',
            minuto: 3),
      ]);
      agenda = _AgendaFalsa();
    });

    AgenteTrabalhoService servico({
      Future<String> Function(List<Map<String, String>>)? responder,
    }) =>
        AgenteTrabalhoService(
          store: store,
          aparelho: aparelho,
          agenda: agenda,
          responder: responder,
        );

    test('pedido de tarefa grava, agenda lembrete e analisa', () async {
      final resultado = await servico().executarPedido(
          'marcar tarefa: enviar relatório amanhã às 10h, prioridade alta',
          agora: agora);
      expect(resultado.ok, isTrue);
      expect(resultado.tarefa, isNotNull);
      expect(store.tarefas(), hasLength(1));
      expect(store.tarefas().first.titulo, 'enviar relatório');
      expect(store.tarefas().first.prioridade, PrioridadeTarefa.alta);
      expect(store.tarefas().first.prazo, DateTime(2026, 12, 22, 10));
      expect(agenda.agendados, 1);
      expect(resultado.mensagem, contains('Tarefa marcada'));
    });

    test('criar tarefa vazia não grava nada', () async {
      final resultado = await servico().criarTarefa(titulo: '   ');
      expect(resultado.ok, isFalse);
      expect(store.tarefas(), isEmpty);
    });

    test('concluir tarefa cancela o lembrete', () async {
      final criada = await servico().criarTarefa(
        titulo: 'Pagar boleto',
        prazo: agora.add(const Duration(days: 1)),
        agora: agora,
      );
      expect(criada.ok, isTrue);
      final feita = await servico().alternarTarefa(criada.tarefa!, true);
      expect(feita.ok, isTrue);
      expect(store.tarefas().first.feita, isTrue);
      expect(agenda.cancelados, 1);
    });

    test('resumo mostra tarefa e e-mail importante', () async {
      await servico().criarTarefa(
          titulo: 'Fechar proposta', prazo: agora, agora: agora);
      final resultado = await servico().executarPedido(
          'verificar notificações e tarefas importantes',
          agora: agora);
      expect(resultado.tipo, TipoPedidoTrabalho.resumirImportantes);
      expect(resultado.ok, isTrue);
      expect(resultado.mensagem, contains('Fechar proposta'));
      expect(resultado.mensagem, contains('Pagamento urgente'));
    });

    test('preparar e-mail chama o app de e-mail e não promete envio', () async {
      final resultado = await servico().executarPedido(
          'enviar e-mail para ana@empresa.com assunto: Proposta texto: '
          'Segue a proposta revisada.',
          agora: agora);
      expect(resultado.ok, isTrue);
      expect(aparelho.composicoes, 1);
      expect(aparelho.ultimoDestinatario, 'ana@empresa.com');
      expect(resultado.mensagem, contains('Enviar'));
    });

    test('e-mail incompleto não abre o app', () async {
      final resultado = await servico()
          .executarPedido('enviar e-mail para ana@empresa.com', agora: agora);
      expect(resultado.ok, isFalse);
      expect(aparelho.composicoes, 0);
      expect(resultado.mensagem, contains('Faltou'));
    });

    test('trabalho difícil executa todos os passos do plano', () async {
      final pedidos = <String>[];
      final resultado = await servico(responder: (mensagens) async {
        pedidos.add(mensagens.last['content'] ?? '');
        return 'entrega ${pedidos.length}';
      }).executarPedido(
          'analise o contrato e proponha um plano de ação',
          agora: agora);
      expect(resultado.ok, isTrue);
      expect(resultado.tipo, TipoPedidoTrabalho.executarTrabalho);
      expect(pedidos.length, greaterThan(1));
      expect(resultado.mensagem, contains('entrega 1'));
    });

    test('falha do provedor é dita, não inventada', () async {
      final resultado = await servico(
              responder: (_) async => throw Exception('sem rede'))
          .executarPedido('analise o contrato', agora: agora);
      expect(resultado.ok, isFalse);
      expect(resultado.mensagem, contains('não foi concluído'));
    });

    test('pesquisa na internet devolve resposta com links das fontes', () async {
      final comPesquisa = AgenteTrabalhoService(
        store: store,
        aparelho: aparelho,
        agenda: agenda,
        pesquisa: _PesquisaFalsa(),
      );
      final resultado = await comPesquisa.executarPedido(
          'pesquise sobre energia solar no Brasil e mostre as fontes',
          agora: agora);
      expect(resultado.ok, isTrue);
      expect(resultado.tipo, TipoPedidoTrabalho.pesquisarWeb);
      expect(resultado.mensagem, contains('A energia solar cresce'));
      expect(resultado.mensagem, contains('Fontes:'));
      expect(resultado.mensagem, contains('https://exemplo.com/solar'));
    });
  });

  group('tela do agente', () {
    testWidgets('marca tarefa, mostra o resumo e abre o e-mail',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 4200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final store = TarefasStore(await SharedPreferences.getInstance(),
          agora: () => agora);
      final aparelho = _AparelhoFalso(lista: [
        _notificacao(
            titulo: 'Cliente',
            texto: 'Contrato urgente vence hoje',
            minuto: 3),
      ]);

      await tester.pumpWidget(MaterialApp(
          home: AgenteTrabalhoPage(
              store: store,
              aparelho: aparelho,
              agenda: _AgendaFalsa())));
      await tester.pumpAndSettle();
      expect(find.text('Agente de trabalho'), findsOneWidget);
      expect(find.textContaining('Contrato urgente vence hoje'),
          findsOneWidget);

      await tester.enterText(
          find.byKey(const ValueKey('agente-pedido')),
          'marcar tarefa: fechar proposta amanhã às 10h, prioridade alta');
      await tester.tap(find.byKey(const ValueKey('agente-executar-pedido')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tarefa marcada: fechar proposta'),
          findsOneWidget);
      expect(store.tarefas(), hasLength(1));
      expect(find.text('fechar proposta'), findsOneWidget);

      await tester.enterText(
          find.byKey(const ValueKey('agente-email-para')),
          'ana@empresa.com');
      await tester.enterText(find.byKey(const ValueKey('agente-email-assunto')),
          'Proposta');
      await tester.enterText(
          find.byKey(const ValueKey('agente-email-corpo')), 'Segue revisada.');
      await tester.ensureVisible(
          find.byKey(const ValueKey('agente-email-abrir')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('agente-email-abrir')));
      await tester.pumpAndSettle();
      expect(aparelho.composicoes, 1);
      expect(aparelho.ultimoDestinatario, 'ana@empresa.com');
      expect(find.textContaining('Confira e toque em Enviar'),
          findsOneWidget);
    });
  });
}
