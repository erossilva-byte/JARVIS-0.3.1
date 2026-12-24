import 'dart:async';

import 'briefing_service.dart';

/// Briefing na abertura do app (Fase 5).
///
/// Mesmo desenho de `RotinasAoAbrir`: roda uma vez na abertura, sem segurar a
/// tela. O `BriefingService` decide se o aviso pode aparecer (interruptor,
/// horário, silêncio), coleta em paralelo com timeout, marca os itens vistos
/// hoje, guarda o cache, mostra a notificação nativa e tenta a fala curta
/// quando a discrição e a mídia permitem.
///
/// Limite declarado: com o app fechado, o Flutter não roda; a coleta acontece
/// ao abrir (ou retomar) o app. A notificação nativa de um briefing antigo
/// pode ser reprogramada pelo alarme do Android, mas o resumo é sempre do
/// momento da abertura.
class BriefingAoAbrir {
  const BriefingAoAbrir._();

  static bool _rodando = false;

  /// Executa o briefing de abertura. Devolve `null` quando não rodou ou falhou.
  static Future<ResultadoBriefing?> executar({
    BriefingService? servico,
    DateTime? agora,
  }) async {
    if (_rodando) return null;
    _rodando = true;
    try {
      final briefing = servico ?? BriefingService();
      return await briefing.gerar(aoAbrir: true, agora: agora);
    } catch (_) {
      // Briefing quebrado não pode impedir o app de abrir.
      return null;
    } finally {
      _rodando = false;
    }
  }

  /// Versão que não segura a abertura do app.
  static void iniciar() {
    unawaited(executar());
  }
}
