import 'package:flutter/services.dart';

import '../core/agente_trabalho.dart';
import '../core/aparelho.dart';
import '../core/entrega_mensagem.dart';
import '../core/intencao.dart';
import '../core/memoria.dart';
import '../core/memoria_conversa.dart';
import '../core/midia_voz.dart';
import '../core/pedido_nucleo.dart';
import '../nucleo/nucleo_controle.dart';
import 'acessibilidade_service.dart';
import 'agente_trabalho_service.dart';
import 'aparelho_service.dart';
import 'memoria_conversa_store.dart';
import 'memoria_store.dart';
import 'rotinas_service.dart';

/// Resultado de uma tarefa pedida por texto ou voz.
class ResultadoTarefa {
  const ResultadoTarefa({
    required this.ok,
    required this.mensagem,
    required this.acao,
  });

  final bool ok;
  final String mensagem;

  /// O que foi executado, em texto curto; vai para o histórico do aparelho.
  final String acao;
}

/// Executa no aparelho as tarefas que a voz pede antes de gastar provedor.
///
/// Cobre o que já existia em telas mas não era alcançável falando: pausar ou
/// retomar a música que está tocando, mandar mensagem, ligar e ativar o núcleo
/// flutuante. Abrir app, lanterna, volume e alarme continuam no
/// `ExecutorComandosAndroid`, que roda antes deste.
///
/// Nada aqui afirma sucesso sem a resposta do Android: quando o canal não
/// existe ou o sistema recusa, o texto diz o motivo e a conversa continua.
class TarefasDaVoz {
  TarefasDaVoz({
    AparelhoService? aparelho,
    Future<NucleoEstado> Function()? iniciarNucleo,
    Future<NucleoEstado> Function()? pararNucleo,
    RotinasService? rotinas,
    Future<MemoriaConversaStore> Function()? memoria,
    Future<MemoriaStore> Function()? memoriaNotas,
    AgenteTrabalhoService? agente,
    Future<AgenteTrabalhoService> Function()? abrirAgente,
  })  : _agente = agente,
        _abrirAgente = abrirAgente ?? (() => AgenteTrabalhoService.abrir()),
        _aparelho = aparelho ??
            // A ligação é conferida lendo a tela do telefone: o aparelho
            // recebe a mesma ponte de acessibilidade que a conversa usa.
            AparelhoService(acessibilidade: AcessibilidadeService()),
        _iniciarNucleo = iniciarNucleo ?? NucleoControle.iniciar,
        _pararNucleo = pararNucleo ?? NucleoControle.parar,
        _rotinas = rotinas,
        _abrirMemoria = memoria ?? MemoriaConversaStore.abrir,
        _abrirMemoriaNotas = memoriaNotas ?? MemoriaStore.abrir;

  final AparelhoService _aparelho;
  final Future<NucleoEstado> Function() _iniciarNucleo;
  final Future<NucleoEstado> Function() _pararNucleo;
  RotinasService? _rotinas;
  final Future<MemoriaConversaStore> Function() _abrirMemoria;
  final Future<MemoriaStore> Function() _abrirMemoriaNotas;
  AgenteTrabalhoService? _agente;
  final Future<AgenteTrabalhoService> Function() _abrirAgente;

  /// Criado só quando uma rotina é pedida, e já sabendo destas tarefas: sem
  /// isso o `RotinasService` criaria outro `TarefasDaVoz`, que criaria outro
  /// `RotinasService`, e a conversa nunca começaria.
  RotinasService get _servicoDeRotinas =>
      _rotinas ??= RotinasService(tarefas: this);

  /// Devolve `null` quando o texto não é uma tarefa desta classe.
  Future<ResultadoTarefa?> executar(String texto) async {
    final limpo = _semAcento(texto);
    if (limpo.isEmpty) return null;
    // Comandos do Android têm prioridade e são tratados antes; não os
    // reinterpretar aqui evita transformar "ligar a lanterna" em ligação.
    for (final termo in const [
      'lanterna',
      'volume',
      'alarme',
      'despertador',
      'nucleo',
    ]) {
      if (limpo.contains(termo)) return null;
    }
    // "Tocar em Enviar" é automação de tela, não música: a tela decide antes
    // e continua sendo quem pede o "sim".
    if (limpo.contains('tela') ||
        RegExp(r'\b(tocar|toca|toque|clicar|clica|clique)\s+(em|no|na|nos|nas)\b')
            .hasMatch(limpo)) {
      return null;
    }

    // Rotina e memória vêm antes de tudo: são respostas locais, sem provedor.
    final daMemoria = await _memoria(texto);
    if (daMemoria != null) return daMemoria;
    final daRotina = await _rotina(texto);
    if (daRotina != null) return daRotina;

    // Agente de trabalho: marcar tarefa, verificar o que é importante e
    // preparar e-mail só são assumidos quando o pedido é explícito.
    if (ehPedidoDeAgenteDeTrabalho(texto)) {
      try {
        final agente = _agente ?? await _abrirAgente();
        _agente = agente;
        final resultado = await agente.executarPedido(texto);
        return ResultadoTarefa(
          ok: resultado.ok,
          mensagem: resultado.mensagem,
          acao: 'agente de trabalho: ${resultado.tipo.name}',
        );
      } catch (_) {
        return const ResultadoTarefa(
          ok: false,
          mensagem: 'Não foi possível usar o agente de trabalho agora.',
          acao: 'agente de trabalho',
        );
      }
    }

    // Daqui para baixo, quem decide o que a frase pede é o interpretador único
    // (`core/intencao.dart`): a ordem das áreas mora lá, com teste próprio, e
    // não neste serviço.
    final intencao = InterpretadorUnico.interpretar(texto);
    switch (intencao) {
      case IntencaoDeMidia(:final pedido):
        return _midia(pedido);
      case IntencaoDeRota(:final rota):
        // `navegar` abre a rota e confere na tela do mapa: a frase só diz
        // "rota aberta" com o destino aparecendo.
        return _rodar(
          acao: rota.resumo,
          chamada: () => _aparelho.navegar(rota),
          recusa: 'O Android não abriu o app de rota.',
        );
      case IntencaoDeMusica(:final pedido):
        return _rodar(
          acao: pedido.resumo,
          chamada: () => _aparelho.spotify(pedido),
          recusa: 'O Android não deixou controlar a música.',
        );
      case IntencaoDeMensagem(:final pedido):
        return _mensagem(pedido);
      case IntencaoDeLigacao(:final pedido):
        return _rodar(
          acao: pedido.resumo,
          chamada: () => _aparelho.ligar(pedido.destino),
          recusa: 'O Android não deixou iniciar a ligação.',
        );
      default:
        return null;
    }
  }

  /// Ativa ou desativa o núcleo flutuante pelo texto, com a resposta real.
  Future<ResultadoTarefa> nucleo(bool ativar, String texto) async {
    final acao = ativar ? 'ativar o núcleo flutuante' : 'desativar o núcleo';
    try {
      final estado = ativar ? await _iniciarNucleo() : await _pararNucleo();
      if (ativar) {
        if (estado.ativo) {
          return ResultadoTarefa(
            ok: true,
            acao: acao,
            mensagem:
                'Núcleo flutuante ativo. Ele fica por cima dos outros apps '
                'até você pedir para desativar.',
          );
        }
        final motivo = estado.motivo == 'sem_permissao'
            ? 'Falta autorizar “Exibir sobre outros apps” para o núcleo aparecer '
                'por cima dos outros aplicativos.'
            : 'O Android não abriu o núcleo flutuante.';
        return ResultadoTarefa(ok: false, acao: acao, mensagem: motivo);
      }
      return ResultadoTarefa(
        ok: !estado.ativo,
        acao: acao,
        mensagem: estado.ativo
            ? 'O núcleo continua na tela; o Android não confirmou a saída.'
            : 'Núcleo flutuante desativado.',
      );
    } on MissingPluginException {
      return ResultadoTarefa(
        ok: false,
        acao: acao,
        mensagem: 'O núcleo flutuante só existe no app Android instalado.',
      );
    } catch (_) {
      return ResultadoTarefa(
        ok: false,
        acao: acao,
        mensagem: 'Não foi possível falar com o núcleo flutuante agora.',
      );
    }
  }

  /// Manda a mensagem pelo melhor caminho, e diz qual foi.
  ///
  /// Primeiro tenta responder pela própria notificação (RemoteInput), que sai
  /// sem abrir o app — só quando a notificação é daquele app **e** fala daquela
  /// pessoa. Sem essa notificação, abre a conversa com o texto pronto e tenta o
  /// envio pela acessibilidade; o que aconteceu vem do Android, não é suposto.
  Future<ResultadoTarefa> _mensagem(PedidoMensagem pedido) async {
    final acao = 'mensagem por ${pedido.app.nome}';
    var entrega = const EntregaDeMensagem(
      canal: CanalEntrega.acessibilidade,
      motivo: 'Abro a conversa com o texto pronto.',
    );
    try {
      var notificacoes = const <NotificacaoAparelho>[];
      try {
        notificacoes = await _aparelho.notificacoes();
      } catch (_) {}
      var instalado = true;
      try {
        final apps = await _aparelho.appsDisponiveis();
        instalado = apps.any((a) => a.id == pedido.app.id);
      } catch (_) {}
      entrega = escolherEntrega(
        pacoteDoApp: pedido.app.pacote,
        destino: pedido.destino,
        notificacoes: notificacoes,
        appInstalado: instalado,
      );
    } catch (_) {}

    if (entrega.canal == CanalEntrega.nenhum) {
      return ResultadoTarefa(ok: false, acao: acao, mensagem: entrega.motivo);
    }
    if (entrega.entregaSozinha) {
      try {
        final resposta = await _aparelho.responderNotificacao(
          texto: pedido.texto,
          chave: entrega.chave,
          pacote: pedido.app.pacote,
        );
        if (resposta.ok) {
          return ResultadoTarefa(
            ok: true,
            acao: acao,
            mensagem: 'Mensagem enviada para ${pedido.destino} respondendo à '
                'notificação do ${pedido.app.nome}, sem abrir o app.',
          );
        }
      } catch (_) {}
    }
    return _rodar(
      acao: acao,
      chamada: () => _aparelho.enviarMensagem(pedido),
      recusa: 'O Android não deixou preparar a mensagem.',
    );
  }

  /// Perguntas de memória, pedido de esquecer e captura explícita da memória
  /// viva, respondidos sem provedor.
  Future<ResultadoTarefa?> _memoria(String texto) async {
    final captura = analisarPedidoDeMemoria(texto);
    if (captura != null) return _guardarMemoriaViva(captura);
    final pede = ehPerguntaDeMemoria(texto) ||
        ehPedidoDeEsquecimento(texto);
    if (!pede) return null;
    try {
      final loja = await _abrirMemoria();
      if (ehPedidoDeEsquecimento(texto)) {
        final quantas = await loja.esquecer(texto);
        return ResultadoTarefa(
          ok: true,
          acao: 'esquecer conversas',
          mensagem: confirmacaoDeEsquecimento(quantas),
        );
      }
      final resposta = respostaDeMemoria(loja.listar(), texto);
      if (resposta == null) return null;
      return ResultadoTarefa(
        ok: true,
        acao: 'lembrar conversa',
        mensagem: resposta,
      );
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<ResultadoTarefa> _guardarMemoriaViva(PedidoDeMemoria pedido) async {
    try {
      final loja = await _abrirMemoriaNotas();
      final existente = loja.listar().where((nota) =>
          chaveTitulo(nota.titulo) == chaveTitulo(pedido.titulo) &&
          nota.texto.trim() == pedido.conteudo.trim());
      if (existente.isNotEmpty) {
        return ResultadoTarefa(
          ok: true,
          acao: 'guardar memória viva',
          mensagem: 'Isso já estava guardado na memória: “${pedido.titulo}”.',
        );
      }
      final agora = DateTime.now();
      await loja.salvar(NotaMemoria(
        id: agora.microsecondsSinceEpoch.toString(),
        titulo: pedido.titulo,
        texto: pedido.conteudo,
        tema: temaDeTipo(pedido.tipo),
        tipo: pedido.tipo,
        tags: <String>[tiposMemoria[pedido.tipo]!.toLowerCase()],
        importancia: pedido.tipo == 'compromisso' ? 2 : 1,
        criadaEm: agora,
        atualizadaEm: agora,
        extras: const <String, String>{'origem': 'captura'},
      ));
      return ResultadoTarefa(
        ok: true,
        acao: 'guardar memória viva',
        mensagem: 'Lembrei (${tiposMemoria[pedido.tipo]}): '
            '“${pedido.titulo}”. Para ver, editar ou apagar, abra a Memória.',
      );
    } catch (_) {
      return const ResultadoTarefa(
        ok: false,
        acao: 'guardar memória viva',
        mensagem: 'Não consegui guardar isso na memória local agora.',
      );
    }
  }

  /// Criar, listar, executar e apagar rotinas por voz.
  Future<ResultadoTarefa?> _rotina(String texto) async {
    final limpo = _semAcento(texto);
    if (!RegExp(r'\b(rotina|ritual)\b').hasMatch(limpo)) return null;
    try {
      if (RegExp(r'\b(quais|lista|listar|mostra|mostrar|tenho)\b')
          .hasMatch(limpo)) {
        return ResultadoTarefa(
          ok: true,
          acao: 'listar rotinas',
          mensagem: await _servicoDeRotinas.listarComoTexto(),
        );
      }
      if (RegExp(r'\b(apaga|apagar|remove|remover|exclui|excluir)\b')
          .hasMatch(limpo)) {
        final nome = _depoisDoMarcador(texto, RegExp(r'\b(rotina|ritual)\b'));
        final apagou = await _servicoDeRotinas.apagarPorNome(nome);
        return ResultadoTarefa(
          ok: apagou,
          acao: 'apagar rotina',
          mensagem: apagou
              ? 'Apaguei a rotina $nome e cancelei o alarme dela.'
              : 'Não achei nenhuma rotina com esse nome.',
        );
      }
      if (RegExp(r'\b(executa|executar|roda|rodar|comeca|comecar)\b')
          .hasMatch(limpo)) {
        final nome = _depoisDoMarcador(texto, RegExp(r'\b(rotina|ritual)\b'));
        final loja = await _servicoDeRotinas.store;
        final rotina = loja.porNome(nome);
        if (rotina == null) {
          return ResultadoTarefa(
            ok: false,
            acao: 'executar rotina',
            mensagem: 'Não achei nenhuma rotina com esse nome.',
          );
        }
        final feito = await _servicoDeRotinas.executarAgora(rotina);
        return ResultadoTarefa(
          ok: feito.ok,
          acao: 'executar rotina ${rotina.nome}',
          mensagem: feito.mensagem,
        );
      }
      final criada = await _servicoDeRotinas.criarPorVoz(texto);
      if (criada == null) {
        return ResultadoTarefa(
          ok: false,
          acao: 'criar rotina',
          mensagem: 'Para criar a rotina eu preciso do nome e do horário. '
              'Por exemplo: “cria uma rotina boa noite às 22h30 que fala boa '
              'noite e pausa a música”.',
        );
      }
      return ResultadoTarefa(
        ok: true,
        acao: 'criar rotina ${criada.nome}',
        mensagem: 'Rotina ${criada.nome} criada para as ${criada.horario}, '
            '${criada.quando}, com ${criada.passos.length} '
            '${criada.passos.length == 1 ? 'passo' : 'passos'}. O alarme '
            'toca mesmo com o app fechado; os passos rodam quando o app abrir '
            'ou quando você tocar no aviso.',
      );
    } catch (_) {
      return ResultadoTarefa(
        ok: false,
        acao: 'rotina',
        mensagem: 'Não consegui falar com o agendador do Android agora.',
      );
    }
  }

  /// O que está tocando, playlist e fila — o resto da música fica no Spotify.
  Future<ResultadoTarefa> _midia(PedidoDeMidia pedido) async {
    switch (pedido.tipo) {
      case TipoDeMidia.estado:
        return _rodar(
          acao: pedido.resumo,
          chamada: _aparelho.midiaAtual,
          recusa: 'O Android não informou o que está tocando.',
        );
      case TipoDeMidia.playlist:
        return _rodar(
          acao: pedido.resumo,
          chamada: () => _aparelho.spotify(PedidoSpotify(AcaoSpotify.tocar,
              faixa: 'playlist ${pedido.alvo}')),
          recusa: 'O Spotify não abriu a playlist.',
        );
      case TipoDeMidia.enfileirar:
        final nome = pedido.alvo.isEmpty ? 'essa música' : '"${pedido.alvo}"';
        return ResultadoTarefa(
          ok: false,
          acao: pedido.resumo,
          mensagem: 'O Android não deixa enfileirar música por fora do Spotify: '
              'a fila é só do app. Se quiser, diga “toca $nome” que eu coloco '
              'para tocar agora.',
        );
    }
  }

  /// Pedido de núcleo no texto, se houver.
  static bool? pedidoDeNucleo(String texto) => pedidoNucleo(texto);

  Future<ResultadoTarefa> _rodar({
    required String acao,
    required Future<ResultadoAparelho> Function() chamada,
    required String recusa,
  }) async {
    try {
      final resultado = await chamada();
      return ResultadoTarefa(
        ok: resultado.ok,
        acao: acao,
        mensagem: resultado.mensagem.isEmpty ? recusa : resultado.mensagem,
      );
    } catch (erro) {
      final motivo = erro is AparelhoIndisponivel ? erro.mensagem : recusa;
      return ResultadoTarefa(ok: false, acao: acao, mensagem: motivo);
    }
  }

  /// Texto depois de “rotina”, sem artigo e sem pontuação.
  static String _depoisDoMarcador(String texto, RegExp marcador) {
    final achado = marcador.firstMatch(_semAcento(texto));
    if (achado == null) return '';
    final resto = texto.substring(
        achado.end > texto.length ? texto.length : achado.end);
    return resto
        .replaceFirst(RegExp(r'^\s*(a|o|as|os)\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'^\s*[,.;:!?]+\s*'), '')
        .replaceAll(RegExp(r'[\s.!?,;]+$'), '')
        .trim();
  }

  static String _semAcento(String texto) {
    const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
    const para = 'aaaaaeeeeiiiiooooouuuuc';
    final saida = StringBuffer();
    for (final rune in texto.toLowerCase().runes) {
      final caractere = String.fromCharCode(rune);
      final indice = de.indexOf(caractere);
      saida.write(indice < 0 ? caractere : para[indice]);
    }
    return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
