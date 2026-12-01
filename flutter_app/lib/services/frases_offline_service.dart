import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../core/frases_offline.dart';
import '../core/persona.dart';
import 'voz_externa_service.dart';

/// Pacote de voz offline: as frases do catálogo, geradas uma vez com a voz do
/// ID e tocadas sem internet.
///
/// Nada entra no APK e nada baixa sozinho: [gerar] só roda quando a pessoa
/// pede. Cada arquivo leva o SHA-256 no manifesto e é conferido na leitura; se
/// o arquivo não bater, a frase volta para a voz do aparelho em vez de tocar
/// áudio corrompido.
class FrasesOfflineService {
  FrasesOfflineService({
    VozExternaService? voz,
    Directory? pasta,
    MethodChannel canal = const MethodChannel('com.jarvis.nova/voz'),
    DateTime Function()? agora,
  })  : _voz = voz ?? VozExternaService(),
        _pastaFixa = pasta,
        _canal = canal,
        _agora = agora ?? DateTime.now;

  final VozExternaService _voz;
  final Directory? _pastaFixa;
  final MethodChannel _canal;
  final DateTime Function() _agora;

  static const nomeManifesto = 'pacote.json';
  static const versaoManifesto = 1;

  /// Pasta do pacote no aparelho. Nulo quando nenhuma pasta serve.
  Future<Directory?> pastaDoPacote() async {
    try {
      final base = _pastaFixa ?? await getApplicationSupportDirectory();
      final pasta = Directory('${base.path}/voz_offline');
      if (!pasta.existsSync()) pasta.createSync(recursive: true);
      return pasta;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _lerManifesto() async {
    final pasta = await pastaDoPacote();
    if (pasta == null) return const {};
    try {
      final arquivo = File('${pasta.path}/$nomeManifesto');
      if (!arquivo.existsSync()) return const {};
      final dados = jsonDecode(arquivo.readAsStringSync());
      if (dados is Map<String, dynamic>) return dados;
      return const {};
    } catch (_) {
      return const {};
    }
  }

  /// Frases registradas no manifesto (id → {arquivo, bytes, sha256}).
  Map<String, Map<String, dynamic>> _registradas(Map<String, dynamic> m) {
    final bruto = m['frases'];
    final saida = <String, Map<String, dynamic>>{};
    if (bruto is Map) {
      bruto.forEach((chave, valor) {
        if (valor is Map) {
          saida['$chave'] = {
            'arquivo': valor['arquivo'],
            'bytes': valor['bytes'],
            'sha256': valor['sha256'],
          };
        }
      });
    }
    return saida;
  }

  Future<void> _gravarManifesto(
    Map<String, dynamic> manifesto,
    Directory pasta,
  ) async {
    final arquivo = File('${pasta.path}/$nomeManifesto');
    final temporario = File('${arquivo.path}.tmp');
    await temporario.writeAsString(jsonEncode(manifesto), flush: true);
    await temporario.rename(arquivo.path);
  }

  /// Estado atual: quantas frases estão prontas, quanto ocupam e quando foram
  /// geradas. Confere o SHA-256 de cada arquivo; arquivo corrompido não conta.
  Future<EstadoPacoteOffline> estado() async {
    final manifesto = await _lerManifesto();
    final registradas = _registradas(manifesto);
    final pasta = await pastaDoPacote();
    var prontas = 0;
    var bytes = 0;
    var corrompidas = 0;
    for (final frase in frasesOffline) {
      final registro = registradas[frase.id];
      if (registro == null || pasta == null) continue;
      final conferido = await _lerFrase(frase.id, registro, pasta);
      if (conferido == null) {
        corrompidas++;
        continue;
      }
      prontas++;
      bytes += conferido.length;
    }
    DateTime? atualizado;
    final quando = manifesto['atualizadoEm'];
    if (quando is String) atualizado = DateTime.tryParse(quando);
    return EstadoPacoteOffline(
      total: frasesOffline.length,
      prontas: prontas,
      bytes: bytes,
      corrompidas: corrompidas,
      atualizadoEm: atualizado,
    );
  }

  /// Lê o arquivo de uma frase e confere tamanho e SHA-256.
  Future<Uint8List?> _lerFrase(
    String id,
    Map<String, dynamic> registro,
    Directory pasta,
  ) async {
    try {
      final nome = registro['arquivo'] is String
          ? registro['arquivo'] as String
          : nomeArquivoFrase(id);
      final arquivo = File('${pasta.path}/$nome');
      if (!arquivo.existsSync()) return null;
      final bytes = await arquivo.readAsBytes();
      if (bytes.isEmpty) return null;
      final esperado = registro['sha256'];
      if (esperado is! String || esperado.isEmpty) return null;
      if (sha256Hex(bytes) != esperado) return null;
      final tamanho = registro['bytes'];
      if (tamanho is int && tamanho != bytes.length) return null;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// Gera as frases que faltam (ou todas, com [forcar]) com a voz configurada.
  ///
  /// Nunca lança: falha de geração vira motivo no resultado, e a frase continua
  /// caindo na voz do aparelho como antes.
  Future<ResultadoGeracaoPacote> gerar({
    bool forcar = false,
    void Function(int feitas, int total)? aoProgredir,
  }) async {
    final pasta = await pastaDoPacote();
    if (pasta == null) {
      return const ResultadoGeracaoPacote(
        motivo: 'Não encontrei uma pasta no aparelho para guardar as frases.',
      );
    }
    final manifesto = Map<String, dynamic>.from(await _lerManifesto());
    final registradas = _registradas(manifesto);
    final novas = <String, Map<String, dynamic>>{};
    var geradas = 0;
    String motivo = '';

    final alvos = frasesOffline;
    for (var i = 0; i < alvos.length; i++) {
      final frase = alvos[i];
      aoProgredir?.call(i, alvos.length);
      if (!forcar && registradas.containsKey(frase.id)) {
        final existente =
            await _lerFrase(frase.id, registradas[frase.id]!, pasta);
        if (existente != null) {
          novas[frase.id] = registradas[frase.id]!;
          continue;
        }
      }
      try {
        // Cada frase é gerada com a voz da persona dela: as do ULTRON usam o
        // ID do ULTRON, as do JARVIS usam o ID do JARVIS.
        final resultado =
            await _voz.gerar(frase.texto, persona: personaDe(frase.persona));
        if (!resultado.ok || resultado.audio == null) {
          motivo = resultado.erro ?? 'O serviço não devolveu áudio.';
          continue;
        }
        final bytes = resultado.audio!;
        final nome = nomeArquivoFrase(frase.id);
        await File('${pasta.path}/$nome').writeAsBytes(bytes, flush: true);
        novas[frase.id] = {
          'arquivo': nome,
          'bytes': bytes.length,
          'sha256': sha256Hex(bytes),
        };
        geradas++;
      } catch (e) {
        motivo = 'Falha ao gravar a frase "${frase.id}": $e';
      }
    }
    aoProgredir?.call(alvos.length, alvos.length);

    await _gravarManifesto({
      'versao': versaoManifesto,
      'atualizadoEm': _agora().toIso8601String(),
      'frases': novas,
    }, pasta);

    final total = frasesOffline.length;
    return ResultadoGeracaoPacote(
      geradas: geradas,
      prontas: novas.length,
      total: total,
      motivo: motivo,
    );
  }

  /// Toca uma frase do pacote sem internet. `false` quando o arquivo sumiu,
  /// não bate com o SHA-256 ou o aparelho não tocou o MP3.
  Future<bool> tocar(String id) async {
    final frase = fraseOfflinePorId(id);
    if (frase == null) return false;
    final manifesto = await _lerManifesto();
    final registro = _registradas(manifesto)[frase.id];
    final pasta = await pastaDoPacote();
    if (registro == null || pasta == null) return false;
    final bytes = await _lerFrase(frase.id, registro, pasta);
    if (bytes == null) return false;
    return _voz.tocarEAguardar(bytes);
  }

  /// Apaga o pacote inteiro. A voz do aparelho continua valendo.
  Future<bool> apagar() async {
    final pasta = await pastaDoPacote();
    if (pasta == null) return false;
    try {
      if (pasta.existsSync()) pasta.deleteSync(recursive: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// O motor de síntese do aparelho tem voz pt-BR instalada?
  Future<bool> vozAndroidPtBr() => _booleano('vozPtBr');

  /// Abre a tela do sistema para instalar/escolher a voz do idioma.
  ///
  /// O app não baixa nada: quem baixa é o Android, na tela dele.
  Future<bool> abrirVozAndroid() => _booleano('abrirAjustesVoz');

  Future<bool> _booleano(String metodo) async {
    try {
      final valor = await _canal.invokeMethod<bool>(metodo);
      return valor == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}

/// O que está no aparelho agora.
class EstadoPacoteOffline {
  const EstadoPacoteOffline({
    required this.total,
    required this.prontas,
    required this.bytes,
    required this.corrompidas,
    this.atualizadoEm,
  });

  final int total;
  final int prontas;
  final int bytes;
  final int corrompidas;
  final DateTime? atualizadoEm;

  int get faltando => total - prontas;
  bool get completo => total > 0 && prontas == total;
  bool get vazio => prontas == 0;
}

/// Resultado de gerar o pacote. [motivo] explica a primeira falha.
class ResultadoGeracaoPacote {
  const ResultadoGeracaoPacote({
    this.geradas = 0,
    this.prontas = 0,
    this.total = 0,
    this.motivo = '',
  });

  final int geradas;
  final int prontas;
  final int total;
  final String motivo;

  bool get ok => motivo.isEmpty && prontas == total;
}

/// SHA-256 em hexadecimal minúsculo — o mesmo formato do manifesto.
String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();
