import 'package:jarvis_nova/core/plano_fala.dart';
import 'package:jarvis_nova/core/politica_stt.dart';
import 'package:jarvis_nova/core/politica_voz.dart';

int _falhas = 0;
int _total = 0;
void _ok(String nome, bool cond, [Object? detalhe]) {
  _total++;
  if (cond) {
    // ignore: avoid_print
    print('OK: $nome');
  } else {
    _falhas++;
    // ignore: avoid_print
    print('FALHA: $nome${detalhe == null ? '' : ' -> $detalhe'}');
  }
}

void main() {
  /* ---------- Voz ---------- */
  var e = estadoVozDosAjustes(null);
  _ok(
      'voz: padrões iguais aos de EstadoPoliticaVoz',
      e.preferencia == 'auto' &&
          e.motorAparelhoPronto &&
          !e.vozNeuralOffline &&
          !e.nuvemLigada &&
          !e.nuvemComChave &&
          e.redeDisponivel &&
          !e.redeMovel &&
          !e.modoEssencial &&
          e.bateria == 100 &&
          e.carregando &&
          !e.forcarNuvem,
      e.preferencia);

  e = estadoVozDosAjustes({
    'preferencia_voz': 'aparelho',
    'motor_pronto': false,
    'voz_neural_baixada': true,
    'voz_nuvem_ligada': true,
    'voz_nuvem_com_chave': true,
    'rede_disponivel': false,
    'rede_movel': true,
    'modo_essencial': true,
    'bateria': 15,
    'carregando': false,
    'voz_sempre_nuvem': true,
  });
  _ok(
      'voz: aceita snake_case dos ajustes',
      e.preferencia == 'aparelho' &&
          !e.motorAparelhoPronto &&
          e.vozNeuralOffline &&
          e.nuvemLigada &&
          e.nuvemComChave &&
          !e.redeDisponivel &&
          e.redeMovel &&
          e.modoEssencial &&
          e.bateria == 15 &&
          !e.carregando &&
          e.forcarNuvem,
      e.preferencia);

  e = estadoVozDosAjustes({
    'preferenciaVoz': 'neural',
    'motorAparelhoPronto': false,
    'vozNeuralOffline': true,
    'nuvemLigada': true,
    'nuvemComChave': true,
    'redeDisponivel': false,
    'redeMovel': true,
    'modoEssencial': true,
    'bateria': 25,
    'carregando': false,
    'forcarNuvem': true,
  });
  _ok(
      'voz: aceita camelCase dos ajustes',
      e.preferencia == 'neural' &&
          !e.motorAparelhoPronto &&
          e.vozNeuralOffline &&
          e.nuvemLigada &&
          e.nuvemComChave &&
          !e.redeDisponivel &&
          e.redeMovel &&
          e.modoEssencial &&
          e.bateria == 25 &&
          !e.carregando &&
          e.forcarNuvem,
      e.preferencia);

  const salvosVoz = <String, Object?>{
    'preferencia_voz': 'nuvem',
    'voz_nuvem_ligada': true,
    'voz_nuvem_com_chave': true,
    'rede_disponivel': true,
    'modo_essencial': true,
    'bateria': 90,
    'carregando': true,
  };
  e = estadoVozDosAjustes(salvosVoz, {
    'preferencia_voz': 'aparelho',
    'rede_disponivel': false,
    'modo_essencial': false,
    'bateria': 12,
    'carregando': false,
  });
  _ok(
      'voz: estado do aparelho sobrescreve os ajustes salvos',
      e.preferencia == 'aparelho' &&
          !e.redeDisponivel &&
          !e.modoEssencial &&
          e.bateria == 12 &&
          !e.carregando &&
          e.nuvemLigada &&
          e.nuvemComChave,
      e.preferencia);

  e = estadoVozDosAjustes({
    'preferencia_voz': '   ',
    'motor_pronto': 'sim',
    'bateria': 'cheia',
    'carregando': 'não',
  });
  _ok(
      'voz: tipos inválidos voltam ao padrão',
      e.preferencia == 'auto' &&
          e.motorAparelhoPronto &&
          e.bateria == 100 &&
          e.carregando,
      e.preferencia);

  var plano = planejarFalaDosAjustes(null, caracteres: 50);
  _ok(
      'plano: padrões falam pelo aparelho, sem aviso de nuvem',
      plano.falar &&
          plano.rota == 'aparelho' &&
          plano.voz == VozDaFala.aparelho &&
          plano.limiteCaracteres == limiteFalaNormal &&
          plano.avisoNuvem.isEmpty &&
          !plano.economizou,
      plano.rota);

  plano = planejarFalaDosAjustes({
    'preferencia_voz': 'nuvem',
    'voz_nuvem_ligada': true,
    'voz_nuvem_com_chave': true,
  }, caracteres: 50);
  _ok(
      'plano: preferência nuvem configurada usa voz externa com aviso de nuvem',
      plano.falar &&
          plano.rota == 'nuvem' &&
          plano.voz == VozDaFala.externa &&
          plano.avisoNuvem.isNotEmpty &&
          plano.limiteCaracteres == limiteFalaNormal &&
          !plano.economizou,
      plano.rota);

  plano = planejarFalaDosAjustes(salvosVoz,
      caracteres: 50, aparelho: {'preferencia_voz': 'aparelho'});
  _ok(
      'plano: aparelho sobrescreve preferência da nuvem (sem aviso de nuvem) e mantém o modo essencial salvo',
      plano.falar &&
          plano.rota == 'aparelho' &&
          plano.voz == VozDaFala.aparelho &&
          plano.avisoNuvem.isEmpty &&
          plano.limiteCaracteres == limiteFalaEssencial &&
          plano.economizou,
      plano.limiteCaracteres);

  plano = planejarFalaDosAjustes(salvosVoz, caracteres: 50, aparelho: {
    'preferencia_voz': 'aparelho',
    'modo_essencial': true,
  });
  _ok(
      'plano: modo essencial encurta a fala do aparelho',
      plano.falar &&
          plano.rota == 'aparelho' &&
          plano.limiteCaracteres == limiteFalaEssencial &&
          plano.economizou,
      plano.limiteCaracteres);

  plano = planejarFalaDosAjustes(salvosVoz, caracteres: 50, aparelho: {
    'preferencia_voz': 'aparelho',
    'modo_essencial': false,
    'rede_movel': true,
  });
  _ok(
      'plano: rede móvel usa limite econômico',
      plano.falar &&
          plano.limiteCaracteres == limiteFalaEconomico &&
          plano.economizou,
      plano.limiteCaracteres);

  plano = planejarFalaDosAjustes(salvosVoz, caracteres: 50, aparelho: {
    'preferencia_voz': 'aparelho',
    'modo_essencial': false,
    'rede_movel': false,
    'bateria': 15,
    'carregando': false,
  });
  _ok(
      'plano: bateria baixa fora do carregador economiza',
      plano.falar &&
          plano.limiteCaracteres == limiteFalaEconomico &&
          plano.economizou,
      plano.limiteCaracteres);

  plano = planejarFalaDosAjustes({'preferencia_voz': 'aparelho'},
      caracteres: 50, microfoneAberto: true);
  _ok(
      'plano: microfone aberto manda calar',
      !plano.falar &&
          plano.voz == VozDaFala.nenhuma &&
          plano.aviso.contains('microfone'),
      plano.aviso);

  plano =
      planejarFalaDosAjustes({'preferencia_voz': 'aparelho'}, caracteres: 0);
  _ok('plano: sem texto não fala',
      !plano.falar && plano.voz == VozDaFala.nenhuma);

  plano = planejarFalaDosAjustes(
      {'motor_pronto': false, 'nuvemLigada': false},
      caracteres: 50);
  _ok(
      'plano: sem motor e sem nuvem explica e não fala',
      !plano.falar &&
          plano.voz == VozDaFala.nenhuma &&
          plano.rota == 'nenhuma' &&
          plano.aviso.isNotEmpty,
      plano.aviso);

  plano =
      planejarFalaDosAjustes({'preferencia_voz': 'telepatia'}, caracteres: 50);
  _ok('plano: preferência inválida é recusada e explica',
      !plano.falar && plano.voz == VozDaFala.nenhuma && plano.aviso.isNotEmpty,
      plano.aviso);

  final estadoVoz = estadoVozDosAjustes(
      salvosVoz, {'preferencia_voz': 'aparelho'});
  final porEstado = planejarFalaComPolitica(estadoVoz, caracteres: 80);
  final porAjustes = planejarFalaDosAjustes(salvosVoz,
      caracteres: 80, aparelho: {'preferencia_voz': 'aparelho'});
  _ok(
      'plano: planejarFalaDosAjustes equivale a planejarFalaComPolitica(estadoVozDosAjustes)',
      porAjustes.voz == porEstado.voz &&
          porAjustes.rota == porEstado.rota &&
          porAjustes.limiteCaracteres == porEstado.limiteCaracteres &&
          porAjustes.aviso == porEstado.aviso &&
          porAjustes.avisoNuvem == porEstado.avisoNuvem &&
          porAjustes.motivo == porEstado.motivo);

  /* ---------- STT ---------- */
  var st = estadoSttDosAjustes(null);
  _ok(
      'stt: padrões iguais aos de EstadoPoliticaStt',
      st.preferencia == 'auto' &&
          !st.groqComChave &&
          st.redeDisponivel &&
          st.androidPronto &&
          !st.androidLocalPronto &&
          !st.somenteLocal &&
          !st.preferirLocal &&
          !st.modoEssencial &&
          !st.redeMovel &&
          st.bateria == 100 &&
          st.carregando,
      st.preferencia);

  st = estadoSttDosAjustes({
    'preferencia_stt': 'android',
    'stt_groq_com_chave': true,
    'rede_disponivel': false,
    'reconhecedor_android_pronto': false,
    'local_pronto': true,
    'stt_somente_local': true,
    'stt_preferir_local': true,
    'modo_essencial': true,
    'rede_movel': true,
    'bateria': 12,
    'carregando': false,
  });
  _ok(
      'stt: aceita snake_case dos ajustes',
      st.preferencia == 'android' &&
          st.groqComChave &&
          !st.redeDisponivel &&
          !st.androidPronto &&
          st.androidLocalPronto &&
          st.somenteLocal &&
          st.preferirLocal &&
          st.modoEssencial &&
          st.redeMovel &&
          st.bateria == 12 &&
          !st.carregando,
      st.preferencia);

  st = estadoSttDosAjustes({
    'preferenciaStt': 'groq',
    'groqComChave': true,
    'redeDisponivel': false,
    'androidPronto': false,
    'androidLocalPronto': true,
    'somenteLocal': true,
    'preferirLocal': true,
    'modoEssencial': true,
    'redeMovel': true,
    'bateria': 12,
    'carregando': false,
  });
  _ok(
      'stt: aceita camelCase dos ajustes',
      st.preferencia == 'groq' &&
          st.groqComChave &&
          !st.redeDisponivel &&
          !st.androidPronto &&
          st.androidLocalPronto &&
          st.somenteLocal &&
          st.preferirLocal &&
          st.modoEssencial &&
          st.redeMovel &&
          st.bateria == 12 &&
          !st.carregando,
      st.preferencia);

  st = estadoSttDosAjustes({'motor': 'groq'});
  _ok('stt: aceita alias motor', st.preferencia == 'groq');
  st = estadoSttDosAjustes({'stt_motor': 'local'});
  _ok('stt: aceita alias stt_motor', st.preferencia == 'local');

  const salvosStt = <String, Object?>{
    'preferencia_stt': 'groq',
    'groq_com_chave': true,
    'rede_disponivel': true,
    'bateria': 80,
    'carregando': true,
  };
  st = estadoSttDosAjustes(salvosStt, {
    'preferencia_stt': 'android',
    'rede_disponivel': false,
    'bateria': 10,
    'carregando': false,
  });
  _ok(
      'stt: estado do aparelho sobrescreve os ajustes salvos',
      st.preferencia == 'android' &&
          st.groqComChave &&
          !st.redeDisponivel &&
          st.bateria == 10 &&
          !st.carregando,
      st.preferencia);

  st = estadoSttDosAjustes({
    'preferencia_stt': '  ',
    'groq_com_chave': 'sim',
    'android_pronto': 'talvez',
    'bateria': 'cheia',
    'carregando': 'não',
  });
  _ok(
      'stt: tipos inválidos voltam ao padrão',
      st.preferencia == 'auto' &&
          !st.groqComChave &&
          st.androidPronto &&
          st.bateria == 100 &&
          st.carregando,
      st.preferencia);

  var d = decidirSttDosAjustes({
    'preferencia_stt': 'groq',
    'groq_com_chave': true,
  });
  _ok(
      'stt: preferência groq com chave usa nuvem e avisa',
      d.ok &&
          d.rota == 'nuvem' &&
          d.motor == 'groq' &&
          d.saiDoAparelho &&
          d.avisoNuvem.isNotEmpty,
      d.rota);

  d = decidirSttDosAjustes({
    'preferencia_stt': 'groq',
    'groqComChave': true,
    'redeDisponivel': false,
  });
  _ok(
      'stt: groq sem rede não cai no aparelho e não avisa nuvem',
      d.ok &&
          d.rota == 'nenhuma' &&
          !d.saiDoAparelho &&
          d.avisoNuvem.isEmpty &&
          d.aviso.contains('sem rede'),
      d.aviso);

  d = decidirSttDosAjustes({
    'preferencia_stt': 'android',
    'groq_com_chave': true,
    'rede_disponivel': true,
  });
  _ok(
      'stt: preferência android nunca usa nuvem',
      d.ok &&
          d.rota == 'aparelho' &&
          d.motor == 'android' &&
          !d.saiDoAparelho &&
          d.avisoNuvem.isEmpty &&
          d.aviso.isNotEmpty,
      d.rota);

  d = decidirSttDosAjustes({
    'preferencia_stt': 'android',
    'android_pronto': false,
    'groq_com_chave': true,
  });
  _ok(
      'stt: android não pronto fica sem transcrição (sem nuvem)',
      d.ok &&
          d.rota == 'nenhuma' &&
          !d.saiDoAparelho &&
          d.avisoNuvem.isEmpty,
      d.rota);

  d = decidirSttDosAjustes({'groq_com_chave': true, 'rede_disponivel': true});
  _ok(
      'stt: auto com chave e rede usa nuvem',
      d.ok && d.rota == 'nuvem' && d.saiDoAparelho && d.avisoNuvem.isNotEmpty,
      d.rota);

  d = decidirSttDosAjustes({
    'somente_local': true,
    'local_pronto': true,
    'groq_com_chave': true,
    'rede_disponivel': true,
  });
  _ok(
      'stt: somente local usa o local e não avisa nuvem',
      d.ok &&
          d.rota == 'aparelho-local' &&
          d.motor == 'android-local' &&
          !d.saiDoAparelho &&
          d.avisoNuvem.isEmpty &&
          d.localDisponivel,
      d.rota);

  d = decidirSttDosAjustes({
    'somente_local': true,
    'groq_com_chave': true,
    'rede_disponivel': true,
  });
  _ok(
      'stt: somente local sem modelo local não usa nuvem',
      d.ok &&
          d.rota == 'nenhuma' &&
          !d.saiDoAparelho &&
          d.aviso.toLowerCase().contains('somente local'),
      d.aviso);

  d = decidirSttDosAjustes({
    'somenteLocal': true,
    'androidLocalPronto': true,
    'motor': 'groq',
  });
  _ok(
      'stt: somente local vence até preferência groq',
      d.ok &&
          d.rota == 'aparelho-local' &&
          d.preferencia == 'groq' &&
          d.avisoNuvem.isEmpty,
      d.preferencia);

  d = decidirSttDosAjustes({'modo_essencial': true, 'android_pronto': true});
  _ok(
      'stt: modo essencial troca a nuvem pelo Android',
      d.ok &&
          d.rota == 'aparelho' &&
          d.motor == 'android' &&
          d.economia &&
          d.motivoEconomia == 'modo essencial ligado' &&
          !d.saiDoAparelho,
      d.motivoEconomia);

  d = decidirSttDosAjustes({
    'preferir_local': true,
    'local_pronto': true,
    'groq_com_chave': true,
  });
  _ok(
      'stt: preferir local usa aparelho-local',
      d.ok && d.rota == 'aparelho-local' && !d.saiDoAparelho,
      d.rota);

  d = decidirSttDosAjustes({
    'rede_movel': true,
    'android_pronto': true,
    'groq_com_chave': true,
  });
  _ok(
      'stt: rede móvel economiza e usa Android',
      d.ok &&
          d.rota == 'aparelho' &&
          d.economia &&
          d.motivoEconomia == 'rede móvel' &&
          d.avisoNuvem.isEmpty,
      d.motivoEconomia);

  d = decidirSttDosAjustes({
    'bateria': 10,
    'carregando': false,
    'android_pronto': true,
  });
  _ok(
      'stt: bateria baixa economiza',
      d.ok &&
          d.rota == 'aparelho' &&
          d.economia &&
          d.motivoEconomia == 'bateria em 10%',
      d.motivoEconomia);

  d = decidirSttDosAjustes({
    'bateria': 10,
    'carregando': true,
    'groq_com_chave': true,
  });
  _ok('stt: bateria baixa carregando não economiza',
      !d.economia && d.rota == 'nuvem', d.rota);

  d = decidirSttDosAjustes({'preferencia_stt': 'telepatia'});
  _ok(
      'stt: preferência inválida é recusada',
      !d.ok && d.codigo == 'preferencia' && d.rota == 'nenhuma',
      d.codigo);

  d = decidirSttDosAjustes(salvosStt, {'preferencia_stt': 'android'});
  _ok(
      'stt: aparelho sobrescreve preferência groq salva (sem nuvem)',
      d.ok &&
          d.rota == 'aparelho' &&
          !d.saiDoAparelho &&
          d.avisoNuvem.isEmpty,
      d.rota);

  if (_falhas > 0) {
    // ignore: avoid_print
    print('\n$_falhas falha(s).');
    throw StateError('$_falhas falha(s)');
  }
  // ignore: avoid_print
  print('\nAjustes → voz/STT (Dart): $_total verificações aprovadas.');
}
