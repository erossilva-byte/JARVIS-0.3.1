/// Teste do entendimento de vários modos (Fase 2 do roteiro).
///
/// Roda com `dart run tool/entendimento_test.dart` — Dart puro, sem emulador.
/// O aceite do roteiro é "200 frases da tabela da Fase 0, mais 50 frases
/// difíceis": as 200 ficam em `tool/lexico_test.dart`, e as 50 de gíria,
/// sotaque escrito e palavra cortada ficam aqui.
library;

// ignore_for_file: avoid_print

import 'dart:io';

import 'package:jarvis_nova/core/entendimento.dart';
import 'package:jarvis_nova/core/lexico.dart';
import 'package:jarvis_nova/core/mapa_voz.dart';

int falhas = 0;
int casos = 0;

void exigir(bool condicao, String mensagem) {
  casos++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

/// As 50 frases difíceis: gíria, sotaque escrito, palavra cortada, conjugação
/// que o reconhecedor devolve fora da tabela.
const List<(String, Intencao)> dificeis = [
  // Ligação, com conjugação e nome torto.
  ('disquei pra Bias', Intencao.ligar),
  ('liguei pro Murilo', Intencao.ligar),
  ('chamei a Ana', Intencao.ligar),
  ('telefona pra Bia', Intencao.ligar),
  ('liga pra ana agora', Intencao.ligar),
  ('diska pro zapa', Intencao.ligar),
  // Mensagem.
  ('mandei mensagem pra Ana no WhatsApp dizendo chego às 9', Intencao.mensagem),
  ('enviei no zap pra Ana falando que chego já', Intencao.mensagem),
  ('me acorda às 6 da manhã', Intencao.alarme),
  ('manda um zap pra Ana dizendo que tô chegando', Intencao.mensagem),
  // Música.
  ('pausei a música', Intencao.musicaPausar),
  ('retomei a música', Intencao.musicaContinuar),
  ('continuo a música', Intencao.musicaContinuar),
  ('toke legião urbana', Intencao.musicaTocar),
  ('bota legião urbana', Intencao.musicaTocar),
  ('colokei legião no spotify', Intencao.musicaTocar),
  ('abaixei o volume', Intencao.volume),
  ('aumentei o volume', Intencao.volume),
  ('próxima faixa', Intencao.musicaProxima),
  ('voltei pra música anterior', Intencao.musicaAnterior),
  // Rota.
  ('me leva até o mercado', Intencao.rota),
  ('rota pro trabalho no waze', Intencao.rota),
  ('como chego no aeroporto', Intencao.rota),
  ('traça a rota pra casa da vó', Intencao.rota),
  // Abrir app.
  ('abri o whatsapp', Intencao.abrirApp),
  ('abro o insta', Intencao.abrirApp),
  ('abre o youtube e pesquisa gatos', Intencao.abrirApp),
  ('abrir o gmail', Intencao.abrirApp),
  // Aparelho.
  ('acendi a lanterna', Intencao.lanterna),
  ('apaga a lanterna', Intencao.lanterna),
  ('desliguei a lanterna', Intencao.lanterna),
  ('me acorda às sete', Intencao.alarme),
  // Tela.
  ('digitei boa noite', Intencao.digitar),
  ('rolei a tela pra baixo', Intencao.rolarTela),
  ('li a tela', Intencao.lerTela),
  ('toquei em enviar', Intencao.tocarElemento),
  ('cliquei no botão enviar', Intencao.tocarElemento),
  // Parar e encerrar.
  ('pare tudo', Intencao.parar),
  ('para a música', Intencao.musicaPausar),
  ('desliga a ligação', Intencao.encerrarLigacao),
  // Reconhecimento que devolve variante de palavra.
  ('retomei o som', Intencao.musicaContinuar),
  ('toca uma playlist calma', Intencao.musicaTocar),
  ('disco pra bia', Intencao.ligar),
  ('abri a câmera', Intencao.abrirApp),
  ('leia a tela pra mim', Intencao.lerTela),
  ('role a tela', Intencao.rolarTela),
  ('mandei um telegram pra Ana dizendo oi', Intencao.mensagem),
  ('pausa o som', Intencao.musicaPausar),
  ('acende a lanterna', Intencao.lanterna),
  ('aumenta o volume pro máximo', Intencao.volume),
];

void main() {
  // 1. Aceite: as 50 frases difíceis viram a intenção certa.
  exigir(dificeis.length == 50,
      'a tabela difícil tem ${dificeis.length} frases; o aceite pede 50');
  final erradas = <String>[];
  for (final (frase, esperada) in dificeis) {
    final achado = ReconhecedorDeIntencao.reconhecer(frase);
    if (achado == null) {
      erradas.add('«$frase» não foi entendida (esperado ${esperada.name})');
    } else if (achado.intencao != esperada) {
      erradas.add('«$frase» virou ${achado.intencao.name}, '
          'esperado ${esperada.name}');
    }
  }
  for (final erro in erradas) {
    exigir(false, erro);
  }
  exigir(erradas.isEmpty,
      '${erradas.length} frase(s) difícil(eis) fora do aceite');

  // 2. A tabela de exemplos cobre todas as intenções (mapa da voz gerado).
  for (final intencao in Intencao.values) {
    exigir(Lexico.exemploDe(intencao).trim().isNotEmpty,
        'intenção ${intencao.name} sem exemplo para o mapa da voz');
  }

  // 2b. O catálogo do mapa nasce do léxico: uma entrada por intenção, mais o
  // que não é intenção (ensinar apelido).
  final caminhos = caminhosDaVoz();
  exigir(caminhos.length == Intencao.values.length + 1,
      'o mapa tem ${caminhos.length} caminhos para ${Intencao.values.length} '
      'intenções');
  for (final intencao in Intencao.values) {
    exigir(caminhos.contains(Lexico.exemploDe(intencao)),
        'exemplo de ${intencao.name} ficou fora do mapa da voz');
  }
  exigir(caminhos.any((c) => c.contains('apelido')),
      'o mapa ainda precisa ensinar apelido');

  // 3. Normalização fonética não estraga frase que já funcionava.
  for (final frase in [
    'liga para a Ana',
    'manda mensagem para a Ana no WhatsApp dizendo oi',
    'pausa a música',
    'abre o whatsapp',
  ]) {
    final antes = ReconhecedorDeIntencao.reconhecer(frase);
    final depois = ReconhecedorDeIntencao.reconhecer(
        VariantesFoneticas.canonizar(Lexico.normalizarFala(frase)));
    exigir(antes != null && depois != null &&
            antes.intencao == depois.intencao,
        '«$frase» mudou de intenção ao canonizar');
  }
  exigir(VariantesFoneticas.canonizar('disquei pra Bias') ==
          'disque pra bias',
      'canonização de «disquei pra Bias» inesperada: '
      '${VariantesFoneticas.canonizar("disquei pra Bias")}');
  exigir(VariantesFoneticas.total >= 40,
      'o mapa de variantes tem só ${VariantesFoneticas.total} palavras');

  // 4. Distância de edição: uma letra, e nada de chute em palavra curta.
  exigir(DistanciaDeEdicao.entre('bia', 'bia') == 0, 'nome igual não é 0');
  exigir(DistanciaDeEdicao.entre('bias', 'bia') == 1, 'letra a mais não é 1');
  exigir(DistanciaDeEdicao.entre('bia', 'bias') == 1, 'letra a menos não é 1');
  exigir(DistanciaDeEdicao.entre('ana', 'bia') > 1, 'nome diferente virou 1');
  exigir(DistanciaDeEdicao.parecidas('murilo', 'murilo'),
      'palavra igual deveria ser parecida');
  exigir(DistanciaDeEdicao.parecidas('murilo', 'murllo'),
      'erro de uma letra deveria ser parecido');
  exigir(!DistanciaDeEdicao.parecidas('murilo', 'murlio'),
      'troca de duas letras não pode passar por uma');
  exigir(!DistanciaDeEdicao.parecidas('ana', 'bia'),
      'palavra que começa diferente não ganha folga');
  exigir(!DistanciaDeEdicao.parecidas('as', 'os'),
      'palavra curtíssima não ganha folga');

  // 5. Casador de nomes: um só parecido, empate não escolhe.
  const contatos = ['Ana', 'Bia', 'Murilo'];
  exigir(CasadorDeNomes.casar('Bias', contatos) == 'Bia', 'Bias não virou Bia');
  exigir(CasadorDeNomes.casar('Ana', contatos) == 'Ana', 'nome exato falhou');
  exigir(CasadorDeNomes.casar('Murilo Silva', contatos) == 'Murilo',
      'nome composto não casou pelo primeiro nome');
  exigir(CasadorDeNomes.casar('Zé', contatos) == null,
      'nome desconhecido não pode ser chutado');
  exigir(CasadorDeNomes.casar('Murillo', ['Murilo', 'Ana']) == 'Murilo',
      'erro de uma letra não casou');
  exigir(CasadorDeNomes.casar('Murillo', ['Murilo', 'Murilo']) == 'Murilo',
      'nome repetido na agenda não casou');

  // 6. Apelido ensinado corrige o destino dito; sem certeza, devolve o dito.
  const apelidos = {'bias': 'Bia', 'murilin': 'Murilo'};
  exigir(CasadorDeNomes.corrigirDestino('Bias', apelidos: apelidos) == 'Bia',
      'apelido «bias» não corrigiu');
  exigir(CasadorDeNomes.corrigirDestino('murilin', apelidos: apelidos) ==
          'Murilo',
      'apelido «murilin» não corrigiu');
  exigir(CasadorDeNomes.corrigirDestino('Zé', apelidos: apelidos) == 'Zé',
      'destino desconhecido foi trocado');
  exigir(CasadorDeNomes.corrigirDestino('Ana', apelidos: const {}) == 'Ana',
      'sem apelidos o destino mudou');

  // 7. Fallback determinístico: verbo + nome conhecido vira pergunta.
  final sugestao = SugestaoDePedido.sugerir(
    'chamei pra Bias',
    nomes: contatos,
    apelidos: apelidos,
  );
  exigir(sugestao != null, '«chamei pra Bias» não virou sugestão');
  if (sugestao != null) {
    exigir(sugestao.intencao == Intencao.ligar,
        'sugestão com intenção errada: ${sugestao.intencao.name}');
    exigir(sugestao.alvo == 'Bia', 'sugestão com alvo errado: ${sugestao.alvo}');
    exigir(sugestao.frase == 'Quis dizer ligar para Bia?',
        'frase da sugestão inesperada: ${sugestao.frase}');
  }
  exigir(
      SugestaoDePedido.sugerir('mandar recado pra Ana', nomes: contatos)
          ?.frase ==
      'Quis dizer mandar mensagem para Ana?',
      'sugestão de mensagem inesperada');
  exigir(
      SugestaoDePedido.sugerir('mandei um zap pra An',
          nomes: const ['Ana']) ==
      null,
      'sugestão com verbo não reconhecido não pode inventar');
  exigir(SugestaoDePedido.sugerir('manda mensagem para a Ana no WhatsApp '
          'dizendo que chego às 9') ==
      null, 'frase já entendida pelo léxico virou sugestão');
  exigir(SugestaoDePedido.sugerir('qual é a capital da França?') == null,
      'pergunta sem verbo de ação virou sugestão');

  // 8. Negação e correção.
  final cancelar = lerCorrecao('não, cancela');
  exigir(cancelar?.tipo == TipoDeCorrecao.cancelar, '«não, cancela» não cancela');
  exigir(lerCorrecao('deixa pra lá')?.tipo == TipoDeCorrecao.cancelar,
      '«deixa pra lá» não cancela');
  final corrigir = lerCorrecao('errado, era pra Ana');
  exigir(corrigir?.tipo == TipoDeCorrecao.corrigirDestino,
      '«errado, era pra Ana» não corrige');
  exigir(corrigir?.alvo == 'ana', 'alvo da correção inesperado: ${corrigir?.alvo}');
  exigir(lerCorrecao('quis dizer Murilo')?.alvo == 'murilo',
      'correção por «quis dizer» falhou');
  exigir(lerCorrecao('de novo')?.tipo == TipoDeCorrecao.repetir,
      '«de novo» não repete');
  exigir(lerCorrecao('bom dia') == null, '«bom dia» virou correção');
  exigir(cancelar?.frase.isNotEmpty == true, 'correção sem frase de volta');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $casos verificações.');
    exit(1);
  }
  print('OK: entendimento — ${dificeis.length} frases difíceis, '
      '${VariantesFoneticas.total} variantes, distância, nomes, sugestão e '
      'correção presos.');
}
