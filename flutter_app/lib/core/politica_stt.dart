/// Política de transcrição (STT) local/nuvem e aviso de nuvem — Dart puro.
///
/// Espelho do `politica_stt.js` da raiz: decide como transcrever o áudio
/// (Groq Whisper na nuvem, reconhecedor do Android ou reconhecimento local no
/// aparelho) e diz quando o áudio sai do aparelho. Reaproveita o aviso de
/// nuvem da [politica_voz.dart] para o texto ser o mesmo na tela de ajustes.
///
/// Preferências:
///  - `auto` (padrão): nuvem quando configurada e com rede, sem economia;
///    preferindo local/economia, usa o local; senão Android; senão nuvem;
///    senão nenhuma;
///  - `groq` (aliases `nuvem`, `whisper`): só Groq Whisper; nunca cai no Android;
///  - `android` (alias `aparelho`): reconhecedor do Android; nunca usa a nuvem;
///  - `android-local` (aliases `local`, `offline`): só reconhecimento local.
///
/// Regras de segurança:
///  - `somenteLocal: true` proíbe a nuvem em qualquer preferência e só usa o
///    reconhecimento local no aparelho (modelo local pronto);
///  - o aviso de nuvem (`avisoNuvem`) e `saiDoAparelho: true` só existem quando
///    a rota escolhida é a nuvem;
///  - a rota `aparelho` avisa que o reconhecedor do Android é do sistema e pode
///    usar a rede conforme o aparelho, sem o JARVIS enviar o áudio.
library;

import 'politica_voz.dart' show avisoDeNuvem, avisoNuvemSttVoz;

const preferenciasPoliticaStt = <String>['auto', 'groq', 'android', 'android-local'];
const rotasPoliticaStt = <String>['nuvem', 'aparelho', 'aparelho-local', 'nenhuma'];
const motoresPoliticaStt = <String>['groq', 'android', 'android-local', 'nenhum'];
const avisoAndroidStt =
    'O reconhecimento do Android é do sistema e pode usar a rede conforme o aparelho; o JARVIS não envia o áudio para a nuvem por esta rota.';

const _aliasesStt = <String, String>{
  'auto': 'auto',
  'groq': 'groq',
  'nuvem': 'groq',
  'whisper': 'groq',
  'android': 'android',
  'aparelho': 'android',
  'android-local': 'android-local',
  'local': 'android-local',
  'offline': 'android-local',
};

const _rotuloRotaStt = <String, String>{
  'nuvem': 'transcrição na nuvem (Groq Whisper)',
  'aparelho': 'reconhecimento do Android',
  'aparelho-local': 'reconhecimento local no aparelho',
  'nenhuma': 'nenhuma transcrição',
};

const _motorDaRotaStt = <String, String>{
  'nuvem': 'groq',
  'aparelho': 'android',
  'aparelho-local': 'android-local',
  'nenhuma': 'nenhum',
};

class EstadoPoliticaStt {
  const EstadoPoliticaStt({
    this.preferencia = 'auto',
    this.groqComChave = false,
    this.redeDisponivel = true,
    this.androidPronto = true,
    this.androidLocalPronto = false,
    this.somenteLocal = false,
    this.preferirLocal = false,
    this.modoEssencial = false,
    this.redeMovel = false,
    this.bateria = 100,
    this.carregando = true,
  });

  final String preferencia;
  final bool groqComChave;
  final bool redeDisponivel;
  final bool androidPronto;
  final bool androidLocalPronto;
  final bool somenteLocal;
  final bool preferirLocal;
  final bool modoEssencial;
  final bool redeMovel;
  final int bateria;
  final bool carregando;
}

class PoliticaStt {
  const PoliticaStt({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.rota,
    required this.motor,
    required this.preferencia,
    required this.motivo,
    required this.aviso,
    required this.avisoNuvem,
    required this.saiDoAparelho,
    required this.economia,
    required this.motivoEconomia,
    required this.nuvemDisponivel,
    required this.localDisponivel,
    required this.modeloLocalDisponivel,
  });

  final bool ok;
  final String codigo;
  final String erro;

  /// `nuvem`, `aparelho`, `aparelho-local` ou `nenhuma`.
  final String rota;

  /// `groq`, `android`, `android-local` ou `nenhum`.
  final String motor;

  /// Preferência resolvida (`auto`, `groq`, `android` ou `android-local`).
  final String preferencia;
  final String motivo;
  final String aviso;
  final String avisoNuvem;
  final bool saiDoAparelho;
  final bool economia;
  final String motivoEconomia;
  final bool nuvemDisponivel;
  final bool localDisponivel;
  final bool modeloLocalDisponivel;
}

PoliticaStt _falhaStt(String codigo, String mensagem) => PoliticaStt(
      ok: false,
      codigo: codigo,
      erro: mensagem,
      rota: 'nenhuma',
      motor: 'nenhum',
      preferencia: 'auto',
      motivo: '',
      aviso: mensagem,
      avisoNuvem: '',
      saiDoAparelho: false,
      economia: false,
      motivoEconomia: '',
      nuvemDisponivel: false,
      localDisponivel: false,
      modeloLocalDisponivel: false,
    );

PoliticaStt _resultadoStt(
  String rota,
  String motivo,
  String aviso, {
  required String preferencia,
  required bool economia,
  required String motivoEconomia,
  required bool nuvemDisponivel,
  required bool localDisponivel,
  required bool modeloLocalDisponivel,
}) =>
    PoliticaStt(
      ok: true,
      codigo: '',
      erro: '',
      rota: rota,
      motor: _motorDaRotaStt[rota]!,
      preferencia: preferencia,
      motivo: motivo,
      aviso: aviso,
      avisoNuvem: rota == 'nuvem' ? avisoNuvemSttVoz : '',
      saiDoAparelho: rota == 'nuvem',
      economia: economia,
      motivoEconomia: motivoEconomia,
      nuvemDisponivel: nuvemDisponivel,
      localDisponivel: localDisponivel,
      modeloLocalDisponivel: modeloLocalDisponivel,
    );

/// Decide a rota da transcrição a partir do estado. Nunca lança.
PoliticaStt decidirPoliticaStt([EstadoPoliticaStt? estado]) {
  final e = estado ?? const EstadoPoliticaStt();
  var bruta = e.preferencia.trim().toLowerCase();
  if (bruta.isEmpty) bruta = 'auto';
  final pref = _aliasesStt[bruta];
  if (pref == null) {
    return _falhaStt('preferencia',
        'Preferência de transcrição desconhecida: use auto, groq, android ou android-local.');
  }
  final groqChave = e.groqComChave;
  final rede = e.redeDisponivel;
  final androidPronto = e.androidPronto;
  final localPronto = e.androidLocalPronto;
  final somenteLocal = e.somenteLocal;
  final preferirLocal = e.preferirLocal;
  final modoEssencial = e.modoEssencial;
  final redeMovel = e.redeMovel;
  final carregando = e.carregando;
  final bateria = e.bateria.clamp(0, 100).toInt();
  final bateriaBaixa = bateria <= 20 && !carregando;
  final economia = modoEssencial || redeMovel || bateriaBaixa;
  final motivoEconomia = modoEssencial
      ? 'modo essencial ligado'
      : redeMovel
          ? 'rede móvel'
          : bateriaBaixa
              ? 'bateria em $bateria%'
              : '';
  final nuvemDisponivel = groqChave && rede;
  final localDisponivel = androidPronto || localPronto;

  PoliticaStt r(String rota, String motivo, String aviso) => _resultadoStt(
        rota,
        motivo,
        aviso,
        preferencia: pref,
        economia: economia,
        motivoEconomia: motivoEconomia,
        nuvemDisponivel: nuvemDisponivel,
        localDisponivel: localDisponivel,
        modeloLocalDisponivel: localPronto,
      );

  if (somenteLocal) {
    if (localPronto) {
      return r('aparelho-local', 'reconhecimento local no aparelho (modo somente local)', '');
    }
    return r('nenhuma', 'modo somente local pedido, mas não há modelo local pronto',
        'O modo somente local está ligado e não há reconhecimento no aparelho pronto: o áudio não sai do aparelho e a transcrição fica indisponível.');
  }
  if (pref == 'android-local') {
    if (localPronto) return r('aparelho-local', 'reconhecimento local no aparelho escolhido', '');
    return r('nenhuma', 'reconhecimento local escolhido, mas não está pronto',
        'O reconhecimento local no aparelho não está pronto; a preferência pede só o modo local.');
  }
  if (pref == 'android') {
    if (androidPronto) return r('aparelho', 'reconhecimento do Android escolhido', avisoAndroidStt);
    return r('nenhuma', 'reconhecimento do Android escolhido, mas não está pronto',
        'O reconhecimento do Android não está pronto e a preferência não usa a nuvem.');
  }
  if (pref == 'groq') {
    if (nuvemDisponivel) {
      return r(
          'nuvem',
          'transcrição Groq Whisper escolhida',
          economia
              ? 'Nuvem escolhida: a economia ($motivoEconomia) não troca a transcrição.'
              : '');
    }
    final motivoFalha = !groqChave ? 'falta a chave da Groq' : 'sem rede agora';
    return r('nenhuma', 'nuvem indisponível: $motivoFalha',
        'Transcrição na nuvem indisponível ($motivoFalha); a preferência não usa o reconhecimento do aparelho.');
  }

  // auto
  if (preferirLocal || economia) {
    final modo = preferirLocal && economia
        ? 'reconhecimento local preferido (economia: $motivoEconomia)'
        : preferirLocal
            ? 'reconhecimento local preferido'
            : 'economia ($motivoEconomia): reconhecimento no aparelho';
    if (localPronto) return r('aparelho-local', modo, '');
    if (androidPronto) {
      return r('aparelho', '$modo; sem modelo local, usando o reconhecimento do Android', avisoAndroidStt);
    }
    if (nuvemDisponivel) {
      return r(
          'nuvem',
          'sem reconhecimento local pronto; usando a nuvem',
          'Não há reconhecimento local pronto${economia ? '; a economia ($motivoEconomia) não impede a nuvem quando não há alternativa local' : ''}.');
    }
    return r('nenhuma', 'sem reconhecimento local e sem nuvem disponível',
        'Nenhuma transcrição disponível: o áudio não sai do aparelho e a mensagem precisa ser digitada.');
  }
  if (nuvemDisponivel) {
    return r('nuvem', 'transcrição Groq Whisper configurada, com rede', '');
  }
  final faltaNuvem = !groqChave ? 'nuvem não configurada (falta a chave da Groq)' : 'sem rede';
  if (localPronto) {
    return r('aparelho-local', 'sem nuvem ($faltaNuvem); usando o reconhecimento local no aparelho', '');
  }
  if (androidPronto) {
    return r('aparelho', 'sem nuvem ($faltaNuvem); usando o reconhecimento do Android', avisoAndroidStt);
  }
  return r('nenhuma', 'sem nuvem e sem reconhecimento no aparelho',
      'Nenhuma transcrição disponível: digite a mensagem.');
}

/// Aviso de nuvem da transcrição (o mesmo texto da política de voz).
String avisoDeNuvemStt() => avisoDeNuvem('stt');

/// Texto curto para a tela de ajustes.
String textoDaPoliticaStt(PoliticaStt? p) {
  if (p == null) return 'Política de transcrição indisponível.';
  if (!p.ok) return 'Política de transcrição inválida: ${p.erro}.';
  final partes = <String>[
    'Transcrição: ${_rotuloRotaStt[p.rota]} — ${p.motivo}.',
  ];
  if (p.aviso.isNotEmpty) partes.add(p.aviso);
  if (p.avisoNuvem.isNotEmpty) partes.add(p.avisoNuvem);
  return partes.join(' ');
}

/// Lista fixa para a tela de ajustes mostrar o que sai do aparelho.
const avisosDaTelaStt = <String>[avisoNuvemSttVoz];

Object? _lerAjusteStt(Object? ajustes, Object? aparelho, List<String> chaves) {
  for (final fonte in <Object?>[aparelho, ajustes]) {
    if (fonte is Map) {
      for (final chave in chaves) {
        if (fonte.containsKey(chave) && fonte[chave] != null) {
          return fonte[chave];
        }
      }
    }
  }
  return null;
}

bool _boolAjusteStt(
    Object? ajustes, Object? aparelho, List<String> chaves, bool padrao) {
  final valor = _lerAjusteStt(ajustes, aparelho, chaves);
  return valor is bool ? valor : padrao;
}

int _bateriaDosAjustesStt(
    Object? ajustes, Object? aparelho, List<String> chaves, int padrao) {
  final valor = _lerAjusteStt(ajustes, aparelho, chaves);
  return valor is num && valor.isFinite ? valor.round() : padrao;
}

/// Monta o estado de STT a partir dos ajustes salvos e do aparelho (prioridade).
/// Aceita os nomes em snake_case e camelCase usados pelo app e pelo PC.
EstadoPoliticaStt estadoSttDosAjustes(Object? ajustes, [Object? aparelho]) {
  final prefBruta = _lerAjusteStt(ajustes, aparelho,
      const ['preferencia_stt', 'preferenciaStt', 'motor', 'stt_motor', 'motor_stt']);
  var pref = prefBruta == null ? '' : prefBruta.toString().trim();
  if (pref.isEmpty) pref = 'auto';
  return EstadoPoliticaStt(
    preferencia: pref,
    groqComChave: _boolAjusteStt(ajustes, aparelho,
        const ['groqComChave', 'groq_com_chave', 'stt_groq_com_chave'], false),
    redeDisponivel: _boolAjusteStt(ajustes, aparelho,
        const ['redeDisponivel', 'rede_disponivel'], true),
    androidPronto: _boolAjusteStt(ajustes, aparelho,
        const ['androidPronto', 'android_pronto', 'reconhecedor_android_pronto'], true),
    androidLocalPronto: _boolAjusteStt(ajustes, aparelho,
        const ['androidLocalPronto', 'android_local_pronto', 'modelo_local_pronto', 'modeloLocalPronto', 'local_pronto'], false),
    somenteLocal: _boolAjusteStt(ajustes, aparelho,
        const ['somenteLocal', 'somente_local', 'stt_somente_local'], false),
    preferirLocal: _boolAjusteStt(ajustes, aparelho,
        const ['preferirLocal', 'preferir_local', 'stt_preferir_local'], false),
    modoEssencial: _boolAjusteStt(ajustes, aparelho,
        const ['modoEssencial', 'modo_essencial'], false),
    redeMovel: _boolAjusteStt(ajustes, aparelho,
        const ['redeMovel', 'rede_movel'], false),
    bateria: _bateriaDosAjustesStt(ajustes, aparelho, const ['bateria'], 100),
    carregando: _boolAjusteStt(ajustes, aparelho, const ['carregando'], true),
  );
}

/// Decide a transcrição direto dos ajustes salvos e do estado do aparelho.
PoliticaStt decidirSttDosAjustes(Object? ajustes, [Object? aparelho]) =>
    decidirPoliticaStt(estadoSttDosAjustes(ajustes, aparelho));

