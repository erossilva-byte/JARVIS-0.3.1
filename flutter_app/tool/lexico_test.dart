/// Teste do dicionário único de intenções (Fase 0 do roteiro).
///
/// Roda com `dart run tool/lexico_test.dart` — sem emulador, sem Flutter.
/// A tabela abaixo é o contrato do pedido do operador: as mesmas funções ditas
/// de vários modos precisam cair na mesma intenção, e conversa não pode virar
/// comando.
library;

// ignore_for_file: avoid_print

import 'dart:io';

import 'package:jarvis_nova/core/lexico.dart';

int falhas = 0;
int casos = 0;

void exigir(bool condicao, String mensagem) {
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

/// Frase e intenção esperada; `null` significa "não é comando".
const tabela = <(String, Intencao?)>[
  // ---- ligar: o pedido do operador, em todas as formas
  ('disque para a BIA', Intencao.ligar),
  ('disca para a Bia', Intencao.ligar),
  ('disque pra Bia', Intencao.ligar),
  ('ligue para a Bia', Intencao.ligar),
  ('liga para a Bia', Intencao.ligar),
  ('liga pra Bia', Intencao.ligar),
  ('ligue pra a Ana', Intencao.ligar),
  ('chama a Bia', Intencao.ligar),
  ('chama o meu pai', Intencao.ligar),
  ('chamar a Ana', Intencao.ligar),
  ('telefone para a Ana', Intencao.ligar),
  ('telefonar para o Murilo', Intencao.ligar),
  ('faz uma chamada para a Ana', Intencao.ligar),
  ('ligar no celular da Ana', Intencao.ligar),
  ('ligue para a Ana agora', Intencao.ligar),
  // ---- encerrar ligação
  ('desliga a ligação', Intencao.encerrarLigacao),
  ('encerra a chamada', Intencao.encerrarLigacao),
  ('encerrar a ligação', Intencao.encerrarLigacao),
  ('termina a ligação', Intencao.encerrarLigacao),
  ('corta a ligação', Intencao.encerrarLigacao),
  ('para a ligação', Intencao.encerrarLigacao),
  // ---- música: pausar
  ('pausa a música', Intencao.musicaPausar),
  ('pause a música', Intencao.musicaPausar),
  ('pausar a música', Intencao.musicaPausar),
  ('interrompa a música', Intencao.musicaPausar),
  ('interrompe a música', Intencao.musicaPausar),
  ('interromper a música', Intencao.musicaPausar),
  ('para a música', Intencao.musicaPausar),
  ('pare a música', Intencao.musicaPausar),
  ('parar a música', Intencao.musicaPausar),
  ('silencia a música', Intencao.musicaPausar),
  ('pausa o som', Intencao.musicaPausar),
  ('pausa o spotify', Intencao.musicaPausar),
  ('pausa', Intencao.musicaPausar),
  ('pause', Intencao.musicaPausar),
  // ---- música: continuar
  ('retome a música', Intencao.musicaContinuar),
  ('retoma a música', Intencao.musicaContinuar),
  ('retomar a música', Intencao.musicaContinuar),
  ('continue a música', Intencao.musicaContinuar),
  ('continua a música', Intencao.musicaContinuar),
  ('continuar a música', Intencao.musicaContinuar),
  ('volta a tocar', Intencao.musicaContinuar),
  ('segue a música', Intencao.musicaContinuar),
  ('despausa', Intencao.musicaContinuar),
  ('despause a música', Intencao.musicaContinuar),
  ('da play', Intencao.musicaContinuar),
  ('dar play', Intencao.musicaContinuar),
  ('retoma o som', Intencao.musicaContinuar),
  ('toca de novo', Intencao.musicaContinuar),
  // ---- música: próxima e anterior
  ('próxima música', Intencao.musicaProxima),
  ('proxima faixa', Intencao.musicaProxima),
  ('pula a música', Intencao.musicaProxima),
  ('pula essa', Intencao.musicaProxima),
  ('passa a música', Intencao.musicaProxima),
  ('avança a música', Intencao.musicaProxima),
  ('pula', Intencao.musicaProxima),
  ('outra música', Intencao.musicaProxima),
  ('música anterior', Intencao.musicaAnterior),
  ('faixa anterior', Intencao.musicaAnterior),
  ('volta a música', Intencao.musicaAnterior),
  ('volta uma música', Intencao.musicaAnterior),
  ('retrocede', Intencao.musicaAnterior),
  ('volta para o começo', Intencao.musicaAnterior),
  // ---- música: tocar
  ('toca Legião Urbana', Intencao.musicaTocar),
  ('toca a música', Intencao.musicaTocar),
  ('tocar Legião Urbana', Intencao.musicaTocar),
  ('coloca a música', Intencao.musicaTocar),
  ('coloque Raul Seixas', Intencao.musicaTocar),
  ('bota um som', Intencao.musicaTocar),
  ('toca no spotify', Intencao.musicaTocar),
  ('quero ouvir Legião', Intencao.musicaTocar),
  ('reproduz a faixa', Intencao.musicaTocar),
  ('toca a faixa', Intencao.musicaTocar),
  // ---- mensagem
  ('manda uma mensagem para a Ana', Intencao.mensagem),
  ('mande uma mensagem para a Ana', Intencao.mensagem),
  ('mandar mensagem para o Murilo', Intencao.mensagem),
  ('envia uma mensagem para a Ana', Intencao.mensagem),
  ('envie mensagem para a Ana', Intencao.mensagem),
  ('escreve para a Ana', Intencao.mensagem),
  ('escreva para o Murilo', Intencao.mensagem),
  ('manda um zap para a Ana', Intencao.mensagem),
  ('manda no whatsapp para a Ana', Intencao.mensagem),
  ('manda mensagem para a Ana dizendo que chego às 9', Intencao.mensagem),
  ('manda', Intencao.mensagem),
  ('envia', Intencao.mensagem),
  // ---- responder notificação
  ('responde a notificação', Intencao.responderNotificacao),
  ('responder a notificação', Intencao.responderNotificacao),
  ('responde a mensagem', Intencao.responderNotificacao),
  ('responde a última', Intencao.responderNotificacao),
  ('responde no whatsapp', Intencao.responderNotificacao),
  ('responde ela', Intencao.responderNotificacao),
  // ---- rota
  ('faça a rota para um local', Intencao.rota),
  ('rota para a rua das flores', Intencao.rota),
  ('rota até o trabalho', Intencao.rota),
  ('navega para a rua das flores', Intencao.rota),
  ('navegar até o centro', Intencao.rota),
  ('me leva para o trabalho', Intencao.rota),
  ('leva me para casa', Intencao.rota),
  ('como chego na rua das flores', Intencao.rota),
  ('caminho até o centro', Intencao.rota),
  ('vai até o mercado', Intencao.rota),
  ('trajeto até o trabalho', Intencao.rota),
  // ---- abrir app
  ('abre o WhatsApp', Intencao.abrirApp),
  ('abra o WhatsApp', Intencao.abrirApp),
  ('abrir o Instagram', Intencao.abrirApp),
  ('abre o YouTube', Intencao.abrirApp),
  ('abre o YouTube e pesquisa gatos', Intencao.abrirApp),
  ('abre o app da câmera', Intencao.abrirApp),
  ('iniciar o Spotify', Intencao.abrirApp),
  ('executar o Gmail', Intencao.abrirApp),
  ('entrar em ajustes', Intencao.abrirApp),
  ('vai para o Instagram', Intencao.abrirApp),
  ('mostra o WhatsApp', Intencao.abrirApp),
  // ---- lanterna
  ('lanterna', Intencao.lanterna),
  ('liga a lanterna', Intencao.lanterna),
  ('ligue a lanterna', Intencao.lanterna),
  ('ligar a lanterna', Intencao.lanterna),
  ('acende a lanterna', Intencao.lanterna),
  ('acender a lanterna', Intencao.lanterna),
  ('desliga a lanterna', Intencao.lanterna),
  ('apaga a lanterna', Intencao.lanterna),
  ('luz do celular', Intencao.lanterna),
  ('flash', Intencao.lanterna),
  ('pisca a lanterna', Intencao.lanterna),
  // ---- volume
  ('volume', Intencao.volume),
  ('volume 50', Intencao.volume),
  ('aumenta o volume', Intencao.volume),
  ('aumentar o volume', Intencao.volume),
  ('sobe o volume', Intencao.volume),
  ('diminui o volume', Intencao.volume),
  ('abaixa o volume', Intencao.volume),
  ('baixa o volume', Intencao.volume),
  ('silencia', Intencao.volume),
  ('mudo', Intencao.volume),
  ('mutar', Intencao.volume),
  ('volume no máximo', Intencao.volume),
  // ---- alarme
  ('alarme', Intencao.alarme),
  ('alarme para 7:30', Intencao.alarme),
  ('despertador', Intencao.alarme),
  ('me acorda às 6', Intencao.alarme),
  ('cria um alarme para 7 e meia', Intencao.alarme),
  ('coloca um alarme para as 8', Intencao.alarme),
  ('marca um alarme', Intencao.alarme),
  ('me lembra às 15', Intencao.alarme),
  // ---- tela
  ('lê a tela', Intencao.lerTela),
  ('ler a tela', Intencao.lerTela),
  ('leia a tela', Intencao.lerTela),
  ('descreve a tela', Intencao.lerTela),
  ('o que tem na tela', Intencao.lerTela),
  ('o que posso tocar aqui', Intencao.lerTela),
  ('quais botões tem aqui', Intencao.lerTela),
  ('mostra a tela', Intencao.lerTela),
  ('toca em Enviar', Intencao.tocarElemento),
  ('tocar em Enviar', Intencao.tocarElemento),
  ('toque em Enviar', Intencao.tocarElemento),
  ('toque no botão enviar', Intencao.tocarElemento),
  ('clica em Enviar', Intencao.tocarElemento),
  ('clique em Enviar', Intencao.tocarElemento),
  ('aperta o play', Intencao.tocarElemento),
  ('digita olá', Intencao.digitar),
  ('digite o texto', Intencao.digitar),
  ('escreve no campo', Intencao.digitar),
  ('preenche o campo', Intencao.digitar),
  ('cola o texto', Intencao.digitar),
  ('rola a tela', Intencao.rolarTela),
  ('rola para baixo', Intencao.rolarTela),
  ('rola para cima', Intencao.rolarTela),
  ('desce a tela', Intencao.rolarTela),
  ('sobe a tela', Intencao.rolarTela),
  ('passa para baixo', Intencao.rolarTela),
  // ---- parar
  ('para tudo', Intencao.parar),
  ('parar tudo', Intencao.parar),
  ('cancela', Intencao.parar),
  ('cancele', Intencao.parar),
  ('chega', Intencao.parar),
  ('para a automação', Intencao.parar),
  ('cancela a automação', Intencao.parar),
  ('aborta', Intencao.parar),
  // ---- mais formas do dia a dia (fecham as 200 frases do aceite)
  ('liga no celular da Ana', Intencao.ligar),
  ('ligar no celular', Intencao.ligar),
  ('encerrar a chamada', Intencao.encerrarLigacao),
  ('desliga a chamada', Intencao.encerrarLigacao),
  ('mutar a música', Intencao.musicaPausar),
  ('para o som', Intencao.musicaPausar),
  ('continua a tocar', Intencao.musicaContinuar),
  ('voltar a tocar', Intencao.musicaContinuar),
  ('avança a música', Intencao.musicaProxima),
  ('pular a música', Intencao.musicaProxima),
  ('volta a faixa', Intencao.musicaAnterior),
  ('mande mensagem', Intencao.mensagem),
  ('envia mensagem', Intencao.mensagem),
  ('responder a última', Intencao.responderNotificacao),
  ('navegue até o centro', Intencao.rota),
  ('ir até o trabalho', Intencao.rota),
  ('abre o Instagram', Intencao.abrirApp),
  ('acende a lanterna', Intencao.lanterna),
  ('volume 30', Intencao.volume),
  ('alarme 7:30', Intencao.alarme),
  ('lê o que está na tela', Intencao.lerTela),
  ('aperte o play', Intencao.tocarElemento),
  ('rolar a tela', Intencao.rolarTela),
  ('pare tudo', Intencao.parar),
  ('para com isso', Intencao.parar),
  ('me lembra de comprar pão', Intencao.alarme),
  ('toca Raul', Intencao.musicaTocar),
  // ---- conversa: nunca vira comando
  ('como ligo a lanterna?', null),
  ('por que a lua é branca?', null),
  ('qual a previsão do tempo?', null),
  ('quando é o próximo feriado?', null),
  ('quem descobriu o brasil?', null),
  ('onde fica a rua das flores?', null),
  ('obrigado', null),
  ('bom dia', null),
  ('o que você acha de jazz?', null),
  ('me explica a diferença entre watt e volt', null),
  ('', null),
  ('   ', null),
];

void main() {
  for (final (frase, esperada) in tabela) {
    casos++;
    final achado = ReconhecedorDeIntencao.reconhecer(frase);
    final obtida = achado?.intencao;
    exigir(
      obtida == esperada,
      '«$frase» caiu em ${obtida?.name ?? 'nada'}, esperado '
      '${esperada?.name ?? 'nada'}',
    );
  }

  // O mesmo pedido, escrito de vários modos, tem de dar o mesmo destino.
  const variantesDeLigar = [
    'disque para a Bia',
    'ligue para a Bia',
    'liga pra Bia',
    'chama a Bia',
    'telefone para a Bia',
  ];
  final destinos = <String>{};
  for (final frase in variantesDeLigar) {
    final achado = ReconhecedorDeIntencao.reconhecer(frase);
    exigir(achado?.intencao == Intencao.ligar, '«$frase» não é ligação');
    exigir(
      achado?.argumento == 'bia',
      '«$frase» deveria apontar para "bia", veio "${achado?.argumento}"',
    );
    destinos.add(achado?.argumento ?? '');
  }
  exigir(destinos.length == 1,
      'as formas de ligar chegaram a destinos diferentes: $destinos');

  // Uma voz por turno não pode custar o argumento: a faixa continua na frase.
  final faixa = ReconhecedorDeIntencao.reconhecer('toca Legião Urbana');
  exigir(faixa?.argumento == 'legiao urbana',
      'a faixa perdida no argumento: "${faixa?.argumento}"');

  // O dicionário tem de continuar grande: encolher a tabela é regressão.
  exigir(casos >= 200, 'a tabela de frases do aceite tem $casos, faltam 200');
  exigir(Lexico.totalDeFormas >= 180,
      'o dicionário encolheu: ${Lexico.totalDeFormas} formas');
  exigir(Lexico.intencoesComVerbo.length == Intencao.values.length,
      'há intenção sem verbo: ${Intencao.values.length - Lexico.intencoesComVerbo.length}');
  for (final intencao in Intencao.values) {
    exigir(Lexico.formasDe(intencao).length >= 8,
        '${rotuloDaIntencao(intencao)} tem menos de oito formas');
  }

  // Normalização: contração e acento não podem separar a mesma frase.
  exigir(Lexico.normalizarFala('Liga  PRA  Bía!') == 'liga para bia',
      'normalização inesperada: "${Lexico.normalizarFala('Liga  PRA  Bía!')}"');
  exigir(Lexico.normalizarFala('TOCA MÚSICA.') == 'toca musica',
      'ponto final não foi removido');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $casos casos.');
    exit(1);
  }
  print('OK: léxico — $casos casos, ${Lexico.totalDeFormas} formas, '
      '${Lexico.intencoesComVerbo.length} intenções.');
}
