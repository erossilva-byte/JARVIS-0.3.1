import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/hud.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/acessibilidade_service.dart';
import 'package:jarvis_nova/services/acessibilidade_store.dart';
import 'package:jarvis_nova/services/aparelho_service.dart';
import 'package:jarvis_nova/services/fala_jarvis.dart';
import 'package:jarvis_nova/services/hud_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConsentimentoFalso implements ConsentimentoAcessibilidade {
  const ConsentimentoFalso();
  @override
  Future<bool> ativo() async => true;
  @override
  Future<void> definir(bool ativo) async {}
}

class _FalaFalsa extends FalaJarvis {
  bool parou = false;
  String falou = '';

  @override
  Future<void> parar() async {
    parou = true;
  }

  @override
  Future<bool> falar(String texto, {Persona? persona}) async {
    falou = texto;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('o contrato do HUD está são', () {
    expect(problemasDoHud(), isEmpty);
  });

  test('são doze ações, com chaves únicas e rótulos', () {
    expect(acoesDoHud.length, 12);
    expect(acoesDoHud.map((a) => a.chave).toSet().length, 12);
    expect(acaoDoHud('musica')?.rotulo, 'Música');
    expect(acaoDoHud('naoExiste'), isNull);
    expect(acaoDoHud(' inicio ')?.chave, 'inicio');
    // Volume, toque, início, voltar e fechar não dependem do Flutter.
    for (final chave in const [
      'mudo',
      'volumeMais',
      'volumeMenos',
      'inicio',
      'voltar',
      'fechar',
    ]) {
      expect(acaoDoHud(chave)?.noAparelho, isTrue, reason: chave);
    }
    for (final chave in const [
      'pararFala',
      'lerTela',
      'musica',
      'proxima',
      'anterior',
    ]) {
      expect(acaoDoHud(chave)?.noAparelho, isFalse, reason: chave);
    }
  });

  test('a pílula junta hora, silêncio e música sem inventar', () {
    expect(hudEmLinha(const EstadoDoHud()), 'sem música');
    expect(hudEmLinha(const EstadoDoHud(hora: '14:32')), '14:32 · sem música');
    // Com dois dados a pílula fica curta: "sem música" só quando cabe.
    expect(hudEmLinha(const EstadoDoHud(hora: '14:32', mudo: true)),
        '14:32 · mudo');
    expect(
      hudEmLinha(const EstadoDoHud(
          hora: '09:05', faixa: 'Tempo Perdido', tocando: true)),
      '09:05 · Tempo Perdido',
    );
    // Música carregada mas parada continua visível, com o sinal de pausa.
    expect(
      hudEmLinha(const EstadoDoHud(hora: '09:05', faixa: 'Será')),
      '09:05 · ⏸ Será',
    );
    expect(rotuloDaMusica(tocando: true), 'Pausar');
    expect(rotuloDaMusica(tocando: false), 'Tocar');
  });

  test('a pílula mostra bateria, alarme e notificações na barra', () {
    expect(hudEmLinha(const EstadoDoHud(bateria: 78)), '78% · sem música');
    expect(
      hudEmLinha(const EstadoDoHud(
          hora: '14:32', bateria: 78, carregando: true)),
      '14:32 · 78% ⚡',
    );
    expect(
      hudEmLinha(const EstadoDoHud(
          hora: '14:32', alarme: '06:30', naoLidas: 3)),
      '14:32 · ⏰ 06:30 · 3 novas',
    );
    expect(hudEmLinha(const EstadoDoHud(naoLidas: 1)), '1 nova · sem música');
    // Sem nada do aparelho, a pílula continua exatamente como era.
    expect(
      hudEmLinha(const EstadoDoHud(hora: '09:05', faixa: 'Será')),
      '09:05 · ⏸ Será',
    );
  });

  test('os atalhos são um catálogo fechado, fora das 12 ações', () {
    expect(atalhosDoHud.map((a) => a.chave).toSet().length,
        atalhosDoHud.length);
    expect(atalhoDoHud('whatsapp')?.pacote, 'com.whatsapp');
    expect(atalhoDoHud('camera')?.pacote, '');
    expect(atalhoDoHud('voar'), isNull);
    // A mesma chave nos dois catálogos confundiria o canal do HUD.
    for (final atalho in atalhosDoHud) {
      expect(acaoDoHud(atalho.chave), isNull, reason: atalho.chave);
    }
  });

  test('a escolha dos atalhos é limpa antes de valer', () {
    expect(
      atalhosValidos(['whatsapp', 'whatsapp', 'voar', ' camera ']),
      ['whatsapp', 'camera'],
    );
    expect(
      atalhosValidos(const [
        'whatsapp',
        'camera',
        'youtube',
        'spotify',
        'lerNotificacoes',
      ]).length,
      maxAtalhosDoHud,
    );
    expect(atalhosDeTexto('spotify, voar, spotify, camera'),
        ['spotify', 'camera']);
    expect(atalhosDeTexto(''), isEmpty);
    expect(atalhosEmTexto(const ['camera', 'whatsapp']),
        'camera,whatsapp');
  });

  test('o estado do HUD vem do Android com padrões seguros', () {
    final estado = EstadoDoHud.deMapa({
      'ativo': true,
      'permissao': true,
      'hora': '23:59',
      'mudo': true,
      'faixa': 'Tempo Perdido',
      'tocando': true,
    });
    expect(estado.ativo, isTrue);
    expect(estado.mudo, isTrue);
    expect(estado.faixa, 'Tempo Perdido');
    expect(estado.bateria, isNull);
    expect(EstadoDoHud.deMapa(null).motivo, 'sem_resposta');
    expect(EstadoDoHud.deMapa({}).ativo, isFalse);
  });

  test('os extras do HUD vêm do Android sem inventar número', () {
    final estado = EstadoDoHud.deMapa({
      'bateria': 64,
      'carregando': true,
      'alarme': ' 06:30 ',
      'naoLidas': 2,
    });
    expect(estado.bateria, 64);
    expect(estado.carregando, isTrue);
    expect(estado.alarme, '06:30');
    expect(estado.naoLidas, 2);
    // -1 é o "não sei" do Android: a pílula não mostra bateria nenhuma.
    final desconhecida = EstadoDoHud.deMapa({'bateria': -1});
    expect(desconhecida.bateria, isNull);
    expect(hudEmLinha(desconhecida), 'sem música');
    expect(EstadoDoHud.deMapa({'naoLidas': -3}).naoLidas, 0);
  });

  group('as ações do HUD', () {
    const canal = MethodChannel('com.jarvis.nova/aparelho_hud');
    final mensageiro =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final chamadas = <Map<Object?, Object?>>[];

    setUp(chamadas.clear);
    tearDown(() => mensageiro.setMockMethodCallHandler(canal, null));

    void responder({bool tocando = true}) {
      mensageiro.setMockMethodCallHandler(canal, (chamada) async {
        chamadas.add({'metodo': chamada.method, ...?chamada.arguments as Map?});
        if (chamada.method == 'spotify') {
          final acao = (chamada.arguments as Map?)?['acao'];
          if (acao == 'estado') {
            return {'ok': tocando, 'titulo': 'Será', 'estado': {'tocando': tocando}};
          }
          return {'ok': true, 'mensagem': 'Feito no Spotify ($acao).'};
        }
        return {'ok': false, 'mensagem': 'método inesperado'};
      });
    }

    HudAcoes acoes({_FalaFalsa? fala, AcessibilidadeService? acessibilidade}) =>
        HudAcoes(
          aparelho: AparelhoService(canal: canal),
          acessibilidade: acessibilidade ?? _AcessibilidadeNenhuma(),
          fala: fala ?? _FalaFalsa(),
        );

    test('id desconhecido devolve texto, não silêncio', () async {
      expect(await acoes().executar('voar'), contains('desconhecida'));
    });

    test('ação do aparelho não chama serviço nenhum', () async {
      responder();
      expect(await acoes().executar('inicio'), 'Feito no aparelho.');
      expect(chamadas, isEmpty);
    });

    test('"calar" para a fala', () async {
      final fala = _FalaFalsa();
      expect(await acoes(fala: fala).executar('pararFala'),
          'Fala interrompida.');
      expect(fala.parou, isTrue);
    });

    test('"tela" lê a tela e devolve o resumo', () async {
      final acessibilidade = AcessibilidadeService(
        ativo: true,
        consentimento: const ConsentimentoFalso(),
        chamada: (metodo, _) async => {
          'ok': true,
          'pacote': 'com.whatsapp',
          'nos': [
            {'texto': 'Conversas', 'clicavel': false}
          ],
          'quantidade': 1,
          'limitado': false,
        },
      );
      final texto = await acoes(acessibilidade: acessibilidade).executar('lerTela');
      expect(texto, contains('Conversas'));
    });

    test('"música" pausa o que toca e toca o que está parado', () async {
      responder(tocando: true);
      final pausando = await acoes().executar('musica');
      expect(chamadas.last['acao'], 'pausar');
      expect(pausando, contains('Feito no Spotify'));

      chamadas.clear();
      responder(tocando: false);
      await acoes().executar('musica');
      expect(chamadas.last['acao'], 'continuar');
    });

    test('"próxima" e "anterior" usam o mesmo caminho da voz', () async {
      responder();
      await acoes().executar('proxima');
      expect(chamadas.last['acao'], 'proxima');
      await acoes().executar('anterior');
      expect(chamadas.last['acao'], 'anterior');
    });

    test('atalho de app abre no aparelho, sem chamar serviço', () async {
      responder();
      expect(await acoes().executar('whatsapp'), 'Feito no aparelho.');
      expect(chamadas, isEmpty);
    });

    test('atalho "Notif." lê a barra em voz alta', () async {
      final fala = _FalaFalsa();
      mensageiro.setMockMethodCallHandler(canal, (chamada) async {
        chamadas.add({'metodo': chamada.method, ...?chamada.arguments as Map?});
        return switch (chamada.method) {
          'notificacoesAcesso' => {'ativo': true},
          'notificacoes' => {
            'ok': true,
            'acesso': true,
            'itens': [
              {
                'app': 'WhatsApp',
                'titulo': 'Ana',
                'texto': 'Chego já',
                'hora': '2026-12-06T10:00:00Z',
                'chave': 'k1',
                'pacote': 'com.whatsapp',
                'respondivel': true,
              },
            ],
          },
          _ => {'ok': false, 'mensagem': 'método inesperado'},
        };
      });
      expect(await acoes(fala: fala).executar('lerNotificacoes'),
          'Lendo 1 notificação.');
      expect(fala.falou, contains('WhatsApp'));
      expect(fala.falou, contains('Chego já'));
    });

    test('atalho "Notif." sem acesso explica, não inventa', () async {
      final fala = _FalaFalsa();
      mensageiro.setMockMethodCallHandler(canal, (chamada) async =>
          chamada.method == 'notificacoesAcesso' ? {'ativo': false} : null);
      expect(await acoes(fala: fala).executar('lerNotificacoes'),
          contains('Ainda não tenho acesso às notificações'));
      expect(fala.falou, isEmpty);
    });

    test('atalho "Status" fala o que o aparelho informou', () async {
      final fala = _FalaFalsa();
      mensageiro.setMockMethodCallHandler(canal, (chamada) async {
        if (chamada.method != 'status') return null;
        return {'bateria': 82, 'carregando': true, 'rede': 'Wi-Fi'};
      });
      final texto = await acoes(fala: fala).executar('statusAparelho');
      expect(texto, contains('bateria em 82%'));
      expect(texto, contains('rede Wi-Fi'));
      expect(fala.falou, texto);
    });
  });

  test('a configuração do HUD começa desligada', () {
    HudConfig.reiniciarParaTeste();
    expect(HudConfig.ativo, isFalse);
    expect(HudConfig.carregada, isFalse);
    expect(HudConfig.atalhos, isEmpty);
  });

  test('os atalhos ficam gravados e voltam limpos', () async {
    SharedPreferences.setMockInitialValues({
      'jarvis.hud.atalhos': 'camera, voar, camera, whatsapp',
    });
    HudConfig.reiniciarParaTeste();
    await HudConfig.carregar();
    expect(HudConfig.atalhos, ['camera', 'whatsapp']);
  });

  test('o limite de atalhos recusa o quinto sem perder os quatro', () async {
    SharedPreferences.setMockInitialValues({});
    HudConfig.reiniciarParaTeste();
    await HudConfig.definirAtalhos(
        const ['whatsapp', 'camera', 'youtube', 'spotify']);
    expect(HudConfig.atalhos.length, maxAtalhosDoHud);
    await HudConfig.definirAtalhos(const [
      'whatsapp',
      'camera',
      'youtube',
      'spotify',
      'lerNotificacoes',
    ]);
    expect(HudConfig.atalhos, ['whatsapp', 'camera', 'youtube', 'spotify']);
  });
}

/// Acessibilidade que não lê nada: só para os testes que não usam a tela.
class _AcessibilidadeNenhuma extends AcessibilidadeService {
  _AcessibilidadeNenhuma()
      : super(ativo: false, consentimento: const ConsentimentoFalso());
}
