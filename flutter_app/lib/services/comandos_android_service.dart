import 'package:flutter/services.dart';

import '../core/comandos_android.dart';
import '../core/execucao.dart';
import '../core/localizacao.dart';
import '../core/portao_tatico.dart';

class ResultadoComando {
  const ResultadoComando(
      {required this.ok,
      required this.mensagem,
      this.ambiguo = false,
      this.acao = '',
      this.caminho = ''});
  final bool ok;
  final String mensagem;
  final bool ambiguo;

  /// O que foi executado, em texto curto; entra no histórico do aparelho.
  final String acao;

  /// Etapas cumpridas pela máquina de estados, com o ponto de parada quando
  /// falhou. Vazio nos comandos que ainda não passam por ela.
  final String caminho;
}

typedef ChamadaComando = Future<Map<Object?, Object?>?> Function(
    String metodo, Map<String, Object?> argumentos);

/// Estado lido do Android pelos comandos: lanterna e volume de mídia.
class EstadoDosComandos {
  const EstadoDosComandos({
    this.lanternaDisponivel = false,
    this.lanternaAcesa = false,
    this.volume,
  });

  final bool lanternaDisponivel;
  final bool lanternaAcesa;
  final int? volume;

  static EstadoDosComandos? deMapa(Object? dados) {
    if (dados is! Map) return null;
    final v = dados['volume'];
    return EstadoDosComandos(
      lanternaDisponivel: dados['lanterna'] == true,
      lanternaAcesa: dados['ligada'] == true,
      volume: v is num ? v.toInt() : null,
    );
  }
}

class ExecutorComandosAndroid {
  ExecutorComandosAndroid({ChamadaComando? chamada, this.ativo = true})
      : _chamada = chamada ?? _canalPadrao;

  static const canal = MethodChannel('com.jarvis.nova/comandos');

  /// Falso quando a interface roda em teste ou em plataforma sem a ponte Android.
  final bool ativo;
  final ChamadaComando _chamada;

  static Future<Map<Object?, Object?>?> _canalPadrao(
      String metodo, Map<String, Object?> argumentos) {
    return canal.invokeMapMethod<Object?, Object?>(metodo, argumentos);
  }

  /// Lê o estado do aparelho sem mudar nada: lanterna e volume de mídia.
  ///
  /// Devolve `null` fora do Android ou quando o Android não responde; quem
  /// chama não inventa estado.
  Future<EstadoDosComandos?> estado() async {
    if (!ativo) return null;
    try {
      final resposta = await _chamada('estado', const {});
      return EstadoDosComandos.deMapa(resposta);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Devolve `null` quando o texto não é um comando Android e deve seguir para a conversa.
  Future<ResultadoComando?> executar(String texto) async {
    final comando = InterpretadorComandos.interpretar(texto);
    if (comando == null) return null;
    // Modo tático: o grupo aparelho precisa estar liberado. A recusa acontece
    // antes da ponte, então o Android nem recebe o pedido.
    final bloqueio = PortaoTatico.doComando(comando);
    if (bloqueio != null) {
      return ResultadoComando(
          ok: false, mensagem: bloqueio, acao: comando.resumo);
    }
    // Abertura de app passa pela máquina de estados: preparar → achar o app →
    // pedir ao Android → verificar → relatar. Quando o Android encontra mais de
    // um app, nada foi aberto e a falha fica em "achar o alvo".
    final execucao = comando is ComandoAbrirApp
        ? (Execucao(
            PlanoDeExecucao.abrirApp(nome: comando.nome),
            pedido: texto.trim(),
          )..concluir(Etapa.preparar))
        : null;
    if (!ativo) {
      execucao?.falharEm(
          'Comandos do Android só funcionam no app Android instalado.',
          etapa: Etapa.preparar);
      return ResultadoComando(
        ok: false,
        mensagem:
            'Comandos do Android só funcionam no app Android instalado.',
        caminho: execucao?.caminho ?? '',
      );
    }
    try {
      final resposta = switch (comando) {
        ComandoLanterna(:final ligar) =>
          await _chamada('lanterna', {'ligar': ligar}),
        ComandoVolume(:final percentual, :final delta, :final duracaoMinutos) =>
          await _chamada('volume', {
            'canal': 'musica',
            'percentual': percentual,
            'delta': delta,
            if (duracaoMinutos != null) 'duracaoMinutos': duracaoMinutos,
          }),
        ComandoAbrirApp(:final nome) =>
          await _chamada('abrirApp', {'nome': nome}),
        ComandoAlarme(:final hora, :final minuto) =>
          await _chamada('alarme', {'hora': hora, 'minuto': minuto}),
        ComandoLocalizacao() => await _chamada('localizacao', const {}),
      };
      if (comando is ComandoLocalizacao) {
        final local = LocalizacaoAparelho.deMapa(resposta);
        return ResultadoComando(
            ok: local.valida,
            mensagem: fraseLocalizacao(local),
            acao: comando.resumo);
      }
      if (resposta == null) {
        execucao?.falharEm('o Android não devolveu o resultado do comando');
        return ResultadoComando(
            ok: false,
            mensagem: 'O Android não devolveu o resultado do comando.',
            caminho: execucao?.caminho ?? '');
      }
      final ambiguo = resposta['ambiguo'] == true;
      final mensagem = resposta['mensagem']?.toString() ??
          (ambiguo
              ? 'Preciso que você diga qual app.'
              : 'Comando executado.');
      if (execucao != null) {
        if (ambiguo) {
          execucao.falharEm(mensagem);
        } else {
          execucao.concluirTudo();
        }
      }
      return ResultadoComando(
        ok: !ambiguo,
        ambiguo: ambiguo,
        acao: comando.resumo,
        mensagem: mensagem,
        caminho: execucao?.caminho ?? '',
      );
    } on MissingPluginException {
      execucao?.falharEm(
          'este aparelho não tem a ponte nativa de comandos do Jarvis');
      return ResultadoComando(
          ok: false,
          acao: comando.resumo,
          mensagem:
              'Este aparelho não tem a ponte nativa de comandos do Jarvis.',
          caminho: execucao?.caminho ?? '');
    } on PlatformException catch (erro) {
      final motivo = erro.message?.trim().isNotEmpty == true
          ? erro.message!
          : 'O Android recusou o comando.';
      // O código do erro diz onde parou: app não encontrado é falha de alvo;
      // qualquer outra coisa é falha na hora de abrir. Sem isso o caminho
      // acusaria a etapa errada.
      final semAlvo = erro.code == 'app_nao_encontrado' || erro.code == 'sem_app';
      execucao?.falharEm(motivo, etapa: semAlvo ? Etapa.acharAlvo : Etapa.abrir);
      return ResultadoComando(
          ok: false,
          acao: comando.resumo,
          mensagem: motivo,
          caminho: execucao?.caminho ?? '');
    } catch (_) {
      execucao?.falharEm('não foi possível executar o comando no Android');
      return ResultadoComando(
          ok: false,
          acao: comando.resumo,
          mensagem: 'Não foi possível executar o comando no Android.',
          caminho: execucao?.caminho ?? '');
    }
  }
}
