/// Teste dos modos táticos — bloco 169.
///
/// Roda com `dart run tool/modo_tatico_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/lexico.dart';
import 'package:jarvis_nova/core/mapa_voz.dart';
import 'package:jarvis_nova/core/modo_tatico.dart';
import 'package:jarvis_nova/core/pedido_abrir.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

void main() {
  ModoTaticoAtivo.reiniciarParaTeste();

  // ------------------------------------------------------------- padrão
  iguais(ModoTatico.livre, ModoTaticoAtivo.modo, 'o padrão é livre');
  exigir(ModoTaticoAtivo.permiteTela(TelaJarvis.pessoas),
      'livre abre qualquer tela');
  iguais(null, ModoTaticoAtivo.bloqueioDaTela(TelaJarvis.pessoas),
      'livre não bloqueia nada');
  iguais(null, ModoTaticoAtivo.bloqueioDaIntencao(Intencao.mensagem),
      'livre não bloqueia intenção');

  // ----------------------------------------------------- sistema sempre
  for (final modo in ModoTatico.values) {
    exigir(modo.permite(GrupoDeFerramentas.sistema),
        '${modo.nome} precisa liberar o sistema');
    exigir(modo.permite(GrupoDeFerramentas.conversa),
        '${modo.nome} precisa liberar a conversa');
  }
  iguais(12, ModoTatico.livre.grupos.length, 'livre libera os 12 grupos');
  iguais(5, ModoTatico.engenharia.bloqueados.length,
      'engenharia bloqueia 5 grupos');
  iguais(6, ModoTatico.estudos.bloqueados.length,
      'estudos bloqueia 6 grupos');
  iguais(4, ModoTatico.casa.bloqueados.length, 'casa bloqueia 4 grupos');

  // ------------------------------------------------------------ nomes
  iguais(ModoTatico.engenharia, ModoTatico.porNome('ENGENHARIA'),
      'o nome ignora caixa');
  iguais(ModoTatico.casa, ModoTatico.porNome(' casa '), 'o nome ignora espaço');
  iguais(ModoTatico.livre, ModoTatico.porNome(''), 'vazio é livre');
  iguais(ModoTatico.livre, ModoTatico.porNome('militar'),
      'modo desconhecido cai no livre, não bloqueia');
  iguais(4, ModoTatico.values.length, 'quatro modos disponíveis');

  // --------------------------------------------------------- mapeamento
  for (final tela in TelaJarvis.values) {
    exigir(GrupoDeFerramentas.values.contains(grupoDaTela(tela)),
        'tela ${tela.chave} sem grupo');
  }
  for (final intencao in Intencao.values) {
    exigir(GrupoDeFerramentas.values.contains(grupoDaIntencao(intencao)),
        'intenção ${intencao.name} sem grupo');
  }
  iguais(GrupoDeFerramentas.engenharia, grupoDaTela(TelaJarvis.cadesimu),
      'CADeSIMU é engenharia');
  iguais(GrupoDeFerramentas.engenharia, grupoDaTela(TelaJarvis.circuito),
      'simulador é engenharia');
  iguais(GrupoDeFerramentas.pessoas, grupoDaTela(TelaJarvis.pessoas),
      'fichas são pessoas');
  iguais(GrupoDeFerramentas.sistema, grupoDaTela(TelaJarvis.configuracoes),
      'ajustes são sistema');
  iguais(GrupoDeFerramentas.comunicacao, grupoDaIntencao(Intencao.mensagem),
      'mensagem é comunicação');
  iguais(GrupoDeFerramentas.engenharia, grupoDaTela(TelaJarvis.projetista),
      'projetista é engenharia');

  // ----------------------------------------------------------- bloqueio
  ModoTaticoAtivo.definir(ModoTatico.engenharia);
  exigir(ModoTaticoAtivo.permiteTela(TelaJarvis.memoria),
      'engenharia mantém a memória');
  exigir(!ModoTaticoAtivo.permiteTela(TelaJarvis.pessoas),
      'engenharia bloqueia as pessoas');
  final recusaTela = ModoTaticoAtivo.bloqueioDaTela(TelaJarvis.pessoas);
  exigir(recusaTela != null, 'a tela bloqueada precisa de recusa');
  exigir(recusaTela!.contains('Engenharia'), 'a recusa diz o modo');
  exigir(recusaTela.contains('fichas de pessoas'), 'a recusa diz o grupo');
  exigir(recusaTela.contains('mapa da voz'), 'a recusa ensina a liberar');
  final recusaMensagem =
      ModoTaticoAtivo.bloqueioDaIntencao(Intencao.mensagem);
  exigir(recusaMensagem != null, 'mensagem bloqueada precisa de recusa');
  exigir(recusaMensagem!.contains('ligações e mensagens'),
      'a recusa diz o grupo da intenção');
  exigir(ModoTaticoAtivo.permiteIntencao(Intencao.parar),
      'parar tudo continua liberado');

  // -------------------------------------------------------------- mapa
  final livre = mapaDaVoz(modo: ModoTatico.livre);
  iguais(TelaJarvis.values.length, livre.first.itens.length,
      'livre lista todas as telas');
  final engenharia = mapaDaVoz(modo: ModoTatico.engenharia);
  exigir(!engenharia.first.itens.contains('abre as pessoas'),
      'engenharia não lista pessoas');
  exigir(engenharia.first.itens.contains('abre o CADeSIMU'),
      'engenharia lista o CADeSIMU');
  exigir(engenharia.first.nota.contains('Modo Engenharia'),
      'a nota diz o modo ativo');
  exigir(engenharia.first.nota.contains('fora do filtro'),
      'a nota conta as telas ocultas');

  final caminhos = caminhosDaVoz(modo: ModoTatico.engenharia);
  exigir(caminhos.any((c) => c.contains('abre o WhatsApp')),
      'engenharia mantém o abrir app');
  exigir(!caminhos.any((c) => c.contains('manda mensagem')),
      'engenharia esconde a mensagem');
  final caminhosLivres = caminhosDaVoz(modo: ModoTatico.livre);
  exigir(caminhosLivres.any((c) => c.contains('manda mensagem')),
      'livre mostra a mensagem');

  // ---------------------------------------------------------- resposta
  ModoTaticoAtivo.reiniciarParaTeste();
  final respostaLivre = respostaMapaDaVoz('quais telas você abre');
  exigir(respostaLivre != null, 'a pergunta é respondida');
  exigir(respostaLivre!.contains('Consigo abrir'), 'livre usa a frase normal');
  ModoTaticoAtivo.definir(ModoTatico.estudos);
  final respostaEstudos = respostaMapaDaVoz('quais telas você abre');
  exigir(respostaEstudos != null, 'a pergunta é respondida no modo');
  exigir(respostaEstudos!.contains('No modo Estudos'),
      'a resposta diz o modo');
  exigir(respostaEstudos.contains('modo Livre'),
      'a resposta ensina a liberar');

  // -------------------------------------------------------------- volta
  ModoTaticoAtivo.reiniciarParaTeste();
  iguais(ModoTatico.livre, ModoTaticoAtivo.modo, 'reiniciar volta ao livre');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('modos táticos com $falhas falha(s)');
  }
  print('OK: modos táticos — $verificacoes verificações (grupos, bloqueios, '
      'mapeamento, catálogo filtrado e resposta).');
}
