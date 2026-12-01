import 'dart:async';

import '../core/frases_offline.dart';
import '../core/persona.dart';
import '../core/plano_fala.dart';
import '../core/sequencia_ativacao.dart';
import 'fala_jarvis.dart';
import 'frases_offline_service.dart';

/// Fala da ativação do ULTRON, na ordem honesta de quem pode falar.
///
/// 1. o pacote de voz offline, se a frase do ULTRON já foi gerada com o ID dele
///    — toca sem internet e com a voz exata;
/// 2. a voz externa do ULTRON (`[FalaJarvis]` com a persona ULTRON), com o ID
///    próprio — nunca o ID do JARVIS;
/// 3. o timbre local do ULTRON, mais grave, quando não há ID, rede ou cota.
///
/// O resultado diz qual das três falou, para a tela poder mostrar em vez de
/// fingir que a voz externa funcionou.
class AtivacaoUltronService {
  AtivacaoUltronService({
    FrasesOfflineService? pacote,
    FalaJarvis? fala,
  })  : _pacote = pacote ?? FrasesOfflineService(),
        _fala = fala ?? FalaJarvis();

  final FrasesOfflineService _pacote;
  final FalaJarvis _fala;

  static const origemPacote = 'pacote';
  static const origemExterna = 'externa';
  static const origemLocal = 'local';

  /// Fala e devolve o que aconteceu. Nunca lança.
  Future<ResultadoAtivacao> falar() async {
    try {
      if (await _pacote.tocar(idFraseAtivacaoUltron)) {
        return const ResultadoAtivacao(
            falou: true, origem: origemPacote, motivo: '');
      }
    } catch (_) {
      // Pacote ausente ou sem permissão de pasta: segue para a voz.
    }
    try {
      final falou =
          await _fala.falar(textoAtivacaoUltron, persona: Persona.ultron);
      final origem =
          _fala.ultimaVoz == VozDaFala.externa ? origemExterna : origemLocal;
      return ResultadoAtivacao(
        falou: falou,
        origem: origem,
        motivo: _fala.ultimoErro ?? '',
      );
    } catch (e) {
      return ResultadoAtivacao(falou: false, origem: origemLocal, motivo: '$e');
    }
  }

  /// A frase existe no catálogo do ULTRON? Guarda contra catálogo sem a frase.
  bool get fraseNoCatalogo =>
      fraseOfflinePorId(idFraseAtivacaoUltron)?.persona == personaUltron;
}

/// O que aconteceu na fala da ativação.
class ResultadoAtivacao {
  const ResultadoAtivacao({
    required this.falou,
    required this.origem,
    required this.motivo,
  });

  final bool falou;

  /// [AtivacaoUltronService.origemPacote], `origemExterna` ou `origemLocal`.
  final String origem;

  /// Por que a voz externa não falou, quando for o caso.
  final String motivo;

  /// Texto para a tela, sem prometer o que não aconteceu.
  String get descricao => switch (origem) {
        AtivacaoUltronService.origemPacote =>
          'Frase do pacote offline, com a voz do ID do ULTRON.',
        AtivacaoUltronService.origemExterna =>
          'Voz externa do ULTRON (ID próprio do ULTRON).',
        _ => motivo.isEmpty
            ? 'Timbre local do ULTRON (mais grave).'
            : 'Timbre local do ULTRON — $motivo',
      };
}
