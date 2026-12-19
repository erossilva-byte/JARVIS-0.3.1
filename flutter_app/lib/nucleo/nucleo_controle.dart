import 'package:flutter/services.dart';

import 'consumo_nucleo.dart';
import 'humor_nucleo.dart';
import 'medicao_nucleo.dart';

/// Estado do núcleo flutuante, como o Android o descreve.
class NucleoEstado {
  const NucleoEstado({
    required this.ativo,
    required this.tamanho,
    required this.intervalo,
    required this.permissao,
    this.pausado = false,
    this.economico = false,
    this.motivo = '',
  });

  final bool ativo;

  /// Lado do núcleo em dp (72 a 160).
  final int tamanho;

  /// Intervalo do teletransporte em milissegundos.
  final int intervalo;

  /// “Exibir sobre outros apps” está autorizado?
  final bool permissao;

  /// Giro e teletransporte congelados, núcleo ainda na tela.
  final bool pausado;

  /// Menos quadros, brilho menor e teletransporte mais raro.
  final bool economico;

  /// `sem_permissao`, `falhou` ou vazio.
  final String motivo;

  static NucleoEstado deMapa(Object? dados) {
    if (dados is! Map) {
      return const NucleoEstado(
          ativo: false,
          tamanho: 112,
          intervalo: 7000,
          permissao: false,
          motivo: 'sem_resposta');
    }
    int inteiro(String chave, int padrao) {
      final valor = dados[chave];
      return valor is int ? valor : padrao;
    }

    return NucleoEstado(
      ativo: dados['ativo'] == true,
      tamanho: inteiro('tamanho', 112),
      intervalo: inteiro('intervalo', 7000),
      permissao: dados['permissao'] == true,
      pausado: dados['pausado'] == true,
      economico: dados['economico'] == true,
      motivo: dados['motivo']?.toString() ?? '',
    );
  }
}

/// Liga e desliga o núcleo flutuante; a janela em si é do lado Android.
class NucleoControle {
  NucleoControle._();

  static const canal = MethodChannel('com.jarvis.nova/nucleo');

  static Future<NucleoEstado> estado() async =>
      NucleoEstado.deMapa(await canal.invokeMethod<Object?>('estado'));

  static Future<NucleoEstado> iniciar({
    int tamanho = 112,
    int intervalo = 7000,
    bool economico = false,
  }) async =>
      NucleoEstado.deMapa(await canal.invokeMethod<Object?>('iniciar', {
        'tamanho': tamanho,
        'intervalo': intervalo,
        'economico': economico,
      }));

  /// Congela o giro e o teletransporte; o núcleo continua na tela.
  static Future<NucleoEstado> definirPausado(bool pausado) async =>
      NucleoEstado.deMapa(await canal
          .invokeMethod<Object?>('definirPausado', {'pausado': pausado}));

  /// Liga o modo econômico: menos quadros e teletransporte mais raro.
  static Future<NucleoEstado> definirEconomico(bool economico) async =>
      NucleoEstado.deMapa(await canal
          .invokeMethod<Object?>('definirEconomico', {'economico': economico}));

  static Future<NucleoEstado> parar() async =>
      NucleoEstado.deMapa(await canal.invokeMethod<Object?>('parar'));

  /// Cor e ritmo do núcleo conforme o JARVIS ouve, pensa ou fala.
  static Future<void> definirHumor(HumorNucleo humor) =>
      canal.invokeMethod<void>('definirHumor', {'humor': humor.name});

  /// Glitches vermelhos do ULTRON no núcleo flutuante: 0 apaga, 1 e 2 avançam,
  /// 3 é a invasão dominando.
  static Future<void> glitch(int nivel) =>
      canal.invokeMethod<void>('glitch', {'nivel': nivel.clamp(0, 3)});

  /// Abre e fecha o terminal de reparo do JARVIS no núcleo flutuante.
  static Future<void> reparo({required bool ativo, int nivel = 0}) =>
      canal.invokeMethod<void>(
          'reparo', {'ativo': ativo, 'nivel': nivel.clamp(0, 3)});

  static Future<bool> teleportar() async =>
      await canal.invokeMethod<bool>('teleportar') ?? false;

  /// Quadros e tempo desenhados em cada modo, medidos pelo próprio núcleo.
  static Future<MedicaoNucleo> medicao() async =>
      MedicaoNucleo.deMapa(await canal.invokeMethod<Object?>('medicao'));

  static Future<MedicaoNucleo> zerarMedicao() async =>
      MedicaoNucleo.deMapa(await canal.invokeMethod<Object?>('zerarMedicao'));

  /// Começa uma janela de consumo no modo atual do núcleo.
  static Future<ConsumoNucleo> iniciarConsumo() async =>
      ConsumoNucleo.deMapa(await canal.invokeMethod<Object?>('iniciarConsumo'));

  /// Fecha a janela e devolve a amostra do modo.
  static Future<ConsumoNucleo> pararConsumo() async =>
      ConsumoNucleo.deMapa(await canal.invokeMethod<Object?>('pararConsumo'));

  static Future<ConsumoNucleo> consumo() async =>
      ConsumoNucleo.deMapa(await canal.invokeMethod<Object?>('consumo'));

  static Future<ConsumoNucleo> zerarConsumo() async =>
      ConsumoNucleo.deMapa(await canal.invokeMethod<Object?>('zerarConsumo'));

  static Future<void> abrirAjusteSobreposicao() =>
      canal.invokeMethod<void>('abrirAjusteSobreposicao');
}
