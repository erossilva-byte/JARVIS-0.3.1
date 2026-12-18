/// Teste do portão tático das ações do aparelho — bloco 173.
///
/// Roda com `dart run tool/portao_tatico_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/comandos_android.dart';
import 'package:jarvis_nova/core/lexico.dart';
import 'package:jarvis_nova/core/midia_voz.dart';
import 'package:jarvis_nova/core/modo_tatico.dart';
import 'package:jarvis_nova/core/portao_tatico.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void liberado(String? frase, String mensagem) =>
    exigir(frase == null, '$mensagem (recusou: $frase)');

void recusado(String? frase, String termo, String mensagem) {
  exigir(frase != null && frase.contains(termo),
      '$mensagem (frase: $frase)');
}

ComandoAndroid lanterna() => const ComandoLanterna(true);

void main() {
  const todos = [
    GrupoDeFerramentas.conversa,
    GrupoDeFerramentas.comunicacao,
    GrupoDeFerramentas.aparelho,
    GrupoDeFerramentas.pessoas,
    GrupoDeFerramentas.arquivos,
    GrupoDeFerramentas.engenharia,
    GrupoDeFerramentas.programacao,
    GrupoDeFerramentas.memoria,
    GrupoDeFerramentas.midia,
    GrupoDeFerramentas.tarefas,
    GrupoDeFerramentas.palco,
    GrupoDeFerramentas.sistema,
  ];

  // ------------------------------------------------------------ modo Livre
  ModoTaticoAtivo.reiniciarParaTeste();
  exigir(ModoTaticoAtivo.modo == ModoTatico.livre, 'o padrão é o modo Livre');
  liberado(PortaoTatico.daLigacao(), 'Livre liga');
  liberado(PortaoTatico.daMensagem(), 'Livre manda mensagem');
  liberado(PortaoTatico.daRota(), 'Livre traça rota');
  liberado(PortaoTatico.daMusica(), 'Livre toca música');
  liberado(PortaoTatico.daMidia(TipoDeMidia.estado), 'Livre lê a mídia');
  liberado(PortaoTatico.doNucleo(), 'Livre mexe no núcleo');
  liberado(PortaoTatico.doComando(lanterna()), 'Livre liga a lanterna');
  exigir(ModoTatico.livre.grupos.length == todos.length,
      'o modo Livre libera todos os grupos');

  // -------------------------------------------------------- modo Engenharia
  ModoTaticoAtivo.definir(ModoTatico.engenharia);
  recusado(PortaoTatico.daLigacao(), 'Engenharia', 'Engenharia recusa ligação');
  recusado(PortaoTatico.daLigacao(), 'ligações e mensagens',
      'a recusa nomeia o grupo comunicação');
  recusado(PortaoTatico.daMensagem(), 'Engenharia',
      'Engenharia recusa mensagem');
  recusado(PortaoTatico.daMusica(), 'Engenharia',
      'Engenharia recusa música');
  recusado(PortaoTatico.daMusica(), 'música e áudio',
      'a recusa da música nomeia o grupo');
  recusado(PortaoTatico.daMidia(TipoDeMidia.playlist), 'tocar uma playlist',
      'a recusa diz qual ação de mídia foi pedida');
  liberado(PortaoTatico.daRota(), 'Engenharia traça rota (grupo aparelho)');
  liberado(PortaoTatico.doComando(lanterna()),
      'Engenharia liga a lanterna (grupo aparelho)');
  liberado(PortaoTatico.doNucleo(), 'Engenharia mexe no núcleo');

  // ----------------------------------------------------------- modo Estudos
  ModoTaticoAtivo.definir(ModoTatico.estudos);
  recusado(PortaoTatico.daRota(), 'Estudos', 'Estudos recusa rota');
  recusado(PortaoTatico.daRota(), 'aparelho e tela',
      'a recusa da rota nomeia o grupo aparelho');
  recusado(PortaoTatico.doNucleo(), 'Estudos', 'Estudos recusa o núcleo');
  recusado(PortaoTatico.daMensagem(), 'ligações e mensagens',
      'Estudos recusa mensagem pelo grupo comunicação');
  recusado(PortaoTatico.daMusica(), 'música e áudio',
      'Estudos recusa música');
  recusado(PortaoTatico.daMidia(TipoDeMidia.estado), 'ver o que está tocando',
      'Estudos recusa ler a mídia com o rótulo certo');

  // ------------------------------------------------------------- modo Casa
  ModoTaticoAtivo.definir(ModoTatico.casa);
  liberado(PortaoTatico.daLigacao(), 'Casa liga');
  liberado(PortaoTatico.daMensagem(), 'Casa manda mensagem');
  liberado(PortaoTatico.daMusica(), 'Casa toca música');
  liberado(PortaoTatico.daMidia(TipoDeMidia.enfileirar), 'Casa enfileira');
  liberado(PortaoTatico.doComando(lanterna()), 'Casa liga a lanterna');
  liberado(PortaoTatico.daRota(), 'Casa traça rota: aparelho está liberado');

  // --------------------------------------------------- cada comando Android
  ModoTaticoAtivo.definir(ModoTatico.estudos);
  recusado(PortaoTatico.doComando(const ComandoLanterna(false)),
      'lanterna', 'a recusa da lanterna diz o que era');
  recusado(PortaoTatico.doComando(const ComandoVolume(percentual: 50)),
      'volume', 'a recusa do volume diz o que era');
  recusado(PortaoTatico.doComando(const ComandoAbrirApp('whatsapp')),
      'abrir outro app', 'a recusa de abrir app diz o que era');
  recusado(PortaoTatico.doComando(const ComandoAlarme(7, 30)),
      'alarme', 'a recusa do alarme diz o que era');
  recusado(PortaoTatico.doComando(const ComandoLocalizacao()),
      'localização', 'a recusa da localização diz o que era');

  // -------------------------------------------- frases e volta ao normal
  final frase = PortaoTatico.daLigacao()!;
  exigir(frase.contains('Troque para o modo Livre'),
      'toda recusa diz como liberar');
  exigir(!frase.contains('null'), 'a frase não vaza valor nulo');

  ModoTaticoAtivo.reiniciarParaTeste();
  liberado(PortaoTatico.daLigacao(), 'voltar ao Livre libera de novo');
  exigir(ModoTaticoAtivo.permiteIntencao(Intencao.ligar),
      'o modo Livre volta a permitir a intenção');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('portão tático com $falhas falha(s)');
  }
  print('OK: portão tático — $verificacoes verificações '
      '(modos, ações, comandos e frases).');
}
