import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/acoes_da_pilula.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/troca_persona.dart';
import 'package:jarvis_nova/services/acoes_da_pilula_service.dart';
import 'package:jarvis_nova/services/comandos_android_service.dart';
import 'package:jarvis_nova/services/ilha_service.dart';
import 'package:jarvis_nova/services/tarefas_da_voz.dart';
import 'package:jarvis_nova/services/troca_ilha_service.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';

/// Executor falso: anota a frase e devolve o que o teste mandar.
class _Falso {
  _Falso({
    this.comando,
    this.tarefa,
    this.fala = true,
    this.comandos = const EstadoDosComandos(),
    this.tocando = false,
    this.pausa = true,
  });

  ResultadoComando? comando;
  ResultadoTarefa? tarefa;
  bool fala;
  EstadoDosComandos? comandos;
  bool tocando;
  bool pausa;

  final frasesComando = <String>[];
  final frasesTarefa = <String>[];
  final faladas = <String>[];
  int pausas = 0;
  int microfones = 0;

  AcoesDaPilulaService servico({TrocaPelaIlhaService? troca}) =>
      AcoesDaPilulaService(
        executarComando: (frase) async {
          frasesComando.add(frase);
          return comando;
        },
        executarTarefa: (frase) async {
          frasesTarefa.add(frase);
          return tarefa;
        },
        falar: (texto) async {
          faladas.add(texto);
          return fala;
        },
        lerComandos: () async => comandos,
        lerMidia: () async => ResultadoAparelho(
          ok: true,
          mensagem: '',
          detalhes: {'disponivel': true, 'tocando': tocando},
        ),
        pausarEscuta: () async {
          pausas++;
          return pausa;
        },
        abrirMicrofone: () async {
          microfones++;
        },
        troca: troca,
      );
}

class _TrocaFalsa extends TrocaPelaIlhaService {
  _TrocaFalsa() : super(inicial: Persona.jarvis);

  final recebidos = <String>[];

  @override
  Future<PlanoDeTroca?> receber(String acao) async {
    recebidos.add(acao);
    return null;
  }
}

class _IlhaFalsa extends IlhaService {
  _IlhaFalsa() : super();
}

class _AcoesFalsas extends AcoesDaPilulaService {
  final ids = <String>[];

  @override
  Future<ResultadoDaPilula?> receber(String id) async {
    ids.add(id);
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    PersonaAtiva.reiniciarParaTeste();
    IlhaService.reiniciarParaTeste();
  });

  test('botão da lanterna vira a frase certa e fala o resultado', () async {
    final falso = _Falso(
      comando: const ResultadoComando(
          ok: true, mensagem: 'Lanterna ligada.', acao: 'lanterna'),
    );
    final resultado = await falso.servico().receber('lanterna');

    expect(resultado, isNotNull);
    expect(resultado!.tipo, TipoDeAcaoDaPilula.comando);
    expect(resultado.ok, isTrue);
    expect(resultado.frase, 'liga a lanterna');
    expect(resultado.mensagem, 'Lanterna ligada.');
    expect(falso.frasesComando, ['liga a lanterna']);
    expect(falso.faladas, ['Lanterna ligada.']);
    expect(resultado.falou, isTrue);
    expect(falso.frasesTarefa, isEmpty);
  });

  test('estado lido muda a frase: lanterna acesa, música tocando, mudo',
      () async {
    final falso = _Falso(
      comandos: const EstadoDosComandos(
          lanternaDisponivel: true, lanternaAcesa: true, volume: 0),
      tocando: true,
    );
    final servico = falso.servico();

    await servico.receber('lanterna');
    await servico.receber('musica');
    await servico.receber('silencio');

    expect(falso.frasesComando, [
      'desliga a lanterna',
      'pausa a música',
      'volume em 50',
    ]);
  });

  test('sem estado do Android os botões pedem a ação de ligar', () async {
    final falso = _Falso(comandos: null, tocando: false);
    final servico = falso.servico();

    await servico.receber('lanterna');
    await servico.receber('musica');
    await servico.receber('silencio');
    await servico.receber('proximaFaixa');

    expect(falso.frasesComando, [
      'liga a lanterna',
      'continua o som',
      'silencia',
      'próxima música',
    ]);
  });

  test('frase de música vai para as tarefas quando os comandos não a pegam',
      () async {
    final falso = _Falso(
      comando: null,
      tarefa: const ResultadoTarefa(
          ok: true, mensagem: 'Música pausada.', acao: 'pausar música'),
      tocando: true,
    );
    final resultado = await falso.servico().receber('musica');

    expect(falso.frasesComando, ['pausa a música']);
    expect(falso.frasesTarefa, ['pausa a música']);
    expect(resultado!.ok, isTrue);
    expect(resultado.mensagem, 'Música pausada.');
    expect(falso.faladas, ['Música pausada.']);
  });

  test('ninguém executou: diz a verdade e fala a falha', () async {
    final falso = _Falso(comando: null, tarefa: null);
    final resultado = await falso.servico().receber('proximaFaixa');

    expect(resultado!.ok, isFalse);
    expect(resultado.mensagem, contains('não virou comando'));
    expect(resultado.falou, isTrue);
    expect(falso.faladas.single, resultado.mensagem);
  });

  test('falha ao falar não derruba o comando já executado', () async {
    final falso = _Falso(
      comando: const ResultadoComando(
          ok: true, mensagem: 'Lanterna ligada.', acao: 'lanterna'),
      fala: false,
    );
    final resultado = await falso.servico().receber('lanterna');

    expect(resultado!.ok, isTrue);
    expect(resultado.falou, isFalse);
    expect(falso.frasesComando, ['liga a lanterna']);
  });

  test('gesto de pausar escuta pausa de verdade e relata', () async {
    final falso = _Falso(pausa: true);
    final ok = await falso.servico().receber('pausarEscuta');
    expect(falso.pausas, 1);
    expect(ok!.tipo, TipoDeAcaoDaPilula.pausarEscuta);
    expect(ok.ok, isTrue);
    expect(ok.mensagem, 'Escuta pausada.');
    expect(falso.faladas, isEmpty);

    final falho = _Falso(pausa: false);
    final nao = await falho.servico().receber('pausarEscuta');
    expect(nao!.ok, isFalse);
    expect(nao.mensagem, contains('Não foi possível pausar'));
    expect(falho.faladas, isEmpty);
  });

  test('falar agora só abre o microfone; não vira comando nem fala', () async {
    final falso = _Falso();
    final resultado = await falso.servico().receber('falarAgora');

    expect(resultado!.tipo, TipoDeAcaoDaPilula.falarAgora);
    expect(resultado.ok, isTrue);
    expect(falso.microfones, 1);
    expect(falso.frasesComando, isEmpty);
    expect(falso.frasesTarefa, isEmpty);
    expect(falso.faladas, isEmpty);
  });

  test('troca de modo pelo toque da pílula vai para o takeover', () async {
    final troca = _TrocaFalsa();
    final falso = _Falso();
    final resultado =
        await falso.servico(troca: troca).receber('trocarModo');

    expect(troca.recebidos, ['trocarModo']);
    expect(resultado!.tipo, TipoDeAcaoDaPilula.trocaDeModo);
    expect(falso.frasesComando, isEmpty);
    expect(falso.faladas, isEmpty);
  });

  test('expandir e id desconhecido não fazem nada', () async {
    final falso = _Falso();
    final servico = falso.servico();

    expect(await servico.receber('expandir'), isNull);
    expect(await servico.receber('qualquerCoisa'), isNull);
    expect(await servico.receber(''), isNull);
    expect(falso.frasesComando, isEmpty);
    expect(falso.frasesTarefa, isEmpty);
    expect(falso.faladas, isEmpty);
    expect(falso.microfones, 0);
    expect(falso.pausas, 0);
  });

  test('o ouvinte único separa troca de modo das demais ações', () async {
    final ilha = _IlhaFalsa();
    final troca = _TrocaFalsa();
    final acoes = _AcoesFalsas();
    final devolvida = AcoesDaPilulaService.ligar(
      ilha: ilha,
      troca: troca,
      acoes: acoes,
    );

    expect(identical(devolvida, ilha), isTrue);
    expect(ilha.aoAcao, isNotNull);

    ilha.aoAcao!('trocarModo');
    ilha.aoAcao!('lanterna');
    ilha.aoAcao!('pausarEscuta');
    await Future<void>.delayed(Duration.zero);

    expect(troca.recebidos, ['trocarModo']);
    expect(acoes.ids, ['lanterna', 'pausarEscuta']);
  });

  test('o canal da pílula tem um dono só no app', () {
    final a = IlhaService.compartilhada;
    final b = IlhaService.compartilhada;
    expect(identical(a, b), isTrue,
        reason: 'dois donos sobrescreveriam o aoAcao um do outro');
  });

  test('botão de silêncio temporizado manda o prazo ao Android e fala o relato',
      () async {
    final chamadas = <MethodCall>[];
    final executor = ExecutorComandosAndroid(
      chamada: (metodo, argumentos) async {
        chamadas.add(MethodCall(metodo, argumentos));
        return {
          'percentual': 0,
          'duracaoMinutos': 15,
          'mensagem':
              'Volume silenciado por 15 minutos. O som volta a 50% em 15 minutos.',
        };
      },
    );
    final faladas = <String>[];
    final servico = AcoesDaPilulaService(
      executarComando: executor.executar,
      executarTarefa: (_) async => null,
      falar: (texto) async {
        faladas.add(texto);
        return true;
      },
      lerComandos: () async => const EstadoDosComandos(),
      lerMidia: () async =>
          const ResultadoAparelho(ok: true, mensagem: ''),
    );

    final resultado = await servico.receber('silenciar15');

    expect(resultado!.tipo, TipoDeAcaoDaPilula.comando);
    expect(resultado.ok, isTrue);
    expect(resultado.frase, 'silencia por 15 minutos');
    expect(chamadas.single.method, 'volume');
    expect(chamadas.single.arguments['canal'], 'musica');
    expect(chamadas.single.arguments['percentual'], 0);
    expect(chamadas.single.arguments['duracaoMinutos'], 15);
    expect(faladas.single, contains('Volume silenciado por 15 minutos.'));
    expect(resultado.falou, isTrue);
  });

  test('ExecutorComandosAndroid.estado lê lanterna e volume sem mudar nada',
      () async {
    final chamadas = <MethodCall>[];
    final executor = ExecutorComandosAndroid(
      chamada: (metodo, argumentos) async {
        chamadas.add(MethodCall(metodo, argumentos));
        return {'lanterna': true, 'ligada': true, 'volume': 0};
      },
    );
    final estado = await executor.estado();

    expect(chamadas.single.method, 'estado');
    expect(chamadas.single.arguments, isEmpty);
    expect(estado!.lanternaDisponivel, isTrue);
    expect(estado.lanternaAcesa, isTrue);
    expect(estado.volume, 0);

    final inativo = ExecutorComandosAndroid(
      ativo: false,
      chamada: (_, __) async => {'ligada': true},
    );
    expect(await inativo.estado(), isNull);
  });

  test('atalhos Palco e Visão são reconhecidos sem virar comando nem fala',
      () async {
    final falso = _Falso();
    final servico = falso.servico();

    for (final id in ['abrirPalco', 'abrirVisao']) {
      final resultado = await servico.receber(id);
      expect(resultado, isNotNull);
      expect(resultado!.tipo, TipoDeAcaoDaPilula.abrirTela);
      expect(resultado.id, id);
      expect(resultado.ok, isTrue);
      expect(resultado.mensagem, '');
    }
    expect(falso.frasesComando, isEmpty,
        reason: 'o atalho não pode virar comando de voz');
    expect(falso.frasesTarefa, isEmpty);
    expect(falso.faladas, isEmpty);
  });

  test('botão de trocar timbre avança o perfil e relata o aplicado', () async {
    var timbre = 'grave';
    final definidos = <String>[];
    final faladas = <String>[];
    final servico = AcoesDaPilulaService(
      lerTimbre: () async => timbre,
      definirTimbre: (id) async {
        definidos.add(id);
        timbre = id;
        return (timbre: id, aplicado: true);
      },
      falar: (texto) async {
        faladas.add(texto);
        return true;
      },
    );

    final primeiro = await servico.receber('trocarTimbre');
    expect(primeiro!.tipo, TipoDeAcaoDaPilula.trocarTimbre);
    expect(primeiro.ok, isTrue);
    expect(primeiro.id, 'trocarTimbre');
    expect(primeiro.mensagem, contains('Timbre Natural'));
    expect(primeiro.mensagem, contains('Aplicado agora.'));
    expect(definidos, ['natural']);
    expect(faladas.single, primeiro.mensagem);
    expect(primeiro.falou, isTrue);

    final segundo = await servico.receber('trocarTimbre');
    expect(segundo!.mensagem, contains('Timbre Ágil'));
    expect(definidos, ['natural', 'agil']);
  });

  test('timbre gravado sem aplicação agora não diz aplicado', () async {
    final faladas = <String>[];
    final servico = AcoesDaPilulaService(
      lerTimbre: () async => 'rapida',
      definirTimbre: (id) async => (timbre: id, aplicado: false),
      falar: (texto) async {
        faladas.add(texto);
        return true;
      },
    );

    final resultado = await servico.receber('trocarTimbre');

    expect(resultado!.ok, isTrue);
    expect(resultado.mensagem, contains('Timbre Grave'));
    expect(resultado.mensagem, contains('Gravado, mas a síntese ainda não aplicou'));
    expect(resultado.mensagem, isNot(contains('Aplicado agora')));
    expect(faladas.single, resultado.mensagem);
  });

  test('falha ao trocar timbre vira relato honesto e falado', () async {
    final faladas = <String>[];
    final servico = AcoesDaPilulaService(
      lerTimbre: () async => throw const TimbreIndisponivel(
          'Os perfis de timbre só existem no app Android instalado.'),
      definirTimbre: (id) async => (timbre: id, aplicado: true),
      falar: (texto) async {
        faladas.add(texto);
        return true;
      },
    );

    final resultado = await servico.receber('trocarTimbre');

    expect(resultado!.tipo, TipoDeAcaoDaPilula.trocarTimbre);
    expect(resultado.ok, isFalse);
    expect(resultado.mensagem, contains('Não consegui trocar o timbre'));
    expect(resultado.mensagem, contains('app Android instalado'));
    expect(resultado.mensagem, isNot(contains('Aplicado')));
    expect(faladas.single, resultado.mensagem);
  });
}
