// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/acoes_da_pilula.dart';
import 'package:jarvis_nova/core/proximo_timbre.dart';
import 'package:jarvis_nova/core/timbre_voz.dart';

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
  // ------------------------------------------------------------- ciclo
  iguais('natural', proximoTimbre('grave'),
      'Grave avança para Natural');
  iguais('agil', proximoTimbre('natural'),
      'Natural avança para Ágil');
  iguais('rapida', proximoTimbre('agil'),
      'Ágil avança para Rápida');
  iguais('grave', proximoTimbre('rapida'),
      'Rápida volta para Grave');
  iguais('natural', proximoTimbre(null),
      'sem perfil gravado começa no Grave e vai para Natural');
  iguais('natural', proximoTimbre(''),
      'perfil vazio conta como padrão');
  iguais('natural', proximoTimbre('desconhecido'),
      'perfil desconhecido conta como padrão');
  iguais('natural', proximoTimbre(' GRAVE '),
      'id com espaço e caixa alta é normalizado');

  // Confere o ciclo inteiro pela lista real de perfis.
  var atual = timbrePadrao;
  final visitados = <String>[atual];
  for (var i = 0; i < perfisTimbre.length; i++) {
    atual = proximoTimbre(atual);
    visitados.add(atual);
  }
  iguais(perfisTimbre.length + 1, visitados.length,
      'o ciclo dá uma volta completa');
  iguais(timbrePadrao, visitados.last,
      'depois de passar por todos os perfis volta ao padrão');
  iguais(perfisTimbre.length, visitados.toSet().length,
      'nenhum perfil fica de fora do ciclo');
  iguais('grave|natural|agil|rapida', visitados.take(4).join('|'),
      'a ordem do ciclo segue a dos perfis');

  // ------------------------------------------------------------- relato
  final natural = timbreDe('natural');
  final aplicado = relatoDoTimbre(natural, aplicado: true);
  iguais(
      'Timbre Natural: tom 1.00 e ritmo 1.28. Aplicado agora.', aplicado,
      'relato de timbre aplicado');
  exigir(aplicado.contains('Natural'), 'relato aplicado cita o perfil');
  exigir(aplicado.contains('1.00') && aplicado.contains('1.28'),
      'relato aplicado cita tom e ritmo');

  final soGravado = relatoDoTimbre(natural, aplicado: false);
  exigir(!soGravado.contains('Aplicado agora'),
      'não aplicado não diz aplicado agora');
  exigir(soGravado.contains('Gravado'),
      'não aplicado diz que ficou gravado');
  exigir(soGravado.contains('a próxima fala já usa o novo timbre'),
      'não aplicado diz quando o timbre vale');
  exigir(soGravado.startsWith('Timbre Natural: tom 1.00 e ritmo 1.28.'),
      'não aplicado mantém a descrição do perfil');

  final agil = relatoDoTimbre(timbreDe('agil'), aplicado: true);
  exigir(agil.contains('Timbre Ágil'), 'relato usa o nome do perfil');
  exigir(agil.contains('1.15') && agil.contains('1.45'),
      'relato do Ágil cita os valores reais');

  // -------------------------------------------------------- falha
  iguais('Não consegui trocar o timbre agora.', falhaAoTrocarTimbre(''),
      'falha sem motivo usa frase curta');
  iguais('Não consegui trocar o timbre agora.',
      falhaAoTrocarTimbre('   '), 'motivo só com espaço é ignorado');
  iguais(
      'Não consegui trocar o timbre: Os perfis de timbre só existem no app Android instalado.',
      falhaAoTrocarTimbre(
          'Os perfis de timbre só existem no app Android instalado.'),
      'falha com motivo cita o motivo');

  // ------------------------------------------------------- pílula
  final acao = AcaoDaPilula.de(
    'trocarTimbre',
    lanternaAcesa: false,
    musicaTocando: false,
    mudo: false,
  );
  iguais(TipoDeAcaoDaPilula.trocarTimbre, acao.tipo,
      'id trocarTimbre vira ação de trocar timbre');
  exigir(acao.frase == null, 'trocar timbre não vira frase de voz');
  iguais('trocarTimbre', acao.id, 'id preservado');
  iguais(TipoDeAcaoDaPilula.trocarTimbre,
      AcaoDaPilula.de(' trocarTimbre ', lanternaAcesa: false,
              musicaTocando: false, mudo: false)
          .tipo,
      'espaço nas pontas não quebra o id');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('próximo timbre com $falhas falha(s)');
  }
  print('OK: próximo timbre — $verificacoes verificações (ciclo, relato, '
      'falha e pílula).');
}
