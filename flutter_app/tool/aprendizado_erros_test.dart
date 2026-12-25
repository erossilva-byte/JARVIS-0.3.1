import 'dart:io';

import 'package:jarvis_nova/core/aprendizado_erros.dart';

void main() {
  // 1. Caderno vazio não gera bloco de prompt.
  final vazio = CadernoDeErros();
  assert(vazio.blocoParaPrompt().isEmpty, 'vazio não deveria gerar bloco');
  assert(vazio.licoes.isEmpty && vazio.regras.isEmpty,
      'caderno novo tem de estar vazio');

  // 2. Registrar falha: ação, causa, vezes e correção.
  final caderno = CadernoDeErros();
  final primeira = caderno.registrar(
    acao: 'abrir app',
    causa: 'App não instalado',
    quando: DateTime.utc(2026, 12, 25, 10),
  );
  assert(primeira.vezes == 1, 'primeira falha deve contar 1');
  assert(!primeira.superada, 'lição nova não está superada');
  assert(primeira.ultimoEm.contains('2026-12-25'), 'data não guardada');
  assert(caderno.licoes.length == 1, 'devia ter uma lição');

  // 3. Mesma ação e mesma causa (caixa/acento diferentes) somam em vez de duplicar.
  final repetida = caderno.registrar(
    acao: 'Abrir App',
    causa: 'app nao instalado',
    quando: DateTime.utc(2026, 12, 25, 11),
  );
  assert(caderno.licoes.length == 1, 'não deveria duplicar a mesma falha');
  assert(repetida.vezes == 2, 'deveria somar vezes: ${repetida.vezes}');
  assert(repetida.ultimoEm.contains('11:'), 'última data não atualizou');

  // 4. Causa diferente é outra lição.
  caderno.registrar(acao: 'abrir app', causa: 'Sem permissão');
  assert(caderno.licoes.length == 2, 'causa diferente é lição separada');
  assert(caderno.ativas().length == 2, 'todas ativas antes do sucesso');

  // 5. Sucesso na mesma ação marca a lição ativa mais recente como superada.
  final superada = caderno.registrarSucesso(
    acao: 'abrir app',
    correcao: 'pedir permissão antes',
    quando: DateTime.utc(2026, 12, 25, 12),
  );
  assert(
      superada != null && superada.superada, 'sucesso deveria superar a lição');
  assert(
      superada!.correcao == 'pedir permissão antes', 'correção não guardada');
  assert(caderno.ativas().length == 1, 'só a mais recente foi superada');
  assert(caderno.registrarSucesso(acao: 'ação que nunca falhou') == null,
      'sucesso sem lição ativa não inventa nada');

  // 6. Bloco do prompt: cita ação, causa, vezes, correção e regras.
  const regra =
      RegraAprendida(gatilho: 'cardápio', correcao: 'responder em duas linhas');
  caderno.registrarRegra(regra);
  final bloco = caderno.blocoParaPrompt();
  assert(bloco.contains('Ação "abrir app"'), 'bloco sem ação');
  assert(bloco.contains('Sem permissão'), 'bloco sem causa');
  assert(bloco.contains('Faça assim: pedir permissão antes'),
      'bloco sem correção');
  assert(bloco.contains('Regras ensinadas pelo usuário'), 'bloco sem regras');
  assert(bloco.contains('Quando "cardápio", faça: responder em duas linhas'),
      'bloco sem a regra');
  assert(
      bloco.length <= limiteCaracteresBlocoErros + 1, 'bloco passou do limite');

  // 7. Regra repetida substitui a anterior; o limite mantém as mais recentes.
  caderno.registrarRegra(const RegraAprendida(
      gatilho: 'Cardápio', correcao: 'responder em uma linha'));
  assert(caderno.regras.length == 1, 'mesmo gatilho não duplica regra');
  assert(caderno.regras.single.correcao == 'responder em uma linha',
      'regra nova deveria substituir a antiga');
  for (var i = 0; i < 30; i++) {
    caderno.registrarRegra(RegraAprendida(gatilho: 'g$i', correcao: 'c$i'));
  }
  assert(caderno.regras.length == limiteRegras,
      'regras deveriam ficar no limite de $limiteRegras');
  assert(caderno.regras.last.gatilho == 'g29',
      'última regra deveria ser a mais nova');

  // 8. Limite de lições: as mais antigas saem.
  final muitas = CadernoDeErros();
  for (var i = 0; i < 80; i++) {
    muitas.registrar(acao: 'ação $i', causa: 'causa $i');
  }
  assert(muitas.licoes.length == limiteLicoes,
      'lições deveriam ficar no limite de $limiteLicoes');
  assert(muitas.licoes.last.acao == 'ação 79', 'última lição errada');
  assert(muitas.licoes.first.acao == 'ação ${80 - limiteLicoes}',
      'lição antiga não saiu');

  // 9. JSON ida e volta; texto inválido vira caderno vazio.
  final json = caderno.paraJson();
  final voltou = CadernoDeErros.deJson(json);
  assert(
      voltou.licoes.length == caderno.licoes.length, 'lições perdidas no JSON');
  assert(
      voltou.regras.length == caderno.regras.length, 'regras perdidas no JSON');
  assert(voltou.licoes.first.acao == 'abrir app', 'ação perdida no JSON');
  assert(CadernoDeErros.deJson('').licoes.isEmpty,
      'vazio deveria dar caderno vazio');
  assert(CadernoDeErros.deJson('{quebrado').licoes.isEmpty,
      'JSON inválido deveria dar caderno vazio');
  assert(CadernoDeErros.deJson('[1,2,3]').regras.isEmpty,
      'JSON sem objeto deveria dar caderno vazio');
  assert(
      CadernoDeErros.deJson(
              '{"licoes":[{"acao":"","causa":"x"},{"acao":"a"}],"regras":[{"gatilho":"g"}]}')
          .licoes
          .isEmpty,
      'lição sem campos obrigatórios deveria ser ignorada');

  // 10. Entrada vazia não grava lição inventada.
  final semAcao = CadernoDeErros();
  semAcao.registrar(acao: '', causa: 'x');
  semAcao.registrar(acao: 'a', causa: '  ');
  assert(semAcao.licoes.isEmpty, 'ação ou causa vazia não deveria gravar');

  // 11. Correção explícita: “quando eu pedir X, faça Y”.
  final c1 =
      correcaoExplicita('Quando eu pedir cardápio, responda em duas linhas');
  assert(c1 != null, 'correção com quando/pedir deveria valer');
  final regraQuando = c1!;
  assert(regraQuando.gatilho == 'cardápio',
      'gatilho errado: ${regraQuando.gatilho}');
  assert(regraQuando.correcao == 'responda em duas linhas', 'correção errada');
  assert(
      regraQuando.regra.gatilho == 'cardápio', 'regra não carrega o gatilho');

  // 12. “se X falhar, tente Y”.
  final c2 = correcaoExplicita('se o email falhar, tente de novo em 1 minuto');
  assert(c2 != null, 'correção com se/falhar deveria valer');
  final regraFalha = c2!;
  assert(regraFalha.gatilho == 'se o email falhar',
      'gatilho errado: ${regraFalha.gatilho}');
  assert(regraFalha.correcao == 'de novo em 1 minuto',
      'correção errada: ${regraFalha.correcao}');

  // 13. Frases parecidas sem o par completo não viram regra.
  assert(correcaoExplicita('quando eu pedir pizza') == null,
      'sem correção não é regra');
  assert(correcaoExplicita('se chover, leve guarda-chuva') == null,
      'sem “falhar” não é regra');
  assert(correcaoExplicita('quando eu pedir X, ') == null,
      'sem correção não é regra');
  assert(correcaoExplicita('') == null, 'vazio não é regra');
  assert(correcaoExplicita('a' * 500) == null, 'texto gigante não é regra');

  // 14. Mensagem da regra aprendida cita gatilho, correção e total.
  final msg = mensagemCorrecaoAprendida(regraQuando, 1);
  assert(
      msg.contains('"cardápio"') && msg.contains('"responda em duas linhas"'),
      'mensagem não cita a regra');
  assert(msg.contains('1 regra guardada'), 'total com singular errado');
  assert(
      mensagemCorrecaoAprendida(regraQuando, 2).contains('2 regras guardadas'),
      'total com plural errado');

  stdout.writeln(
      'OK: aprendizado com erros — lições, vezes, sucesso, regras, prompt, JSON e correção explícita');
}
