import '../core/agente_trabalho.dart';
import '../core/aparelho.dart';
import '../core/hermes_plano.dart';
import '../core/pesquisa_web.dart';
import '../core/tarefas.dart';
import 'agenda_service.dart';
import 'aparelho_service.dart';
import 'pesquisa_web_service.dart';
import 'provider_service.dart';
import 'tarefas_store.dart';

/// O que a tela precisa para mostrar o trabalho do dia.
class DadosDoTrabalho {
  const DadosDoTrabalho({
    required this.resumo,
    required this.notificacoesDisponiveis,
    this.aviso = '',
  });

  final ResumoDeTrabalho resumo;
  final bool notificacoesDisponiveis;
  final String aviso;
}

/// Resultado de um pedido ao agente de trabalho.
class ResultadoAgenteTrabalho {
  const ResultadoAgenteTrabalho({
    required this.ok,
    required this.mensagem,
    required this.tipo,
    this.tarefa,
  });

  final bool ok;
  final String mensagem;
  final TipoPedidoTrabalho tipo;
  final Tarefa? tarefa;
}

/// Executa os pedidos do agente: grava tarefas, resume o que importa, prepara
/// e-mail e roda trabalhos difíceis com o provedor configurado.
///
/// O e-mail nunca é enviado sozinho: [prepararEmail] abre o app de e-mail com
/// os campos prontos e a pessoa confirma o envio. Sem provedor de IA, o
/// trabalho difícil explica o que falta em vez de inventar uma resposta.
class AgenteTrabalhoService {
  AgenteTrabalhoService({
    required TarefasStore store,
    AparelhoService? aparelho,
    AgendaService? agenda,
    PesquisaWebService? pesquisa,
    Future<String> Function(List<Map<String, String>> mensagens)? responder,
  })  : _store = store,
        _aparelho = aparelho ?? AparelhoService(),
        _agenda = agenda ?? AgendaService(),
        _pesquisa = pesquisa ?? PesquisaWebService(),
        _responder = responder;

  final TarefasStore _store;
  final AparelhoService _aparelho;
  final AgendaService _agenda;
  final PesquisaWebService _pesquisa;
  final Future<String> Function(List<Map<String, String>> mensagens)? _responder;

  static Future<AgenteTrabalhoService> abrir({
    AparelhoService? aparelho,
    AgendaService? agenda,
    PesquisaWebService? pesquisa,
    Future<String> Function(List<Map<String, String>> mensagens)? responder,
  }) async =>
      AgenteTrabalhoService(
        store: await TarefasStore.abrir(),
        aparelho: aparelho,
        agenda: agenda,
        pesquisa: pesquisa,
        responder: responder,
      );

  Future<DadosDoTrabalho> carregarTrabalho({
    DateTime? agora,
    int limiteNotificacoes = 30,
  }) async {
    final quando = agora ?? DateTime.now();
    var disponiveis = false;
    var aviso = '';
    var notificacoes = const <NotificacaoAparelho>[];
    try {
      disponiveis = await _aparelho.temAcessoNotificacoes();
      if (disponiveis) {
        notificacoes = await _aparelho.notificacoes(limite: limiteNotificacoes);
      }
    } catch (_) {
      disponiveis = false;
      aviso = 'Não foi possível ler as notificações deste aparelho agora.';
    }
    return DadosDoTrabalho(
      resumo: resumoDeTrabalho(
        _store.tarefas(),
        notificacoes,
        agora: quando,
      ),
      notificacoesDisponiveis: disponiveis,
      aviso: aviso,
    );
  }

  Future<ResultadoAgenteTrabalho> executarPedido(
    String texto, {
    DateTime? agora,
  }) async {
    final quando = agora ?? DateTime.now();
    final pedido = interpretarPedidoDeTrabalho(texto, agora: quando);
    if (!pedido.completo) {
      final falta = pedido.faltando.join(', ');
      return ResultadoAgenteTrabalho(
        ok: false,
        tipo: pedido.tipo,
        mensagem: 'Faltou $falta no pedido. Exemplo: ${_exemplo(pedido.tipo)}',
      );
    }
    switch (pedido.tipo) {
      case TipoPedidoTrabalho.criarTarefa:
        return criarTarefa(
          titulo: pedido.titulo,
          notas: pedido.notas,
          prazo: pedido.prazo,
          prioridade: pedido.prioridade,
          agora: quando,
        );
      case TipoPedidoTrabalho.resumirImportantes:
        final dados = await carregarTrabalho(agora: quando);
        final partes = <String>[];
        if (!dados.notificacoesDisponiveis) {
          partes.add(dados.aviso.isEmpty
              ? 'Sem acesso às notificações: autorize a leitura em Aparelho para ver e-mails e avisos importantes. As tarefas continuam abaixo.'
              : dados.aviso);
        }
        partes.add(textoResumoDeTrabalho(dados.resumo));
        return ResultadoAgenteTrabalho(
          ok: true,
          tipo: pedido.tipo,
          mensagem: partes.join('\n'),
        );
      case TipoPedidoTrabalho.prepararEmail:
        return prepararEmail(
          destinatario: pedido.destinatario,
          assunto: pedido.assunto,
          corpo: pedido.corpo,
          tipo: pedido.tipo,
        );
      case TipoPedidoTrabalho.pesquisarWeb:
        try {
          final resultado = await _pesquisa.responder(texto);
          return ResultadoAgenteTrabalho(
            ok: true,
            tipo: pedido.tipo,
            mensagem: textoComFontes(resultado.texto, resultado.fontes),
          );
        } on PesquisaWebException catch (falha) {
          return ResultadoAgenteTrabalho(
            ok: false,
            tipo: pedido.tipo,
            mensagem: falha.message,
          );
        }
      case TipoPedidoTrabalho.executarTrabalho:
        return _executarTrabalho(pedido.textoOriginal);
    }
  }

  Future<ResultadoAgenteTrabalho> criarTarefa({
    required String titulo,
    String notas = '',
    DateTime? prazo,
    PrioridadeTarefa prioridade = PrioridadeTarefa.normal,
    DateTime? agora,
  }) async {
    final quando = agora ?? DateTime.now();
    final limpo = titulo.trim();
    if (limpo.isEmpty) {
      return const ResultadoAgenteTrabalho(
        ok: false,
        tipo: TipoPedidoTrabalho.criarTarefa,
        mensagem: 'Escreva o título da tarefa antes de marcar.',
      );
    }
    final salva = await _store.salvarTarefa(Tarefa(
      id: '',
      titulo: limpo,
      notas: notas.trim(),
      prazo: prazo,
      prioridade: prioridade,
      origem: 'agente de trabalho',
      criadaEm: quando,
    ));
    if (!salva.ok || salva.valor == null) {
      return ResultadoAgenteTrabalho(
        ok: false,
        tipo: TipoPedidoTrabalho.criarTarefa,
        mensagem: salva.erro ?? 'Não foi possível marcar a tarefa.',
      );
    }
    final tarefa = salva.valor!;
    if (tarefa.prazo != null) {
      try {
        await _agenda.agendar(
          id: tarefa.lembreteId,
          titulo: 'JARVIS · tarefa',
          texto: tarefa.titulo,
          quando: tarefa.prazo!,
        );
      } catch (_) {
        // A tarefa já está gravada; o lembrete é um extra que pode falhar.
      }
    }
    final analise = analisarContextoTarefa(tarefa, agora: quando);
    final prazoTexto =
        tarefa.prazo == null ? 'sem prazo' : 'para ${tarefa.prazoRotulo}';
    return ResultadoAgenteTrabalho(
      ok: true,
      tipo: TipoPedidoTrabalho.criarTarefa,
      tarefa: tarefa,
      mensagem: 'Tarefa marcada: ${tarefa.titulo} ($prazoTexto, '
          'prioridade ${tarefa.prioridade.rotulo.toLowerCase()}). '
          '${analise.proximoPasso}',
    );
  }

  Future<ResultadoAgenteTrabalho> alternarTarefa(
    Tarefa tarefa,
    bool feita,
  ) async {
    final erro = await _store.marcarFeita(tarefa.id, feita);
    if (erro != null) {
      return ResultadoAgenteTrabalho(
        ok: false,
        tipo: TipoPedidoTrabalho.criarTarefa,
        mensagem: erro,
      );
    }
    if (feita) {
      try {
        await _agenda.cancelar(tarefa.lembreteId);
      } catch (_) {
        // Cancelar um lembrete que não existe não desfaz a conclusão.
      }
    } else if (tarefa.prazo != null && tarefa.prazo!.isAfter(DateTime.now())) {
      try {
        await _agenda.agendar(
          id: tarefa.lembreteId,
          titulo: 'JARVIS · tarefa',
          texto: tarefa.titulo,
          quando: tarefa.prazo!,
        );
      } catch (_) {
        // A reabertura já foi gravada.
      }
    }
    return ResultadoAgenteTrabalho(
      ok: true,
      tipo: TipoPedidoTrabalho.criarTarefa,
      mensagem: feita
          ? 'Tarefa concluída: ${tarefa.titulo}.'
          : 'Tarefa reaberta: ${tarefa.titulo}.',
    );
  }

  Future<ResultadoAgenteTrabalho> prepararEmail({
    required String destinatario,
    required String assunto,
    required String corpo,
    TipoPedidoTrabalho tipo = TipoPedidoTrabalho.prepararEmail,
  }) async {
    final faltando = <String>[];
    if (destinatario.trim().isEmpty) faltando.add('destinatário');
    if (assunto.trim().isEmpty) faltando.add('assunto');
    if (corpo.trim().isEmpty) faltando.add('corpo');
    if (faltando.isNotEmpty) {
      return ResultadoAgenteTrabalho(
        ok: false,
        tipo: tipo,
        mensagem: 'Faltou ${faltando.join(', ')}. Preencha para abrir o e-mail '
            'com tudo pronto.',
      );
    }
    final resultado = await _aparelho.comporEmail(
      destinatario: destinatario,
      assunto: assunto,
      corpo: corpo,
    );
    return ResultadoAgenteTrabalho(
      ok: resultado.ok,
      tipo: tipo,
      mensagem: resultado.mensagem,
    );
  }

  Future<ResultadoAgenteTrabalho> _executarTrabalho(String texto) async {
    final plano = planejarPedido(texto);
    final partes = <String>[];
    try {
      final Future<String> Function(List<Map<String, String>>) responder;
      final injetado = _responder;
      if (injetado != null) {
        responder = injetado;
      } else {
        final provedor = ProviderService(secrets: PlatformSecretStore());
        responder = (mensagens) async =>
            (await provedor.completeWithFallback(mensagens)).texto;
      }
      for (var i = 0; i < plano.passos.length; i++) {
        final passo = plano.passos[i];
        final resposta = await responder([
          {
            'role': 'system',
            'content': 'Você é o agente ${plano.rota.nome} do JARVIS Nova. '
                'Domínio: ${plano.rota.dominio}. Trabalhe em português do Brasil, '
                'com passos claros e sem inventar dados que você não tem. '
                'Aviso do plano: ${plano.aviso}',
          },
          {
            'role': 'user',
            'content': 'Pedido completo: $texto\n\n'
                'Passo ${i + 1} de ${plano.passos.length}: ${passo.titulo}\n'
                '${passo.instrucao}\n\n'
                '${partes.isEmpty ? '' : 'Resultado dos passos anteriores:\n${partes.join('\n\n')}\n\n'}'
                'Entregue este passo de forma objetiva.',
          },
        ]);
        final limpa = resposta.trim();
        if (limpa.isNotEmpty) {
          partes.add('${passo.titulo}: $limpa');
        }
      }
    } on ProviderException catch (e) {
      final semProvedor =
          e.message.startsWith('Nenhum provedor de IA está configurado');
      return ResultadoAgenteTrabalho(
        ok: false,
        tipo: TipoPedidoTrabalho.executarTrabalho,
        mensagem: semProvedor
            ? 'Nenhum provedor de IA está configurado. Cadastre uma chave em '
                'Provedores de IA para o agente executar trabalhos difíceis; '
                'marcar tarefas, analisar o dia e preparar e-mail continuam '
                'funcionando.'
            : e.message,
      );
    } catch (_) {
      return const ResultadoAgenteTrabalho(
        ok: false,
        tipo: TipoPedidoTrabalho.executarTrabalho,
        mensagem: 'O trabalho não foi concluído. Verifique a conexão e o '
            'provedor de IA e tente de novo.',
      );
    }
    if (partes.isEmpty) {
      return const ResultadoAgenteTrabalho(
        ok: false,
        tipo: TipoPedidoTrabalho.executarTrabalho,
        mensagem: 'O provedor não devolveu resposta. Tente de novo.',
      );
    }
    return ResultadoAgenteTrabalho(
      ok: true,
      tipo: TipoPedidoTrabalho.executarTrabalho,
      mensagem: 'Trabalho concluído pelo agente ${plano.rota.nome}:\n\n'
          '${partes.join('\n\n')}',
    );
  }

  String _exemplo(TipoPedidoTrabalho tipo) => switch (tipo) {
        TipoPedidoTrabalho.criarTarefa =>
          '“marcar tarefa: enviar relatório amanhã às 10h, prioridade alta”.',
        TipoPedidoTrabalho.prepararEmail =>
          '“enviar e-mail para equipe@empresa.com assunto: Reunião texto: '
              'Confirmo nossa reunião de amanhã às 10h.”',
        TipoPedidoTrabalho.resumirImportantes =>
          '“verificar notificações e tarefas importantes”.',
        TipoPedidoTrabalho.pesquisarWeb =>
          '“pesquise sobre energia solar no Brasil e mostre as fontes”.',
        TipoPedidoTrabalho.executarTrabalho =>
          '“faça um resumo do contrato anexado”.',
      };
}
