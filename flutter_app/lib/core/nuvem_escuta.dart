import 'dart:convert';
import 'dart:typed_data';

/// Transcrição explícita na nuvem (Groq) — Fase 2, bloco 2E.
///
/// Só roda quando o usuário escolheu o motor `nuvem` na tela, aceitou o aviso
/// de envio do áudio e tem a chave da Groq configurada. Não existe troca
/// silenciosa de motor: qualquer falha vira erro explícito, sem cair no
/// reconhecimento do Android nem no modelo local.
class NuvemEscuta {
  static const String endpoint =
      'https://api.groq.com/openai/v1/audio/transcriptions';
  static const String modelo = 'whisper-large-v3';
  static const String modeloReserva = 'whisper-large-v3-turbo';
  static const String idioma = 'pt';
  static const String dica =
      'Jarvis, assistente pessoal em português do Brasil. Vocabulário: '
      'Jarvis, Obsidian, Wi-Fi, WhatsApp, YouTube, Spotify, Groq, CADeSIMU, '
      'disjuntor, contator, CLP.';
  static const int taxaPadrao = 16000;
  static const int limiteMs = 20000;

  static const String motivoAvisoNaoAceito =
      'Aviso de envio do áudio à nuvem não aceito. Abra o app, aceite o aviso '
      'em Transcrição do comando e tente de novo. Nada saiu do aparelho.';
  static const String motivoSemChave =
      'Chave da Groq não configurada. Cadastre a chave em Provedores de IA. '
      'Nada saiu do aparelho.';
  static const String motivoSemTexto =
      'A transcrição na nuvem (Groq) não retornou texto. Nada foi enviado a '
      'outro motor.';
  static const String motivoRede =
      'Não foi possível alcançar a Groq. Verifique a conexão. Nada foi '
      'enviado a outro motor.';
  static const String motivoTempo =
      'A transcrição na nuvem (Groq) demorou mais de 30 segundos. Nada foi '
      'enviado a outro motor.';
  static const String motivoFalha =
      'Falha na transcrição na nuvem (Groq). Nada foi enviado a outro motor.';

  /// Motivo explícito antes de qualquer envio; vazio = permitido.
  static String motivoParaEnviar({
    required bool avisoAceito,
    required bool chaveGroq,
  }) {
    if (!avisoAceito) return motivoAvisoNaoAceito;
    if (!chaveGroq) return motivoSemChave;
    return '';
  }

  /// Cabeçalho WAV (PCM 16 bits mono) para enviar o áudio à Groq.
  static Uint8List wavDePcm(Uint8List pcm, {int taxa = taxaPadrao}) {
    final cabecalho = ByteData(44);
    void ascii(int inicio, String texto) {
      for (var i = 0; i < texto.length; i++) {
        cabecalho.setUint8(inicio + i, texto.codeUnitAt(i));
      }
    }

    final dataLen = pcm.length;
    ascii(0, 'RIFF');
    cabecalho.setUint32(4, 36 + dataLen, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    cabecalho.setUint32(16, 16, Endian.little);
    cabecalho.setUint16(20, 1, Endian.little); // PCM
    cabecalho.setUint16(22, 1, Endian.little); // mono
    cabecalho.setUint32(24, taxa, Endian.little);
    cabecalho.setUint32(28, taxa * 2, Endian.little);
    cabecalho.setUint16(32, 2, Endian.little);
    cabecalho.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    cabecalho.setUint32(40, dataLen, Endian.little);
    final saida = BytesBuilder(copy: false)
      ..add(cabecalho.buffer.asUint8List(0, 44))
      ..add(pcm);
    return saida.toBytes();
  }

  /// Lê `{"text": "..."}` da resposta da Groq; vazio quando não há texto.
  static String lerTexto(String corpo) {
    try {
      final dados = jsonDecode(corpo);
      if (dados is Map && dados['text'] is String) {
        return (dados['text'] as String).trim();
      }
    } catch (_) {
      // Resposta fora do formato: o chamador trata como falta de texto.
    }
    return '';
  }

  /// Mensagem explícita para cada status HTTP da Groq. Nunca troca de motor.
  static String mensagemHttp(int status) {
    switch (status) {
      case 401:
      case 403:
        return 'A Groq recusou a chave. Confira a chave em Provedores de IA. '
            'Nada foi enviado a outro motor.';
      case 413:
        return 'O áudio é grande demais para a Groq (HTTP 413). Nada foi '
            'enviado a outro motor.';
      case 429:
        return 'A Groq atingiu o limite de uso (HTTP 429). Não vou repetir nem '
            'trocar de motor automaticamente.';
      default:
        if (status >= 500) {
          return 'O serviço da Groq está instável (HTTP $status). Nada foi '
              'enviado a outro motor.';
        }
        return 'A Groq não concluiu a transcrição (HTTP $status). Nada foi '
            'enviado a outro motor.';
    }
  }
}
