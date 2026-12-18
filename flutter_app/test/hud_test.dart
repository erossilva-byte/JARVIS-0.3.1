import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/hud.dart';
import 'package:jarvis_nova/services/acessibilidade_service.dart';
import 'package:jarvis_nova/services/acessibilidade_store.dart';
import 'package:jarvis_nova/services/aparelho_service.dart';
import 'package:jarvis_nova/services/comandos_android_service.dart';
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

  @override
  Future<void> parar() async {
    parou = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('o contrato do HUD está são', () {
    expect(problemasDoHud(), isEmpty);
  });

  test('são treze ações, com chaves únicas e rótulos', () {
    expect(acoesDoHud.length, 13);
    expect(acoesDoHud.map((a) => a.chave).toSet().length, 13);
    expect(acaoDoHud('musica')?.rotulo, 'Música');
    expect(acaoDoHud('lanterna')?.rotulo, 'Lanterna');
    expect(acaoDoHud('lanterna')?.noAparelho, isFalse);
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

  test('a configuração do HUD corta a faixa, descarta botão e faz ida e volta', () {
    expect(problemasDoHud(), isEmpty);
    final config = const ConfigHud(
      posicao: PosicaoHud.baseDireita,
      escala: 9,
      opacidade: .1,
      mostrarHora: false,
      animacoes: false,
      botoes: {'falar', 'lanterna', 'naoExiste'},
    ).normalizada();
    expect(config.escala, ConfigHud.escalaMax);
    expect(config.opacidade, ConfigHud.opacidadeMin);
    expect(config.botoesEfetivos, ['falar', 'lanterna']);
    final copia = ConfigHud.deMapa(config.paraMapa());
    expect(copia.posicao, PosicaoHud.baseDireita);
    expect(copia.mostrarHora, isFalse);
    expect(copia.animacoes, isFalse);
    expect(copia.botoesEfetivos, ['falar', 'lanterna']);
    expect(const ConfigHud(botoes: {'naoExiste'}).botoesEfetivos.length,
        acoesDoHud.length,
        reason: 'sem botão válido, o HUD não pode ficar vazio');
    expect(
        hudEmLinha(const EstadoDoHud(hora: '14:32'),
            config: const ConfigHud(mostrarHora: false)),
        'sem música');
    expect(hudEmLinha(const EstadoDoHud(voz: 'ouvindo')), 'ouvindo · sem música');
  });

  test('a personalização do HUD grava e relê nas preferências', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    HudConfig.reiniciarParaTeste();
    await HudConfig.salvarConfig(const ConfigHud(
      posicao: PosicaoHud.topoCentro,
      escala: 1.2,
      opacidade: .75,
      mostrarHora: false,
      animacoes: false,
      botoes: {'falar', 'musica'},
    ));
    expect(HudConfig.config.posicao, PosicaoHud.topoCentro);
    expect(HudConfig.config.escala, 1.2);
    HudConfig.reiniciarParaTeste();
    await HudConfig.carregar();
    expect(HudConfig.config.posicao, PosicaoHud.topoCentro);
    expect(HudConfig.config.opacidade, .75);
    expect(HudConfig.config.mostrarHora, isFalse);
    expect(HudConfig.config.animacoes, isFalse);
    expect(HudConfig.config.botoesEfetivos, ['falar', 'musica']);
    HudConfig.reiniciarParaTeste();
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
    expect(EstadoDoHud.deMapa(null).motivo, 'sem_resposta');
    expect(EstadoDoHud.deMapa({}).ativo, isFalse);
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
          comandos: ExecutorComandosAndroid(
            chamada: (metodo, argumentos) async {
              final registro = <Object?, Object?>{'metodo': metodo};
              registro.addAll(argumentos);
              chamadas.add(registro);
              return {'ligada': true, 'mensagem': 'Lanterna ligada.'};
            },
          ),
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

    test('"lanterna" alterna pelo canal de comandos do Android', () async {
      final texto = await acoes().executar('lanterna');
      expect(chamadas.last['metodo'], 'lanterna');
      expect(chamadas.last['ligar'], isNull,
          reason: 'sem valor, o Android alterna o estado real da lanterna');
      expect(texto, 'Lanterna ligada.');
    });
  });

  test('a configuração do HUD começa desligada', () {
    HudConfig.reiniciarParaTeste();
    expect(HudConfig.ativo, isFalse);
    expect(HudConfig.carregada, isFalse);
  });
}

/// Acessibilidade que não lê nada: só para os testes que não usam a tela.
class _AcessibilidadeNenhuma extends AcessibilidadeService {
  _AcessibilidadeNenhuma()
      : super(ativo: false, consentimento: const ConsentimentoFalso());
}
