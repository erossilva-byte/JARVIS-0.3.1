import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/notificacoes_voz.dart';

NotificacaoAparelho _msg(
  String app,
  String titulo,
  String texto, {
  bool responde = true,
  String chave = '',
}) =>
    NotificacaoAparelho(
      app: app,
      titulo: titulo,
      texto: texto,
      hora: DateTime(2026, 12, 6, 10, 30),
      pacote: 'pacote.${app.toLowerCase()}',
      chave: chave.isEmpty ? 'chave-$app' : chave,
      respondivel: responde,
    );

void main() {
  group('ler as notificações', () {
    test('“leia minhas notificações” vira leitura das cinco mais recentes', () {
      final pedido = pedidoDeNotificacao('leia minhas notificações');
      expect(pedido, isA<LerNotificacoes>());
      final ler = pedido as LerNotificacoes;
      expect(ler.resumir, isFalse);
      expect(ler.limite, 5);
      expect(ler.app, isEmpty);
    });

    test('pergunta de chegada também pede a lista', () {
      for (final frase in const [
        'o que chegou?',
        'quem me chamou',
        'tem mensagem nova?',
        'alguma novidade no celular',
      ]) {
        expect(
          pedidoDeNotificacao(frase),
          isA<LerNotificacoes>(),
          reason: 'a frase "$frase" precisa ler as notificações',
        );
      }
    });

    test('“resuma” liga o resumo por IA', () {
      final pedido = pedidoDeNotificacao('resuma minhas mensagens');
      expect(pedido, isA<LerNotificacoes>());
      expect((pedido as LerNotificacoes).resumir, isTrue);
    });

    test('app citado filtra a lista e “todas” aumenta o limite', () {
      final doWhats = pedidoDeNotificacao(
        'leia as notificações do WhatsApp',
      ) as LerNotificacoes;
      expect(doWhats.app, 'WhatsApp');
      expect(doWhats.pacote, 'com.whatsapp');

      final todas =
          pedidoDeNotificacao('leia todas as notificações') as LerNotificacoes;
      expect(todas.limite, 8);
    });

    test(
      'enviar mensagem, ler a tela e conversa comum não são notificação',
      () {
        for (final frase in const [
          'manda mensagem para a Ana no WhatsApp dizendo que chego às 9',
          'ler a tela',
          'como está o tempo hoje',
          'toca uma música',
        ]) {
          expect(
            pedidoDeNotificacao(frase),
            isNull,
            reason: 'a frase "$frase" não é pedido de notificação',
          );
        }
      },
    );
  });

  group('responder pela notificação', () {
    test('“responde para o João que estou chegando” separa pessoa e texto', () {
      final pedido = pedidoDeNotificacao(
        'responde para o João que estou chegando',
      );
      expect(pedido, isA<ResponderNotificacao>());
      final resposta = pedido as ResponderNotificacao;
      expect(resposta.destino, 'João');
      expect(resposta.texto, 'estou chegando');
      expect(resposta.ultima, isFalse);
      expect(resposta.app, isEmpty);
    });

    test('“responda a Ana dizendo que já vou” tira o “que” do texto', () {
      final resposta = pedidoDeNotificacao(
        'responda a Ana dizendo que já vou',
      ) as ResponderNotificacao;
      expect(resposta.destino, 'Ana');
      expect(resposta.texto, 'já vou');
    });

    test('dois-pontos e app citado funcionam juntos', () {
      final resposta = pedidoDeNotificacao(
        'responde no WhatsApp para a Ana: chego já',
      ) as ResponderNotificacao;
      expect(resposta.app, 'WhatsApp');
      expect(resposta.pacote, 'com.whatsapp');
      expect(resposta.destino, 'Ana');
      expect(resposta.texto, 'chego já');
    });

    test(
      '“a última mensagem” e “responde que sim” respondem a mais recente',
      () {
        final ultima = pedidoDeNotificacao(
          'responde a última mensagem dizendo que sim',
        ) as ResponderNotificacao;
        expect(ultima.ultima, isTrue);
        expect(ultima.destino, isEmpty);
        expect(ultima.texto, 'sim');

        final direta =
            pedidoDeNotificacao('responde que sim') as ResponderNotificacao;
        expect(direta.ultima, isTrue);
        expect(direta.texto, 'sim');
      },
    );

    test('pergunta, negação e frase sem texto não respondem nada', () {
      for (final frase in const [
        'quem respondeu minha mensagem',
        'como respondo isso',
        'não responda para a Ana',
        'responde para o João',
      ]) {
        expect(
          pedidoDeNotificacao(frase),
          isNull,
          reason: 'a frase "$frase" não pode enviar resposta',
        );
      }
    });
  });

  group('escolha da notificação alvo', () {
    final lista = [
      _msg('Telegram', 'Bruno', 'consegue me buscar?'),
      _msg('WhatsApp', 'João', 'chegou o boleto'),
      _msg('WhatsApp', 'Grupo do prédio', 'reunião hoje', responde: false),
      _msg('WhatsApp', 'Ana', 'te ligo depois'),
    ];

    test('a pessoa citada decide o alvo', () {
      expect(
        escolherParaResposta(lista, destino: 'João')?.texto,
        'chegou o boleto',
      );
      expect(
        escolherParaResposta(lista, destino: 'Ana')?.texto,
        'te ligo depois',
      );
    });

    test('sem a pessoa, vale a mais recente respondível', () {
      expect(escolherParaResposta(lista)?.app, 'Telegram');
    });

    test('o app citado limita a escolha, e não respondível fica de fora', () {
      expect(escolherParaResposta(lista, app: 'WhatsApp')?.titulo, 'João');
      expect(escolherParaResposta(lista, destino: 'Grupo do prédio'), isNull);
      expect(
        escolherParaResposta([_msg('WhatsApp', 'Ana', 'oi', responde: false)]),
        isNull,
      );
    });

    test('filtro por app usa nome e pacote', () {
      expect(notificacoesDoApp(lista, app: 'whatsapp').length, 3);
      expect(
        notificacoesDoApp(lista, pacote: 'pacote.telegram').single.app,
        'Telegram',
      );
      expect(notificacoesDoApp(lista), lista);
    });
  });

  group('fala da leitura', () {
    test('sem notificação, a frase diz isso sem inventar', () {
      expect(falaDeLeitura(const []), contains('Não há notificação'));
    });

    test('uma notificação é anunciada no singular', () {
      final fala = falaDeLeitura([_msg('WhatsApp', 'Mãe', 'me liga')]);
      expect(fala, startsWith('Uma notificação.'));
      expect(fala, contains('me liga'));
    });

    test('várias são numeradas e as que sobram são contadas', () {
      final lista = [
        for (var i = 0; i < 7; i++) _msg('WhatsApp', 'Pessoa $i', 'texto $i'),
      ];
      final fala = falaDeLeitura(lista, limite: 5);
      expect(fala, startsWith('7 notificações.'));
      expect(fala, contains('1. WhatsApp: Pessoa 0'));
      expect(fala, contains('5. WhatsApp: Pessoa 4'));
      expect(fala, isNot(contains('Pessoa 6')));
      expect(fala, contains('E mais 2'));
    });
  });
}
