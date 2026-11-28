import 'dart:async';

import 'rotinas_service.dart';

/// Rotinas na abertura do app.
///
/// O alarme do Android toca com o app fechado — ele aparece como notificação da
/// rotina. Quando o app volta (toque no aviso ou abertura normal), três coisas
/// acontecem aqui, nesta ordem:
///
/// 1. os alarmes são reprogramados, porque o `AlarmManager` perde tudo quando o
///    celular reinicia;
/// 2. as rotinas que venceram enquanto o app estava fechado rodam agora, e o
///    resultado diz quantos minutos passaram do horário;
/// 3. o próximo toque de cada uma é reprogramado depois de rodar.
///
/// Nada aqui bloqueia a abertura: falha de armazenamento ou canal ausente é
/// engolida para o app continuar utilizável.
class RotinasAoAbrir {
  const RotinasAoAbrir._();

  static bool _rodando = false;

  static Future<void> executar({RotinasService? servico}) async {
    if (_rodando) return;
    _rodando = true;
    try {
      final rotinas = servico ?? RotinasService();
      try {
        await rotinas.reagendarTodas();
      } catch (_) {
        // Sem canal (desktop/teste) não há o que reprogramar.
      }
      await rotinas.executarVencidas();
    } catch (_) {
      // Rotina quebrada não pode impedir o app de abrir.
    } finally {
      _rodando = false;
    }
  }

  /// Versão que não segura a abertura do app.
  static void iniciar() {
    unawaited(executar());
  }
}
