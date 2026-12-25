import 'dart:io';

import 'package:jarvis_nova/core/aprender_tarefa.dart';
import 'package:jarvis_nova/core/habilidades.dart';

void main() {
  // 1. Frase de ensinar: nome e passos separados por ponto e vírgula.
  final pedido = pedidoDeAprenderTarefa(
      'Aprenda a tarefa Revisar texto: leia tudo; corrija a ortografia; resuma');
  assert(pedido != null, 'frase de aprender tarefa deveria ser aceita');
  final tarefa = pedido!;
  assert(tarefa.nome == 'Revisar texto', 'nome errado: ${tarefa.nome}');
  assert(tarefa.passos.length == 3, 'devia ter 3 passos');
  assert(tarefa.passos[0] == 'leia tudo', 'primeiro passo errado');
  assert(tarefa.passos[2] == 'resuma', 'último passo errado');

  // 2. Passos em linhas numeradas, com setas e com acento preservado.
  final numerado = pedidoDeAprenderTarefa(
      'aprender tarefa Backup\n1. abra o app de notas →\n2. toque em salvar\n3. confira a cópia');
  assert(numerado != null, 'passos em linha deveriam valer');
  final emLinha = numerado!;
  assert(emLinha.passos.length == 3, 'esperava 3 passos: ${emLinha.passos}');
  assert(emLinha.passos[0] == 'abra o app de notas', 'seta não separou');
  assert(emLinha.passos[1] == 'toque em salvar', 'numeração não saiu');
  assert(emLinha.passos[2] == 'confira a cópia', 'acento perdido');

  // 3. “nova tarefa”, “ensine o procedimento” e caixa alta.
  assert(
      pedidoDeAprenderTarefa(
                  'NOVA TAREFA Fechar o mês: separe notas; some tudo')!
              .nome ==
          'Fechar o mês',
      'nova tarefa deveria funcionar');
  assert(
      pedidoDeAprenderTarefa(
              'ensine o procedimento Ligar TV: ache o controle; aperte power') !=
          null,
      'ensine o procedimento deveria funcionar');

  // 4. Sem verbo explícito, sem separador ou sem passos: não é pedido.
  assert(pedidoDeAprenderTarefa('aprenda coisas novas') == null,
      'conversa comum não é tarefa');
  assert(pedidoDeAprenderTarefa('aprenda a tarefa Revisar texto') == null,
      'sem separador não há passos');
  assert(pedidoDeAprenderTarefa('aprenda a tarefa X: ') == null,
      'sem passos não é tarefa');
  assert(pedidoDeAprenderTarefa('') == null, 'vazio não é tarefa');
  assert(pedidoDeAprenderTarefa('revisar texto: leia tudo; corrija') == null,
      'sem verbo não sequestra conversa');

  // 5. Nome de arquivo seguro: minúsculo, sem acento, sem caminho.
  assert(arquivoDaTarefa('Revisar texto') == 'aprendida-revisar-texto',
      'slug errado');
  assert(arquivoDaTarefa('Ação / Revisão!') == 'aprendida-acao-revisao',
      'slug com acento ou barra errado');
  assert(arquivoDaTarefa('../../../etc/passwd') == 'aprendida-etc-passwd',
      'travessia não foi removida');
  assert(
      arquivoDaTarefa('') == 'aprendida-tarefa', 'vazio deveria virar tarefa');

  // 6. Nome comprido é cortado no limite.
  final nomeLongo = 'X' * 100;
  final pedidoLongo =
      pedidoDeAprenderTarefa('aprenda a tarefa $nomeLongo: passo um');
  assert(pedidoLongo != null && pedidoLongo.nome.length == limiteNomeTarefa,
      'nome deveria ser cortado em $limiteNomeTarefa');

  // 7. Limite de passos e de tamanho de cada passo.
  final muitos = List.generate(20, (i) => 'passo $i').join(';');
  final pedidoMuitos =
      pedidoDeAprenderTarefa('aprenda a tarefa Muitos: $muitos');
  assert(
      pedidoMuitos != null && pedidoMuitos.passos.length == limitePassosTarefa,
      'devia guardar no máximo $limitePassosTarefa passos');
  final grande = 'a' * 500;
  final pedidoGrande =
      pedidoDeAprenderTarefa('aprenda a tarefa Grande: $grande');
  assert(
      pedidoGrande != null &&
          pedidoGrande.passos.single.length <= limiteCaracteresPasso + 1,
      'passo deveria ser cortado');

  // 8. Markdown: frontmatter com nome, gatilhos e origem, e passos numerados.
  final md = markdownDaTarefa(tarefa);
  assert(md.contains('nome: Revisar texto'), 'frontmatter sem nome');
  assert(md.contains('gatilhos: Revisar texto'), 'frontmatter sem gatilhos');
  assert(md.contains('origem: aprendida'), 'frontmatter sem origem');
  assert(md.contains('1. leia tudo') && md.contains('3. resuma'),
      'passos não foram numerados');
  final lida = lerHabilidade(md, origem: 'Habilidades/${tarefa.arquivo}.md');
  assert(lida != null, 'habilidade não foi lida de volta');
  final habilidade = lida!;
  assert(habilidade.nome == 'Revisar texto', 'nome perdido na leitura');
  assert(habilidade.instrucoes.contains('2. corrija a ortografia'),
      'instruções perdidas na leitura');
  final casam =
      habilidadesQueCasam([habilidade], 'agora vamos revisar texto, por favor');
  assert(casam.length == 1 && casam.first.nome == 'Revisar texto',
      'tarefa aprendida deveria casar pelo nome');
  assert(
      habilidadesQueCasam([habilidade], 'qual é a previsão do tempo').isEmpty,
      'tarefa não deveria casar com outro assunto');

  // 9. Esquecer: verbo + tarefa; conversa comum não casa.
  final esquecer = pedidoDeEsquecerTarefa('Esqueça a tarefa Revisar texto.');
  assert(esquecer != null && esquecer.nome == 'Revisar texto',
      'nome com acento deveria voltar igual: ${esquecer?.nome}');
  assert(esquecer!.arquivo == 'aprendida-revisar-texto', 'arquivo errado');
  assert(pedidoDeEsquecerTarefa('apague a habilidade Ação / Revisão') != null,
      'apague a habilidade deveria valer');
  assert(pedidoDeEsquecerTarefa('esqueça isso') == null,
      'esquecer sem tarefa não é pedido');
  assert(pedidoDeEsquecerTarefa('esqueça o que conversamos hoje') == null,
      'frase comum não pode virar remoção de tarefa');

  // 10. Listar: só com “tarefa/habilidade” e objetivo de lista.
  assert(pedidoDeListarTarefas('quais tarefas você aprendeu?'),
      'pergunta de lista deveria casar');
  assert(pedidoDeListarTarefas('lista as tarefas aprendidas'),
      'lista deveria casar');
  assert(!pedidoDeListarTarefas('o que você aprendeu hoje?'),
      'pergunta comum não é lista de tarefas');
  assert(!pedidoDeListarTarefas('me explica a tarefa'),
      'pedido sem lista não casa');

  // 11. Resposta da lista: vazia ensina a ensinar; com nomes mostra a lista.
  assert(respostaListaTarefas(const []).contains('ainda não me ensinou'),
      'lista vazia deveria explicar');
  final comNomes = respostaListaTarefas(const ['Revisar texto', 'Backup']);
  assert(comNomes.contains('(2)') && comNomes.contains('• Backup'),
      'lista com nomes errada');

  // 12. Resumo para o histórico de execuções.
  assert(tarefa.resumo == 'aprender tarefa Revisar texto', 'resumo errado');

  stdout.writeln(
      'OK: aprender tarefa — pedido, passos, arquivo seguro, Markdown, gatilhos, esquecer e listar');
}
