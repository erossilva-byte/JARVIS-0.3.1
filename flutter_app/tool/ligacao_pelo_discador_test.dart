/// Teste da ligação que cai no discador — bloco 182 (roteiro, item 4.2).
///
/// Roda com `dart run tool/ligacao_pelo_discador_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/ligacao_pelo_discador.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

ResultadoAparelho resposta({
  bool ok = true,
  String? situacao,
  String mensagem = 'Discando para Bia (11999998888).',
}) =>
    ResultadoAparelho(
      ok: ok,
      mensagem: mensagem,
      detalhes: {
        'ok': ok,
        if (situacao != null) 'situacao': situacao,
      },
    );

void main() {
  // -------------------------------------------------- leitura da situação
  final esperado = <String, SituacaoDaLigacao>{
    'discou': SituacaoDaLigacao.discou,
    'discador': SituacaoDaLigacao.discador,
    'sem_discador': SituacaoDaLigacao.discadorIndisponivel,
    'recusada': SituacaoDaLigacao.recusaDoAndroid,
  };
  esperado.forEach((chave, situacao) {
    exigir(
      situacaoDaLigacao(resposta(ok: chave == 'discou', situacao: chave)) ==
          situacao,
      'situação «$chave» deveria virar ${situacao.name}',
    );
  });

  exigir(
    situacaoDaLigacao(resposta(situacao: '  DISCou ')) ==
        SituacaoDaLigacao.discou,
    'situação com espaço e maiúscula é lida',
  );
  exigir(
    situacaoDaLigacao(resposta(situacao: 'qualquer_outra')) ==
        SituacaoDaLigacao.desconhecida,
    'situação desconhecida não vira sucesso',
  );
  exigir(
    situacaoDaLigacao(resposta()) == SituacaoDaLigacao.discou,
    'Android antigo com ok verdadeiro continua discando',
  );
  exigir(
    situacaoDaLigacao(resposta(ok: false)) ==
        SituacaoDaLigacao.recusaDoAndroid,
    'ok falso sem situação é a recusa do Android',
  );
  exigir(
    situacaoDaLigacao(resposta(ok: false, situacao: 'discador')) ==
        SituacaoDaLigacao.discador,
    'discador vale mesmo com ok falso',
  );
  exigir(
    situacaoDaLigacao(resposta(ok: false, situacao: 'sem_discador')) ==
        SituacaoDaLigacao.discadorIndisponivel,
    'sem discador vale com ok falso',
  );

  // -------------------------------------------------- o que confirma a ligação
  for (final situacao in SituacaoDaLigacao.values) {
    final confirmada = situacao == SituacaoDaLigacao.discou;
    exigir(
      ligacaoConfirmada(situacao) == confirmada,
      'ligacaoConfirmada(${situacao.name}) deveria ser $confirmada',
    );
  }
  exigir(ligacaoConfirmada(SituacaoDaLigacao.discou),
      'discou é a única que confirma');
  exigir(!ligacaoConfirmada(SituacaoDaLigacao.discador),
      'só abrir o discador não confirma a ligação');
  exigir(!ligacaoConfirmada(SituacaoDaLigacao.discadorIndisponivel),
      'discador que não abriu não confirma');
  exigir(!ligacaoConfirmada(SituacaoDaLigacao.recusaDoAndroid),
      'recusa do Android não confirma');
  exigir(!ligacaoConfirmada(SituacaoDaLigacao.desconhecida),
      'situação desconhecida não confirma');

  // -------------------------------------------------- explicações e dicas
  for (final situacao in SituacaoDaLigacao.values) {
    final explicacao = explicacaoDaLigacao(situacao);
    exigir(explicacao.trim().isNotEmpty,
        '${situacao.name} precisa de explicação');
    exigir(!explicacao.endsWith('.'),
        '${situacao.name}: explicação entra no meio da frase, sem ponto final');
  }
  exigir(
    explicacaoDaLigacao(SituacaoDaLigacao.discador).contains('discador'),
    'discador diz que só o discador abriu',
  );
  exigir(
    explicacaoDaLigacao(SituacaoDaLigacao.discador).contains('negada'),
    'discador diz que a permissão foi negada',
  );
  exigir(
    explicacaoDaLigacao(SituacaoDaLigacao.discadorIndisponivel)
        .contains('não abriu'),
    'sem discador diz que o discador não abriu',
  );
  exigir(
    explicacaoDaLigacao(SituacaoDaLigacao.desconhecida)
        .contains('não confirmou'),
    'desconhecida diz que o Android não confirmou',
  );

  for (final situacao in const [
    SituacaoDaLigacao.discador,
    SituacaoDaLigacao.discadorIndisponivel,
    SituacaoDaLigacao.desconhecida,
  ]) {
    exigir(dicaParaLigar(situacao).trim().isNotEmpty,
        '${situacao.name} precisa de dica');
  }
  for (final situacao in const [
    SituacaoDaLigacao.discou,
    SituacaoDaLigacao.recusaDoAndroid,
  ]) {
    exigir(dicaParaLigar(situacao).isEmpty,
        '${situacao.name} não precisa de dica');
  }
  exigir(
    dicaParaLigar(SituacaoDaLigacao.discador).contains('Toque em ligar'),
    'dica do discador manda tocar em ligar',
  );
  exigir(
    dicaParaLigar(SituacaoDaLigacao.discador)
        .contains('permissão de telefone'),
    'dica do discador fala da permissão',
  );
  exigir(
    dicaParaLigar(SituacaoDaLigacao.discadorIndisponivel)
        .contains('permissão de telefone'),
    'dica sem discador manda autorizar a permissão',
  );

  // -------------------------------------------------- frases do relato
  final discou = relatarLigacao(
    situacao: SituacaoDaLigacao.discou,
    destino: 'Bia',
    mensagem: 'Discando para Bia (11999998888).',
  );
  exigir(discou == 'Discando para Bia (11999998888).',
      'discou mantém a mensagem do Android com número');

  final discouSemMensagem = relatarLigacao(
    situacao: SituacaoDaLigacao.discou,
    destino: 'Bia',
  );
  exigir(discouSemMensagem == 'Discando para Bia.',
      'discou sem mensagem usa a frase curta do núcleo');

  final noDiscador = relatarLigacao(
    situacao: SituacaoDaLigacao.discador,
    destino: 'Bia',
  );
  exigir(noDiscador.contains('não liguei para Bia'),
      'discador diz que não ligou');
  exigir(noDiscador.contains('permissão de telefone foi negada'),
      'discador diz que a permissão foi negada');
  exigir(noDiscador.contains('Abri o discador'),
      'discador diz que abriu o discador');
  exigir(noDiscador.contains('Toque em ligar'),
      'discador dá a dica de tocar em ligar');
  exigir(!noDiscador.contains('Discando'),
      'discador nunca finge que está discando');

  final semDiscador = relatarLigacao(
    situacao: SituacaoDaLigacao.discadorIndisponivel,
    destino: 'Bia',
  );
  exigir(semDiscador.contains('não consegui abrir o discador'),
      'sem discador diz que não abriu');
  exigir(semDiscador.contains('Autorize'), 'sem discador manda autorizar');

  final recusa = 'Não achei o número de Bia nos contatos.';
  final doAndroid = relatarLigacao(
    situacao: SituacaoDaLigacao.recusaDoAndroid,
    destino: 'Bia',
    mensagem: recusa,
  );
  exigir(doAndroid == recusa,
      'recusa do Android devolve exatamente a mensagem dele');

  final semMensagem = relatarLigacao(
    situacao: SituacaoDaLigacao.recusaDoAndroid,
    destino: 'Bia',
  );
  exigir(semMensagem.contains('Não consegui ligar'),
      'sem mensagem do Android, a frase é própria e honesta');

  final desconhecida = relatarLigacao(
    situacao: SituacaoDaLigacao.desconhecida,
    destino: 'Bia',
  );
  exigir(desconhecida.contains('Não liguei'),
      'desconhecida diz que não ligou');
  exigir(desconhecida.contains('não confirmou'),
      'desconhecida é honesta: não confirmou');

  final vazia = relatarLigacao(
    situacao: SituacaoDaLigacao.discou,
    destino: '  ',
  );
  exigir(vazia.contains('o contato'),
      'destino vazio usa o padrão');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) {
    throw StateError('ligação pelo discador: $falhas falha(s)');
  }
}
