import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/conta_google.dart';
import '../core/novidades.dart';
import '../core/palco.dart';

/// Guarda o que a abertura do app já viu: e-mails conhecidos, o dia em que as
/// notícias recentes já apareceram e a conta Google usada.
class AberturaStore {
  AberturaStore._();

  static const chaveVistos = 'jarvis.abertura.emails.v1';
  static const chaveEstado = 'jarvis.abertura.estado.v1';

  static Future<SharedPreferences?> _abrir() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  static Future<({Set<String> vistos, Map<String, Object?> estado})>
      ler() async {
    final prefs = await _abrir();
    if (prefs == null) return (vistos: <String>{}, estado: <String, Object?>{});
    var vistos = <String>{};
    var estado = <String, Object?>{};
    try {
      vistos = vistosDeTexto(prefs.getString(chaveVistos) ?? '');
    } catch (_) {}
    try {
      final bruto = prefs.getString(chaveEstado);
      if (bruto != null) {
        final dados = jsonDecode(bruto);
        if (dados is Map) estado = Map<String, Object?>.from(dados);
      }
    } catch (_) {}
    return (vistos: vistos, estado: estado);
  }

  static Future<void> salvar(
      Set<String> vistos, Map<String, Object?> estado) async {
    final prefs = await _abrir();
    if (prefs == null) return;
    try {
      await prefs.setString(chaveVistos, vistosParaTexto(vistos));
      await prefs.setString(chaveEstado, jsonEncode(estado));
    } catch (_) {}
  }
}

/// Alerta de abertura: e-mails novos desde a última abertura e notícias
/// recentes (uma vez por dia).
///
/// Nada aqui inventa conteúdo: falha de rede, conta ausente ou lista vazia
/// deixam aquela parte de fora. Sem nada para dizer, devolve texto vazio.
class AberturaService {
  AberturaService({
    this.emails,
    this.conta,
    this.noticias,
    DateTime Function()? agora,
  }) : _agora = agora ?? DateTime.now;

  /// E-mails importantes de hoje; nulo quando a conta Google não está conectada.
  final Future<List<EmailImportante>> Function()? emails;

  /// E-mail da conta Google conectada (para notar troca de conta).
  final Future<String> Function()? conta;

  /// Manchetes recentes; nulo quando não há como buscar.
  final Future<List<ItemPalco>> Function()? noticias;

  final DateTime Function() _agora;

  Future<String> boasVindas() async {
    final lido = await AberturaStore.ler();
    var vistos = lido.vistos;
    final estado = Map<String, Object?>.of(lido.estado);
    final agora = _agora();
    String dois(int v) => v.toString().padLeft(2, '0');
    final dia = '${agora.year}-${dois(agora.month)}-${dois(agora.day)}';
    final iniciado = estado['iniciado'] == true;
    final contaSalva = estado['conta']?.toString() ?? '';
    final noticiasDia = estado['noticiasDia']?.toString() ?? '';
    final partes = <String>[];
    var mudou = false;

    final buscarEmails = emails;
    if (buscarEmails != null) {
      try {
        final atuais = await buscarEmails();
        var contaAtual = '';
        try {
          contaAtual = (await conta?.call())?.trim() ?? '';
        } catch (_) {
          contaAtual = '';
        }
        final mesmaConta = contaAtual.isEmpty ||
            contaSalva.isEmpty ||
            contaAtual == contaSalva;
        // Primeira vez (ou conta nova): só marca como visto, sem alarme falso.
        if (iniciado && mesmaConta) {
          final alerta = textoAlertaEmailNovo(emailsNovos(atuais, vistos));
          if (alerta.isNotEmpty) partes.add(alerta);
        }
        final novosVistos = vistosComAtuais(vistos, atuais);
        if (novosVistos.length != vistos.length) {
          vistos = novosVistos;
          mudou = true;
        }
        if (!iniciado || (contaAtual.isNotEmpty && contaAtual != contaSalva)) {
          estado['iniciado'] = true;
          if (contaAtual.isNotEmpty) estado['conta'] = contaAtual;
          mudou = true;
        }
      } catch (_) {
        // Sem rede ou sem permissão: a abertura segue sem alerta de e-mail.
      }
    }

    final buscarNoticias = noticias;
    if (buscarNoticias != null && noticiasDia != dia) {
      try {
        final itens = await buscarNoticias();
        final texto = textoNoticiasRecentes(itens);
        if (texto.isNotEmpty) {
          partes.add(texto);
          estado['noticiasDia'] = dia;
          estado['iniciado'] = true;
          mudou = true;
        }
      } catch (_) {
        // Notícias fora do ar: tenta de novo na próxima abertura.
      }
    }

    if (mudou) await AberturaStore.salvar(vistos, estado);
    return partes.join('\n\n');
  }
}
