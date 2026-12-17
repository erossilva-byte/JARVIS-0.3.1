/// Teste do modo confiante do toque na tela — bloco 175.
///
/// Roda com `dart run tool/modo_confiante_test.dart`; Dart puro, sem aparelho.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/modo_confiante.dart';
import 'package:jarvis_nova/core/tela_assistida.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

TelaVista vista(
  String pacote, {
  List<String> botoes = const ['Abrir', 'Enviar'],
  List<String> textos = const ['Conversa', 'Abrir', 'Enviar'],
}) {
  return TelaVista(
    pacote: pacote,
    titulo: textos.isEmpty ? '' : textos.first,
    impressao: '0000ab12',
    textos: textos,
    acoes: [
      for (final botao in botoes)
        AcaoNaTela(alvo: botao, destrutiva: riscoDaAcao(botao).isNotEmpty),
    ],
    quantidade: textos.length,
    limitada: false,
  );
}

void main() {
  const ligado = ModoConfiante(ligado: true);
  const desligado = ModoConfiante(ligado: false);

  // ------------------------------------------------------------- a lista
  exigir(nomeDoApp('com.whatsapp') == 'WhatsApp', 'WhatsApp tem nome');
  exigir(nomeDoApp('com.google.android.apps.maps') == 'Maps', 'Maps tem nome');
  exigir(nomeDoApp('com.waze') == 'Waze', 'Waze tem nome');
  exigir(nomeDoApp('com.spotify.music') == 'Spotify', 'Spotify tem nome');
  exigir(nomeDoApp('com.example.desconhecido').isEmpty,
      'app fora da lista não tem nome');
  exigir(nomeDoApp(' Com.WhatsApp ').isNotEmpty,
      'o nome do app não depende de caixa nem de espaço');
  exigir(appsConhecidos.contains('com.whatsapp'), 'WhatsApp está na lista');
  exigir(appsConhecidos.contains('com.android.settings'),
      'Ajustes está na lista');
  exigir(!appsConhecidos.contains('com.example.desconhecido'),
      'app desconhecido fica fora da lista');
  exigir(appsConhecidos.every((p) => nomeDoApp(p).isNotEmpty),
      'todo pacote da lista tem nome para falar');

  // --------------------------------------------------- desligado pergunta
  exigir(
      desligado.decidir(tela: vista('com.whatsapp'), alvo: 'Abrir') ==
          DecisaoDoToque.perguntar,
      'desligado, mesmo o toque de navegação pergunta');
  exigir(
      desligado.motivoDaPergunta(tela: vista('com.whatsapp'), alvo: 'Abrir')
          .contains('desligado'),
      'o motivo diz que o modo está desligado');

  // ------------------------------------------- ligado e app conhecido toca
  exigir(
      ligado.decidir(tela: vista('com.whatsapp'), alvo: 'Abrir') ==
          DecisaoDoToque.executar,
      'WhatsApp com Abrir sai sem pergunta');
  exigir(
      ligado.decidir(tela: vista('com.spotify.music', botoes: ['Próxima']),
              alvo: 'Próxima') ==
          DecisaoDoToque.executar,
      'Spotify com Próxima sai sem pergunta');
  exigir(
      ligado.decidir(tela: vista('com.google.android.apps.maps'), alvo: 'abrir') ==
          DecisaoDoToque.executar,
      'o alvo não depende de caixa');
  exigir(
      ligado.decidir(tela: vista('com.whatsapp'), alvo: ' Abrir ') ==
          DecisaoDoToque.executar,
      'o espaço em volta do alvo não atrapalha');
  exigir(
      ligado.motivoDaPergunta(tela: vista('com.whatsapp'), alvo: 'Abrir')
          .isEmpty,
      'quando vai executar, o motivo da pergunta é vazio');

  // --------------------------------------------------- risco continua perguntando
  for (final risco in ['Enviar', 'Apagar', 'Pagar', 'Ligar', 'Confirmar']) {
    exigir(
        ligado.decidir(tela: vista('com.whatsapp'), alvo: risco) ==
            DecisaoDoToque.perguntar,
        '«$risco» tem risco e continua perguntando');
  }
  final motivoRisco =
      ligado.motivoDaPergunta(tela: vista('com.whatsapp'), alvo: 'Pagar');
  exigir(motivoRisco.contains('risco'),
      'o motivo do alvo arriscado fala de risco');

  // ------------------------------------------------------- recusas do modo
  exigir(
      ligado.decidir(tela: null, alvo: 'Abrir') == DecisaoDoToque.perguntar,
      'sem leitura da tela, pergunta');
  exigir(
      ligado
              .motivoDaPergunta(tela: null, alvo: 'Abrir')
              .contains('ler a tela'),
      'sem leitura, o motivo diz que não conseguiu ler');
  exigir(
      ligado.decidir(
              tela: vista('com.whatsapp', textos: const []), alvo: 'Abrir') ==
          DecisaoDoToque.perguntar,
      'tela protegida pergunta');
  exigir(
      ligado.decidir(tela: vista('com.example.outro'), alvo: 'Abrir') ==
          DecisaoDoToque.perguntar,
      'app desconhecido pergunta');
  exigir(
      ligado
              .motivoDaPergunta(tela: vista('com.example.outro'), alvo: 'Abrir')
              .contains('conhecidos'),
      'app desconhecido é explicado pelo motivo');
  exigir(
      ligado.decidir(tela: vista('com.whatsapp'), alvo: 'Compartilhar') ==
          DecisaoDoToque.perguntar,
      'botão fora da tela lida pergunta');
  exigir(
      ligado.decidir(tela: vista('com.whatsapp'), alvo: '   ') ==
          DecisaoDoToque.perguntar,
      'alvo vazio pergunta');
  exigir(
      ligado.decidir(
              tela: vista('com.whatsapp'), alvo: 'Abrir', consentido: false) ==
          DecisaoDoToque.perguntar,
      'sem consentimento, o modo confiante não age');
  exigir(
      ligado
              .motivoDaPergunta(
                  tela: vista('com.whatsapp'), alvo: 'Abrir', consentido: false)
              .contains('não está autorizada'),
      'sem consentimento, o motivo diz que falta autorização');
  exigir(
      ligado.decidir(tela: vista('com.whatsapp'), alvo: 'Enviar') ==
          DecisaoDoToque.perguntar,
      'o modo não executa um botão arriscado só porque o app é conhecido');

  // ------------------------------------------------------------- o relato
  final valeu =
      ligado.relato(alvo: 'Abrir', pacote: 'com.whatsapp', mudou: true);
  exigir(valeu.contains('Toquei em "Abrir"'), 'o relato diz o que tocou');
  exigir(valeu.contains('WhatsApp'), 'o relato nomeia o app');
  exigir(valeu.contains('valeu'), 'com a tela mudada, o relato diz que valeu');
  exigir(valeu.contains('Não perguntei'),
      'o relato explica por que não perguntou');

  final semEfeito =
      ligado.relato(alvo: 'Abrir', pacote: 'com.whatsapp', mudou: false);
  exigir(semEfeito.contains('não mudou'), 'sem mudança, o relato diz isso');
  exigir(semEfeito.contains('não posso dizer'),
      'sem mudança, o relato não afirma sucesso');
  exigir(!semEfeito.contains('valeu'),
      'sem mudança, o relato não usa a palavra sucesso');

  final semNome =
      ligado.relato(alvo: 'Abrir', pacote: 'com.example.outro', mudou: true);
  exigir(semNome.contains('na tela'), 'sem nome, o relato fala da tela');
  exigir(!semNome.contains('no com.example.outro'),
      'o relato não mostra o pacote cru como se fosse nome');

  print(verificacoes == 0
      ? 'nada verificado'
      : '$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) {
    throw StateError('modo confiante: $falhas falha(s)');
  }
}
