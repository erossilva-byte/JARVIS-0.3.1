import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/ambiente_da_pilula.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/proximo_alarme.dart';
import 'package:jarvis_nova/core/uso_do_dia.dart';
import 'package:jarvis_nova/services/comandos_android_service.dart';
import 'package:jarvis_nova/services/ilha_service.dart';
import 'package:jarvis_nova/services/persona_service.dart';
import 'package:jarvis_nova/services/pilula_service.dart';

/// Ponte falsa: registra o que o Flutter pediu à pílula, sem Android.
class IlhaFalsa extends IlhaService {
  IlhaFalsa({this.aceita = true});

  bool aceita;
  int ligacoes = 0;
  final List<RetratoDaIlha> retratos = [];

  @override
  Future<EstadoDaIlhaNoAparelho> ligar(RetratoDaIlha retrato) async {
    ligacoes++;
    retratos.add(retrato);
    if (!aceita) {
      return const EstadoDaIlhaNoAparelho(
        ativo: false,
        permissao: false,
        motivo: 'sem_permissao',
      );
    }
    return const EstadoDaIlhaNoAparelho(
      ativo: true,
      permissao: true,
      visivel: true,
      iniciado: true,
    );
  }

  @override
  Future<bool> atualizar(RetratoDaIlha retrato) async {
    if (!aceita) return false;
    retratos.add(retrato);
    return true;
  }
}

/// Preferência falsa: o teste decide o que o "topo" gravou.
class PersonaFalsa extends PersonaService {
  PersonaFalsa({this.lida = Persona.jarvis});

  Persona lida;

  @override
  Future<Persona> carregar() async => lida;

  @override
  Future<bool> gravar(Persona persona) async {
    lida = persona;
    return true;
  }
}

PilulaService montar({
  IlhaFalsa? ilha,
  PersonaFalsa? personas,
  DateTime? agora,
}) =>
    PilulaService(
      ilha: ilha ?? IlhaFalsa(),
      personas: personas ?? PersonaFalsa(),
      relogio: () => agora ?? DateTime(2026, 12, 9, 14, 32),
      faseEscuta: () => 'idle',
      intervalo: const Duration(hours: 1),
    );

void main() {
  // A ponte falsa e o serviço usam MethodChannel: o teste precisa do binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(PersonaAtiva.reiniciarParaTeste);
  tearDown(PersonaAtiva.reiniciarParaTeste);

  test('iniciar sobe a pílula com a persona em vigor', () async {
    final ilha = IlhaFalsa();
    final servico = montar(ilha: ilha);

    expect(await servico.iniciar(), isTrue);
    expect(servico.iniciada, isTrue);
    expect(ilha.ligacoes, 1);
    expect(ilha.retratos.first.modo, ModoDaIlha.jarvis);
    expect(ilha.retratos.first.paraMapa()['corModo'], 0xFF3E8FBF);

    servico.parar();
    expect(servico.iniciada, isFalse);
  });

  test('iniciar duas vezes não duplica a janela', () async {
    final ilha = IlhaFalsa();
    final servico = montar(ilha: ilha);

    await servico.iniciar();
    await servico.iniciar();

    expect(ilha.ligacoes, 1);
    servico.parar();
  });

  test('sem permissão a pílula não é prometida', () async {
    final ilha = IlhaFalsa(aceita: false);
    final servico = montar(ilha: ilha);

    expect(await servico.iniciar(), isFalse);
    expect(servico.iniciada, isFalse);
    expect(ilha.ligacoes, 1);
  });

  test('modo escolhido no topo vale no app ao iniciar', () async {
    PersonaAtiva.reiniciarParaTeste();
    final personas = PersonaFalsa(lida: Persona.ultron);
    final ilha = IlhaFalsa();
    final servico = montar(ilha: ilha, personas: personas);

    expect(await servico.iniciar(), isTrue);

    expect(PersonaAtiva.atual, Persona.ultron,
        reason: 'a preferência gravada pela pílula manda');
    expect(ilha.retratos.first.modo, ModoDaIlha.ultron);
    expect(ilha.retratos.first.paraMapa()['corModo'], 0xFFD92332);
    servico.parar();
  });

  test('atualizar não reenvia retrato igual e reenvia na troca de modo',
      () async {
    final ilha = IlhaFalsa();
    final personas = PersonaFalsa();
    final servico = montar(ilha: ilha, personas: personas);
    await servico.iniciar();
    expect(ilha.retratos.length, 1);

    expect(await servico.atualizar(), isTrue);
    expect(ilha.retratos.length, 1, reason: 'nada mudou, nada é reenviado');

    // A troca no app grava a preferência e aplica a persona, como o takeover.
    PersonaAtiva.definir(Persona.ultron);
    personas.lida = Persona.ultron;
    expect(await servico.atualizar(), isTrue);
    expect(ilha.retratos.length, 2);
    expect(ilha.retratos.last.modo, ModoDaIlha.ultron);
    expect(ilha.retratos.last.paraMapa()['corModo'], 0xFFD92332);
    servico.parar();
  });

  test('troca no topo durante o app entra no app inteiro', () async {
    final personas = PersonaFalsa();
    final servico = montar(personas: personas);
    await servico.iniciar();
    expect(PersonaAtiva.atual, Persona.jarvis);

    // A pílula gravou "ultron"; o relógio do serviço lê e aplica.
    personas.lida = Persona.ultron;
    await servico.atualizar();

    expect(PersonaAtiva.atual, Persona.ultron);
    servico.parar();
  });

  test('depois de parar, atualizar não chama a ponte', () async {
    final ilha = IlhaFalsa();
    final servico = montar(ilha: ilha);
    await servico.iniciar();
    servico.parar();

    expect(await servico.atualizar(), isFalse);
    expect(ilha.retratos.length, 1);
  });

  test('discrição deixa o retrato em cinza sem esconder', () async {
    final ilha = IlhaFalsa();
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 9, 14, 32),
      faseEscuta: () => 'idle',
      discretao: () => true,
      intervalo: const Duration(hours: 1),
    );

    expect(await servico.iniciar(), isTrue);
    expect(ilha.retratos.first.modoDiscreto, isTrue);
    expect(ilha.retratos.first.cor, 0xFF8A9AA5);
    expect(ilha.retratos.first.paraMapa()['discreto'], isTrue);
    expect(ilha.retratos.first.paraMapa()['visivel'], isTrue,
        reason: 'discrição não esconde a pílula');
    servico.parar();
  });

  test('retrato carrega bateria, faixa e botões reais do aparelho',
      () async {
    final ilha = IlhaFalsa();
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 15, 14, 32),
      faseEscuta: () => 'listening',
      intervalo: const Duration(hours: 1),
      lerAparelho: () async => const EstadoAparelho(
          bateria: 73, carregando: true, volume: 0),
      lerMidia: () async => const ResultadoAparelho(
        ok: true,
        mensagem: '',
        detalhes: {
          'tocando': true,
          'titulo': 'Tempo Perdido',
          'artista': 'Legião Urbana',
          'posicao': 45000,
        },
      ),
      lerComandos: () async => const EstadoDosComandos(
          lanternaDisponivel: true, lanternaAcesa: true, volume: 0),
    );

    expect(await servico.iniciar(), isTrue);
    final retrato = ilha.retratos.first;
    expect(retrato.bateria, 73);
    expect(retrato.carregando, isTrue);
    expect(retrato.audio, EstadoDeAudio.tocando);
    expect(retrato.faixa?.titulo, 'Tempo Perdido');
    expect(retrato.faixa?.artista, 'Legião Urbana');
    expect(retrato.audioTexto, 'Tempo Perdido — Legião Urbana');
    expect(retrato.bateriaTexto, contains('73%'));
    expect(retrato.botoes.map((b) => b.rotulo).toList(),
        ['apagar lanterna', 'pausar música', 'desmutar', 'falar agora']);
    expect(retrato.jarvis, EstadoDoJarvis.ouvindo);
    servico.parar();
  });

  test('mudança no aparelho reenvia o retrato', () async {
    final ilha = IlhaFalsa();
    var bateria = 50;
    var tocando = false;
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 15, 14, 32),
      faseEscuta: () => 'idle',
      intervalo: const Duration(hours: 1),
      lerAparelho: () async => EstadoAparelho(bateria: bateria, volume: 30),
      lerMidia: () async => ResultadoAparelho(
        ok: true,
        mensagem: '',
        detalhes: {
          'tocando': tocando,
          'titulo': 'Tempo Perdido',
          'artista': 'Legião Urbana',
        },
      ),
      lerComandos: () async => const EstadoDosComandos(volume: 30),
    );
    await servico.iniciar();
    expect(ilha.retratos.length, 1);
    expect(ilha.retratos.first.bateria, 50);
    expect(ilha.retratos.first.audio, EstadoDeAudio.silencio);

    bateria = 49;
    tocando = true;
    expect(await servico.atualizar(), isTrue);
    expect(ilha.retratos.length, 2,
        reason: 'bateria e música mudaram, o retrato precisa ir de novo');
    expect(ilha.retratos.last.bateria, 49);
    expect(ilha.retratos.last.audio, EstadoDeAudio.tocando);
    expect(ilha.retratos.last.botoes[1].rotulo, 'pausar música');

    expect(await servico.atualizar(), isTrue);
    expect(ilha.retratos.length, 2, reason: 'nada mudou, nada é reenviado');
    servico.parar();
  });

  test('falha ao ler o aparelho deixa o retrato honesto e não lança',
      () async {
    final ilha = IlhaFalsa();
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 15, 14, 32),
      faseEscuta: () => 'idle',
      intervalo: const Duration(hours: 1),
      lerAparelho: () async => throw Exception('sem ponte'),
      lerMidia: () async => throw Exception('sem sessão'),
      lerComandos: () async => throw Exception('sem comandos'),
    );

    expect(await servico.iniciar(), isTrue);
    final retrato = ilha.retratos.first;
    expect(retrato.bateria, isNull);
    expect(retrato.bateriaTexto, '?');
    expect(retrato.audio, EstadoDeAudio.silencio);
    expect(retrato.faixa, isNull);
    expect(retrato.botoes[0].rotulo, 'acender lanterna');
    expect(retrato.botoes[1].rotulo, 'tocar música');
    expect(retrato.botoes[2].rotulo, 'silenciar');
    servico.parar();
  });

  test('tela bloqueada e app em vídeo escondem a pílula', () async {
    final ilha = IlhaFalsa();
    var ambiente = const AmbienteDaPilula(appEmFoco: 'com.whatsapp');
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 15, 14, 32),
      faseEscuta: () => 'idle',
      intervalo: const Duration(hours: 1),
      lerAparelho: () async => const EstadoAparelho(bateria: 80, volume: 30),
      lerMidia: () async => const ResultadoAparelho(ok: true, mensagem: ''),
      lerComandos: () async => const EstadoDosComandos(volume: 30),
      lerAmbiente: () async => ambiente,
    );

    expect(await servico.iniciar(), isTrue);
    expect(ilha.retratos.first.visibilidade.visivel, isTrue);

    ambiente = const AmbienteDaPilula(appEmFoco: 'com.google.android.youtube');
    expect(await servico.atualizar(), isTrue);
    expect(ilha.retratos.length, 2);
    expect(ilha.retratos.last.visibilidade.visivel, isFalse);
    expect(ilha.retratos.last.visibilidade.motivo, 'video_ou_jogo');

    ambiente = const AmbienteDaPilula(telaBloqueada: true);
    await servico.atualizar();
    expect(servico.retrato().visibilidade.visivel, isFalse);
    expect(servico.retrato().visibilidade.motivo, 'tela_bloqueada');
    servico.parar();
  });

  test('microfone em uso aparece no indicador e reenvia o retrato',
      () async {
    final ilha = IlhaFalsa();
    var microfone = false;
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 15, 14, 32),
      faseEscuta: () => 'idle',
      intervalo: const Duration(hours: 1),
      lerAparelho: () async => const EstadoAparelho(volume: 30),
      lerMidia: () async => const ResultadoAparelho(ok: true, mensagem: ''),
      lerComandos: () async => const EstadoDosComandos(volume: 30),
      lerAmbiente: () async => AmbienteDaPilula(
          microfoneEmUso: microfone, privacidadeDisponivel: true),
    );

    expect(await servico.iniciar(), isTrue);
    expect(ilha.retratos.first.privacidadeTexto, '');

    microfone = true;
    expect(await servico.atualizar(), isTrue);
    expect(ilha.retratos.length, 2);
    expect(ilha.retratos.last.privacidadeTexto, 'microfone em uso');
    expect(ilha.retratos.last.paraMapa()['privacidade'], 'microfone em uso');
    servico.parar();
  });

  test('falha ao ler o ambiente não esconde a pílula nem lança', () async {
    final ilha = IlhaFalsa();
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 15, 14, 32),
      faseEscuta: () => 'idle',
      intervalo: const Duration(hours: 1),
      lerAparelho: () async => const EstadoAparelho(volume: 30),
      lerMidia: () async => const ResultadoAparelho(ok: true, mensagem: ''),
      lerComandos: () async => const EstadoDosComandos(volume: 30),
      lerAmbiente: () async => throw Exception('sem ambiente'),
    );

    expect(await servico.iniciar(), isTrue);
    final retrato = ilha.retratos.first;
    expect(retrato.visibilidade.visivel, isTrue);
    expect(retrato.privacidadeTexto, '');
    expect(retrato.proximoAlarme, '');
    expect(
        retrato.linhasDoPainel.any((l) => l.startsWith('alarme')), isFalse);
    expect(retrato.ultimosComandos, isEmpty);
    servico.parar();
  });

  test('próximo alarme do ambiente entra no painel e reenvia quando muda',
      () async {
    final ilha = IlhaFalsa();
    var alarme = ProximoAlarme(
      disponivel: true,
      quando: DateTime(2026, 12, 15, 16, 0),
      rotulo: '16:00',
    );
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 15, 14, 32),
      faseEscuta: () => 'idle',
      intervalo: const Duration(hours: 1),
      lerAparelho: () async => const EstadoAparelho(bateria: 80, volume: 30),
      lerMidia: () async => const ResultadoAparelho(ok: true, mensagem: ''),
      lerComandos: () async => const EstadoDosComandos(volume: 30),
      lerAmbiente: () async => AmbienteDaPilula(proximoAlarme: alarme),
    );

    expect(await servico.iniciar(), isTrue);
    expect(ilha.retratos.first.proximoAlarme,
        'alarme 16:00 (em 1 h 28 min)');
    expect(
        ilha.retratos.first.linhasDoPainel
            .contains('alarme 16:00 (em 1 h 28 min)'),
        isTrue);
    expect(ilha.retratos.first.paraMapa()['proximoAlarme'],
        'alarme 16:00 (em 1 h 28 min)');

    alarme = const ProximoAlarme(disponivel: true);
    expect(await servico.atualizar(), isTrue);
    expect(ilha.retratos.length, 2,
        reason: 'o alarme mudou, o retrato precisa ir de novo');
    expect(ilha.retratos.last.proximoAlarme, 'nenhum alarme ligado');
    servico.parar();
  });

  test('3 últimos comandos do histórico entram no painel e reenviam quando mudam',
      () async {
    final ilha = IlhaFalsa();
    RegistroExecucao comando(int minuto, String acao) => RegistroExecucao(
          em: DateTime(2026, 12, 15, 14, minuto),
          origem: OrigemExecucao.voz,
          pedido: acao,
          acao: acao,
          ok: true,
          mensagem: '',
        );
    var registros = <RegistroExecucao>[
      comando(1, 'abrir o app WhatsApp'),
      comando(3, 'ligar a lanterna'),
      comando(2, 'volume em 50%'),
      comando(0, 'comando antigo'),
    ];
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 15, 14, 32),
      faseEscuta: () => 'idle',
      intervalo: const Duration(hours: 1),
      lerAparelho: () async => const EstadoAparelho(bateria: 80, volume: 30),
      lerMidia: () async => const ResultadoAparelho(ok: true, mensagem: ''),
      lerComandos: () async => const EstadoDosComandos(volume: 30),
      lerAmbiente: () async => const AmbienteDaPilula(),
      lerUltimosComandos: () async => registros,
    );

    expect(await servico.iniciar(), isTrue);
    expect(ilha.retratos.first.ultimosComandos, [
      '✓ ligar a lanterna',
      '✓ volume em 50%',
      '✓ abrir o app WhatsApp',
    ]);
    expect(ilha.retratos.first.linhasDoPainel.contains('✓ ligar a lanterna'),
        isTrue);
    expect(ilha.retratos.first.paraMapa()['ultimosComandos'],
        ['✓ ligar a lanterna', '✓ volume em 50%', '✓ abrir o app WhatsApp']);

    registros = [comando(4, 'tirar foto')];
    expect(await servico.atualizar(), isTrue);
    expect(ilha.retratos.length, 2,
        reason: 'o histórico mudou, o retrato precisa ir de novo');
    expect(ilha.retratos.last.ultimosComandos, ['✓ tirar foto']);
    servico.parar();
  });

  test('uso de tokens do dia entra no painel e reenvia quando muda', () async {
    final ilha = IlhaFalsa();
    var uso = const UsoDoDia(
      dia: '2026-12-15',
      chamadas: 2,
      tokensEntrada: 1000,
      tokensSaida: 500,
    );
    final servico = PilulaService(
      ilha: ilha,
      personas: PersonaFalsa(),
      relogio: () => DateTime(2026, 12, 15, 14, 32),
      faseEscuta: () => 'idle',
      intervalo: const Duration(hours: 1),
      lerAparelho: () async => const EstadoAparelho(bateria: 80, volume: 30),
      lerMidia: () async => const ResultadoAparelho(ok: true, mensagem: ''),
      lerComandos: () async => const EstadoDosComandos(volume: 30),
      lerAmbiente: () async => const AmbienteDaPilula(),
      lerUltimosComandos: () async => const <RegistroExecucao>[],
      lerUsoDoDia: () async => uso,
    );

    expect(await servico.iniciar(), isTrue);
    expect(ilha.retratos.first.usoDoDia,
        'hoje: 2 respostas de IA · 1.500 tokens');
    expect(
        ilha.retratos.first.linhasDoPainel
            .contains('hoje: 2 respostas de IA · 1.500 tokens'),
        isTrue);
    expect(ilha.retratos.first.paraMapa()['usoDoDia'],
        'hoje: 2 respostas de IA · 1.500 tokens');

    uso = const UsoDoDia(dia: '2026-12-15', chamadas: 1);
    expect(await servico.atualizar(), isTrue);
    expect(ilha.retratos.length, 2,
        reason: 'o uso do dia mudou, o retrato precisa ir de novo');
    expect(ilha.retratos.last.usoDoDia,
        'hoje: 1 resposta de IA · tokens não informados');
    servico.parar();
  });

  test('ponte ausente devolve falso em vez de lançar', () async {
    // Sem Android, o canal responde MissingPluginException: o serviço engole.
    final servico = PilulaService(
      relogio: () => DateTime(2026, 12, 9, 14, 32),
      intervalo: const Duration(hours: 1),
    );

    expect(await servico.iniciar(), isFalse);
    expect(servico.iniciada, isFalse);
    servico.parar();
  });
}
