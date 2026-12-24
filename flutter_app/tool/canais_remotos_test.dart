// Teste puro do bloco 7H: canais remotos e histórico compartilhado.
// Rodar: dart --enable-asserts tool/canais_remotos_test.dart
import '../lib/core/canais_remotos.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  check(canalSuportado('telegram'), 'telegram é suportado');
  check(canalSuportado('WhatsApp'), 'canal case-insensitive');
  check(!canalSuportado('slack'), 'canal não suportado é recusado');
  check(canaisSuportados.contains('telegram'), 'lista fechada tem telegram');
  check(canaisSuportados.length == 4, 'quatro canais suportados');

  final cfg = ConfiguracaoTelegram(token: 'segredo', chatId: '123', permitidos: ['ana']);
  check(cfg.configurado, 'configuração do telegram');
  check(cfg.token == 'segredo', 'token acessível');
  check(cfg.chatId == '123', 'chat id acessível');
  check(cfg.remetentePermitido('ana'), 'remetente permitido');
  check(!cfg.remetentePermitido('outro'), 'remetente não permitido');
  check(!cfg.paraMapaSeguro().containsKey('segredo'), 'mapa seguro não vaza segredo');
  check(cfg.paraMapaSeguro()['identificador'] == '123', 'mapa seguro tem o chat id');

  final msg = mensagemDeCanal(
    id: 'm1',
    canal: 'telegram',
    remetente: 'ana',
    texto: 'oi',
  );
  check(msg.autorizada, 'mensagem autorizada');
  check(msg.paraJsonl().contains('"id":"m1"'), 'JSONL da mensagem');
  final lida = MensagemDeCanal.deMapa(msg.paraMapa());
  check(lida.id == 'm1' && lida.texto == 'oi', 'roundtrip da mensagem');

  final historico = HistoricoCompartilhado();
  check(historico.adicionar(msg), 'adiciona mensagem');
  check(!historico.adicionar(msg), 'não duplica pelo id');
  check(historico.tamanho == 1, 'tamanho do histórico');
  check(historico.paraJsonl() == msg.paraJsonl(), 'JSONL do histórico');
  final relido = HistoricoCompartilhado.deJsonl(historico.paraJsonl());
  check(relido.length == 1, 'lê JSONL');
  final quebrado = HistoricoCompartilhado.deJsonl('{quebrado\n{"id":"ok","canal":"telegram","remetente":"ana","texto":"oi"}');
  check(quebrado.length == 1, 'linha quebrada não derruba o histórico');

  check(pedidoDeCanalRemoto('telegram: oi'), 'reconhece pedido de canal');
  check(pedidoDeCanalRemoto('manda no telegram'), 'reconhece pedido falado');
  check(!pedidoDeCanalRemoto('oi'), 'conversa não vira canal');
  check(limiteAnexosCanal == 5, 'limite de anexos');
  check(limiteCaracteresCanal == 4000, 'limite de caracteres');

  if (erros == 0) {
    print('OK: canais remotos — suporte, autorização, histórico idempotente '
        'e JSONL (7H).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
