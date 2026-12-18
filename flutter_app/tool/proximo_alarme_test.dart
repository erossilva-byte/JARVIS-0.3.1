// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/ambiente_da_pilula.dart';
import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/core/leitura_da_pilula.dart';
import 'package:jarvis_nova/core/pilula_viva.dart';
import 'package:jarvis_nova/core/proximo_alarme.dart';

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
  final agora = DateTime(2026, 12, 15, 6, 30);

  // ---------------------------------------------------------------- deMapa
  final ausente = ProximoAlarme.deMapa(null);
  exigir(!ausente.disponivel, 'ausente não está disponível');
  iguais('', ausente.texto(agora), 'ausente tem texto vazio');
  exigir(!ProximoAlarme.deMapa('texto').disponivel,
      'valor que não é mapa não está disponível');
  exigir(!ProximoAlarme.deMapa({'disponivel': false}).disponivel,
      'disponivel=false não está disponível');

  final semAlarme =
      ProximoAlarme.deMapa({'disponivel': true, 'quandoMs': 0, 'rotulo': ''});
  exigir(semAlarme.disponivel, 'resposta sem alarme está disponível');
  exigir(!semAlarme.existe, 'sem horário e sem rótulo não existe alarme');
  iguais('nenhum alarme ligado', semAlarme.texto(agora),
      'resposta vazia vira “nenhum alarme ligado”');

  final soRotulo = ProximoAlarme.deMapa(
      {'disponivel': true, 'quandoMs': 0, 'rotulo': ' 7:30 '});
  exigir(soRotulo.existe, 'só o rótulo já é um alarme');
  iguais('alarme 7:30', soRotulo.texto(agora),
      'alarme só com rótulo usa o texto do sistema');

  final quebrado = ProximoAlarme.deMapa(
      {'disponivel': true, 'quandoMs': 'lixo', 'rotulo': '07:30'});
  exigir(quebrado.quando == null, 'quandoMs inválido fica sem horário');
  iguais('alarme 07:30', quebrado.texto(agora), 'rótulo continua valendo');

  // ------------------------------------------------------------- roundtrip
  final comHora = ProximoAlarme(
    disponivel: true,
    quando: DateTime(2026, 12, 15, 7, 30),
    rotulo: '07:30',
  );
  final volta = ProximoAlarme.deMapa(comHora.paraMapa());
  exigir(volta.disponivel, 'roundtrip preserva disponível');
  iguais(comHora.quando, volta.quando, 'roundtrip preserva o horário');
  iguais('07:30', volta.rotulo, 'roundtrip preserva o rótulo');
  iguais(true, comHora.paraMapa()['disponivel'], 'mapa tem disponível');
  iguais(comHora.quando!.millisecondsSinceEpoch, comHora.paraMapa()['quandoMs'],
      'mapa tem quandoMs');

  // --------------------------------------------------------------- texto
  iguais('alarme 07:30 (em 1 h)', comHora.texto(agora),
      'alarme uma hora à frente');
  final duasHoras = ProximoAlarme(
      disponivel: true, quando: DateTime(2026, 12, 15, 8, 40));
  iguais('alarme 08:40 (em 2 h 10 min)', duasHoras.texto(agora),
      'alarme com horas e minutos');
  final daquiPouco = ProximoAlarme(
      disponivel: true, quando: DateTime(2026, 12, 15, 6, 30, 30));
  iguais('alarme 06:30 (em menos de 1 min)', daquiPouco.texto(agora),
      'alarme em menos de um minuto');
  final passado = ProximoAlarme(
      disponivel: true, quando: DateTime(2026, 12, 15, 6, 20));
  iguais('alarme 06:20', passado.texto(agora),
      'alarme passado não ganha contagem');
  final amanha = ProximoAlarme(
      disponivel: true, quando: DateTime(2026, 12, 16, 7, 0));
  iguais('alarme amanhã 07:00 (em 1 d)', amanha.texto(agora),
      'alarme no dia seguinte diz amanhã');
  final outroDia = ProximoAlarme(
      disponivel: true, quando: DateTime(2026, 12, 18, 9, 0));
  iguais('alarme 18/12 09:00 (em 3 d 2 h)', outroDia.texto(agora),
      'alarme em outro dia mostra data');
  final ontem = ProximoAlarme(
      disponivel: true, quando: DateTime(2026, 12, 14, 7, 0));
  iguais('alarme ontem 07:00', ontem.texto(agora),
      'alarme de ontem aparece com o dia e sem contagem');
  final indisponivelComHora = ProximoAlarme(
      quando: DateTime(2026, 12, 15, 7, 30), rotulo: '07:30');
  iguais('', indisponivelComHora.texto(agora),
      'sem disponível nada é afirmado');

  // --------------------------------------------------------- distância
  iguais('em 1 h', comHora.distancia(agora), 'distância de uma hora');
  iguais('em 2 h 10 min', duasHoras.distancia(agora),
      'distância com horas e minutos');
  iguais('em menos de 1 min', daquiPouco.distancia(agora),
      'distância abaixo de um minuto');
  iguais('', passado.distancia(agora), 'alarme passado não tem distância');
  iguais('', soRotulo.distancia(agora), 'só rótulo não tem distância');
  final quarenta = ProximoAlarme(
      disponivel: true, quando: DateTime(2026, 12, 15, 7, 10));
  iguais('em 40 min', quarenta.distancia(agora), 'distância em minutos');

  // --------------------------------------------- ambiente e retrato
  final ambiente = AmbienteDaPilula(
    appEmFoco: 'com.whatsapp',
    proximoAlarme: comHora,
  );
  final ambienteVolta = AmbienteDaPilula.deMapa(ambiente.paraMapa());
  exigir(ambienteVolta.proximoAlarme.disponivel,
      'ambiente preserva o alarme disponível');
  iguais(comHora.quando, ambienteVolta.proximoAlarme.quando,
      'ambiente preserva o horário do alarme');
  iguais('', AmbienteDaPilula.deMapa(null).proximoAlarme.texto(agora),
      'ambiente ausente não tem alarme');

  final leitura = LeituraDaPilula.deFontes(ambiente: ambiente);
  exigir(leitura.proximoAlarme.existe,
      'a leitura da pílula carrega o próximo alarme');

  final retrato = PilulaViva.montar(agora: agora, proximoAlarme: comHora);
  iguais('alarme 07:30 (em 1 h)', retrato.proximoAlarme,
      'o retrato formata o alarme com a hora atual');
  exigir(retrato.linhasDoPainel.contains('alarme 07:30 (em 1 h)'),
      'a linha do alarme entra no painel');
  iguais('alarme 07:30 (em 1 h)', retrato.paraMapa()['proximoAlarme'],
      'o mapa do retrato leva o alarme');

  final comAlarmeNoMapa = RetratoDaIlha.deMapa(retrato.paraMapa());
  iguais('alarme 07:30 (em 1 h)', comAlarmeNoMapa.proximoAlarme,
      'RetratoDaIlha lê o alarme de volta');

  final semAlarmeNoRetrato = PilulaViva.montar(agora: agora);
  iguais('', semAlarmeNoRetrato.proximoAlarme,
      'sem leitura o retrato não trava linha de alarme');
  exigir(!semAlarmeNoRetrato.linhasDoPainel.any((l) => l.startsWith('alarme')),
      'sem leitura o painel não fala de alarme');

  exigir(
      PilulaViva.mudou(
        retrato,
        PilulaViva.montar(
            agora: agora,
            proximoAlarme: const ProximoAlarme(disponivel: true)),
      ),
      'mudança no próximo alarme reenvia o retrato');
  exigir(
      !PilulaViva.mudou(
        retrato,
        PilulaViva.montar(agora: agora, proximoAlarme: comHora),
      ),
      'mesmo alarme não reenvia o retrato');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('próximo alarme com $falhas falha(s)');
  }
  print('OK: próximo alarme — $verificacoes verificações (leitura, texto, '
      'distância, painel e retrato).');
}
