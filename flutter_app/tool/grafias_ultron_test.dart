/// Testes puros das grafias do ULTRON — Fase 2, bloco 2D.
///
/// Roda sem Flutter/emulador:
/// `dart --packages=... --enable-asserts tool/grafias_ultron_test.dart`.
library;

import 'package:jarvis_nova/core/grafias_ultron.dart';

int falhas = 0;
int rodados = 0;

void exigir(bool condicao, String mensagem) {
  rodados++;
  if (!condicao) {
    falhas++;
    print('FALHA: $mensagem');
  }
}

void main() {
  // Lista única e espelho: os termos esperados estão presentes.
  for (final termo in const [
    'ultron',
    'ultrons',
    'ultran',
    'ultrin',
    'altron',
    'alltron',
    'utron',
    'ul tron',
    'ultra on',
    'ultraon',
    'ultrão',
    'outron',
    'autron',
  ]) {
    exigir(GrafiasUltron.grafias.contains(termo),
        'lista de grafias sem "$termo"');
    exigir(GrafiasUltron.aceita(termo), '"$termo" deveria ser aceita');
  }

  // Aceita com acento, maiúsculas e ruído de pontuação.
  exigir(GrafiasUltron.aceita('ULTRON'), 'ULTRON em maiúsculas');
  exigir(GrafiasUltron.aceita('Ultron!'), 'Ultron com pontuação');
  exigir(GrafiasUltron.aceita('Ultrão'), 'Ultrão com acento');
  exigir(GrafiasUltron.aceita('ultrão'), 'ultrão minúsculo com acento');
  exigir(GrafiasUltron.aceita('  UL TRON  '), 'UL TRON com espaços');
  exigir(GrafiasUltron.aceita('Ultra on'), 'Ultra on em duas palavras');
  exigir(GrafiasUltron.aceita('Alltron'), 'Alltron com dois L');
  exigir(GrafiasUltron.aceita('ei ultron'), 'ultron no meio da frase');
  exigir(!GrafiasUltron.aceita('JARVIS, ultron'),
      'frase com Jarvis é rejeitada mesmo com ultron junto');
  exigir(GrafiasUltron.grafiaDe('Ultrons') == 'ultrons',
      'grafiaDe devolve a grafia que casou');
  exigir(GrafiasUltron.grafiaDe('ULTRA ON') == 'ultra on',
      'grafiaDe normaliza espaço interno');
  exigir(GrafiasUltron.grafiaDe('Outron') == 'outron', 'Outron casa');
  exigir(GrafiasUltron.grafiaDe('Autron') == 'autron', 'Autron casa');

  // Tolerância de edição até 1 em alvo com 5 letras ou mais.
  exigir(GrafiasUltron.aceita('Ultrom'), 'Ultrom ≈ ultron (troca de 1 letra)');
  exigir(GrafiasUltron.aceita('Utrron'), 'Utrron ≈ ultron (1 letra a mais)');
  exigir(GrafiasUltron.aceita('Utrn'), 'Utrn ≈ utron (falta 1 letra em alvo de 5)');
  exigir(!GrafiasUltron.aceita('Utrm'), 'utrm tem 4 letras e não casa com utron');
  exigir(!GrafiasUltron.aceita('Utrxxon'), '2 letras erradas não casam');
  exigir(!GrafiasUltron.aceita('Ultrxxon'), '2 erros em ultron não casam');

  // Rejeições obrigatórias.
  for (final termo in const [
    'Jarvis',
    'JARVIS',
    'jarvis',
    'Javis',
    'ultravioleta',
    'luz ultravioleta',
    'elétrico',
    'eletrico',
    'Elétrica',
    'elétron',
    'eletron',
    'elétrons',
  ]) {
    exigir(!GrafiasUltron.aceita(termo), '"$termo" NÃO pode acordar o ULTRON');
  }
  exigir(!GrafiasUltron.aceita('Jarvis, ultron'),
      'frase com Jarvis é rejeitada mesmo com ultron junto');
  exigir(!GrafiasUltron.aceita('ligar o elétrico'),
      'frase com elétrico é rejeitada');
  exigir(!GrafiasUltron.aceita(''), 'texto vazio não acorda');
  exigir(!GrafiasUltron.aceita('   '), 'texto só com espaços não acorda');
  exigir(!GrafiasUltron.aceita('bom dia'), 'frase comum não acorda');
  exigir(!GrafiasUltron.aceita('oi tudo bem'), 'conversa não acorda');
  exigir(GrafiasUltron.grafiaDe('Jarvis') == null,
      'grafiaDe("Jarvis") devolve null');

  // Normalização.
  exigir(GrafiasUltron.normalizar('  ULTRÃO!  ') == 'ultrao',
      'normalizar tira acento, pontuação e espaços extras');
  exigir(GrafiasUltron.normalizar('Ultra   On') == 'ultra on',
      'normalizar colapsa espaços internos');

  if (falhas > 0) {
    print('\ngrafias_ultron: $falhas falha(s) em $rodados verificações.');
    throw StateError('grafias_ultron_test falhou');
  }
  print('OK: grafias_ultron — lista do ULTRON, tolerância de edição e '
      'rejeição de Jarvis/ultravioleta/elétrico/elétron ($rodados verificações).');
}
