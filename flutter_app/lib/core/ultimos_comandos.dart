/// Os 3 últimos comandos do aparelho para o painel da pílula — bloco 200.
///
/// O roteiro lista, entre as sugestões extras da pílula, a “lista dos 3 últimos
/// comandos”. O JARVIS já guarda cada execução no aparelho (`core/historico_voz`
/// e `HistoricoVozService`, canal `com.jarvis.nova/fundo`); este arquivo pega
/// os três mais recentes e monta as linhas curtas do painel.
///
/// Honestidade e privacidade:
/// - sem leitura do histórico (`registros` nulo, canal ausente) a lista sai
///   vazia e a linha some do painel — não afirma “sem comandos recentes” sem
///   ter lido;
/// - histórico lido e vazio vira “sem comandos recentes”;
/// - cada linha mostra a **ação decidida** (`acao`), que não carrega segredo; o
///   pedido só aparece quando a ação veio vazia, e o canal já mascara PIN no
///   pedido antes de gravar;
/// - linha longa é cortada com `…` para caber na pílula.
///
/// Dart puro: quem lê o Android é `services/pilula_service.dart`.
library;

import 'historico_voz.dart';

/// Quantos comandos a pílula lista.
const int ultimosComandosNaPilula = 3;

/// Texto mostrado quando o histórico foi lido e está vazio.
const String semComandosRecentes = 'sem comandos recentes';

/// Tamanho máximo de cada linha no painel.
const int limiteDaLinhaDoComando = 40;

/// Uma linha do painel: `✓ liga a lanterna` ou `✗ abrir o app WhatsApp`.
String linhaDoUltimoComando(RegistroExecucao registro) {
  final marca = registro.ok ? '✓' : '✗';
  final titulo = registro.titulo.trim().replaceAll(RegExp(r'\s+'), ' ');
  final texto = titulo.isEmpty ? 'comando sem descrição' : titulo;
  if (texto.length <= limiteDaLinhaDoComando) return '$marca $texto';
  return '$marca ${texto.substring(0, limiteDaLinhaDoComando - 1).trimRight()}…';
}

/// Linhas dos últimos comandos, do mais recente para o mais antigo.
///
/// [registros] nulo significa “não consegui ler”; qualquer valor inválido em
/// [quantos] devolve lista vazia.
List<String> linhasDosUltimosComandos(
  List<RegistroExecucao>? registros, {
  int quantos = ultimosComandosNaPilula,
}) {
  if (registros == null || quantos <= 0) return const [];
  if (registros.isEmpty) return const [semComandosRecentes];
  final ordenados = [...registros]..sort((a, b) => b.em.compareTo(a.em));
  return [for (final registro in ordenados.take(quantos)) linhaDoUltimoComando(registro)];
}
