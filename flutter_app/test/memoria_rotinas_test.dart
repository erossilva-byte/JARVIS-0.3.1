import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/memoria_conversa.dart';
import 'package:jarvis_nova/core/rotinas.dart';

TrocaDeConversa _troca(DateTime em, String pergunta, String resposta) =>
    TrocaDeConversa(em: em, pergunta: pergunta, resposta: resposta);

void main() {
  group('memória da conversa', () {
    final agora = DateTime(2026, 11, 28, 21);
    final trocas = [
      _troca(DateTime(2026, 11, 28, 9), 'qual o condensador do ar?',
          'O condensador fica na unidade externa.'),
      _troca(DateTime(2026, 11, 27, 20), 'como era o nome do fornecedor?',
          'O fornecedor é a Refrigeração Sul.'),
      // Mais de 90 dias antes de `agora`: é o que a poda por idade tira.
      _troca(DateTime(2026, 6, 1, 10), 'assunto velho', 'já passou do prazo'),
    ];

    test('poda por idade e mantém o que é recente', () {
      final vivas = podarTrocas(trocas, agora: agora);
      expect(vivas.length, 2);
      expect(vivas.first.pergunta, contains('condensador'));
    });

    test('poda por limite, do mais antigo para o mais novo', () {
      final vivas = podarTrocas(trocas, agora: agora, limite: 1);
      expect(vivas.length, 1);
      expect(vivas.single.pergunta, contains('condensador'));
    });

    test('acha o assunto sem provedor', () {
      final achadas = buscarTrocas(trocas, 'o que falamos do condensador?');
      expect(achadas, isNotEmpty);
      expect(achadas.first.resposta, contains('unidade externa'));
    });

    test('responde “ontem” com o que houve ontem', () {
      final resposta = respostaDeMemoria(
          podarTrocas(trocas, agora: agora), 'o que falei ontem?',
          agora: agora);
      expect(resposta, contains('fornecedor'));
      expect(resposta, contains('Ontem'));
    });

    test('responde por assunto e admite quando não lembra', () {
      final vivas = podarTrocas(trocas, agora: agora);
      expect(respostaDeMemoria(vivas, 'lembra do que falamos sobre condensador'),
          contains('condensador'));
      expect(respostaDeMemoria(vivas, 'lembra do que falamos sobre guilhotina'),
          contains('não achei'));
    });

    test('memória vazia é dita, não inventada', () {
      expect(respostaDeMemoria(const [], 'lembra do que falamos sobre ar'),
          contains('Ainda não guardei'));
    });

    test('esquecer hoje não toca no que é de ontem', () {
      final alvo = trocasAEsquecer(podarTrocas(trocas, agora: agora),
          'esquece o que a gente conversou hoje', agora: agora);
      expect(alvo.length, 1);
      expect(alvo.single.pergunta, contains('condensador'));
    });

    test('esquecer tudo pega a memória inteira', () {
      final alvo = trocasAEsquecer(trocas, 'apaga toda a memória',
          agora: agora);
      expect(alvo.length, trocas.length);
    });

    test('contexto fica dentro do orçamento', () {
      // 200 cabe a linha do condensador mais o cabeçalho, e ainda sobra
      // margem: o corte por orçamento continua sendo o que manda.
      final bloco = contextoDeConversa(trocas, 'condensador', orcamento: 200);
      expect(bloco.length, lessThan(260));
      expect(bloco, contains('memória local'));
    });
  });

  group('rotinas', () {
    test('cria rotina de “boa noite” com dois passos', () {
      final rotina = rotinaDoPedido(
          'cria uma rotina boa noite às 22h30 que fala boa noite e pausa a música',
          id: 1);
      expect(rotina, isNotNull);
      expect(rotina!.nome, 'boa noite');
      expect(rotina.hora, 22);
      expect(rotina.minuto, 30);
      expect(rotina.dias, isEmpty);
      expect(rotina.passos.length, 2);
      expect(rotina.passos.first.tipo, PassoDaRotina.falar);
      expect(rotina.passos.last.tipo, PassoDaRotina.musica);
    });

    test('rotina sem horário não é criada', () {
      expect(rotinaDoPedido('cria uma rotina de domingo que fala oi'), isNull);
    });

    test('dias úteis são reconhecidos', () {
      final rotina = rotinaDoPedido(
          'rotina acordar às 6h de segunda a sexta que fala bom dia',
          id: 2);
      expect(rotina?.dias, [1, 2, 3, 4, 5]);
      expect(rotina?.hora, 6);
    });

    test('próxima execução nunca fica no passado', () {
      final rotina = Rotina(
        id: 3,
        nome: 'almoço',
        hora: 12,
        minuto: 0,
        passos: const [PassoRotina(PassoDaRotina.falar, 'hora do almoço')],
      );
      final agora = DateTime(2026, 11, 28, 13);
      expect(rotina.proximaExecucao(agora), DateTime(2026, 11, 29, 12));
    });

    test('próxima execução respeita os dias escolhidos', () {
      // 2026-11-28 é sábado: a próxima segunda é dia 30.
      final rotina = Rotina(
        id: 4,
        nome: 'semana',
        hora: 8,
        minuto: 0,
        dias: const [1],
        passos: const [PassoRotina(PassoDaRotina.falar, 'bom dia')],
      );
      final agora = DateTime(2026, 11, 28, 10);
      expect(rotina.proximaExecucao(agora), DateTime(2026, 11, 30, 8));
    });

    test('vencida só no dia certo e uma vez por dia', () {
      final rotina = Rotina(
        id: 5,
        nome: 'noite',
        hora: 22,
        minuto: 30,
        passos: const [PassoRotina(PassoDaRotina.falar, 'boa noite')],
      );
      expect(rotina.vencida(DateTime(2026, 11, 28, 22, 40)), isTrue);
      expect(rotina.vencida(DateTime(2026, 11, 28, 18)), isFalse);
      final jaRodou = rotina.copiarCom(ultimaEm: DateTime(2026, 11, 28, 22, 35));
      expect(jaRodou.vencida(DateTime(2026, 11, 28, 22, 45)), isFalse);
    });

    test('passos de tela são separados dos que rodam sozinhos', () {
      const rotina = Rotina(
        id: 6,
        nome: 'misto',
        hora: 7,
        minuto: 0,
        passos: [
          PassoRotina(PassoDaRotina.falar, 'bom dia'),
          PassoRotina(PassoDaRotina.musica, 'toca playlist manhã'),
          PassoRotina(PassoDaRotina.abrirApp, 'abre o jornal'),
        ],
      );
      expect(rotina.passosSemTela.length, 2);
      expect(rotina.passosComTela.single.texto, 'abre o jornal');
    });

    test('ida e volta pelo JSON', () {
      const rotina = Rotina(
        id: 7,
        nome: 'ida',
        hora: 9,
        minuto: 15,
        dias: [2, 4],
        passos: [PassoRotina(PassoDaRotina.falar, 'oi')],
      );
      final voltou = rotinasDeJson(jsonDeRotinas([rotina])).single;
      expect(voltou.nome, 'ida');
      expect(voltou.dias, [2, 4]);
      expect(voltou.passos.single.texto, 'oi');
      expect(voltou.horario, '09:15');
    });
  });
}
