// ignore_for_file: avoid_print

import '../lib/core/acessibilidade_voz.dart';

void main() {
  final ler = interpretarComandoAcessibilidade('leia a tela');
  assert(ler != null && ler.acao == AcaoAcessibilidade.ler, 'ler');
  final clicar = interpretarComandoAcessibilidade('clicar em OK');
  assert(clicar != null && clicar.acao == AcaoAcessibilidade.clicar && clicar.alvo == 'ok', 'clicar');
  final digitar = interpretarComandoAcessibilidade('digitar olá');
  assert(digitar != null && digitar.acao == AcaoAcessibilidade.digitar && digitar.texto == 'olá', 'digitar');
  final rolar = interpretarComandoAcessibilidade('rolar para baixo');
  assert(rolar != null && rolar.acao == AcaoAcessibilidade.rolar, 'rolar');
  final esperar = interpretarComandoAcessibilidade('esperar 500');
  assert(esperar != null && esperar.tempoMs == 500, 'esperar');
  final voltar = interpretarComandoAcessibilidade('voltar');
  assert(voltar != null && voltar.acao == AcaoAcessibilidade.voltar, 'voltar');
  final inicio = interpretarComandoAcessibilidade('ir para o inicio');
  assert(inicio != null && inicio.acao == AcaoAcessibilidade.inicio, 'inicio');
  assert(ehComandoAcessibilidade('leia a tela'), 'eh');
  assert(!ehComandoAcessibilidade('oi'), 'nao eh');
  assert(resumoComandoAcessibilidade(ler!).contains('Ler'), 'resumo');
  // roundtrip
  final m = ler!.paraMapa();
  final r = ComandoAcessibilidade.deMapa(m);
  assert(r != null && r.acao == AcaoAcessibilidade.ler, 'roundtrip');
  // alias
  assert(interpretar('voltar') != null, 'alias interpretar');
  assert(rotulo(AcaoAcessibilidade.voltar) == 'Voltar', 'alias rotulo');
  print('ok — acessibilidade_voz: comandos e aliases');
}
