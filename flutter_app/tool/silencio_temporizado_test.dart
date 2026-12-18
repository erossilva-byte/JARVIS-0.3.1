// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/comandos_android.dart';
import 'package:jarvis_nova/core/silencio_temporizado.dart';

int verificacoes = 0;
int falhas = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

void main() {
  // --------------------------------------------------------------- opções
  iguais('15|30|60', opcoesDeSilencioMin.join('|'),
      'a pílula oferece 15, 30 e 60 minutos');
  iguais('15 min', rotuloDoSilencio(15), 'rótulo de 15 minutos');
  iguais('30 min', rotuloDoSilencio(30), 'rótulo de 30 minutos');
  iguais('1 h', rotuloDoSilencio(60), 'rótulo de 60 minutos vira 1 h');
  iguais('2 h', rotuloDoSilencio(120), 'duas horas em rótulo curto');
  iguais('silencia por 15 minutos', pedidoDeSilencioTemporizado(15),
      'frase de 15 minutos');
  iguais('silencia por 30 minutos', pedidoDeSilencioTemporizado(30),
      'frase de 30 minutos');
  iguais('silencia por 60 minutos', pedidoDeSilencioTemporizado(60),
      'frase de 60 minutos');

  // ------------------------------------------------------- leitura do pedido
  for (final minutos in opcoesDeSilencioMin) {
    iguais(minutos, minutosDeSilencioDoPedido(pedidoDeSilencioTemporizado(minutos)),
        'a frase de $minutos minutos é lida de volta');
  }
  iguais(15, minutosDeSilencioDoPedido('silencia por 15 min'),
      'abreviação min é aceita');
  iguais(null, minutosDeSilencioDoPedido('silencia por 30'),
      'sem unidade não é temporizado');

  final leituras = <String, int?>{
    'silencia por 15 minutos': 15,
    'silenciar por 30 minutos': 30,
    'silencie o som por 60 minutos': 60,
    'mudo por 45 min': 45,
    'mutar por 1 hora': 60,
    'silencia por 2 horas': 120,
    'JARVIS, silencia por 20 minutos, por favor': 20,
    'silencia': null,
    'silenciar': null,
    'silencia a música': null,
    'silencia a música por 3 minutos': null,
    'não silencia por 15 minutos': null,
    'nunca silencia por 15 minutos': null,
    'silencia por 0 minutos': null,
    'silencia por 1441 minutos': null,
    'silencia por 25 horas': null,
    'silencia por muitos minutos': null,
    'que horas são': null,
    '': null,
  };
  leituras.forEach((frase, esperado) {
    iguais(esperado, minutosDeSilencioDoPedido(frase),
        'leitura de «$frase»');
  });

  // ---------------------------------------------------- frases no comandos
  final quinze = InterpretadorComandos.interpretar('silencia por 15 minutos');
  exigir(quinze is ComandoVolume, 'silencia por 15 minutos é comando de volume');
  final volumeQuinze = quinze as ComandoVolume;
  iguais(0, volumeQuinze.percentual, 'o silêncio zera o volume');
  iguais(15, volumeQuinze.duracaoMinutos, 'o prazo é 15 minutos');
  exigir(volumeQuinze.temporizado, 'o comando fica marcado como temporizado');
  iguais('silenciar por 15 minutos', volumeQuinze.resumo,
      'resumo do silêncio temporizado');

  final umaHora = InterpretadorComandos.interpretar('silencia por 1 hora');
  exigir(umaHora is ComandoVolume && umaHora.duracaoMinutos == 60,
      'uma hora vira 60 minutos');

  final simples = InterpretadorComandos.interpretar('silencia');
  exigir(simples is ComandoVolume, 'silencia simples vira volume zero');
  iguais(0, (simples as ComandoVolume).percentual, 'silencia zera o volume');
  iguais(null, simples.duracaoMinutos, 'silencia simples não tem prazo');
  exigir(!simples.temporizado, 'silencia simples não é temporizado');
  iguais('definir o volume em 0%', simples.resumo, 'resumo do silêncio');
  exigir(InterpretadorComandos.interpretar('silencia o som') is ComandoVolume,
      'silencia o som é volume zero');

  final musica = InterpretadorComandos.interpretar('silencia a música');
  exigir(musica == null,
      'silencia a música continua indo para a pausa da música, não para o mudo');
  exigir(InterpretadorComandos.interpretar('não silencia por 15 minutos') == null,
      'negação não vira silêncio');
  exigir(InterpretadorComandos.interpretar('silencia por 0 minutos') == null,
      'prazo zero não vira comando');
  exigir(InterpretadorComandos.interpretar('silencia por 25 horas') == null,
      'prazo acima de 24 horas não vira comando');

  // --------------------------------------------------------------- estado
  final inicio = DateTime(2026, 12, 15, 14, 0);
  final silencio = SilencioTemporizado(minutos: 30, inicio: inicio);
  iguais(DateTime(2026, 12, 15, 14, 30), silencio.fim, 'fim do silêncio');
  iguais('30 min', silencio.rotulo, 'rótulo do silêncio');
  exigir(silencio.estaAtivo(DateTime(2026, 12, 15, 14, 10)),
      'no meio do prazo está ativo');
  exigir(!silencio.estaAtivo(DateTime(2026, 12, 15, 14, 30)),
      'no fim do prazo não está mais ativo');
  exigir(!silencio.estaAtivo(DateTime(2026, 12, 15, 15, 0)),
      'depois do prazo não está ativo');
  iguais(const Duration(minutes: 20),
      silencio.restante(DateTime(2026, 12, 15, 14, 10)),
      'quanto falta no meio do prazo');
  iguais(Duration.zero, silencio.restante(DateTime(2026, 12, 15, 15, 0)),
      'depois do prazo não falta nada');

  final porPedido = SilencioTemporizado.dePedido('silencia por 60 minutos',
      agora: inicio);
  exigir(porPedido != null && porPedido.minutos == 60,
      'dePedido monta o silêncio de 60 minutos');
  iguais(null, SilencioTemporizado.dePedido('silencia', agora: inicio),
      'pedido sem prazo não monta silêncio temporizado');
  iguais(null, SilencioTemporizado.dePedido('não silencia por 15 minutos',
      agora: inicio), 'negação não monta silêncio temporizado');

  final mapa = silencio.paraMapa();
  final volta = SilencioTemporizado.deMapa(mapa);
  exigir(volta != null && volta.minutos == 30 && volta.inicio == inicio,
      'paraMapa/deMapa preservam minutos e início');
  iguais(null, SilencioTemporizado.deMapa({'minutos': 0}), 'mapa inválido');
  iguais(null, SilencioTemporizado.deMapa(null), 'mapa ausente');
  iguais(null, SilencioTemporizado.deMapa('texto'), 'mapa que não é mapa');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('silêncio temporizado com $falhas falha(s)');
  }
  print('OK: silêncio temporizado — $verificacoes verificações (opções, '
      'pedido, comando e estado).');
}
