import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/entrega_mensagem.dart';
import 'package:jarvis_nova/core/midia_voz.dart';
import 'package:jarvis_nova/core/rota_voz.dart';

NotificacaoAparelho _notificacao({
  String app = 'WhatsApp',
  String pacote = 'com.whatsapp',
  String titulo = 'Ana',
  String texto = 'oi, tudo bem?',
  bool respondivel = true,
}) =>
    NotificacaoAparelho(
      app: app,
      titulo: titulo,
      texto: texto,
      hora: DateTime(2026, 11, 28, 9),
      chave: 'chave-$titulo',
      pacote: pacote,
      respondivel: respondivel,
    );

void main() {
  group('entrega da mensagem', () {
    test('responde pela notificação da pessoa certa', () {
      final entrega = escolherEntrega(
        pacoteDoApp: 'com.whatsapp',
        destino: 'a Ana',
        notificacoes: [_notificacao()],
        appInstalado: true,
      );
      expect(entrega.canal, CanalEntrega.notificacao);
      expect(entrega.chave, 'chave-Ana');
      expect(entrega.entregaSozinha, isTrue);
    });

    test('não responde no chat errado: só pelo nome de outra pessoa', () {
      final entrega = escolherEntrega(
        pacoteDoApp: 'com.whatsapp',
        destino: 'o Murilo',
        notificacoes: [_notificacao()],
        appInstalado: true,
      );
      expect(entrega.canal, CanalEntrega.acessibilidade);
      expect(entrega.chave, isEmpty);
    });

    test('notificação de outro app não serve', () {
      final entrega = escolherEntrega(
        pacoteDoApp: 'com.whatsapp',
        destino: 'Ana',
        notificacoes: [_notificacao(app: 'Telegram', pacote: 'org.telegram.messenger')],
        appInstalado: true,
      );
      expect(entrega.canal, CanalEntrega.acessibilidade);
    });

    test('sem campo de resposta, cai para o app aberto', () {
      final entrega = escolherEntrega(
        pacoteDoApp: 'com.whatsapp',
        destino: 'Ana',
        notificacoes: [_notificacao(respondivel: false)],
        appInstalado: true,
      );
      expect(entrega.canal, CanalEntrega.acessibilidade);
    });

    test('app ausente é dito, não fingido', () {
      final entrega = escolherEntrega(
        pacoteDoApp: 'com.whatsapp',
        destino: 'Ana',
        notificacoes: const [],
        appInstalado: false,
      );
      expect(entrega.canal, CanalEntrega.nenhum);
      expect(entrega.motivo, contains('não está instalado'));
    });

    test('número dito casa pelos dígitos', () {
      final entrega = escolherEntrega(
        pacoteDoApp: 'com.whatsapp',
        destino: '(11) 98888-7777',
        notificacoes: [
          _notificacao(titulo: '+55 11 98888-7777', texto: 'oi'),
        ],
        appInstalado: true,
      );
      expect(entrega.canal, CanalEntrega.notificacao);
    });
  });

  group('rota', () {
    test('rota até um lugar no Maps', () {
      final rota = interpretarRota('me leva até o mercado municipal');
      expect(rota, isNotNull);
      expect(rota!.app, AppDeRota.maps);
      expect(rota.destino, 'mercado municipal');
      expect(uriDaRota(rota), startsWith('google.navigation:q='));
    });

    test('waze dito na frase escolhe o Waze', () {
      final rota = interpretarRota('rota para o trabalho no Waze');
      expect(rota, isNotNull);
      expect(rota!.app, AppDeRota.waze);
      expect(rota.destino, 'trabalho');
      expect(uriDaRota(rota), startsWith('waze://?q='));
    });

    test('CEP ganha o hífen', () {
      final rota = interpretarRota('rota para 01310100');
      expect(rota?.destino, '01310-100');
    });

    test('música não vira rota', () {
      expect(interpretarRota('vai para a próxima música'), isNull);
      expect(interpretarRota('toca Legião Urbana'), isNull);
    });

    test('pedido sem destino não é rota', () {
      expect(interpretarRota('me leva'), isNull);
    });
  });

  group('mídia', () {
    test('o que está tocando', () {
      expect(interpretarMidia('o que está tocando?')?.tipo, TipoDeMidia.estado);
      expect(interpretarMidia('qual música está tocando')?.tipo,
          TipoDeMidia.estado);
    });

    test('playlist pelo nome', () {
      final pedido = interpretarMidia('toca a playlist rock nacional');
      expect(pedido?.tipo, TipoDeMidia.playlist);
      expect(pedido?.alvo, 'rock nacional');
    });

    test('enfileirar é reconhecido para explicar o limite', () {
      final pedido = interpretarMidia('enfileira Legião Urbana');
      expect(pedido?.tipo, TipoDeMidia.enfileirar);
      expect(pedido?.alvo, 'Legião Urbana');
    });

    test('pausar não é pedido novo de mídia', () {
      expect(interpretarMidia('pausa a música'), isNull);
    });
  });
}
