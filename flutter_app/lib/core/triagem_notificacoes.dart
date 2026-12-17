/// A triagem de notificações — Fase 7 do roteiro.
///
/// O roteiro pede o que o ULTRON já tem: decidir o que falar, em vez de ler
/// tudo ou nada. As regras, nesta primeira versão:
///
/// - **remetente silenciado** — o app ou o título contém um nome da lista:
///   a notificação nunca é falada, nem de dia nem de noite;
/// - **urgente** — o app/título é VIP ou o texto traz uma palavra de urgência
///   (“agora”, “ligar”, “hospital”…): passa sempre;
/// - **modo noturno** — entre 22h e 7h, só o urgente é falado;
/// - **só urgente** — quando ligado, o normal fica de fora a qualquer hora.
///
/// A triagem decide o que **falar**, não apaga a notificação: a lista continua
/// inteira na tela. Nada aqui inventa remetente ou urgência que o texto não tem.
///
/// Dart puro: testável sem aparelho.
library;

import 'aparelho.dart';

/// O que a triagem decide sobre uma notificação.
enum UrgenciaNotificacao {
  /// Passa sempre: palavra de urgência ou app VIP.
  urgente,

  /// Passa de dia; fica de fora à noite ou com “só urgente”.
  normal,

  /// Nunca é falada: remetente silenciado.
  silenciada,
}

/// As regras configuradas pela pessoa.
class RegrasDaTriagem {
  const RegrasDaTriagem({
    this.appsVip = const {},
    this.palavrasUrgentes = padraoDeUrgencia,
    this.remetentesSilenciados = const {},
    this.modoNoturno = true,
    this.soUrgente = false,
    this.inicioNoite = 22,
    this.fimNoite = 7,
  });

  /// Palavras que fazem uma notificação urgente por padrão.
  static const Set<String> padraoDeUrgencia = {
    'urgente',
    'agora',
    'ligar',
    'ligue',
    'emergencia',
    'atrasado',
    'atrasada',
    'remedio',
    'acidente',
    'hospital',
    'socorro',
  };

  /// Apps (ou títulos) que sempre passam.
  final Set<String> appsVip;

  /// Palavras que marcam urgência, sem acento e em minúsculas.
  final Set<String> palavrasUrgentes;

  /// Apps ou remetentes que nunca são falados.
  final Set<String> remetentesSilenciados;

  /// Liga a regra da noite (22h–7h por padrão).
  final bool modoNoturno;

  /// Quando ligado, só o urgente é falado, de dia ou de noite.
  final bool soUrgente;

  final int inicioNoite;
  final int fimNoite;

  static const RegrasDaTriagem padrao = RegrasDaTriagem();

  RegrasDaTriagem copiarCom({
    Set<String>? appsVip,
    Set<String>? palavrasUrgentes,
    Set<String>? remetentesSilenciados,
    bool? modoNoturno,
    bool? soUrgente,
  }) =>
      RegrasDaTriagem(
        appsVip: appsVip ?? this.appsVip,
        palavrasUrgentes: palavrasUrgentes ?? this.palavrasUrgentes,
        remetentesSilenciados:
            remetentesSilenciados ?? this.remetentesSilenciados,
        modoNoturno: modoNoturno ?? this.modoNoturno,
        soUrgente: soUrgente ?? this.soUrgente,
        inicioNoite: inicioNoite,
        fimNoite: fimNoite,
      );

  Map<String, Object?> paraJson() => {
        'appsVip': appsVip.toList()..sort(),
        'palavrasUrgentes': palavrasUrgentes.toList()..sort(),
        'remetentesSilenciados': remetentesSilenciados.toList()..sort(),
        'modoNoturno': modoNoturno,
        'soUrgente': soUrgente,
      };

  /// Lê as regras; campo inválido volta ao padrão, sem lançar.
  static RegrasDaTriagem deJson(Map<String, Object?> dados) {
    Set<String> lista(Object? valor) => valor is List
        ? {
            for (final item in valor)
              if (item is String && item.trim().isNotEmpty)
                item.trim().toLowerCase()
          }
        : const {};
    final palavras = lista(dados['palavrasUrgentes']);
    return RegrasDaTriagem(
      appsVip: lista(dados['appsVip']),
      palavrasUrgentes:
          palavras.isEmpty ? padraoDeUrgencia : palavras,
      remetentesSilenciados: lista(dados['remetentesSilenciados']),
      modoNoturno: dados['modoNoturno'] is bool
          ? dados['modoNoturno'] as bool
          : true,
      soUrgente: dados['soUrgente'] == true,
    );
  }
}

class TriagemNotificacoes {
  const TriagemNotificacoes._();

  /// Letras minúsculas e sem acento, para comparar sem errar.
  static String normalizar(String texto) {
    const comAcento = 'áàâãäéèêëíìîïóòôõöúùûüç';
    const semAcento = 'aaaaaeeeeiiiiooooouuuuc';
    final minusculo = texto.toLowerCase();
    final saida = StringBuffer();
    for (final letra in minusculo.split('')) {
      final posicao = comAcento.indexOf(letra);
      saida.write(posicao >= 0 ? semAcento[posicao] : letra);
    }
    return saida.toString();
  }

  /// Algum item da lista aparece no texto?
  static bool contem(Set<String> itens, String texto) {
    final alvo = normalizar(texto);
    for (final item in itens) {
      final chave = normalizar(item.trim());
      if (chave.isNotEmpty && alvo.contains(chave)) return true;
    }
    return false;
  }

  /// Está dentro da janela da noite? Aceita janela que cruza a meia-noite.
  static bool noPeriodoNoturno(DateTime agora, RegrasDaTriagem regras) {
    final hora = agora.hour;
    if (regras.inicioNoite == regras.fimNoite) return false;
    if (regras.inicioNoite < regras.fimNoite) {
      return hora >= regras.inicioNoite && hora < regras.fimNoite;
    }
    return hora >= regras.inicioNoite || hora < regras.fimNoite;
  }

  /// Classifica uma notificação.
  static UrgenciaNotificacao classificar(
    NotificacaoAparelho notificacao,
    RegrasDaTriagem regras, {
    DateTime? agora,
  }) {
    final quando = agora ?? DateTime.now();
    final cabeca = '${notificacao.app} ${notificacao.titulo}';
    final corpo = '${notificacao.titulo} ${notificacao.texto}';

    if (contem(regras.remetentesSilenciados, cabeca)) {
      return UrgenciaNotificacao.silenciada;
    }
    if (contem(regras.appsVip, cabeca)) return UrgenciaNotificacao.urgente;
    if (contem(regras.palavrasUrgentes, corpo)) {
      return UrgenciaNotificacao.urgente;
    }
    if (regras.soUrgente) return UrgenciaNotificacao.silenciada;
    if (regras.modoNoturno && noPeriodoNoturno(quando, regras)) {
      return UrgenciaNotificacao.silenciada;
    }
    return UrgenciaNotificacao.normal;
  }

  /// As notificações que a triagem deixa falar, na ordem recebida.
  static List<NotificacaoAparelho> visiveis(
    List<NotificacaoAparelho> lista,
    RegrasDaTriagem regras, {
    DateTime? agora,
  }) =>
      [
        for (final n in lista)
          if (classificar(n, regras, agora: agora) !=
              UrgenciaNotificacao.silenciada)
            n,
      ];

  /// Quantas a triagem cala nesta lista.
  static int caladas(
    List<NotificacaoAparelho> lista,
    RegrasDaTriagem regras, {
    DateTime? agora,
  }) =>
      lista.length - visiveis(lista, regras, agora: agora).length;

  /// Frases para ler em voz alta, já triadas.
  static List<String> frasesDeLeitura(
    List<NotificacaoAparelho> lista,
    RegrasDaTriagem regras, {
    DateTime? agora,
    int limite = 5,
  }) {
    final quantas = limite < 1 ? 1 : limite;
    return [
      for (final n in visiveis(lista, regras, agora: agora).take(quantas))
        if (n.fraseLeitura.trim().isNotEmpty) n.fraseLeitura,
    ];
  }

  /// Resumo de uma linha para a tela.
  static String resumo(
    List<NotificacaoAparelho> lista,
    RegrasDaTriagem regras, {
    DateTime? agora,
  }) {
    final quando = agora ?? DateTime.now();
    final caladasAgora = caladas(lista, regras, agora: quando);
    final noite = regras.modoNoturno && noPeriodoNoturno(quando, regras);
    final partes = <String>[
      '${visiveis(lista, regras, agora: quando).length} para falar',
      '$caladasAgora calada(s)',
      if (noite) 'modo noturno',
      if (regras.soUrgente) 'só urgente',
    ];
    return partes.join(' · ');
  }
}
