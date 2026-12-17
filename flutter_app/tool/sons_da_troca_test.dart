// Teste puro do Bloco 190 — sons do takeover por persona.
//
// Roda sem Flutter: `dart run --enable-asserts tool/sons_da_troca_test.dart`.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/sons_da_troca.dart';
import 'package:jarvis_nova/core/troca_persona.dart';

int verificacoes = 0;
int falhas = 0;

void exigir(bool condicao, String motivo) {
  verificacoes++;
  if (!condicao) {
    falhas++;
    print('FALHA: $motivo');
  }
}

void main() {
  // Lista fechada dos três arquivos empacotados.
  exigir(SonsDaTroca.disponiveis.length == 3, 'três sons empacotados');
  exigir(SonsDaTroca.arquivoDisponivel('sfx_mode_switch.wav'),
      'troca de modo é conhecida');
  exigir(SonsDaTroca.arquivoDisponivel('sfx_jarvis_takeover.wav'),
      'entrada do ULTRON é conhecida');
  exigir(SonsDaTroca.arquivoDisponivel('sfx_jarvis_retake.wav'),
      'retomada do JARVIS é conhecida');
  exigir(!SonsDaTroca.arquivoDisponivel('sfx_outro.wav'),
      'arquivo fora da lista não é aceito');
  exigir(!SonsDaTroca.arquivoDisponivel('../sfx_mode_switch.wav'),
      'caminho com .. não é aceito');
  exigir(!SonsDaTroca.arquivoDisponivel(''),
      'nome vazio não é aceito');

  // O plano agora marca todos os sons das duas personas como disponíveis.
  final paraUltron = PlanoDeTroca.entre(Persona.jarvis, Persona.ultron);
  exigir(paraUltron.sons.length == 2, 'plano para ULTRON tem dois sons');
  exigir(paraUltron.sons.every((s) => s.disponivel),
      'os sons do ULTRON estão disponíveis');
  // Ordem de toque: troca de modo primeiro, som da persona depois.
  final ordemUltron = SonsDaTroca.emOrdem(paraUltron);
  exigir(ordemUltron.length == 2, 'ULTRON: dois sons para tocar');
  exigir(ordemUltron.first == 'sfx_mode_switch.wav',
      'ULTRON: a troca de modo toca primeiro');
  exigir(ordemUltron.last == 'sfx_jarvis_takeover.wav',
      'ULTRON: o som de entrada toca depois');

  final paraJarvis = PlanoDeTroca.entre(Persona.ultron, Persona.jarvis);
  exigir(paraJarvis.sons.every((s) => s.disponivel),
      'os sons do JARVIS estão disponíveis');
  final ordemJarvis = SonsDaTroca.emOrdem(paraJarvis);
  exigir(ordemJarvis.length == 2, 'JARVIS: dois sons para tocar');
  exigir(ordemJarvis.first == 'sfx_mode_switch.wav',
      'JARVIS: a troca de modo toca primeiro');
  exigir(ordemJarvis.last == 'sfx_jarvis_retake.wav',
      'JARVIS: o som de retomada toca depois');

  // Plano sem sons ou com sons indisponíveis não toca nada.
  const semSons = PlanoDeTroca(
    de: Persona.jarvis,
    para: Persona.ultron,
    linha: '',
    duracao: PlanoDeTroca.duracaoPadrao,
    sons: [],
    origem: OrigemDaTroca.voz,
  );
  exigir(SonsDaTroca.emOrdem(semSons).isEmpty,
      'plano sem sons não toca nada');

  const indisponivel = PlanoDeTroca(
    de: Persona.jarvis,
    para: Persona.jarvis,
    linha: '',
    duracao: PlanoDeTroca.duracaoPadrao,
    sons: [
      SomDaTroca(arquivo: 'sfx_mode_switch.wav', disponivel: false),
      SomDaTroca(arquivo: 'sfx_fora.wav', disponivel: true),
    ],
    origem: OrigemDaTroca.voz,
  );
  exigir(SonsDaTroca.emOrdem(indisponivel).isEmpty,
      'som marcado indisponível ou fora da lista não toca');

  // Um só som disponível sai só ele, sem inventar o outro.
  const umSo = PlanoDeTroca(
    de: Persona.jarvis,
    para: Persona.ultron,
    linha: '',
    duracao: PlanoDeTroca.duracaoPadrao,
    sons: [
      SomDaTroca(arquivo: 'sfx_jarvis_takeover.wav', disponivel: true),
    ],
    origem: OrigemDaTroca.voz,
  );
  final ordemUm = SonsDaTroca.emOrdem(umSo);
  exigir(ordemUm.length == 1 && ordemUm.first == 'sfx_jarvis_takeover.wav',
      'um só som disponível sai só ele');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) throw StateError('$falhas falha(s) no teste puro');
}
