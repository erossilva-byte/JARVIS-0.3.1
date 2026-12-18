/// Teste da ponte remota assinada — bloco 170.
///
/// Roda com `dart run tool/ponte_remota_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/comando_remoto.dart';
import 'package:jarvis_nova/core/ponte_remota.dart';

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

void main() {
  // --------------------------------------------------------- classificação
  iguais(CaminhoDaPonte.redeLocal, classificacaoDoHost('192.168.0.20'),
      'LAN continua LAN');
  iguais(CaminhoDaPonte.redeLocal, classificacaoDoHost('10.0.0.2'),
      '10/8 continua LAN');
  iguais(CaminhoDaPonte.tunel, classificacaoDoHost('100.64.0.1'),
      'início do CGNAT é túnel');
  iguais(CaminhoDaPonte.tunel, classificacaoDoHost('100.101.20.7'),
      'meio do CGNAT é túnel');
  iguais(CaminhoDaPonte.tunel, classificacaoDoHost('100.127.255.254'),
      'fim do CGNAT é túnel');
  iguais(null, classificacaoDoHost('100.63.0.1'),
      'antes do CGNAT é recusado');
  iguais(null, classificacaoDoHost('100.128.0.1'),
      'depois do CGNAT é recusado');
  iguais(CaminhoDaPonte.tunel,
      classificacaoDoHost('meu-celular.tail1a2b.ts.net'),
      'MagicDNS é túnel');
  iguais(CaminhoDaPonte.tunel, classificacaoDoHost('CELULAR.TS.NET'),
      'MagicDNS ignora caixa');
  iguais(null, classificacaoDoHost('meu.ts.net.evil.com'),
      'domínio parecido é recusado');
  iguais(null, classificacaoDoHost('-celular.ts.net'),
      'nome começando com hífen é recusado');
  iguais(null, classificacaoDoHost('8.8.8.8'), 'IP público é recusado');
  iguais(null, classificacaoDoHost('exemplo.com'), 'domínio comum é recusado');
  iguais(null, classificacaoDoHost(''), 'vazio é recusado');

  // -------------------------------------------------------------- aceitação
  exigir(enderecoAceitoNaPonte('192.168.0.20', permitirTunel: false),
      'LAN vale com o túnel desligado');
  exigir(!enderecoAceitoNaPonte('100.64.0.1', permitirTunel: false),
      'túnel não vale desligado');
  exigir(enderecoAceitoNaPonte('100.64.0.1', permitirTunel: true),
      'túnel vale ligado');
  exigir(!enderecoAceitoNaPonte('8.8.8.8', permitirTunel: true),
      'IP público nunca vale');
  exigir(enderecoDeTunel('100.90.1.2'), 'enderecoDeTunel reconhece CGNAT');
  exigir(!enderecoDeTunel('192.168.1.2'), 'LAN não é túnel');

  // ----------------------------------------------------------- chave
  final chave = chaveDaPonte('token-de-teste-123');
  iguais(64, chave.length, 'a chave é hexadecimal de 32 bytes');
  // Vetor fixo: o mesmo número é conferido no PC (bloco 171) e em Python.
  iguais('98ea3e3e6beced6b726910cb2d9bdbebb5e849f4ddad08b3723cbbcacc589330',
      chave, 'a chave bate com o vetor compartilhado');
  iguais(chave, chaveDaPonte(' token-de-teste-123 '),
      'a chave ignora espaço nas pontas');
  exigir(chave != 'token-de-teste-123', 'a chave não é o token');
  exigir(chave != chaveDaPonte('outro-token'), 'token diferente, chave diferente');

  // ---------------------------------------------------------- mensagem
  final mensagem = mensagemAssinada(
      id: 'ABCDEF0123456789ABCDEF0123456789',
      emitidoEm: '2026-12-11T10:00:00.000Z',
      acao: 'abrir_conversa');
  exigir(mensagem.startsWith('jarvis/3\n'), 'a mensagem começa no protocolo');
  exigir(mensagem.contains('abcdef0123456789abcdef0123456789'),
      'o id entra em minúsculas');
  exigir(mensagem.endsWith('abrir_conversa\n'),
      'ação sem tela termina com quebra de linha');
  final comTela = mensagemAssinada(
      id: 'a' * 32,
      emitidoEm: 'x',
      acao: 'abrir_tela',
      tela: ' memoria ');
  exigir(comTela.endsWith('abrir_tela\nmemoria'), 'a tela entra sem espaço');

  // ----------------------------------------------------------- assinatura
  final assinatura = assinarComando(
    chave: chave,
    id: 'a' * 32,
    emitidoEm: '2026-12-11T10:00:00.000Z',
    acao: 'abrir_conversa',
  );
  iguais(64, assinatura.length, 'assinatura hexadecimal de 32 bytes');
  iguais('b11dbb072157dd6234fb2f5be6e99b6b23f57e18076c9027a4c2e7049ed9a4b8',
      assinatura, 'a assinatura bate com o vetor compartilhado');
  final pedido = <String, Object?>{
    'protocolo': protocoloDaPonte,
    'id': 'a' * 32,
    'emitidoEm': '2026-12-11T10:00:00.000Z',
    'acao': 'abrir_conversa',
    'argumentos': const <String, Object?>{},
    'assinatura': assinatura,
  };
  exigir(assinaturaConfere(pedido, chave: chave), 'a assinatura confere');
  exigir(!assinaturaConfere(pedido, chave: chaveDaPonte('outro')),
      'chave errada não confere');
  final trocado = Map<String, Object?>.from(pedido)..['acao'] = 'abrir_tela';
  trocado['argumentos'] = {'tela': 'memoria'};
  exigir(!assinaturaConfere(trocado, chave: chave),
      'corpo trocado não confere');
  final semAssinatura = Map<String, Object?>.from(pedido)
    ..remove('assinatura');
  exigir(!assinaturaConfere(semAssinatura, chave: chave),
      'sem assinatura não confere');
  final curta = Map<String, Object?>.from(pedido)..['assinatura'] = 'abc';
  exigir(!assinaturaConfere(curta, chave: chave),
      'assinatura curta não confere');
  exigir(!assinaturaConfere('lixo', chave: chave), 'mapa inválido não confere');

  // ------------------------------------------------------------ validação
  final agora = DateTime.utc(2026, 12, 11, 10, 0, 10);
  final semVistos = <String>{};

  final tunelSemAssinatura = validarComandoNaPonte(
    Map<String, Object?>.from(pedido)..remove('assinatura'),
    agora: agora,
    idsUsados: semVistos,
    chaveDaPonte: chave,
    exigirAssinatura: true,
  );
  exigir(!tunelSemAssinatura.ok, 'túnel sem assinatura é recusado');
  iguais(401, tunelSemAssinatura.codigoHttp, 'a recusa do túnel é 401');

  final tunelOk = validarComandoNaPonte(
    pedido,
    agora: agora,
    idsUsados: semVistos,
    chaveDaPonte: chave,
    exigirAssinatura: true,
  );
  exigir(tunelOk.ok, 'túnel assinado é aceito: ${tunelOk.erro}');
  iguais('abrir_conversa', tunelOk.comando?.acao, 'a ação chega certa');

  final lanSemAssinatura = validarComandoNaPonte(
    Map<String, Object?>.from(pedido)
      ..['protocolo'] = protocoloAtual
      ..remove('assinatura'),
    agora: agora,
    idsUsados: semVistos,
    chaveDaPonte: chave,
    exigirAssinatura: false,
  );
  exigir(lanSemAssinatura.ok, 'LAN sem assinatura continua valendo');

  final semChave = validarComandoNaPonte(
    pedido,
    agora: agora,
    idsUsados: semVistos,
    chaveDaPonte: null,
    exigirAssinatura: true,
  );
  iguais(401, semChave.codigoHttp, 'sem chave a recusa é 401');

  final acaoDesconhecida = validarComandoNaPonte(
    pedido,
    agora: agora,
    idsUsados: semVistos,
    chaveDaPonte: chave,
    exigirAssinatura: true,
  );
  exigir(acaoDesconhecida.ok,
      'assinatura válida não muda a lista fechada de ações');

  // ---------------------------------------------------------- negociação
  final negociado = negociacaoDaPonte(comando: true);
  iguais(protocoloDaPonte, negociado['protocolo'], 'anuncia jarvis/3');
  final recursos = (negociado['recursos'] as List).cast<String>();
  exigir(recursos.contains(recursoPonte), 'anuncia o recurso da ponte');
  exigir(recursos.contains(recursoComando), 'anuncia o comando');
  final lido = lerNegociacao(negociado);
  iguais('jarvis/3', lido.protocolo, 'o outro lado lê jarvis/3');
  exigir(aceitaComando(negociado), 'jarvis/3 com comando é aceito');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('ponte remota com $falhas falha(s)');
  }
  print('OK: ponte remota — $verificacoes verificações (túnel, chave, '
      'assinatura, recusas e negociação).');
}
