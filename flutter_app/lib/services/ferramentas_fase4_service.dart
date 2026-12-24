import 'package:flutter/services.dart';

import '../core/agenda_google.dart';
import '../core/ferramentas_fase4.dart';
import '../core/gmail.dart';
import '../core/google_resposta.dart';
import '../core/noticias_manchetes.dart';
import 'agenda_google_service.dart';
import 'gmail_service.dart';
import 'noticias_service.dart';

/// Executa os comandos da Fase 4 no roteador, com confirmação nas ações de
/// risco. Devolve sempre uma [RespostaGoogle] ou um pedido de confirmação.
class FerramentasFase4Service {
  FerramentasFase4Service({
    GmailService? gmail,
    AgendaGoogleService? agenda,
    NoticiasService? noticias,
  })  : _gmail = gmail ?? GmailService(),
        _agenda = agenda ?? AgendaGoogleService(),
        _noticias = noticias ?? NoticiasService();

  final GmailService _gmail;
  final AgendaGoogleService _agenda;
  final NoticiasService _noticias;

  /// Executa o comando. Ações que pedem confirmação só rodam com
  /// [confirmado] verdadeiro; sem isso devolve pedido pendente.
  Future<RespostaGoogle> executar(
    ComandoFase4 comando, {
    bool confirmado = false,
  }) async {
    if (comando.exigeConfirmacao && !confirmado) {
      return RespostaGoogle.ok({
        'pendenteDeConfirmacao': true,
        'pergunta': confirmacaoDaFerramenta(comando),
        'ferramenta': comando.ferramenta.id,
      });
    }
    final p = comando.parametros;
    switch (comando.ferramenta) {
      case FerramentaFase4.emailListar:
      case FerramentaFase4.emailLer:
        final consulta = (p['consulta'] ?? '').toString();
        final limite = (p['limite'] as num?)?.toInt() ?? 5;
        if (comando.ferramenta == FerramentaFase4.emailLer &&
            (p['texto'] ?? '').toString().isNotEmpty) {
          return _gmail.buscar(consulta.isEmpty ? '${p['texto']}' : consulta,
              limite: limite);
        }
        return _gmail.buscar(consulta, limite: limite);
      case FerramentaFase4.emailResponder:
        return _gmail.criarRascunho(
          para: (p['destinatario'] ?? '').toString(),
          assunto: 'Re: ${(p['assunto'] ?? '').toString()}'.trim(),
          corpo: (p['corpo'] ?? '').toString(),
        );
      case FerramentaFase4.emailEnviar:
        return _gmail.enviar(
          para: (p['destinatario'] ?? '').toString(),
          assunto: (p['assunto'] ?? '').toString(),
          corpo: (p['corpo'] ?? '').toString(),
          confirmado: confirmado,
        );
      case FerramentaFase4.agendaListar:
        return _agenda.eventos(dias: (p['dias'] as num?)?.toInt() ?? 7);
      case FerramentaFase4.tarefasListar:
        return _agenda.tarefas();
      case FerramentaFase4.agendaCriar:
        final inicioMs = (p['inicioMs'] as num?)?.toInt() ?? 0;
        if (inicioMs <= 0) {
          return const RespostaGoogle.erro(
              CodigoGoogle.invalido, 'Informe a data e a hora do evento.');
        }
        return _agenda.criarEvento(
          titulo: (p['titulo'] ?? '').toString(),
          inicio: DateTime.fromMillisecondsSinceEpoch(inicioMs),
        );
      case FerramentaFase4.noticiasManchetes:
        return _noticias.buscar(consulta: (p['consulta'] ?? '').toString());
    }
  }

  /// Atalho de texto: interpreta e executa quando reconhecer um comando.
  Future<RespostaGoogle?> executarTexto(
    String texto, {
    bool confirmado = false,
    DateTime? agora,
  }) async {
    final comando = interpretarComandoFase4(texto, agora: agora);
    if (comando == null) return null;
    return executar(comando, confirmado: confirmado);
  }

  /// Frase falada curta a partir da resposta estruturada.
  static String fraseDaResposta(FerramentaFase4 ferramenta, RespostaGoogle r) {
    if (!r.ok) return r.erro.isEmpty ? 'Não deu para concluir.' : r.erro;
    final dados = r.dados;
    if (dados is Map && dados['pendenteDeConfirmacao'] == true) {
      return (dados['pergunta'] ?? 'Confirma?').toString();
    }
    final itens = dados is Map ? dados['itens'] : null;
    if (ferramenta == FerramentaFase4.emailListar ||
        ferramenta == FerramentaFase4.emailLer) {
      final lista = <MensagemGmail>[];
      if (itens is List) {
        for (final item in itens) {
          lista.add(MensagemGmail.deJson(item));
        }
      }
      return resumirMensagensGmail(lista);
    }
    if (ferramenta == FerramentaFase4.agendaListar) {
      final lista = <EventoGoogle>[];
      if (itens is List) {
        for (final item in itens) lista.add(EventoGoogle.deJson(item));
      }
      return resumirAgenda(lista);
    }
    if (ferramenta == FerramentaFase4.tarefasListar) {
      final lista = <TarefaGoogle>[];
      if (itens is List) {
        for (final item in itens) lista.add(TarefaGoogle.deJson(item));
      }
      return resumirTarefas(lista);
    }
    if (ferramenta == FerramentaFase4.noticiasManchetes) {
      final lista = <Manchete>[];
      final brutos = dados is Map ? dados['manchetes'] : null;
      if (brutos is List) {
        for (final item in brutos) lista.add(Manchete.deJson(item));
      }
      final aviso = dados is Map ? (dados['aviso'] ?? '').toString() : '';
      final resumo = resumoManchetes(lista);
      return aviso.isEmpty ? resumo : '$resumo $aviso';
    }
    return 'Feito.';
  }

  /// `true` quando o texto é um comando da Fase 4.
  static bool reconhece(String texto) =>
      interpretarComandoFase4(texto) != null;

  /// Trata o erro de canal ausente sem esconder: devolve `null` fora do Android.
  static bool ehIndisponivel(RespostaGoogle r) =>
      r.codigo == CodigoGoogle.naoConfigurado;

  /// Evita import não usado em ambientes sem o canal: mantém o tipo exposto.
  static const MethodChannel canalPadrao = MethodChannel('com.jarvis.nova/google');
}
