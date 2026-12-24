/// Ligação entre planos persistentes e conversa (fechamento do bloco 7C).
///
/// Duas pontes puras:
/// 1. [planoDeResultadoDoAgente] transforma o resultado do laço de agente
///    (7B) em plano persistente, com os recibos de cada passo, para guardar e
///    mostrar depois;
/// 2. [pedidoDeListarPlanos]/[respostaDosPlanos] respondem “meus planos” na
///    conversa, com o estado real de cada plano guardado.
///
/// Dart puro: sem Flutter, sem disco e sem rede.
library;

import 'laco_agente.dart';
import 'plano_persistente.dart';

/// Converte as ações executadas pelo laço de agente em um plano persistente.
///
/// Só entram os passos que tiveram chamada (`agir`). O estado de cada passo
/// vem do recibo: `ok` conclui, pendente de confirmação deixa aguardando
/// permissão, falha sem recibo ou com recibo !ok marca falhou. Devolve `null`
/// quando nenhuma ação rodou (não há o que guardar).
PlanoPersistente? planoDeResultadoDoAgente(
  ResultadoDoLaco resultado, {
  DateTime? agora,
  String? id,
}) {
  final acoes = [
    for (final p in resultado.estado.passos)
      if (p.passo == PassoAgente.agir && p.chamada != null) p,
  ];
  if (acoes.isEmpty) return null;
  final passos = <PassoPersistente>[];
  for (var i = 0; i < acoes.length; i++) {
    final p = acoes[i];
    final chamada = p.chamada!;
    final recibo = p.recibo;
    final estado = recibo == null
        ? EstadoPasso.falhou
        : recibo.pendenteDeConfirmacao
            ? EstadoPasso.aguardandoPermissao
            : recibo.ok
                ? EstadoPasso.concluido
                : EstadoPasso.falhou;
    passos.add(PassoPersistente(
      ordem: i + 1,
      ferramenta: chamada.ferramenta,
      parametros: chamada.parametros,
      descricao: p.descricao,
      estado: estado,
      recibo: recibo,
      pergunta: recibo?.pendenteDeConfirmacao == true ? recibo!.motivo : '',
    ));
  }
  final ms = (agora ?? DateTime.now()).millisecondsSinceEpoch;
  final esperando =
      passos.any((p) => p.estado == EstadoPasso.aguardandoPermissao);
  final estadoFinal = resultado.concluido
      ? EstadoTarefa.concluida
      : esperando
          ? EstadoTarefa.esperandoPermissao
          : EstadoTarefa.falhou;
  final pedido = resultado.estado.pedido.trim();
  return PlanoPersistente(
    id: id ?? 'laco-$ms-${pedido.length}',
    pedido: pedido,
    passos: passos,
    estado: estadoFinal,
    quandoMs: ms,
    resultado: resultado.mensagem,
  );
}

final _pedidoDePlanos = RegExp(
  r'\bplanos?\b',
  caseSensitive: false,
);
final _verboDeLista = RegExp(
  r'\b(quais|meus|minhas|lista|listar|liste|mostra|mostrar|mostre|tenho|'
  r'guardados|guardadas|pendentes|andamento)\b',
  caseSensitive: false,
);

/// O texto pede a lista de planos guardados? (“meus planos”, “quais planos
/// tenho”, “lista os planos guardados”)
bool pedidoDeListarPlanos(String texto) {
  final limpo = texto.trim();
  if (limpo.length < 4) return false;
  final semAcento = limpo
      .toLowerCase()
      .replaceAll(RegExp(r'[áàâãä]'), 'a')
      .replaceAll(RegExp(r'[éèêë]'), 'e')
      .replaceAll(RegExp(r'[íìîï]'), 'i')
      .replaceAll(RegExp(r'[óòôõö]'), 'o')
      .replaceAll(RegExp(r'[úùûü]'), 'u')
      .replaceAll('ç', 'c');
  if (!_pedidoDePlanos.hasMatch(semAcento)) return false;
  if (RegExp(r'\b(planeja|planejar|planeje|planejamento)\b')
      .hasMatch(semAcento)) {
    return false;
  }
  return _verboDeLista.hasMatch(semAcento);
}

/// Resposta curta da lista de planos, com estado real de cada um.
String respostaDosPlanos(List<PlanoPersistente> planos) {
  if (planos.isEmpty) return 'Nenhum plano guardado até agora.';
  final linhas = [
    for (final p in planos)
      '• ${p.pedido} — ${p.resumo}',
  ];
  final abertos = planos.where((p) => !p.estado.encerrado).length;
  final total = planos.length;
  final cabecalho = total == 1
      ? 'Tenho 1 plano guardado.'
      : 'Tenho $total planos guardados'
          '${abertos > 0 ? ' ($abertos em andamento)' : ''}.';
  return '$cabecalho\n${linhas.join('\n')}';
}
