import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/persona.dart';
import '../core/troca_ilha.dart';
import '../core/troca_persona.dart';
import 'abrir_tela.dart';
import 'hotword_modo_service.dart';
import 'ilha_service.dart';
import 'persona_service.dart';
import 'sistema_android.dart';
import 'takeover_page.dart';

/// Liga o toque de modo da pílula ao takeover do app.
///
/// A pílula avisa pelo canal `com.jarvis.nova/ilha` com o id `trocarModo`. Aqui
/// o toque vira o mesmo `TakeoverPage` da voz; ao fim (ou ao pular), a persona é
/// aplicada e gravada. Sem navegador pronto nada é desenhado e a persona **não**
/// muda: melhor não trocar do que trocar pela metade.
class TrocaPelaIlhaService {
  TrocaPelaIlhaService({Persona? inicial, GlobalKey<NavigatorState>? navegador})
      : _troca = TrocaDePersona(inicial: inicial),
        _navegador = navegador;

  final TrocaDePersona _troca;
  final GlobalKey<NavigatorState>? _navegador;

  Persona get persona => _troca.personaAtual;

  /// Recebe um id de ação (pílula ou atalho); devolve o plano quando é a troca.
  ///
  /// A origem vem do id: `trocarModo` é a pílula; `trocarModoAtalho` é o
  /// atalho do sistema. O resto do caminho é o mesmo.
  PlanoDeTroca? entender(String acao) {
    final origem = TrocaPelaIlha.origemDe(acao);
    if (origem == null) return null;
    return _troca.iniciar(
      TrocaPelaIlha.destino(_troca.personaAtual),
      origem: origem,
    );
  }

  /// Trata o toque: abre o takeover e aplica a troca no fim.
  ///
  /// Devolve o plano concluído, ou `null` quando o id não é a troca ou quando
  /// não há tela para desenhar.
  Future<PlanoDeTroca?> receber(String acao) async {
    final plano = entender(acao);
    if (plano == null) return null;
    final destino = (_navegador ?? AbrirTela.navegador).currentState;
    if (destino == null) {
      _troca.cancelar();
      return null;
    }
    try {
      await destino.push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => TakeoverPage(plano: plano),
      ));
    } catch (_) {
      // Rota recusada: a troca não aconteceu, e a persona continua a de antes.
      _troca.cancelar();
      return null;
    }
    final concluido = _troca.concluir();
    if (concluido != null) {
      await const PersonaService().gravar(concluido.para);
      // Fase 6: a palavra que acorda o assistente muda com a persona.
      await HotwordModoService().aplicar(persona: concluido.para);
    }
    return concluido;
  }

  /// Escuta a pílula e o atalho do sistema. Chamado uma vez em `main`.
  static IlhaService ligar({IlhaService? ilha}) {
    final servico = ilha ?? IlhaService.compartilhada;
    servico.aoAcao = (acao) {
      if (TrocaPelaIlha.origemDe(acao) == null) return;
      unawaited(TrocaPelaIlhaService().receber(acao));
    };
    // O atalho do sistema chega como intenção do Android, não pela pílula.
    SistemaAndroid.intencoes.listen((intencao) {
      if (TrocaPelaIlha.origemDe(intencao.acao) == null) return;
      unawaited(TrocaPelaIlhaService().receber(intencao.acao));
    });
    return servico;
  }
}
