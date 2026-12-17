/// O histórico de notificações — Fase 7 do roteiro.
///
/// O roteiro pede o que o ULTRON guarda em SQLite: “o que chegou enquanto eu
/// dirigia”, com reciclagem de 7, 14 ou 30 dias e os aplicativos de banco fora.
/// Aqui ficam as **regras**: o que entra, o que envelhece, o que é banco e como
/// a lista é contada e lida. O arquivo em disco fica em
/// `services/historico_notificacoes_store.dart`.
///
/// O JARVIS guarda uma cópia do que já leu. Nada é apagado do Android e nada é
/// inventado: item sem app válido não entra.
///
/// Dart puro: testável sem aparelho.
library;

import 'aparelho.dart';
import 'triagem_notificacoes.dart';

/// Uma notificação já guardada no histórico.
class ItemHistorico {
  const ItemHistorico({
    required this.app,
    required this.titulo,
    required this.texto,
    required this.hora,
    this.pacote = '',
    this.chave = '',
  });

  final String app;
  final String titulo;
  final String texto;
  final DateTime hora;
  final String pacote;
  final String chave;

  /// Identidade do item: a chave do Android quando existe; senão, o conteúdo.
  String get id => chave.isNotEmpty
      ? chave
      : '$pacote|$app|$titulo|$texto|${hora.millisecondsSinceEpoch}';

  /// Frase para leitura em voz alta — só o que existe, sem inventar remetente.
  String get fraseLeitura {
    final corpo = texto.trim().isEmpty ? titulo.trim() : texto.trim();
    final cabeca = titulo.trim().isEmpty || corpo == titulo.trim()
        ? app
        : '$app: ${titulo.trim()}';
    return corpo.isEmpty ? cabeca : '$cabeca. $corpo';
  }

  /// O item como notificação do aparelho, para a triagem ou a leitura.
  NotificacaoAparelho comoNotificacao() => NotificacaoAparelho(
        app: app,
        titulo: titulo,
        texto: texto,
        hora: hora,
        chave: chave,
        pacote: pacote,
      );

  Map<String, Object?> paraJson() => {
        'app': app,
        'titulo': titulo,
        'texto': texto,
        'hora': hora.toIso8601String(),
        'pacote': pacote,
        'chave': chave,
      };

  /// Item do JSON; sem app ou sem hora legível, devolve `null`.
  static ItemHistorico? deJson(Object? dados) {
    if (dados is! Map) return null;
    final app = dados['app'];
    if (app is! String || app.trim().isEmpty) return null;
    final hora = dados['hora'];
    final quando = hora is String ? DateTime.tryParse(hora) : null;
    if (quando == null) return null;
    String texto(Object? valor) => valor is String ? valor : '';
    return ItemHistorico(
      app: app,
      titulo: texto(dados['titulo']),
      texto: texto(dados['texto']),
      hora: quando,
      pacote: texto(dados['pacote']),
      chave: texto(dados['chave']),
    );
  }
}

/// As regras do histórico: quanto tempo guardar e se banco entra.
class RegrasDoHistorico {
  const RegrasDoHistorico({
    this.dias = 7,
    this.guardarBancos = false,
    this.appsBancos = padraoDeBancos,
  });

  /// Dias aceitos pela reciclagem: os três do roteiro.
  static const Set<int> diasValidos = {7, 14, 30};

  /// Apps de banco que ficam fora por padrão. A lista é curta e auditável:
  /// casar “banco” no nome pega o resto.
  static const Set<String> padraoDeBancos = {
    'banco',
    'nubank',
    'itau',
    'bradesco',
    'santander',
    'caixa',
    'sicredi',
    'sicoob',
    'picpay',
    'mercadopago',
    'paypal',
  };

  /// Quantos dias o histórico guarda: 7, 14 ou 30.
  final int dias;

  /// Quando falso, notificação de banco não entra e não fica.
  final bool guardarBancos;

  /// Nomes de app/pacote tratados como banco.
  final Set<String> appsBancos;

  static const RegrasDoHistorico padrao = RegrasDoHistorico();

  RegrasDoHistorico copiarCom({
    int? dias,
    bool? guardarBancos,
    Set<String>? appsBancos,
  }) =>
      RegrasDoHistorico(
        dias: dias ?? this.dias,
        guardarBancos: guardarBancos ?? this.guardarBancos,
        appsBancos: appsBancos ?? this.appsBancos,
      );

  Map<String, Object?> paraJson() => {
        'dias': dias,
        'guardarBancos': guardarBancos,
        'appsBancos': appsBancos.toList()..sort(),
      };

  /// Lê as regras; dia fora da lista volta a 7, sem lançar.
  static RegrasDoHistorico deJson(Map<String, Object?> dados) {
    final dias = dados['dias'];
    final listaBancos = dados['appsBancos'];
    final bancos = listaBancos is List
        ? {
            for (final item in listaBancos)
              if (item is String && item.trim().isNotEmpty)
                item.trim().toLowerCase()
          }
        : const <String>{};
    return RegrasDoHistorico(
      dias: dias is int && diasValidos.contains(dias) ? dias : 7,
      guardarBancos: dados['guardarBancos'] == true,
      appsBancos: bancos.isEmpty ? padraoDeBancos : bancos,
    );
  }
}

class HistoricoNotificacoes {
  const HistoricoNotificacoes._();

  /// Teto do arquivo: o excedente mais antigo cai na gravação.
  static const int maximoItens = 500;

  /// O app ou o pacote é de banco?
  static bool ehBanco(ItemHistorico item, RegrasDoHistorico regras) {
    final alvo = TriagemNotificacoes.normalizar('${item.app} ${item.pacote}');
    for (final nome in regras.appsBancos) {
      final chave = TriagemNotificacoes.normalizar(nome.trim());
      if (chave.isNotEmpty && alvo.contains(chave)) return true;
    }
    return false;
  }

  /// Converte a notificação lida em item do histórico.
  ///
  /// `null` quando o banco está fora ou quando a notificação não tem app.
  static ItemHistorico? itemDe(
    NotificacaoAparelho notificacao,
    RegrasDoHistorico regras,
  ) {
    if (notificacao.app.trim().isEmpty) return null;
    final item = ItemHistorico(
      app: notificacao.app,
      titulo: notificacao.titulo,
      texto: notificacao.texto,
      hora: notificacao.hora,
      pacote: notificacao.pacote,
      chave: notificacao.chave,
    );
    if (!regras.guardarBancos && ehBanco(item, regras)) return null;
    return item;
  }

  /// Junta o que já estava guardado com o que acabou de ser lido.
  ///
  /// A mesma chave não duplica: a versão nova substitui a antiga. A lista sai
  /// da mais recente para a mais antiga e já reciclada.
  static List<ItemHistorico> registrar(
    List<ItemHistorico> atuais,
    List<NotificacaoAparelho> novas,
    RegrasDoHistorico regras, {
    DateTime? agora,
  }) {
    final mapa = <String, ItemHistorico>{};
    for (final item in atuais) {
      mapa.putIfAbsent(item.id, () => item);
    }
    for (final notificacao in novas) {
      final item = itemDe(notificacao, regras);
      if (item != null) mapa[item.id] = item;
    }
    final lista = mapa.values.toList()
      ..sort((a, b) => b.hora.compareTo(a.hora));
    return reciclar(lista, regras, agora: agora);
  }

  /// Tira o que passou da idade, o banco (quando fora) e o excedente.
  static List<ItemHistorico> reciclar(
    List<ItemHistorico> itens,
    RegrasDoHistorico regras, {
    DateTime? agora,
  }) {
    final quando = agora ?? DateTime.now();
    final corte = quando.subtract(Duration(days: regras.dias));
    final vivos = [
      for (final item in itens)
        if (!item.hora.isBefore(corte) &&
            (regras.guardarBancos || !ehBanco(item, regras)))
          item,
    ]..sort((a, b) => b.hora.compareTo(a.hora));
    return vivos.length > maximoItens
        ? vivos.sublist(0, maximoItens)
        : vivos;
  }

  /// O que chegou no dia de [dia] (padrão: hoje).
  static List<ItemHistorico> doDia(
    List<ItemHistorico> itens, {
    DateTime? dia,
  }) {
    final quando = dia ?? DateTime.now();
    final inicio = DateTime(quando.year, quando.month, quando.day);
    final fim = inicio.add(const Duration(days: 1));
    return doPeriodo(itens, inicio, fim);
  }

  /// O que chegou entre [de] e [ate] — `ate` fora do intervalo.
  static List<ItemHistorico> doPeriodo(
    List<ItemHistorico> itens,
    DateTime de,
    DateTime ate,
  ) {
    final lista = [
      for (final item in itens)
        if (!item.hora.isBefore(de) && item.hora.isBefore(ate)) item,
    ]..sort((a, b) => b.hora.compareTo(a.hora));
    return lista;
  }

  /// Frases do dia para ler em voz alta, com limite.
  static List<String> frasesDoDia(
    List<ItemHistorico> itens, {
    DateTime? dia,
    int limite = 5,
  }) {
    final quantas = limite < 1 ? 1 : limite;
    return [
      for (final item in doDia(itens, dia: dia).take(quantas))
        if (item.fraseLeitura.trim().isNotEmpty) item.fraseLeitura,
    ];
  }

  /// Quantos itens de banco estão guardados.
  static int bancos(List<ItemHistorico> itens, RegrasDoHistorico regras) =>
      itens.where((item) => ehBanco(item, regras)).length;

  /// Resumo de uma linha: “12 guardada(s) · 7 dias · 3 hoje · bancos fora”.
  static String resumo(
    List<ItemHistorico> itens,
    RegrasDoHistorico regras, {
    DateTime? agora,
  }) {
    final hoje = doDia(itens, dia: agora).length;
    final partes = <String>[
      '${itens.length} guardada(s)',
      '${regras.dias} dia(s)',
      '$hoje hoje',
      if (!regras.guardarBancos) 'bancos fora',
    ];
    return partes.join(' · ');
  }
}
