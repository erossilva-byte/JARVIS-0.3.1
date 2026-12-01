import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/frases_offline.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/frases_offline_service.dart';
import 'package:jarvis_nova/services/voz_externa_service.dart';

/// Serviço de voz de mentira: gera bytes determinísticos por texto, sem rede.
class _VozFalsa extends VozExternaService {
  int gerados = 0;
  String? erro;
  bool toca = true;
  Uint8List? ultimoTocado;

  /// Persona de cada frase gerada, para provar que o pacote não mistura vozes.
  final List<Persona> personas = [];

  @override
  Future<ResultadoVozExterna> gerar(
    String texto, {
    Persona persona = Persona.jarvis,
  }) async {
    gerados++;
    personas.add(persona);
    if (erro != null) return ResultadoVozExterna(erro: erro);
    return ResultadoVozExterna(
      audio: Uint8List.fromList(utf8.encode('mp3:$texto')),
      status: 200,
    );
  }

  @override
  Future<bool> tocarEAguardar(Uint8List audio) async {
    ultimoTocado = audio;
    return toca;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory raiz;
  late _VozFalsa voz;
  late FrasesOfflineService pacote;

  setUp(() {
    raiz = Directory.systemTemp.createTempSync('jarvis_frases_');
    voz = _VozFalsa();
    pacote = FrasesOfflineService(
      voz: voz,
      pasta: raiz,
      agora: () => DateTime(2026, 11, 30, 12, 0, 0),
    );
  });

  tearDown(() {
    if (raiz.existsSync()) raiz.deleteSync(recursive: true);
  });

  test('gera o pacote inteiro com a voz do ID e grava o manifesto', () async {
    final resultado = await pacote.gerar();
    expect(resultado.ok, isTrue, reason: resultado.motivo);
    expect(resultado.geradas, frasesOffline.length);
    expect(voz.gerados, frasesOffline.length);
    // As frases do ULTRON são geradas com a voz do ULTRON, e vice-versa.
    for (final frase in frasesOffline) {
      expect(voz.personas, contains(personaDe(frase.persona)));
    }
    expect(voz.personas.where((p) => p == Persona.ultron).length,
        frasesOfflineUltron.length);

    final estado = await pacote.estado();
    expect(estado.prontas, frasesOffline.length);
    expect(estado.total, frasesOffline.length);
    expect(estado.completo, isTrue);
    expect(estado.bytes, greaterThan(0));
    expect(estado.corrompidas, 0);
    expect(estado.atualizadoEm, DateTime(2026, 11, 30, 12, 0, 0));

    final manifesto = File('${raiz.path}/voz_offline/pacote.json');
    expect(manifesto.existsSync(), isTrue);
    final dados =
        jsonDecode(manifesto.readAsStringSync()) as Map<String, dynamic>;
    expect(dados['versao'], 1);
    final frases = dados['frases'] as Map<String, dynamic>;
    expect(frases.length, frasesOffline.length);
    for (final frase in frasesOffline) {
      final registro = frases[frase.id] as Map<String, dynamic>;
      expect(registro['arquivo'], nomeArquivoFrase(frase.id));
      final arquivo = File('${raiz.path}/voz_offline/${registro['arquivo']}');
      final bytes = arquivo.readAsBytesSync();
      expect(registro['sha256'], sha256Hex(bytes));
      expect(registro['bytes'], bytes.length);
    }
  });

  test('pacote completo não chama a rede de novo', () async {
    await pacote.gerar();
    final chamadas = voz.gerados;
    final segundo = await pacote.gerar();
    expect(segundo.ok, isTrue);
    expect(segundo.geradas, 0);
    expect(voz.gerados, chamadas, reason: 'chamou a nuvem com o pacote pronto');
  });

  test('forçar regenera todas as frases', () async {
    await pacote.gerar();
    final chamadas = voz.gerados;
    await pacote.gerar(forcar: true);
    expect(voz.gerados, chamadas + frasesOffline.length);
  });

  test('arquivo corrompido não conta e não toca', () async {
    await pacote.gerar();
    final arquivo = File('${raiz.path}/voz_offline/frase_abertura.mp3');
    expect(arquivo.existsSync(), isTrue);
    arquivo.writeAsBytesSync(utf8.encode('lixo'));

    final estado = await pacote.estado();
    expect(estado.prontas, frasesOffline.length - 1);
    expect(estado.corrompidas, 1);
    expect(estado.completo, isFalse);
    expect(await pacote.tocar('abertura'), isFalse,
        reason: 'tocou arquivo que não bate com o SHA-256');
  });

  test('toca a frase certa pelo canal e recusa id fora do catálogo', () async {
    await pacote.gerar();
    expect(await pacote.tocar('abertura'), isTrue);
    expect(voz.ultimoTocado, isNotNull);
    expect(
        utf8.decode(voz.ultimoTocado!),
        utf8.decode(
            utf8.encode('mp3:${fraseOfflinePorId('abertura')!.texto}')));
    expect(await pacote.tocar('nao_existe'), isFalse);
  });

  test('aparelho que não toca o MP3 devolve false, sem quebrar', () async {
    await pacote.gerar();
    voz.toca = false;
    expect(await pacote.tocar('pronto'), isFalse);
  });

  test('apagar limpa o pacote e volta a faltar tudo', () async {
    await pacote.gerar();
    expect(await pacote.apagar(), isTrue);
    final estado = await pacote.estado();
    expect(estado.prontas, 0);
    expect(estado.completo, isFalse);
    expect(await pacote.tocar('abertura'), isFalse);
  });

  test('falha de geração não lança e explica o motivo', () async {
    voz.erro = 'A chave do Fish Audio foi recusada.';
    final resultado = await pacote.gerar();
    expect(resultado.ok, isFalse);
    expect(resultado.geradas, 0);
    expect(resultado.prontas, 0);
    expect(resultado.motivo, contains('recusada'));
    final estado = await pacote.estado();
    expect(estado.prontas, 0);
    expect(estado.faltando, frasesOffline.length);
  });

  test('sem pasta no aparelho, explica em vez de estourar', () async {
    final semPasta = FrasesOfflineService(voz: voz, pasta: raiz);
    // A pasta é criada sob demanda; apagar a raiz antes simula indisponível.
    await pacote.gerar();
    raiz.deleteSync(recursive: true);
    final estado = await semPasta.estado();
    expect(estado.prontas, 0);
    expect(await semPasta.tocar('abertura'), isFalse);
  });

  test('a voz pt-BR do Android é conferida pelo canal, não pelo palpite',
      () async {
    // Sem canal registrado no teste, o serviço responde "não" em vez de lançar.
    expect(await pacote.vozAndroidPtBr(), isFalse);
    expect(await pacote.abrirVozAndroid(), isFalse);
  });
}
