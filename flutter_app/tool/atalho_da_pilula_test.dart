// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/acoes_da_pilula.dart';
import 'package:jarvis_nova/core/atalho_da_pilula.dart';
import 'package:jarvis_nova/core/pedido_abrir.dart';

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

AcaoDaPilula acao(String id) => AcaoDaPilula.de(
      id,
      lanternaAcesa: false,
      musicaTocando: false,
      mudo: false,
    );

void main() {
  // ------------------------------------------------------------- atalhos
  iguais(2, AtalhoDaPilula.todos.length, 'dois atalhos no painel');
  iguais('abrirPalco|abrirVisao', AtalhoDaPilula.ids.join('|'),
      'ids dos atalhos na ordem do painel');
  iguais('Palco|Visão', AtalhoDaPilula.todos.map((a) => a.rotulo).join('|'),
      'rótulos dos atalhos');
  iguais('palco|visao', AtalhoDaPilula.todos.map((a) => a.tela).join('|'),
      'chaves das telas');

  final palco = AtalhoDaPilula.porId('abrirPalco');
  exigir(palco != null, 'abrirPalco é um atalho');
  iguais('palco', palco?.tela, 'abrirPalco aponta para a chave palco');
  iguais(TelaJarvis.palco, palco?.telaDoJarvis,
      'a chave palco existe em TelaJarvis');

  final visao = AtalhoDaPilula.porId('abrirVisao');
  exigir(visao != null, 'abrirVisao é um atalho');
  iguais('visao', visao?.tela, 'abrirVisao aponta para a chave visao');
  iguais(TelaJarvis.visao, visao?.telaDoJarvis,
      'a chave visao existe em TelaJarvis');

  iguais('abrirPalco', AtalhoDaPilula.porId(' abrirPalco ')?.id,
      'espaço nas pontas não atrapalha');
  for (final id in [null, '', '  ', 'abrir', 'palco', 'abrirTela', 'x']) {
    iguais(null, AtalhoDaPilula.porId(id), '«$id» não é atalho');
  }

  // Toda chave de atalho é reconhecida pelo mesmo catálogo da voz.
  for (final atalho in AtalhoDaPilula.todos) {
    iguais(atalho.telaDoJarvis, TelaJarvis.porChave(atalho.tela),
        'a chave ${atalho.tela} vem do catálogo de telas');
    exigir(atalho.telaDoJarvis != null,
        'o atalho ${atalho.id} precisa de uma tela existente');
  }

  // -------------------------------------------------------------- pílula
  iguais('abrirPalco|abrirVisao', AcaoDaPilula.idsDosAtalhos.join('|'),
      'AcaoDaPilula expõe os ids dos atalhos');
  for (final atalho in AtalhoDaPilula.todos) {
    final acao_ = acao(atalho.id);
    iguais(TipoDeAcaoDaPilula.abrirTela, acao_.tipo,
        '${atalho.id} vira abrir tela');
    iguais(atalho.id, acao_.id, 'id do atalho preservado');
    exigir(acao_.frase == null, '${atalho.id} não vira frase de comando');
  }
  iguais(TipoDeAcaoDaPilula.abrirTela, acao(' abrirVisao ').tipo,
      'espaço nas pontas não quebra o atalho');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('atalho da pílula com $falhas falha(s)');
  }
  print('OK: atalho da pílula — $verificacoes verificações (palco, visão, '
      'catálogo de telas e ação).');
}
