/// Como a mensagem sai de verdade.
///
/// O caminho antigo era único: abrir o app do WhatsApp com o texto pronto e
/// tentar o envio sem toque pela acessibilidade. Faltava o caminho que o
/// Android oferece antes de qualquer app abrir — responder pela própria
/// notificação (RemoteInput), que sai sem trocar de tela.
///
/// Aqui a escolha é explícita e verificável, e o motivo é dito em voz alta:
/// responder a notificação só é aceito quando a notificação é **daquele app**
/// e menciona **aquela pessoa**. Responder no chat errado seria pior do que
/// abrir o app.
library;

import 'aparelho.dart';

/// Caminho por onde a mensagem vai sair.
enum CanalEntrega {
  /// RemoteInput na notificação: sai sem abrir o app.
  notificacao,

  /// O app abre com o texto pronto e a acessibilidade toca em enviar.
  acessibilidade,

  /// O app abre com o texto no campo; a pessoa confirma.
  appComTexto,

  /// Nenhum caminho possível neste aparelho.
  nenhum,
}

class EntregaDeMensagem {
  const EntregaDeMensagem({
    required this.canal,
    required this.motivo,
    this.chave = '',
  });

  final CanalEntrega canal;

  /// Frase curta que explica a escolha — vai junto da resposta falada.
  final String motivo;

  /// Chave da notificação respondível escolhida; vazia nos outros canais.
  final String chave;

  /// Só o RemoteInput entrega sem abrir tela.
  bool get entregaSozinha => canal == CanalEntrega.notificacao;

  /// Se vale a pena tentar o canal antes de abrir o app.
  bool get valeTentar => canal != CanalEntrega.nenhum;
}

const _dePara = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _simples(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _dePara.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Primeiro nome dito, sem tratamento (“para a Ana”, “pro Murilo”).
String primeiroNome(String destino) {
  final limpo = _simples(destino).replaceAll(RegExp(r'^[^a-z0-9]+'), '');
  final partes = limpo.split(' ').where((p) => p.isNotEmpty).toList();
  if (partes.isEmpty) return '';
  const tratamento = {'o', 'a', 'os', 'as', 'para', 'pro', 'pra', 'do', 'da'};
  for (final parte in partes) {
    if (!tratamento.contains(parte)) return parte;
  }
  return partes.first;
}

bool _soDigitos(String texto) =>
    texto.replaceAll(RegExp(r'[^0-9]'), '').length >= 8;

/// A notificação é daquele app e fala daquela pessoa?
bool notificacaoServe(NotificacaoAparelho notificacao, String pacote,
    String destino) {
  if (!notificacao.respondivel) return false;
  final doApp = pacote.isEmpty ||
      notificacao.pacote == pacote ||
      _simples(notificacao.app).contains(_simples(pacote));
  if (!doApp) return false;
  if (pacote.isEmpty && notificacao.pacote.isEmpty) return false;
  final conversa = _simples('${notificacao.titulo} ${notificacao.texto}');
  if (_soDigitos(destino)) {
    final numero = destino.replaceAll(RegExp(r'[^0-9]'), '');
    return conversa.replaceAll(RegExp(r'[^0-9]'), '').contains(numero);
  }
  final nome = primeiroNome(destino);
  if (nome.isEmpty) return false;
  return conversa.split(' ').contains(nome);
}

/// Escolhe o caminho da mensagem com o que o aparelho informou.
///
/// [notificacoes] vem de `AparelhoService.notificacoes()`; [appInstalado] de
/// `appsDisponiveis()`. Sem notificação da pessoa certa, o canal cai para o
/// app aberto — nunca responde no chat errado.
EntregaDeMensagem escolherEntrega({
  required String pacoteDoApp,
  required String destino,
  required List<NotificacaoAparelho> notificacoes,
  required bool appInstalado,
}) {
  if (destino.trim().isEmpty) {
    return const EntregaDeMensagem(
      canal: CanalEntrega.nenhum,
      motivo: 'Faltou dizer para quem é a mensagem.',
    );
  }
  final candidatas = notificacoes
      .where((n) => notificacaoServe(n, pacoteDoApp, destino))
      .toList()
    ..sort((a, b) => b.hora.compareTo(a.hora));
  if (candidatas.isNotEmpty) {
    return EntregaDeMensagem(
      canal: CanalEntrega.notificacao,
      chave: candidatas.first.chave,
      motivo: 'Respondo pela notificação de ${candidatas.first.app}, '
          'sem abrir o app.',
    );
  }
  if (!appInstalado) {
    return const EntregaDeMensagem(
      canal: CanalEntrega.nenhum,
      motivo: 'Esse app de mensagem não está instalado neste aparelho.',
    );
  }
  return const EntregaDeMensagem(
    canal: CanalEntrega.acessibilidade,
    motivo: 'Sem notificação respondível: abro a conversa com o texto pronto '
        'e tento enviar pela acessibilidade.',
  );
}
