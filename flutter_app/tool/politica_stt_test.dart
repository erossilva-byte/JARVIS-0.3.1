import 'package:jarvis_nova/core/politica_stt.dart';
import 'package:jarvis_nova/core/politica_voz.dart'
    show avisoDeNuvem, avisoNuvemSttVoz;

void main() {
  // 1. Constantes, aviso de nuvem e compatibilidade com politica_voz.
  assert(preferenciasPoliticaStt.join(',') == 'auto,groq,android,android-local');
  assert(rotasPoliticaStt.join(',') == 'nuvem,aparelho,aparelho-local,nenhuma');
  assert(motoresPoliticaStt.join(',') == 'groq,android,android-local,nenhum');
  assert(avisoDeNuvem('stt') == avisoNuvemSttVoz);
  assert(avisoDeNuvemStt() == avisoNuvemSttVoz);
  assert(avisosDaTelaStt.length == 1 && avisosDaTelaStt.first == avisoNuvemSttVoz);
  assert(avisoAndroidStt.contains('Android') &&
      avisoAndroidStt.contains('sistema') &&
      avisoAndroidStt.contains('não envia'));

  // 2. Estado e preferência inválidos.
  var p = decidirPoliticaStt(const EstadoPoliticaStt(preferencia: 'telepatia'));
  assert(!p.ok && p.codigo == 'preferencia' && p.rota == 'nenhuma' && p.motor == 'nenhum');
  assert(p.erro.contains('auto, groq, android ou android-local'));
  assert(!p.saiDoAparelho && p.avisoNuvem.isEmpty && !p.economia);
  p = decidirPoliticaStt();
  assert(p.ok && p.rota == 'aparelho' && p.motor == 'android' && p.preferencia == 'auto');
  assert(p.aviso == avisoAndroidStt && !p.saiDoAparelho && p.avisoNuvem.isEmpty);
  p = decidirPoliticaStt(const EstadoPoliticaStt(preferencia: ''));
  assert(p.ok && p.preferencia == 'auto');

  // 3. Auto: nuvem configurada, sem nuvem, rede, local e nada.
  const nuvemConfig = EstadoPoliticaStt(
      groqComChave: true, redeDisponivel: true);
  p = decidirPoliticaStt(nuvemConfig);
  assert(p.ok && p.rota == 'nuvem' && p.motor == 'groq');
  assert(p.avisoNuvem == avisoNuvemSttVoz && p.saiDoAparelho);
  assert(p.motivo.contains('configurada, com rede') && p.aviso.isEmpty);
  assert(p.nuvemDisponivel && p.localDisponivel);
  p = decidirPoliticaStt(const EstadoPoliticaStt(groqComChave: false));
  assert(p.rota == 'aparelho' && p.motivo.contains('falta a chave da Groq'));
  p = decidirPoliticaStt(
      const EstadoPoliticaStt(groqComChave: true, redeDisponivel: false));
  assert(p.rota == 'aparelho' && p.motivo.contains('sem rede') && !p.nuvemDisponivel);
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, androidPronto: true, androidLocalPronto: true));
  assert(p.rota == 'nuvem');
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: false, androidPronto: false, androidLocalPronto: true));
  assert(p.rota == 'aparelho-local' && p.motor == 'android-local');
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: false, androidPronto: true, androidLocalPronto: true));
  assert(p.rota == 'aparelho-local');
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: false, androidPronto: false, androidLocalPronto: false));
  assert(p.rota == 'nenhuma' && p.motor == 'nenhum' && p.aviso.contains('digite a mensagem'));
  assert(!p.saiDoAparelho && p.avisoNuvem.isEmpty && !p.localDisponivel && !p.modeloLocalDisponivel);

  // 4. Preferência explícita: groq, android e android-local.
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'groq', groqComChave: true, redeDisponivel: true));
  assert(p.rota == 'nuvem' && p.motor == 'groq' && p.avisoNuvem == avisoNuvemSttVoz && p.saiDoAparelho);
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'groq', groqComChave: false, androidPronto: true));
  assert(p.rota == 'nenhuma' && p.motor == 'nenhum' && p.aviso.contains('falta a chave da Groq'));
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'groq', groqComChave: true, redeDisponivel: false, androidPronto: true));
  assert(p.rota == 'nenhuma' && p.motivo.contains('sem rede agora'));
  assert(p.avisoNuvem.isEmpty && !p.saiDoAparelho);
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'android', groqComChave: true, redeDisponivel: true));
  assert(p.rota == 'aparelho' && p.motor == 'android' && p.avisoNuvem.isEmpty && !p.saiDoAparelho);
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'android', androidPronto: false, groqComChave: true));
  assert(p.rota == 'nenhuma' && p.motivo.contains('não está pronto'));
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'android-local', androidLocalPronto: true, groqComChave: true));
  assert(p.rota == 'aparelho-local' && p.motor == 'android-local' && p.modeloLocalDisponivel && !p.saiDoAparelho);
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'android-local', androidLocalPronto: false, androidPronto: true, groqComChave: true));
  assert(p.rota == 'nenhuma' && p.aviso.contains('pede só o modo local'));

  // 5. Aliases de preferência.
  for (final par in <List<String>>[
    ['nuvem', 'groq'],
    ['whisper', 'groq'],
    ['aparelho', 'android'],
    ['local', 'android-local'],
    ['offline', 'android-local'],
    [' GROQ ', 'groq'],
    ['Android-Local', 'android-local'],
  ]) {
    p = decidirPoliticaStt(EstadoPoliticaStt(
        preferencia: par[0], groqComChave: true, androidLocalPronto: true));
    assert(p.ok && p.preferencia == par[1], '${par[0]} -> ${p.preferencia}');
  }

  // 6. On-device obrigatório (somenteLocal) bloqueia a nuvem.
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'groq', groqComChave: true, somenteLocal: true, androidLocalPronto: true));
  assert(p.rota == 'aparelho-local' && !p.saiDoAparelho && p.avisoNuvem.isEmpty);
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'groq', groqComChave: true, somenteLocal: true, androidLocalPronto: false));
  assert(p.rota == 'nenhuma' && !p.saiDoAparelho && p.aviso.contains('áudio não sai do aparelho'));
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'android', androidPronto: true, somenteLocal: true, androidLocalPronto: false));
  assert(p.rota == 'nenhuma');
  p = decidirPoliticaStt(const EstadoPoliticaStt(somenteLocal: true, androidLocalPronto: true));
  assert(p.rota == 'aparelho-local');
  assert(p.avisoNuvem.isEmpty && !p.saiDoAparelho);

  // 7. Preferir local e economia.
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, preferirLocal: true, androidLocalPronto: true));
  assert(p.rota == 'aparelho-local' && p.motivo == 'reconhecimento local preferido' && !p.saiDoAparelho);
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, preferirLocal: true, androidPronto: true, androidLocalPronto: false));
  assert(p.rota == 'aparelho' && p.motivo.contains('sem modelo local') && p.aviso == avisoAndroidStt);
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, preferirLocal: true, androidPronto: false, androidLocalPronto: false));
  assert(p.rota == 'nuvem' && p.avisoNuvem == avisoNuvemSttVoz && p.aviso.contains('Não há reconhecimento local pronto'));
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: false, preferirLocal: true, androidPronto: false, androidLocalPronto: false));
  assert(p.rota == 'nenhuma' && p.aviso.contains('áudio não sai do aparelho'));

  for (final c in <List<Object>>[
    ['modoEssencial', true, 'modo essencial ligado'],
    ['redeMovel', true, 'rede móvel'],
    ['bateria', 15, 'bateria em 15%'],
  ]) {
    final e = EstadoPoliticaStt(
      groqComChave: true,
      androidLocalPronto: true,
      modoEssencial: c[0] == 'modoEssencial' && c[1] == true,
      redeMovel: c[0] == 'redeMovel' && c[1] == true,
      bateria: c[0] == 'bateria' ? c[1] as int : 100,
      carregando: false,
    );
    p = decidirPoliticaStt(e);
    assert(p.rota == 'aparelho-local' && p.economia && p.motivoEconomia == c[2],
        '${c[0]} -> ${p.motivoEconomia}');
  }
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, redeMovel: true, androidLocalPronto: false, androidPronto: true));
  assert(p.rota == 'aparelho' && p.economia && p.aviso == avisoAndroidStt);
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, redeMovel: true, androidLocalPronto: false, androidPronto: false));
  assert(p.rota == 'nuvem' && p.avisoNuvem == avisoNuvemSttVoz && p.aviso.contains('economia (rede móvel)'));
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, bateria: 15, carregando: false));
  assert(p.economia && p.rota == 'aparelho' && p.motivoEconomia == 'bateria em 15%');
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, bateria: 15, carregando: true));
  assert(!p.economia && p.rota == 'nuvem');
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, bateria: 20, carregando: false));
  assert(p.economia && p.motivoEconomia == 'bateria em 20%');
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, bateria: 21, carregando: false));
  assert(!p.economia && p.rota == 'nuvem');
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, bateria: -5, carregando: false, androidLocalPronto: true));
  assert(p.economia && p.motivoEconomia == 'bateria em 0%');
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, bateria: 999, carregando: false));
  assert(!p.economia && p.rota == 'nuvem');
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      preferencia: 'groq', groqComChave: true, redeMovel: true));
  assert(p.rota == 'nuvem' && p.economia && p.aviso.contains('economia (rede móvel) não troca'));
  p = decidirPoliticaStt(const EstadoPoliticaStt(
      groqComChave: true, preferirLocal: true, redeMovel: true, androidLocalPronto: true));
  assert(p.rota == 'aparelho-local' && p.motivo == 'reconhecimento local preferido (economia: rede móvel)');

  // 8. Aviso de nuvem só existe na rota nuvem.
  const casos = <EstadoPoliticaStt>[
    EstadoPoliticaStt(),
    nuvemConfig,
    EstadoPoliticaStt(redeMovel: true),
    EstadoPoliticaStt(modoEssencial: true),
    EstadoPoliticaStt(bateria: 5, carregando: false),
    EstadoPoliticaStt(preferencia: 'groq', groqComChave: true),
    EstadoPoliticaStt(preferencia: 'groq', groqComChave: false),
    EstadoPoliticaStt(preferencia: 'android'),
    EstadoPoliticaStt(preferencia: 'android-local', androidLocalPronto: true),
    EstadoPoliticaStt(somenteLocal: true, androidLocalPronto: true),
    EstadoPoliticaStt(somenteLocal: true, groqComChave: true),
    EstadoPoliticaStt(preferirLocal: true, groqComChave: true),
    EstadoPoliticaStt(groqComChave: true, redeDisponivel: false),
    EstadoPoliticaStt(groqComChave: false, androidPronto: false, androidLocalPronto: false),
  ];
  const motorDaRota = <String, String>{
    'nuvem': 'groq',
    'aparelho': 'android',
    'aparelho-local': 'android-local',
    'nenhuma': 'nenhum',
  };
  for (final estado in casos) {
    p = decidirPoliticaStt(estado);
    final coerente = p.rota == 'nuvem'
        ? p.saiDoAparelho && p.avisoNuvem == avisoNuvemSttVoz
        : !p.saiDoAparelho && p.avisoNuvem.isEmpty;
    assert(coerente, 'aviso de nuvem fora da rota nuvem (${p.rota})');
    assert(p.motor == motorDaRota[p.rota], 'motor ${p.motor} não combina com ${p.rota}');
  }

  // 9. Texto para a tela.
  p = decidirPoliticaStt(nuvemConfig);
  var t = textoDaPoliticaStt(p);
  assert(t.contains('Transcrição: transcrição na nuvem (Groq Whisper)'));
  assert(t.contains('configurada, com rede') && t.contains(avisoNuvemSttVoz));
  p = decidirPoliticaStt(const EstadoPoliticaStt(preferencia: 'android'));
  t = textoDaPoliticaStt(p);
  assert(t.contains('reconhecimento do Android') && t.contains(avisoAndroidStt) && !t.contains(avisoNuvemSttVoz));
  assert(textoDaPoliticaStt(null) == 'Política de transcrição indisponível.');
  p = decidirPoliticaStt(const EstadoPoliticaStt(preferencia: 'x'));
  assert(textoDaPoliticaStt(p).contains('inválida') && textoDaPoliticaStt(p).contains(p.erro));

  print('ok politica_stt');
}
