import 'dart:async';

import '../core/acoes_da_pilula.dart';
import '../core/aparelho.dart';
import '../core/proximo_timbre.dart';
import '../core/responder_notificacao.dart';
import '../core/timbre_voz.dart';
import '../core/troca_ilha.dart';
import '../core/troca_persona.dart';
import '../ui_common.dart' show jarvisKwsController;
import 'aparelho_service.dart';
import 'comandos_android_service.dart';
import 'fala_jarvis.dart';
import 'ilha_service.dart';
import 'sistema_android.dart';
import 'tarefas_da_voz.dart';
import 'troca_ilha_service.dart';
import 'voz_jarvis.dart';

/// Resultado de um toque ou gesto da pílula.
class ResultadoDaPilula {
  const ResultadoDaPilula({
    required this.id,
    required this.tipo,
    required this.ok,
    required this.mensagem,
    this.frase = '',
    this.falou = false,
  });

  final String id;
  final TipoDeAcaoDaPilula tipo;
  final bool ok;
  final String mensagem;

  /// Frase que o toque virou (vazia quando não é comando).
  final String frase;

  /// A resposta foi falada em voz alta?
  final bool falou;
}

/// Executa os botões e gestos da pílula do topo.
///
/// O botão não tem caminho paralelo: ele vira a mesma frase que a pessoa
/// falaria e passa pelo executor de comandos do Android e, se não for comando,
/// pelas tarefas da voz (música, próxima faixa). O resultado é falado com a voz
/// de resposta (respeitando discrição, canal de fala e persona).
///
/// Nada aqui afirma sucesso sem a resposta de quem executou: falha do Android ou
/// do executor volta com `ok: false` e a mensagem recebida, e é falada também.
class AcoesDaPilulaService {
  AcoesDaPilulaService({
    Future<ResultadoComando?> Function(String)? executarComando,
    Future<ResultadoTarefa?> Function(String)? executarTarefa,
    Future<bool> Function(String)? falar,
    Future<EstadoDosComandos?> Function()? lerComandos,
    Future<ResultadoAparelho> Function()? lerMidia,
    Future<bool> Function()? pausarEscuta,
    Future<void> Function()? abrirMicrofone,
    Future<String> Function()? lerTimbre,
    Future<({String timbre, bool aplicado})> Function(String id)? definirTimbre,
    Future<List<NotificacaoAparelho>> Function()? lerNotificacoes,
    TrocaPelaIlhaService? troca,
  })  : _executarComando =
            executarComando ?? ExecutorComandosAndroid().executar,
        _executarTarefa = executarTarefa ?? TarefasDaVoz().executar,
        _falar = falar ?? FalaJarvis().falar,
        _lerComandos = lerComandos ?? ExecutorComandosAndroid().estado,
        _lerMidia = lerMidia ?? AparelhoService().midiaAtual,
        _pausarEscuta = pausarEscuta ?? _pararEscutaPadrao,
        _abrirMicrofone = abrirMicrofone ?? _abrirMicrofonePadrao,
        _lerTimbre = lerTimbre ?? const VozJarvis().timbreAtual,
        _definirTimbre = definirTimbre ?? const VozJarvis().definirTimbre,
        _lerNotificacoes = lerNotificacoes ?? AparelhoService().notificacoes,
        _troca = troca ?? TrocaPelaIlhaService();

  final Future<ResultadoComando?> Function(String) _executarComando;
  final Future<ResultadoTarefa?> Function(String) _executarTarefa;
  final Future<bool> Function(String) _falar;
  final Future<EstadoDosComandos?> Function() _lerComandos;
  final Future<ResultadoAparelho> Function() _lerMidia;
  final Future<bool> Function() _pausarEscuta;
  final Future<void> Function() _abrirMicrofone;
  final Future<String> Function() _lerTimbre;
  final Future<({String timbre, bool aplicado})> Function(String id)
      _definirTimbre;
  final Future<List<NotificacaoAparelho>> Function() _lerNotificacoes;
  final TrocaPelaIlhaService _troca;

  static Future<bool> _pararEscutaPadrao() async {
    try {
      await jarvisKwsController.stop();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// O Android abre o app com `ACAO_VOZ` (tela de voz); aqui não há segundo
  /// caminho de tela. Mantido como gancho para teste.
  static Future<void> _abrirMicrofonePadrao() async {}

  /// Lê o estado dos três botões que dependem do aparelho.
  ///
  /// Sem resposta do Android os três ficam desligados (frase de ligar/tocar);
  /// o executor dirá se já estava ligado ou se nada toca — não inventa estado.
  Future<({bool lanternaAcesa, bool musicaTocando, bool mudo})> _estado()
      async {
    var lanternaAcesa = false;
    var mudo = false;
    var musicaTocando = false;
    try {
      final comandos = await _lerComandos();
      if (comandos != null) {
        lanternaAcesa = comandos.lanternaAcesa;
        mudo = comandos.volume == 0;
      }
    } catch (_) {
      // Sem a ponte de comandos: estado vazio, e a frase pede para ligar.
    }
    try {
      final midia = await _lerMidia();
      musicaTocando = midia.detalhes['tocando'] == true;
    } catch (_) {
      // Sem sessão de mídia lida: nada é dado como tocando.
    }
    return (
      lanternaAcesa: lanternaAcesa,
      musicaTocando: musicaTocando,
      mudo: mudo,
    );
  }

  /// Recebe um id da pílula e executa o que ele pede.
  ///
  /// Devolve `null` quando o id não pede nada (`expandir`, vazio, desconhecido).
  Future<ResultadoDaPilula?> receber(String id) async {
    final limpo = id.trim();
    if (limpo.isEmpty) return null;
    if (TrocaPelaIlha.origemDe(limpo) != null) {
      PlanoDeTroca? plano;
      try {
        plano = await _troca.receber(limpo);
      } catch (_) {
        plano = null;
      }
      return ResultadoDaPilula(
        id: limpo,
        tipo: TipoDeAcaoDaPilula.trocaDeModo,
        ok: plano != null,
        mensagem: plano?.linha ?? '',
      );
    }
    final estado = await _estado();
    final acao = AcaoDaPilula.de(
      limpo,
      lanternaAcesa: estado.lanternaAcesa,
      musicaTocando: estado.musicaTocando,
      mudo: estado.mudo,
    );
    switch (acao.tipo) {
      case TipoDeAcaoDaPilula.ignorar:
        return null;
      case TipoDeAcaoDaPilula.falarAgora:
        await _abrirMicrofone();
        return ResultadoDaPilula(
          id: acao.id,
          tipo: acao.tipo,
          ok: true,
          mensagem: '',
        );
      case TipoDeAcaoDaPilula.pausarEscuta:
        var ok = false;
        try {
          ok = await _pausarEscuta();
        } catch (_) {
          ok = false;
        }
        return ResultadoDaPilula(
          id: acao.id,
          tipo: acao.tipo,
          ok: ok,
          mensagem: ok
              ? 'Escuta pausada.'
              : 'Não foi possível pausar a escuta agora.',
        );
      case TipoDeAcaoDaPilula.trocarTimbre:
        return _trocarTimbre();
      case TipoDeAcaoDaPilula.responderUltima:
        return _responderUltima();
      case TipoDeAcaoDaPilula.abrirTela:
        // “Palco” e “Visão” (bloco 202): o Android já abriu o app com a chave
        // da tela; o Flutter recebe a intenção e a página sobe pelo AbrirTela.
        // Aqui só se confirma que o toque foi reconhecido, sem falar nada.
        return ResultadoDaPilula(
          id: acao.id,
          tipo: acao.tipo,
          ok: true,
          mensagem: '',
        );
      case TipoDeAcaoDaPilula.trocaDeModo:
        // Já tratado acima; mantido para o switch ficar completo.
        return null;
      case TipoDeAcaoDaPilula.comando:
        final frase = acao.frase ?? '';
        var ok = false;
        var mensagem = '';
        var executou = false;
        try {
          final comando = await _executarComando(frase);
          if (comando != null) {
            ok = comando.ok;
            mensagem = comando.mensagem;
            executou = true;
          }
        } catch (_) {
          // Falha da ponte: cai para as tarefas antes de relatar.
        }
        if (!executou) {
          try {
            final tarefa = await _executarTarefa(frase);
            if (tarefa != null) {
              ok = tarefa.ok;
              mensagem = tarefa.mensagem;
              executou = true;
            }
          } catch (_) {
            executou = false;
          }
        }
        if (!executou) {
          ok = false;
          mensagem = 'O toque da pílula não virou comando neste aparelho.';
        }
        var falou = false;
        if (mensagem.trim().isNotEmpty) {
          try {
            falou = await _falar(mensagem);
          } catch (_) {
            falou = false;
          }
        }
        return ResultadoDaPilula(
          id: acao.id,
          tipo: acao.tipo,
          ok: ok,
          mensagem: mensagem,
          frase: frase,
          falou: falou,
        );
    }
  }

  /// Confere se há notificação respondível e relata o que abriu (bloco 204).
  ///
  /// A página do aparelho (com o diálogo de resposta direta) é aberta pelo
  /// Android com `JarvisAbrirTela.EXTRA_TELA = aparelho`. Aqui a resposta é
  /// honesta: sem notificação com campo de resposta, a frase diz isso em vez
  /// de prometer uma resposta que não sai.
  Future<ResultadoDaPilula> _responderUltima() async {
    var ok = false;
    String mensagem;
    try {
      final lista = await _lerNotificacoes();
      final alvo = notificacaoParaResponder(lista);
      ok = alvo != null;
      mensagem = relatoDaRespostaNaPilula(alvo);
    } catch (_) {
      mensagem = falhaAoLerNotificacoes;
    }
    var falou = false;
    try {
      falou = await _falar(mensagem);
    } catch (_) {
      falou = false;
    }
    return ResultadoDaPilula(
      id: 'responderUltima',
      tipo: TipoDeAcaoDaPilula.responderUltima,
      ok: ok,
      mensagem: mensagem,
      falou: falou,
    );
  }

  /// Avança para o próximo perfil de timbre e relata o que a síntese disse.
  ///
  /// Lê o perfil atual, grava o próximo em ciclo e fala o relato. Sem canal
  /// (fora do Android) ou recusa da síntese, a troca falha com o motivo dito;
  /// nunca afirma “aplicado” sem a confirmação do Android.
  Future<ResultadoDaPilula> _trocarTimbre() async {
    var ok = false;
    String mensagem;
    try {
      final atual = await _lerTimbre();
      final proximo = proximoTimbre(atual);
      final resposta = await _definirTimbre(proximo);
      final perfil = timbreDe(resposta.timbre);
      ok = true;
      mensagem = relatoDoTimbre(perfil, aplicado: resposta.aplicado);
    } catch (erro) {
      final motivo = erro is TimbreIndisponivel ? erro.mensagem : '';
      mensagem = falhaAoTrocarTimbre(motivo);
    }
    var falou = false;
    try {
      falou = await _falar(mensagem);
    } catch (_) {
      falou = false;
    }
    return ResultadoDaPilula(
      id: 'trocarTimbre',
      tipo: TipoDeAcaoDaPilula.trocarTimbre,
      ok: ok,
      mensagem: mensagem,
      falou: falou,
    );
  }

  /// Liga os toques da pílula e do atalho uma vez, no `main`.
  ///
  /// Uma única instância do canal (`IlhaService.compartilhada`) recebe os ids;
  /// o mesmo ouvinte decide: troca de persona vai para o takeover, o resto vai
  /// para [receber]. Antes, `PilulaService` e a troca criavam donos diferentes
  /// do mesmo canal e o último sobrescrevia o `aoAcao` do outro.
  static IlhaService ligar({
    IlhaService? ilha,
    AcoesDaPilulaService? acoes,
    TrocaPelaIlhaService? troca,
  }) {
    final servico = ilha ?? IlhaService.compartilhada;
    final deTroca = troca ?? TrocaPelaIlhaService();
    final executor = acoes ?? AcoesDaPilulaService(troca: deTroca);
    servico.aoAcao = (id) {
      if (TrocaPelaIlha.origemDe(id) != null) {
        unawaited(deTroca.receber(id));
        return;
      }
      unawaited(executor.receber(id));
    };
    // O atalho do sistema chega como intenção do Android, não pela pílula.
    SistemaAndroid.intencoes.listen((intencao) {
      if (TrocaPelaIlha.origemDe(intencao.acao) == null) return;
      unawaited(deTroca.receber(intencao.acao));
    });
    return servico;
  }
}
