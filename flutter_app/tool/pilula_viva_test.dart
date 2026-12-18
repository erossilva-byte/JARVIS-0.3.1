/// Teste do retrato vivo da pílula — Fase 5.
///
/// Roda com `dart run tool/pilula_viva_test.dart`; Dart puro, sem emulador.
/// Prende: a cor e o rótulo vêm da persona em vigor, a escuta vira estado sem
/// inventar, bateria desconhecida é `?`, a tela bloqueada esconde e só o que
/// mudou vale uma atualização.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/pilula_viva.dart';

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
  final momento = DateTime(2026, 12, 9, 14, 32);

  // ------------------------------------------------------- estado da escuta
  iguais(EstadoDoJarvis.ouvindo, PilulaViva.estadoDe('listening'),
      'escutando vira ouvindo');
  iguais(EstadoDoJarvis.pensando, PilulaViva.estadoDe('starting'),
      'iniciando vira pensando');
  iguais(EstadoDoJarvis.pensando, PilulaViva.estadoDe('stopping'),
      'encerrando vira pensando');
  iguais(EstadoDoJarvis.erro, PilulaViva.estadoDe('error'), 'falha vira erro');
  iguais(EstadoDoJarvis.erro, PilulaViva.estadoDe('unavailable'),
      'indisponível vira erro');
  iguais(EstadoDoJarvis.esperando, PilulaViva.estadoDe('idle'),
      'pronto vira esperando');
  iguais(EstadoDoJarvis.pausado, PilulaViva.estadoDe('unknown'),
      'não verificado não finge que está ouvindo');
  iguais(EstadoDoJarvis.pausado, PilulaViva.estadoDe('qualquer outra'),
      'fase desconhecida fica pausada');

  // ------------------------------------------------------------ modo JARVIS
  final jarvis = PilulaViva.montar(agora: momento, persona: Persona.jarvis);
  iguais(ModoDaIlha.jarvis, jarvis.modo, 'modo azul no JARVIS');
  iguais('JARVIS', jarvis.paraMapa()['rotuloModo'], 'rótulo do modo JARVIS');
  iguais(0xFF3E8FBF, jarvis.cor, 'a cor da pílula é a do JARVIS');
  iguais('14:32', jarvis.hora, 'a hora vem do relógio do aparelho');
  iguais('?', jarvis.bateriaTexto, 'bateria desconhecida é "?"');
  iguais('quieto', jarvis.audioTexto, 'sem áudio a pílula diz quieto');
  exigir(jarvis.visibilidade.visivel, 'tela normal mostra a pílula');
  iguais(EstadoDoJarvis.pausado, jarvis.jarvis,
      'sem fase informada não afirma escuta');

  // ------------------------------------------------------------ modo ULTRON
  final ultron = PilulaViva.montar(agora: momento, persona: Persona.ultron);
  iguais(ModoDaIlha.ultron, ultron.modo, 'modo vermelho no ULTRON');
  iguais('ULTRON', ultron.paraMapa()['rotuloModo'], 'rótulo do modo ULTRON');
  iguais(0xFFD92332, ultron.cor, 'a cor da pílula é a do ULTRON');
  iguais('ULTRON', PilulaViva.rotuloDoModo(Persona.ultron), 'rótulo público');

  // A persona em vigor manda quando ninguém passa persona.
  PersonaAtiva.reiniciarParaTeste();
  iguais(ModoDaIlha.jarvis, PilulaViva.montar(agora: momento).modo,
      'sem persona explícita, vale a ativa');
  PersonaAtiva.definir(Persona.ultron);
  iguais(ModoDaIlha.ultron, PilulaViva.montar(agora: momento).modo,
      'a pílula segue o modo ativo');
  PersonaAtiva.reiniciarParaTeste();

  // --------------------------------------------------------- fase e áudio
  final ouvindo = PilulaViva.montar(
      agora: momento, persona: Persona.jarvis, faseEscuta: 'listening');
  iguais(EstadoDoJarvis.ouvindo, ouvindo.jarvis, 'fase de escuta entra no retrato');
  exigir(ouvindo.pontoPulsando, 'escutando pulsa');

  final faixa = FaixaNaIlha(
    titulo: 'Humble',
    artista: 'Kendrick',
    posicao: const Duration(seconds: 12),
    duracao: const Duration(minutes: 3, seconds: 7),
  );
  final tocando = PilulaViva.montar(
    agora: momento,
    persona: Persona.jarvis,
    audio: EstadoDeAudio.tocando,
    faixa: faixa,
  );
  iguais('Humble — Kendrick', tocando.audioTexto, 'a faixa manda no áudio');
  iguais('0:12 / 3:07', tocando.paraMapa()['tempoDaFaixa'], 'tempo da faixa');

  // ------------------------------------------------------- visibilidade
  final bloqueada = PilulaViva.montar(agora: momento, telaBloqueada: true);
  exigir(!bloqueada.visibilidade.visivel, 'tela bloqueada esconde a pílula');
  iguais('tela_bloqueada', bloqueada.visibilidade.motivo,
      'o motivo da pílula escondida é dito');

  final discreta = PilulaViva.montar(agora: momento, modoDiscreto: true);
  iguais(0xFF8A9AA5, discreta.cor, 'discrição deixa a pílula em cinza');
  exigir(!discreta.pontoPulsando, 'discrição não pulsa');

  // ------------------------------------------------------ só o que mudou
  final base = PilulaViva.montar(agora: momento, persona: Persona.jarvis);
  exigir(PilulaViva.mudou(null, base), 'primeiro retrato sempre envia');
  exigir(!PilulaViva.mudou(base, PilulaViva.montar(
        agora: momento, persona: Persona.jarvis)), 'retrato igual não reenvia');
  exigir(PilulaViva.mudou(base, PilulaViva.montar(
        agora: momento, persona: Persona.ultron)), 'troca de persona reenvia');
  exigir(PilulaViva.mudou(base, PilulaViva.montar(
        agora: momento.add(const Duration(minutes: 1)), persona: Persona.jarvis)),
      'minuto novo reenvia a hora');
  exigir(PilulaViva.mudou(base, PilulaViva.montar(
        agora: momento, persona: Persona.jarvis, faseEscuta: 'error')),
      'estado novo reenvia');
  exigir(PilulaViva.mudou(base, PilulaViva.montar(
        agora: momento, persona: Persona.jarvis, bateria: 80)),
      'bateria nova reenvia');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('pílula viva com $falhas falha(s)');
  }
  print('OK: pílula viva — $verificacoes verificações (modo, escuta, áudio, '
      'visibilidade e o que muda).');
}
