import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/nuvem_escuta.dart';
import 'escuta_config_service.dart';
import 'provider_service.dart';

/// Resultado de uma transcrição na nuvem (Groq).
class ResultadoTranscricaoNuvem {
  const ResultadoTranscricaoNuvem({
    required this.ok,
    this.texto = '',
    this.erro = '',
  });

  factory ResultadoTranscricaoNuvem.sucesso(String texto) =>
      ResultadoTranscricaoNuvem(ok: true, texto: texto);

  factory ResultadoTranscricaoNuvem.falha(String motivo) =>
      ResultadoTranscricaoNuvem(ok: false, erro: motivo);

  final bool ok;
  final String texto;
  final String erro;
}

/// Transcrição explícita na nuvem (Groq) — Fase 2, bloco 2E.
///
/// A chave da Groq é lida do mesmo cofre do app ([SecretStore]); o aviso
/// aceito vem de `jarvis.escuta.nuvem.aceita`. Sem um dos dois, nada é
/// enviado. Se a Groq falhar, o erro é explícito e nenhum outro motor é
/// chamado no lugar.
class TranscricaoNuvemService {
  TranscricaoNuvemService({
    required SecretStore secrets,
    http.Client? client,
    Future<bool> Function()? avisoAceito,
  })  : _secrets = secrets,
        _client = client ?? http.Client(),
        _avisoAceito = avisoAceito ?? _aceitePadrao;

  final SecretStore _secrets;
  final http.Client _client;
  final Future<bool> Function() _avisoAceito;

  static Future<bool> _aceitePadrao() => EscutaConfigService().nuvemAceita();

  static bool _temChave(String? valor) =>
      valor != null && valor.trim().isNotEmpty;

  /// Transcreve PCM 16 bits mono usando a API da Groq. Nunca lança: devolve
  /// sucesso com texto ou falha com motivo explícito.
  Future<ResultadoTranscricaoNuvem> transcreverPcm(
    Uint8List pcm,
    int taxa,
  ) async {
    if (pcm.isEmpty) {
      return ResultadoTranscricaoNuvem.falha(
          'Áudio vazio para transcrição na nuvem.');
    }
    var chave = '';
    try {
      chave = (await _secrets.read('groq'))?.trim() ?? '';
    } catch (_) {
      chave = '';
    }
    var aceito = false;
    try {
      aceito = await _avisoAceito();
    } catch (_) {
      aceito = false;
    }
    final motivo = NuvemEscuta.motivoParaEnviar(
      avisoAceito: aceito,
      chaveGroq: _temChave(chave),
    );
    if (motivo.isNotEmpty) return ResultadoTranscricaoNuvem.falha(motivo);

    final wav = NuvemEscuta.wavDePcm(
      pcm,
      taxa: taxa > 0 ? taxa : NuvemEscuta.taxaPadrao,
    );
    try {
      var modelo = NuvemEscuta.modelo;
      var resposta = await _enviar(wav, chave, modelo);
      // 400 pode ser o modelo principal recusado; tenta o turbo uma vez.
      // 429 nunca é repetido e nada cai para outro motor.
      if (resposta.statusCode == 400 &&
          modelo != NuvemEscuta.modeloReserva) {
        modelo = NuvemEscuta.modeloReserva;
        resposta = await _enviar(wav, chave, modelo);
      }
      if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
        return ResultadoTranscricaoNuvem.falha(
            NuvemEscuta.mensagemHttp(resposta.statusCode));
      }
      final texto = NuvemEscuta.lerTexto(resposta.body);
      if (texto.isEmpty) {
        return ResultadoTranscricaoNuvem.falha(NuvemEscuta.motivoSemTexto);
      }
      return ResultadoTranscricaoNuvem.sucesso(texto);
    } on TimeoutException {
      return ResultadoTranscricaoNuvem.falha(NuvemEscuta.motivoTempo);
    } on http.ClientException {
      return ResultadoTranscricaoNuvem.falha(NuvemEscuta.motivoRede);
    } catch (_) {
      return ResultadoTranscricaoNuvem.falha(NuvemEscuta.motivoFalha);
    }
  }

  Future<http.Response> _enviar(
    Uint8List wav,
    String chave,
    String modelo,
  ) async {
    final pedido = http.MultipartRequest('POST', Uri.parse(NuvemEscuta.endpoint))
      ..headers['Authorization'] = 'Bearer $chave'
      ..fields['model'] = modelo
      ..fields['language'] = NuvemEscuta.idioma
      ..fields['temperature'] = '0'
      ..fields['prompt'] = NuvemEscuta.dica
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        wav,
        filename: 'audio.wav',
      ));
    final fluxo =
        await _client.send(pedido).timeout(const Duration(seconds: 30));
    return http.Response.fromStream(fluxo)
        .timeout(const Duration(seconds: 30));
  }
}
