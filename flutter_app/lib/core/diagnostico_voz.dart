/// Diário da voz externa — o que aconteceu na última tentativa, para a tela.
///
/// Dart puro (sem Flutter e sem rede). A conversa escreve aqui cada tentativa e
/// cada troca de voz; a tela de voz externa lê e mostra. Sem isso o usuário só
/// via "a voz do aparelho falou" e não tinha como saber se faltava chave,
/// cota, tempo ou se o serviço recusou o pedido.
library;

import 'plano_fala.dart';

class DiagnosticoVoz {
  const DiagnosticoVoz({
    this.tentativas = 0,
    this.status,
    this.latenciaMs,
    this.cache = false,
    this.erro,
    this.respostaServico = '',
    this.vozDaUltimaResposta = VozDaFala.nenhuma,
    this.motivoDaUltimaTroca = '',
    this.quando,
  });

  /// Quantas vezes a nuvem foi procurada desde a abertura do app.
  final int tentativas;

  /// Status HTTP da última tentativa; nulo quando não houve rede (cache).
  final int? status;

  /// Quanto a última geração levou, em milissegundos.
  final int? latenciaMs;

  /// A última geração saiu do cache em disco, sem tocar a rede.
  final bool cache;

  /// Motivo do último fallback ou da última falha; nulo quando deu certo.
  final String? erro;

  /// Trecho do corpo de erro que o serviço devolveu.
  final String respostaServico;

  /// Quem falou a última resposta.
  final VozDaFala vozDaUltimaResposta;

  /// Por que a última resposta caiu na voz do aparelho.
  final String motivoDaUltimaTroca;

  /// Quando foi a última tentativa.
  final DateTime? quando;

  bool get tentou => tentativas > 0;
}

/// Guarda o último diagnóstico. Um só por processo: a conversa e a tela de voz
/// externa vivem no mesmo app e precisam enxergar a mesma tentativa.
class DiarioDaVoz {
  DiarioDaVoz._();

  static DiagnosticoVoz ultimo = const DiagnosticoVoz();

  /// Registra uma ida à nuvem (ou um acerto de cache).
  static void registrarTentativa({
    int? status,
    int? latenciaMs,
    bool cache = false,
    String? erro,
    String respostaServico = '',
  }) {
    final anterior = ultimo;
    ultimo = DiagnosticoVoz(
      tentativas: anterior.tentativas + 1,
      status: status,
      latenciaMs: latenciaMs,
      cache: cache,
      erro: erro,
      respostaServico: respostaServico,
      vozDaUltimaResposta: anterior.vozDaUltimaResposta,
      motivoDaUltimaTroca: anterior.motivoDaUltimaTroca,
      quando: DateTime.now(),
    );
  }

  /// Registra com qual voz a última resposta foi falada e por quê.
  static void registrarFala(VozDaFala voz, {String motivo = ''}) {
    final anterior = ultimo;
    ultimo = DiagnosticoVoz(
      tentativas: anterior.tentativas,
      status: anterior.status,
      latenciaMs: anterior.latenciaMs,
      cache: anterior.cache,
      erro: anterior.erro,
      respostaServico: anterior.respostaServico,
      vozDaUltimaResposta: voz,
      motivoDaUltimaTroca: motivo,
      quando: anterior.quando,
    );
  }

  static void limparParaTeste() {
    ultimo = const DiagnosticoVoz();
  }
}

/// Texto do diagnóstico mostrado na tela. Nunca inclui a chave.
String resumoDoDiagnostico(
  DiagnosticoVoz d, {
  required bool ativa,
  required bool temChave,
  Duration prazo = prazoPadraoDiagnostico,
}) {
  final linhas = <String>[
    'Chave do serviço: ${temChave ? 'salva no cofre' : 'não existe'}',
    'Interruptor da voz externa: ${ativa ? 'ligado' : 'desligado'}',
    'Prazo por frase: ${prazo.inMilliseconds} ms',
  ];
  if (!d.tentou) {
    linhas.add('Nenhuma tentativa de voz externa desde que o app abriu.');
  } else {
    final quando = d.quando;
    final hora = quando == null
        ? ''
        : ' às ${quando.hour.toString().padLeft(2, '0')}:'
            '${quando.minute.toString().padLeft(2, '0')}:'
            '${quando.second.toString().padLeft(2, '0')}';
    final tempo = d.latenciaMs == null ? '' : ' em ${d.latenciaMs} ms';
    if (d.cache) {
      linhas.add('Última tentativa: veio do cache do aparelho$tempo$hora.');
    } else if (d.status != null) {
      linhas.add('Última tentativa: HTTP ${d.status}$tempo$hora.');
    } else {
      linhas.add('Última tentativa: sem resposta HTTP$tempo$hora.');
    }
    if (d.respostaServico.isNotEmpty) {
      linhas.add('Resposta do serviço: ${d.respostaServico}');
    }
  }
  if ((d.erro ?? '').isNotEmpty) {
    linhas.add('Último motivo de fallback: ${d.erro}');
  }
  final voz = switch (d.vozDaUltimaResposta) {
    VozDaFala.externa => 'voz externa',
    VozDaFala.neural => 'voz neural offline',
    VozDaFala.aparelho => 'voz do aparelho',
    VozDaFala.nenhuma => 'nenhuma (nada falou)',
  };
  linhas.add('Voz da última resposta: $voz.');
  if (d.motivoDaUltimaTroca.isNotEmpty) {
    linhas.add('Por quê: ${d.motivoDaUltimaTroca}');
  }
  return linhas.join('\n');
}

/// Prazo mostrado quando quem chama não informa outro.
const prazoPadraoDiagnostico = Duration(seconds: 6);
