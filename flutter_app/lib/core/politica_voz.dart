/// Política de voz neural e aviso de nuvem — Dart puro.
///
/// Espelho do `politica_voz.js` da raiz: decide qual voz deve falar (nuvem,
/// neural baixada no aparelho, voz do aparelho ou nenhuma) e diz quando o texto
/// sai do aparelho. Complementa o `plano_fala.dart` (mesmas regras de economia
/// em rede móvel/bateria baixa/modo essencial) com a voz neural offline e o
/// aviso de nuvem explícitos.
///
/// Preferências:
///  - `auto` (padrão): nuvem quando configurada, com rede e sem economia;
///    senão voz neural baixada; senão voz do aparelho; senão nenhuma;
///  - `aparelho`: só a síntese do aparelho; nunca usa nuvem;
///  - `neural`: voz neural baixada; sem ela, voz do aparelho; nunca usa nuvem;
///  - `nuvem` (ou `forcarNuvem: true`): nuvem quando houver chave, ligada e
///    rede; a economia não troca a voz; sem nuvem, cai para neural e depois
///    aparelho, explicando o motivo.
///
/// O aviso de nuvem só existe quando a rota escolhida é `nuvem`
/// (`saiDoAparelho: true`).
library;

const preferenciasPoliticaVoz = <String>['auto', 'aparelho', 'neural', 'nuvem'];
const rotasPoliticaVoz = <String>['nuvem', 'neural', 'aparelho', 'nenhuma'];
const servicoNuvemVoz = 'Fish Audio';
const avisoNuvemTtsVoz =
    'Atenção: o texto da resposta sai do aparelho e vai para o serviço de voz na nuvem (Fish Audio).';
const avisoNuvemSttVoz =
    'Atenção: o áudio do microfone sai do aparelho e vai para o serviço de transcrição na nuvem.';

class EstadoPoliticaVoz {
  const EstadoPoliticaVoz({
    this.preferencia = 'auto',
    this.motorAparelhoPronto = true,
    this.vozNeuralOffline = false,
    this.nuvemLigada = false,
    this.nuvemComChave = false,
    this.redeDisponivel = true,
    this.redeMovel = false,
    this.modoEssencial = false,
    this.bateria = 100,
    this.carregando = true,
    this.forcarNuvem = false,
  });

  final String preferencia;
  final bool motorAparelhoPronto;
  final bool vozNeuralOffline;
  final bool nuvemLigada;
  final bool nuvemComChave;
  final bool redeDisponivel;
  final bool redeMovel;
  final bool modoEssencial;
  final int bateria;
  final bool carregando;
  final bool forcarNuvem;
}

class PoliticaVoz {
  const PoliticaVoz({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.rota,
    required this.voz,
    required this.motivo,
    required this.aviso,
    required this.avisoNuvem,
    required this.saiDoAparelho,
    required this.economia,
    required this.motivoEconomia,
    required this.nuvemDisponivel,
    required this.vozNeuralDisponivel,
  });

  final bool ok;
  final String codigo;
  final String erro;

  /// `nuvem`, `neural`, `aparelho` ou `nenhuma`.
  final String rota;

  /// Nome alinhado ao `VozDaFala`: `externa`, `neural`, `aparelho`, `nenhuma`.
  final String voz;
  final String motivo;
  final String aviso;
  final String avisoNuvem;
  final bool saiDoAparelho;
  final bool economia;
  final String motivoEconomia;
  final bool nuvemDisponivel;
  final bool vozNeuralDisponivel;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'ok': ok,
        'codigo': codigo,
        'erro': erro,
        'rota': rota,
        'voz': voz,
        'motivo': motivo,
        'aviso': aviso,
        'avisoNuvem': avisoNuvem,
        'saiDoAparelho': saiDoAparelho,
        'economia': economia,
        'motivoEconomia': motivoEconomia,
        'nuvemDisponivel': nuvemDisponivel,
        'vozNeuralDisponivel': vozNeuralDisponivel,
      };
}

const _vozDaRota = <String, String>{
  'nuvem': 'externa',
  'neural': 'neural',
  'aparelho': 'aparelho',
  'nenhuma': 'nenhuma',
};

const _rotuloRota = <String, String>{
  'nuvem': 'voz na nuvem',
  'neural': 'voz neural baixada no aparelho',
  'aparelho': 'voz do aparelho',
  'nenhuma': 'nenhuma voz',
};

PoliticaVoz _falhaPolitica(String codigo, String erro) => PoliticaVoz(
      ok: false,
      codigo: codigo,
      erro: erro,
      rota: 'nenhuma',
      voz: 'nenhuma',
      motivo: '',
      aviso: erro,
      avisoNuvem: '',
      saiDoAparelho: false,
      economia: false,
      motivoEconomia: '',
      nuvemDisponivel: false,
      vozNeuralDisponivel: false,
    );

PoliticaVoz _resultadoPolitica(
  String rota,
  String motivo,
  String aviso, {
  required bool economia,
  required String motivoEconomia,
  required bool nuvemDisponivel,
  required bool vozNeuralDisponivel,
}) =>
    PoliticaVoz(
      ok: true,
      codigo: '',
      erro: '',
      rota: rota,
      voz: _vozDaRota[rota]!,
      motivo: motivo,
      aviso: aviso,
      avisoNuvem: rota == 'nuvem' ? avisoNuvemTtsVoz : '',
      saiDoAparelho: rota == 'nuvem',
      economia: economia,
      motivoEconomia: motivoEconomia,
      nuvemDisponivel: nuvemDisponivel,
      vozNeuralDisponivel: vozNeuralDisponivel,
    );

/// Decide a rota da voz a partir do estado. Nunca lança.
PoliticaVoz decidirPoliticaVoz(EstadoPoliticaVoz estado) {
  var pref = estado.preferencia.trim().toLowerCase();
  if (pref.isEmpty) pref = 'auto';
  if (pref == 'externa') pref = 'nuvem';
  if (pref == 'offline') pref = 'neural';
  if (!preferenciasPoliticaVoz.contains(pref)) {
    return _falhaPolitica('preferencia',
        'Preferência de voz desconhecida: use ${preferenciasPoliticaVoz.join(', ')}.');
  }
  final motorPronto = estado.motorAparelhoPronto;
  final neural = estado.vozNeuralOffline;
  final nuvemLigada = estado.nuvemLigada;
  final nuvemComChave = estado.nuvemComChave;
  final rede = estado.redeDisponivel;
  final redeMovel = estado.redeMovel;
  final modoEssencial = estado.modoEssencial;
  final carregando = estado.carregando;
  final forcarNuvem = estado.forcarNuvem;
  final bateria = estado.bateria.clamp(0, 100).toInt();
  final bateriaBaixa = bateria <= 20 && !carregando;
  final economia = modoEssencial || redeMovel || bateriaBaixa;
  final motivoEconomia = modoEssencial
      ? 'modo essencial ligado'
      : redeMovel
          ? 'rede móvel'
          : bateriaBaixa
              ? 'bateria em $bateria%'
              : '';
  final nuvemDisponivel = nuvemLigada && nuvemComChave && rede;

  PoliticaVoz r(String rota, String motivo, String aviso) => _resultadoPolitica(
        rota,
        motivo,
        aviso,
        economia: economia,
        motivoEconomia: motivoEconomia,
        nuvemDisponivel: nuvemDisponivel,
        vozNeuralDisponivel: neural,
      );

  PoliticaVoz semNuvem(String motivo, String aviso) {
    if (neural) {
      return r('neural', motivo, '$aviso Usando a voz neural baixada no aparelho.');
    }
    if (motorPronto) {
      return r('aparelho', motivo, '$aviso Usando a voz do aparelho.');
    }
    return r('nenhuma', motivo,
        '$aviso Nenhuma voz respondeu neste aparelho: a resposta continua na tela.');
  }

  if (pref == 'aparelho') {
    if (motorPronto) return r('aparelho', 'voz do aparelho escolhida', '');
    return r('nenhuma', 'voz do aparelho escolhida, mas o motor não está pronto',
        'A voz do aparelho não está pronta e a preferência pede só o aparelho.');
  }
  if (pref == 'neural') {
    if (neural) return r('neural', 'voz neural baixada escolhida', '');
    if (motorPronto) {
      return r('aparelho', 'voz neural offline não instalada',
          'A voz neural offline não está instalada; usando a voz do aparelho.');
    }
    return r('nenhuma', 'voz neural offline não instalada e motor do aparelho fora',
        'A voz neural offline não está instalada e a voz do aparelho não está pronta; a resposta continua na tela.');
  }
  if (pref == 'nuvem' || forcarNuvem) {
    if (nuvemDisponivel) {
      return r(
          'nuvem',
          'voz na nuvem escolhida',
          economia
              ? 'Voz externa sempre: a economia ($motivoEconomia) não troca a voz.'
              : '');
    }
    final motivoFalha = !nuvemLigada
        ? 'a voz na nuvem está desligada'
        : !nuvemComChave
            ? 'falta a chave do serviço de voz'
            : 'sem rede agora';
    return semNuvem(
        'nuvem indisponível: $motivoFalha', 'Voz na nuvem indisponível ($motivoFalha).');
  }

  // auto
  if (nuvemDisponivel && !economia) {
    return r('nuvem', 'voz na nuvem configurada, com rede e sem economia', '');
  }
  if (economia) {
    final motivoEco = 'economia ($motivoEconomia)';
    if (neural) {
      return r('neural', motivoEco,
          'Voz neural do aparelho ($motivoEconomia): a voz na nuvem fica para quando a economia não estiver valendo.');
    }
    if (motorPronto) {
      return r('aparelho', motivoEco,
          'Voz do aparelho ($motivoEconomia): a voz externa fica para quando a economia não estiver valendo.');
    }
    return r('nenhuma', motivoEco,
        'Economia ligada ($motivoEconomia) e o motor do aparelho não está pronto: a resposta continua na tela.');
  }
  if (!nuvemLigada || !nuvemComChave) {
    if (neural) return r('neural', 'voz neural baixada; nuvem não configurada', '');
    if (motorPronto) return r('aparelho', 'voz do aparelho; nuvem não configurada', '');
    return r('nenhuma', 'sem nuvem, sem voz neural e sem motor do aparelho',
        'Nenhuma voz disponível: a resposta continua na tela.');
  }
  if (!rede) {
    if (neural) {
      return r('neural', 'sem rede; usando a voz neural baixada',
          'Sem rede: a voz neural do aparelho assume.');
    }
    if (motorPronto) {
      return r('aparelho', 'sem rede; usando a voz do aparelho',
          'Sem rede: a voz do aparelho assume.');
    }
    return r('nenhuma', 'sem rede e sem motor do aparelho',
        'Sem rede e sem voz local: a resposta continua na tela.');
  }
  if (neural) return r('neural', 'voz neural baixada', '');
  if (motorPronto) return r('aparelho', 'voz do aparelho', '');
  return r('nenhuma', 'nenhuma voz disponível',
      'Nenhuma voz disponível: a resposta continua na tela.');
}

/// Aviso escrito do que sai do aparelho quando a rota é nuvem (`tts` ou `stt`).
String avisoDeNuvem(String tipo) {
  final t = tipo.trim().toLowerCase();
  if (t == 'tts' || t == 'fala' || t == 'voz') return avisoNuvemTtsVoz;
  if (t == 'stt' || t == 'transcricao' || t == 'áudio' || t == 'audio' || t == 'microfone') {
    return avisoNuvemSttVoz;
  }
  return '';
}

/// Texto curto para a tela de ajustes.
String textoDaPoliticaVoz(PoliticaVoz p) {
  if (!p.ok) return 'Política de voz inválida: ${p.erro}.';
  final partes = <String>[
    'Voz escolhida: ${_rotuloRota[p.rota]} — ${p.motivo}.',
  ];
  if (p.aviso.isNotEmpty) partes.add(p.aviso);
  if (p.avisoNuvem.isNotEmpty) partes.add(p.avisoNuvem);
  return partes.join(' ');
}

/// Lista fixa para a tela de ajustes mostrar o que sai do aparelho.
const avisosDaTelaVoz = <String>[avisoNuvemTtsVoz, avisoNuvemSttVoz];

Object? _lerAjusteVoz(Object? ajustes, Object? aparelho, List<String> chaves) {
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

bool _boolAjusteVoz(
    Object? ajustes, Object? aparelho, List<String> chaves, bool padrao) {
  final valor = _lerAjusteVoz(ajustes, aparelho, chaves);
  return valor is bool ? valor : padrao;
}

int _bateriaDosAjustes(
    Object? ajustes, Object? aparelho, List<String> chaves, int padrao) {
  final valor = _lerAjusteVoz(ajustes, aparelho, chaves);
  return valor is num && valor.isFinite ? valor.round() : padrao;
}

/// Monta o estado da política de voz a partir dos ajustes salvos e do estado
/// do aparelho (que tem prioridade). Aceita nomes em snake_case e camelCase.
EstadoPoliticaVoz estadoVozDosAjustes(Object? ajustes, [Object? aparelho]) {
  final prefBruta = _lerAjusteVoz(ajustes, aparelho,
      const ['preferencia_voz', 'preferenciaVoz', 'preferencia']);
  var pref = prefBruta == null ? '' : prefBruta.toString().trim();
  if (pref.isEmpty) pref = 'auto';
  return EstadoPoliticaVoz(
    preferencia: pref,
    motorAparelhoPronto: _boolAjusteVoz(ajustes, aparelho,
        const ['motorAparelhoPronto', 'motor_pronto', 'voz_motor_pronto', 'motorPronto'], true),
    vozNeuralOffline: _boolAjusteVoz(ajustes, aparelho,
        const ['vozNeuralOffline', 'voz_neural_baixada', 'vozNeuralBaixada', 'voz_neural_offline'], false),
    nuvemLigada: _boolAjusteVoz(ajustes, aparelho,
        const ['nuvemLigada', 'voz_nuvem_ligada', 'vozNuvemLigada'], false),
    nuvemComChave: _boolAjusteVoz(ajustes, aparelho,
        const ['nuvemComChave', 'voz_nuvem_com_chave', 'vozNuvemComChave'], false),
    redeDisponivel: _boolAjusteVoz(ajustes, aparelho,
        const ['redeDisponivel', 'rede_disponivel'], true),
    redeMovel: _boolAjusteVoz(ajustes, aparelho,
        const ['redeMovel', 'rede_movel'], false),
    modoEssencial: _boolAjusteVoz(ajustes, aparelho,
        const ['modoEssencial', 'modo_essencial'], false),
    bateria: _bateriaDosAjustes(ajustes, aparelho, const ['bateria'], 100),
    carregando: _boolAjusteVoz(ajustes, aparelho, const ['carregando'], true),
    forcarNuvem: _boolAjusteVoz(ajustes, aparelho,
        const ['forcarNuvem', 'voz_sempre_nuvem', 'vozSempreNuvem', 'sempre_nuvem'], false),
  );
}

