import 'dart:async';

import 'package:flutter/services.dart';

import '../core/ferramentas.dart';
import '../core/laco_agente.dart';
import '../core/plano_persistente.dart';
import 'agente_service.dart';
import 'planos_store.dart';

/// Quem executa um passo guardado e devolve o recibo (injetável no teste).
typedef ExecutorDePassoPersistente = Future<ReciboFerramenta> Function(
    PlanoPersistente plano, PassoPersistente passo);

/// Quem mostra a notificação (injetável no teste).
typedef NotificadorDePlano = Future<bool> Function(String titulo, String texto);

/// Retomada dos planos persistentes na abertura do app (bloco 7C).
///
/// Mesmo desenho de `BriefingAoAbrir` e `RotinasAoAbrir`: roda uma vez ao
/// abrir/retomar o app, sem segurar a tela.
///
/// Regras:
/// - plano em curso continua do próximo passo pendente, mantendo os recibos
///   dos passos já concluídos (cada passo é gravado antes do seguinte);
/// - plano esperando permissão fica parado: não executa sem o “sim”;
/// - plano vencido não retoma e vira falha com motivo;
/// - notificação só em resultado, bloqueio ou pedido de decisão — plano que
///   apenas continuou em curso não avisa.
class PlanosAoAbrir {
  const PlanosAoAbrir._();

  static const MethodChannel canalAvisos =
      MethodChannel('com.jarvis.nova/briefing');

  static bool _rodando = false;

  /// Executor padrão de um passo guardado: usa o executor único do bloco 7A
  /// pelo roteador. Ferramenta sem rota reconhecida devolve recibo de falha.
  static Future<ReciboFerramenta> executarPassoPadrao(
    PlanoPersistente plano,
    PassoPersistente passo,
  ) async {
    final chamada = ChamadaFerramenta(
      ferramenta: passo.ferramenta,
      parametros: passo.parametros,
      textoOriginal: plano.pedido,
    );
    return AgenteService.executarComRoteador(chamada);
  }

  static Future<bool> _notificarPadrao(String titulo, String texto) async {
    try {
      final dados = await canalAvisos.invokeMapMethod<Object?, Object?>(
        'notificar',
        {'titulo': titulo, 'texto': texto},
      );
      return dados?['ok'] == true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _avisarSePreciso(
    PlanoPersistente plano,
    NotificadorDePlano avisar,
  ) async {
    // Notificação só em resultado, bloqueio ou decisão.
    if (avisoDoPlano(plano) == TipoAviso.nenhum) return;
    try {
      await avisar(tituloDoAviso(plano), textoDoAviso(plano));
    } catch (_) {
      // Notificação que falha não desfaz o plano já gravado.
    }
  }

  /// Retoma os planos guardados. Devolve as decisoes tomadas.
  ///
  /// [executarPasso] e [notificar] são injetáveis; [maxPassosPorAbertura]
  /// limita o quanto uma abertura pode andar para não prender o app.
  static Future<List<RetomadaDoPlano>> executar({
    PlanosStore? store,
    ExecutorDePassoPersistente? executarPasso,
    NotificadorDePlano? notificar,
    DateTime? agora,
    Duration validade = validadePlano,
    int maxPassosPorAbertura = 8,
  }) async {
    if (_rodando) return const [];
    _rodando = true;
    try {
      final loja = store ?? await PlanosStore.abrir();
      final avisar = notificar ?? _notificarPadrao;
      final executar = executarPasso ?? executarPassoPadrao;
      final quando = agora ?? DateTime.now();
      final decisoes = <RetomadaDoPlano>[];

      for (final plano in loja.listarRetomaveis(
          agora: quando, validade: validade)) {
        var atual = plano;
        final decisao = atual.retomarDe(quando, validade: validade);
        decisoes.add(decisao);
        atual = decisao.plano;

        if (decisao.acao == AcaoDaRetomada.vencido) {
          await loja.salvar(atual);
          await _avisarSePreciso(atual, avisar);
          continue;
        }
        if (decisao.acao == AcaoDaRetomada.esperarPermissao) {
          await loja.salvar(atual);
          await _avisarSePreciso(atual, avisar);
          continue;
        }
        if (decisao.acao != AcaoDaRetomada.executar) continue;

        await loja.salvar(atual);
        if (atual.estado == EstadoTarefa.esperandoPermissao) {
          await _avisarSePreciso(atual, avisar);
          continue;
        }
        var andou = 0;
        while (andou < maxPassosPorAbertura) {
          final passo = atual.proximoPassoPendente;
          if (passo == null ||
              atual.estado.encerrado ||
              atual.estado == EstadoTarefa.esperandoPermissao ||
              passo.estado == EstadoPasso.aguardandoPermissao ||
              ParadaDeEmergencia.parada) {
            break;
          }
          final recibo = await executar(atual, passo);
          atual = atual.comPassoConcluido(passo.ordem, recibo);
          await loja.salvar(atual);
          andou++;
          // Permissão pendente ou falha param o plano até a próxima decisão;
          // o recibo já ficou guardado.
          if (recibo.pendenteDeConfirmacao || !recibo.ok) break;
        }
        await _avisarSePreciso(atual, avisar);
      }
      return decisoes;
    } catch (_) {
      // Plano quebrado não pode impedir o app de abrir.
      return const [];
    } finally {
      _rodando = false;
    }
  }

  /// Versão que não segura a abertura do app.
  static void iniciar() {
    unawaited(executar());
  }
}
