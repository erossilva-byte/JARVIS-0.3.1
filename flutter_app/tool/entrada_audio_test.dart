/// Teste do roteador de entrada de áudio — bloco 166.
///
/// Roda com `dart run tool/entrada_audio_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/entrada_audio.dart';

int falhas = 0;
int verificacoes = 0;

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

List<EntradaDisponivel> lista(List<EntradaDeAudio> tipos) => [
      for (final tipo in tipos)
        EntradaDisponivel(tipo: tipo, nome: RoteadorDeEntrada.rotulo(tipo)),
    ];

void main() {
  const auto = RoteadorDeEntrada.automatico;

  // ------------------------------------------------------------- nomes
  iguais(EntradaDeAudio.aparelho, RoteadorDeEntrada.porNome('aparelho'),
      'aparelho por nome');
  iguais(EntradaDeAudio.fone, RoteadorDeEntrada.porNome(' FONE '),
      'nome ignora caixa e espaço');
  iguais(EntradaDeAudio.bluetooth,
      RoteadorDeEntrada.porNome('bluetooth'), 'bluetooth por nome');
  iguais(null, RoteadorDeEntrada.porNome('microfone'), 'nome desconhecido vira nulo');
  iguais(null, RoteadorDeEntrada.porNome(''), 'nome vazio vira nulo');
  exigir(RoteadorDeEntrada.ehAutomatica(''), 'vazio é automático');
  exigir(RoteadorDeEntrada.ehAutomatica('AUTO'), 'auto ignora caixa');
  exigir(!RoteadorDeEntrada.ehAutomatica('fone'), 'fone não é automático');
  iguais('Fone com fio', RoteadorDeEntrada.rotulo(EntradaDeAudio.fone),
      'o rótulo é legível');

  // -------------------------------------------------------- ler lista
  final lidos = RoteadorDeEntrada.lerDispositivos([
    {'tipo': 'aparelho', 'nome': 'MIC interno'},
    {'tipo': 'fone', 'nome': 'Headset'},
    {'tipo': 'fone', 'nome': 'Outro fone'},
    {'tipo': 'microfone', 'nome': 'lixo'},
    'lixo',
    {'tipo': 'bluetooth'},
  ]);
  iguais(3, lidos.length, 'três tipos, sem repetir e sem lixo');
  iguais('MIC interno', lidos.first.nome, 'o nome do Android é preservado');
  iguais('Bluetooth', lidos.last.nome,
      'sem nome, usa o rótulo do tipo');
  iguais(0, RoteadorDeEntrada.lerDispositivos('lixo').length,
      'lista inválida vira vazia');
  iguais(0, RoteadorDeEntrada.lerDispositivos(null).length,
      'lista ausente vira vazia');

  // --------------------------------------------------------- resolver
  final completo = lista(
      [EntradaDeAudio.aparelho, EntradaDeAudio.fone, EntradaDeAudio.bluetooth]);
  iguais(
      EntradaDeAudio.bluetooth,
      RoteadorDeEntrada.resolver(preferida: auto, disponiveis: completo),
      'automático prefere Bluetooth');
  final semBluetooth = lista([EntradaDeAudio.aparelho, EntradaDeAudio.fone]);
  iguais(
      EntradaDeAudio.fone,
      RoteadorDeEntrada.resolver(preferida: auto, disponiveis: semBluetooth),
      'sem Bluetooth, automático usa o fone');
  iguais(
      EntradaDeAudio.aparelho,
      RoteadorDeEntrada.resolver(
          preferida: auto, disponiveis: lista([EntradaDeAudio.aparelho])),
      'sem acessório, automático usa o aparelho');
  iguais(
      null,
      RoteadorDeEntrada.resolver(preferida: auto, disponiveis: const []),
      'sem entrada na lista não há como ouvir');
  iguais(
      EntradaDeAudio.aparelho,
      RoteadorDeEntrada.resolver(
          preferida: 'aparelho', disponiveis: completo),
      'escolha explícita vence o automático');
  iguais(
      EntradaDeAudio.bluetooth,
      RoteadorDeEntrada.resolver(
          preferida: 'fone', disponiveis: lista([EntradaDeAudio.bluetooth])),
      'escolha desconectada volta ao automático');
  iguais(
      EntradaDeAudio.fone,
      RoteadorDeEntrada.resolver(
          preferida: 'inexistente', disponiveis: semBluetooth),
      'escolha inválida volta ao automático');

  // -------------------------------------------------- escolha presente
  exigir(
      RoteadorDeEntrada.escolhaDisponivel(
          preferida: 'fone', disponiveis: semBluetooth),
      'fone conectado: escolha vale');
  exigir(
      !RoteadorDeEntrada.escolhaDisponivel(
          preferida: 'bluetooth', disponiveis: semBluetooth),
      'Bluetooth desconectado: escolha não vale');
  exigir(
      RoteadorDeEntrada.escolhaDisponivel(preferida: auto, disponiveis: const []),
      'automático sempre vale');

  // ---------------------------------------------------------- resumo
  final resumoAuto = RoteadorDeEntrada.resumo(
      preferida: auto, disponiveis: semBluetooth);
  exigir(resumoAuto.contains('fone com fio'), 'o resumo diz a entrada');
  exigir(resumoAuto.contains('2 entrada(s)'), 'o resumo conta as entradas');
  exigir(resumoAuto.contains('automático'), 'o resumo diz o modo');
  final resumoEscolhido = RoteadorDeEntrada.resumo(
      preferida: 'fone', disponiveis: semBluetooth);
  exigir(resumoEscolhido.contains('escolhido'), 'escolha presente aparece');
  final resumoPerdido = RoteadorDeEntrada.resumo(
      preferida: 'bluetooth', disponiveis: semBluetooth);
  exigir(resumoPerdido.contains('escolha indisponível'),
      'escolha perdida é avisada');
  exigir(
      RoteadorDeEntrada.resumo(preferida: auto, disponiveis: const [])
          .contains('Nenhuma entrada'),
      'sem lista o resumo é honesto');

  // ---------------------------------------------------------- opções
  iguais(3, RoteadorDeEntrada.opcoes(completo).length,
      'as três entradas aparecem');
  iguais('aparelho', RoteadorDeEntrada.opcoes(completo).first.name,
      'a ordem das opções é fixa');
  iguais(1, RoteadorDeEntrada.opcoes(lista([EntradaDeAudio.bluetooth])).length,
      'só o que existe é oferecido');

  // -------------------------------------------------- EntradaDisponivel
  final item = EntradaDisponivel.deMapa({'tipo': 'fone', 'nome': 'Fone USB'});
  iguais(EntradaDeAudio.fone, item?.tipo, 'o mapa vira entrada');
  iguais('Fone USB', item?.nome, 'o nome vem do mapa');
  iguais(
      'Bluetooth',
      EntradaDisponivel.deMapa({'tipo': 'bluetooth'})?.nome,
      'sem nome, o rótulo do tipo');
  iguais(null, EntradaDisponivel.deMapa({'tipo': 'usb'}), 'tipo inválido vira nulo');
  iguais(null, EntradaDisponivel.deMapa('lixo'), 'mapa inválido vira nulo');

  // --------------------------------------------------------- contratos
  iguais(3, RoteadorDeEntrada.ordemAutomatica.length,
      'a ordem automática cobre as três entradas');
  iguais(EntradaDeAudio.bluetooth, RoteadorDeEntrada.ordemAutomatica.first,
      'Bluetooth vem primeiro no automático');
  iguais(EntradaDeAudio.aparelho, RoteadorDeEntrada.ordemAutomatica.last,
      'o aparelho é o último recurso');
  iguais('aparelho', RoteadorDeEntrada.nome(EntradaDeAudio.aparelho),
      'o nome interno é o gravado');
  iguais(3, EntradaDeAudio.values.length, 'três entradas conhecidas');
  iguais('auto', auto, 'o valor automático é estável');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('entrada de áudio com $falhas falha(s)');
  }
  print('OK: entrada de áudio — $verificacoes verificações (nomes, lista, '
      'automático, escolha, resumo e opções).');
}
