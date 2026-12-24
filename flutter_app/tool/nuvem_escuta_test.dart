import 'dart:typed_data';

import 'package:jarvis_nova/core/nuvem_escuta.dart';

int _ok = 0;

void _exigir(bool condicao, String descricao) {
  if (!condicao) {
    print('FALHA: $descricao');
    throw StateError(descricao);
  }
  _ok++;
}

void main() {
  // 1. Endpoint e modelo da Groq ficam num lugar só, explícitos.
  _exigir(NuvemEscuta.endpoint ==
      'https://api.groq.com/openai/v1/audio/transcriptions', 'endpoint');
  _exigir(NuvemEscuta.modelo == 'whisper-large-v3', 'modelo principal');
  _exigir(NuvemEscuta.modeloReserva == 'whisper-large-v3-turbo',
      'modelo de reserva');
  _exigir(NuvemEscuta.idioma == 'pt', 'idioma português');
  _exigir(NuvemEscuta.taxaPadrao == 16000, 'taxa padrão 16 kHz');
  _exigir(NuvemEscuta.limiteMs == 20000, 'limite de 20 s');

  // 2. Sem aviso aceito ou sem chave, nada é enviado.
  _exigir(NuvemEscuta.motivoParaEnviar(avisoAceito: false, chaveGroq: false)
      .isNotEmpty, 'sem aviso e sem chave bloqueia');
  _exigir(NuvemEscuta.motivoParaEnviar(avisoAceito: true, chaveGroq: false) ==
      NuvemEscuta.motivoSemChave, 'sem chave bloqueia com motivo');
  _exigir(NuvemEscuta.motivoParaEnviar(avisoAceito: false, chaveGroq: true) ==
      NuvemEscuta.motivoAvisoNaoAceito, 'sem aviso bloqueia com motivo');
  _exigir(NuvemEscuta.motivoParaEnviar(avisoAceito: true, chaveGroq: true) ==
      '', 'com aviso e chave libera');
  _exigir(NuvemEscuta.motivoSemChave.contains('Nada saiu do aparelho'),
      'sem chave não sai áudio');
  _exigir(NuvemEscuta.motivoAvisoNaoAceito.contains('Nada saiu do aparelho'),
      'sem aviso não sai áudio');

  // 3. Cabeçalho WAV correto para PCM 16 bits mono.
  final pcm = Uint8List.fromList(List<int>.generate(320, (i) => i % 256));
  final wav = NuvemEscuta.wavDePcm(pcm, taxa: 16000);
  _exigir(wav.length == 44 + pcm.length, 'tamanho do WAV');
  String ascii(int inicio, int tamanho) =>
      String.fromCharCodes(wav.sublist(inicio, inicio + tamanho));
  _exigir(ascii(0, 4) == 'RIFF', 'assinatura RIFF');
  _exigir(ascii(8, 4) == 'WAVE', 'assinatura WAVE');
  _exigir(ascii(12, 4) == 'fmt ', 'bloco fmt');
  _exigir(ascii(36, 4) == 'data', 'bloco data');
  final dados = ByteData.sublistView(wav);
  _exigir(dados.getUint32(4, Endian.little) == 36 + pcm.length,
      'tamanho RIFF');
  _exigir(dados.getUint16(20, Endian.little) == 1, 'formato PCM');
  _exigir(dados.getUint16(22, Endian.little) == 1, 'mono');
  _exigir(dados.getUint32(24, Endian.little) == 16000, 'taxa no WAV');
  _exigir(dados.getUint32(28, Endian.little) == 32000, 'byte rate');
  _exigir(dados.getUint16(32, Endian.little) == 2, 'alinhamento');
  _exigir(dados.getUint16(34, Endian.little) == 16, 'bits por amostra');
  _exigir(dados.getUint32(40, Endian.little) == pcm.length,
      'tamanho dos dados');
  for (var i = 0; i < pcm.length; i++) {
    _exigir(wav[44 + i] == pcm[i], 'byte $i do PCM preservado');
  }

  // 4. Leitura da resposta da Groq.
  _exigir(NuvemEscuta.lerTexto('{"text":"  Abra a porta  "}') ==
      'Abra a porta', 'lê campo text');
  _exigir(NuvemEscuta.lerTexto('{"text":""}') == '', 'texto vazio');
  _exigir(NuvemEscuta.lerTexto('{"outro":1}') == '', 'sem campo text');
  _exigir(NuvemEscuta.lerTexto('não é json') == '', 'JSON inválido');
  _exigir(NuvemEscuta.lerTexto('') == '', 'corpo vazio');

  // 5. Erros HTTP explícitos, sem troca silenciosa de motor.
  _exigir(NuvemEscuta.mensagemHttp(401).contains('recusou a chave'),
      '401 explica a chave');
  _exigir(NuvemEscuta.mensagemHttp(403)
      .contains('Nada foi enviado a outro motor'), '403 sem fallback');
  _exigir(NuvemEscuta.mensagemHttp(413).contains('grande demais'),
      '413 explica o tamanho');
  _exigir(NuvemEscuta.mensagemHttp(429).contains('HTTP 429'),
      '429 explica o limite');
  _exigir(NuvemEscuta.mensagemHttp(429).contains('trocar de motor'),
      '429 não troca de motor');
  _exigir(NuvemEscuta.mensagemHttp(500).contains('instável'),
      '500 explica a instabilidade');
  _exigir(NuvemEscuta.mensagemHttp(500)
      .contains('Nada foi enviado a outro motor'), '500 sem fallback');
  _exigir(NuvemEscuta.mensagemHttp(418)
      .contains('Nada foi enviado a outro motor'), 'outro status sem fallback');
  for (final motivo in <String>[
    NuvemEscuta.motivoSemTexto,
    NuvemEscuta.motivoRede,
    NuvemEscuta.motivoTempo,
    NuvemEscuta.motivoFalha,
  ]) {
    _exigir(motivo.contains('Nada foi enviado a outro motor'),
        'falha da nuvem não cai para outro motor: $motivo');
  }

  print('OK: nuvem_escuta — Groq explícita, aviso/chave obrigatórios, WAV, '
      'leitura da resposta e erros sem fallback ($_ok verificações).');
}
