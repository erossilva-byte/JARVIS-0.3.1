/// Teste do histórico de notificações — bloco 164.
///
/// Roda com `dart run tool/historico_notificacoes_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/historico_notificacoes.dart';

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

NotificacaoAparelho nota(
  String app,
  String titulo,
  String texto, {
  String pacote = '',
  String chave = '',
  DateTime? hora,
}) =>
    NotificacaoAparelho(
      app: app,
      titulo: titulo,
      texto: texto,
      hora: hora ?? DateTime(2026, 12, 10, 12),
      pacote: pacote,
      chave: chave,
    );

void main() {
  const regras = RegrasDoHistorico.padrao;
  final agora = DateTime(2026, 12, 10, 12);

  // ------------------------------------------------------------- entrada
  final item = HistoricoNotificacoes.itemDe(
      nota('WhatsApp', 'Ana', 'chegou bem', chave: 'k1'), regras);
  exigir(item != null, 'mensagem comum entra no histórico');
  iguais('k1', item?.id, 'a chave do Android é a identidade');
  iguais('WhatsApp: Ana. chegou bem', item?.fraseLeitura,
      'frase de leitura sem inventar remetente');

  final banco = HistoricoNotificacoes.itemDe(
      nota('Nubank', 'Fatura', 'vence amanhã'), regras);
  iguais(null, banco, 'banco fica fora por padrão');
  final bancoComRegra = HistoricoNotificacoes.itemDe(
      nota('Nubank', 'Fatura', 'vence amanhã'),
      regras.copiarCom(guardarBancos: true));
  exigir(bancoComRegra != null, 'com a regra ligada, o banco entra');
  exigir(
      HistoricoNotificacoes.ehBanco(
          item!, regras.copiarCom(appsBancos: {'whatsapp'})),
      'a lista de bancos é configurável');
  exigir(
      HistoricoNotificacoes.ehBanco(
          ItemHistorico(
            app: 'Banco do Brasil',
            titulo: 'Pix',
            texto: 'recebido',
            hora: DateTime(2026, 12, 10, 10),
          ),
          regras),
      '“banco” no nome pega o resto');
  iguais(null,
      HistoricoNotificacoes.itemDe(nota('', 'sem app', 'nada'), regras),
      'notificação sem app não entra');

  // ------------------------------------------------------------ registrar
  final primeira = HistoricoNotificacoes.itemDe(
      nota('WhatsApp', 'Ana', 'chegou bem',
          chave: 'a1', hora: DateTime(2026, 12, 10, 9)),
      regras)!;
  final juntos = HistoricoNotificacoes.registrar(
    [primeira],
    [
      nota('SMS', 'Mãe', 'me liga',
          chave: 'b1', hora: DateTime(2026, 12, 10, 11)),
      nota('WhatsApp', 'Ana', 'chegou bem',
          chave: 'a1', hora: DateTime(2026, 12, 10, 9)),
    ],
    regras,
    agora: agora,
  );
  iguais(2, juntos.length, 'a mesma chave não duplica');
  iguais('b1', juntos.first.id, 'a mais recente vem primeiro');
  iguais('a1', juntos.last.id, 'a mais antiga vem depois');

  final comBanco = HistoricoNotificacoes.registrar(
    const [],
    [nota('Itaú', 'Pix', 'recebido', chave: 'c1')],
    regras,
    agora: agora,
  );
  iguais(0, comBanco.length, 'registrar também barra o banco');

  final novaVersao = HistoricoNotificacoes.registrar(
    [primeira],
    [nota('WhatsApp', 'Ana', 'chegou bem, e já saiu',
        chave: 'a1', hora: DateTime(2026, 12, 10, 10))],
    regras,
    agora: agora,
  );
  iguais(1, novaVersao.length, 'a chave repetida substitui, não soma');
  exigir(novaVersao.first.texto.contains('já saiu'),
      'a versão nova do texto vence');

  // ------------------------------------------------------------- reciclar
  final velho = ItemHistorico(
    app: 'WhatsApp',
    titulo: 'Ana',
    texto: 'ontem',
    hora: agora.subtract(const Duration(days: 8)),
    chave: 'velho',
  );
  final recente = ItemHistorico(
    app: 'WhatsApp',
    titulo: 'Ana',
    texto: 'hoje',
    hora: agora.subtract(const Duration(hours: 2)),
    chave: 'novo',
  );
  iguais(1,
      HistoricoNotificacoes.reciclar([velho, recente], regras, agora: agora).length,
      '8 dias cai com a reciclagem de 7');
  iguais(2,
      HistoricoNotificacoes.reciclar([velho, recente],
              regras.copiarCom(dias: 14), agora: agora)
          .length,
      '14 dias mantém o de 8 dias');
  iguais(2,
      HistoricoNotificacoes.reciclar([velho, recente],
              regras.copiarCom(dias: 30), agora: agora)
          .length,
      '30 dias mantém o de 8 dias');
  final bancoAntigo = ItemHistorico(
    app: 'Bradesco',
    titulo: 'Fatura',
    texto: 'venceu',
    hora: agora.subtract(const Duration(hours: 1)),
  );
  iguais(0,
      HistoricoNotificacoes.reciclar([bancoAntigo], regras, agora: agora).length,
      'banco guardado antes não fica com a regra desligada');

  // ------------------------------------------------------------- limite
  final muitos = [
    for (var i = 0; i < 520; i++)
      ItemHistorico(
        app: 'App',
        titulo: 'Item $i',
        texto: 'texto',
        hora: agora.subtract(Duration(minutes: 520 - i)),
        chave: 'i$i',
      ),
  ];
  final podados =
      HistoricoNotificacoes.reciclar(muitos, regras, agora: agora);
  iguais(HistoricoNotificacoes.maximoItens, podados.length,
      'o arquivo respeita o teto de 500');
  iguais('Item 519', podados.first.titulo, 'o mais novo fica');
  iguais('Item 20', podados.last.titulo, 'o mais antigo cai');

  // --------------------------------------------------------------- dia
  final dias = [
    ...HistoricoNotificacoes.registrar(
      const [],
      [
        nota('WhatsApp', 'Ana', 'hoje cedo',
            chave: 'd1', hora: DateTime(2026, 12, 10, 8)),
        nota('WhatsApp', 'Ana', 'ontem',
            chave: 'd2', hora: DateTime(2026, 12, 9, 20)),
      ],
      regras,
      agora: agora,
    ),
  ];
  iguais(1, HistoricoNotificacoes.doDia(dias, dia: agora).length,
      'o dia conta só o que chegou hoje');
  iguais(2,
      HistoricoNotificacoes.doPeriodo(
              dias, DateTime(2026, 12, 9), DateTime(2026, 12, 11))
          .length,
      'o período do ontem ao hoje traz os dois');
  iguais(0,
      HistoricoNotificacoes.doPeriodo(
              dias, DateTime(2026, 12, 11), DateTime(2026, 12, 12))
          .length,
      'período sem item devolve vazio');
  final frases = HistoricoNotificacoes.frasesDoDia(dias, dia: agora);
  iguais(1, frases.length, 'uma frase do dia');
  exigir(frases.first.contains('hoje cedo'), 'a frase é a de hoje');
  iguais(1, HistoricoNotificacoes.frasesDoDia(dias, dia: agora, limite: 5).length,
      'o limite não aumenta a lista');

  // --------------------------------------------------------------- JSON
  final personalizada = RegrasDoHistorico(
    dias: 30,
    guardarBancos: true,
    appsBancos: {'cofrinho'},
  );
  final volta = RegrasDoHistorico.deJson(personalizada.paraJson());
  iguais(30, volta.dias, 'os dias voltam do JSON');
  iguais(true, volta.guardarBancos, 'a regra de banco volta');
  exigir(volta.appsBancos.length == 1 && volta.appsBancos.contains('cofrinho'),
      'a lista de bancos volta');
  iguais(7, RegrasDoHistorico.deJson({'dias': 9}).dias,
      'dia fora da lista volta a 7');
  iguais(7, RegrasDoHistorico.deJson({'dias': '30'}).dias,
      'dia em texto volta ao padrão');
  iguais(RegrasDoHistorico.padraoDeBancos,
      RegrasDoHistorico.deJson({'appsBancos': []}).appsBancos,
      'lista de bancos vazia volta ao padrão');

  final itemJson = ItemHistorico.deJson(primeira.paraJson());
  exigir(itemJson != null, 'o item volta do JSON');
  iguais(primeira.id, itemJson?.id, 'a identidade volta igual');
  iguais(primeira.hora, itemJson?.hora, 'a hora volta igual');
  iguais(null, ItemHistorico.deJson({'app': '', 'hora': '2026-12-10'}),
      'item sem app é descartado');
  iguais(null, ItemHistorico.deJson({'app': 'WhatsApp', 'hora': 'ontem'}),
      'hora ilegível descarta o item');
  iguais(null, ItemHistorico.deJson('lixo'), 'item que não é mapa é descartado');

  // ------------------------------------------------------------- resumo
  final resumo =
      HistoricoNotificacoes.resumo(dias, regras, agora: agora);
  exigir(resumo.contains('2 guardada(s)'), 'o resumo conta o total');
  exigir(resumo.contains('7 dia(s)'), 'o resumo mostra a janela');
  exigir(resumo.contains('1 hoje'), 'o resumo conta o dia');
  exigir(resumo.contains('bancos fora'), 'o resumo avisa do banco');
  exigir(
      !HistoricoNotificacoes.resumo(
              dias, regras.copiarCom(guardarBancos: true), agora: agora)
          .contains('bancos fora'),
      'com banco ligado, o resumo não avisa');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('histórico com $falhas falha(s)');
  }
  print('OK: histórico de notificações — $verificacoes verificações (entrada, '
      'banco, reciclagem, teto, dia, JSON e resumo).');
}
