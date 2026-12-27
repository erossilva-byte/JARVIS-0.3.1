/// Plano de fala — quem fala, com qual voz e até quanto texto.
///
/// Dart puro (sem Flutter, sem rede): a tela só fornece o estado do aparelho e o
/// plano diz o que fazer. É aqui que ficam as três regras que faltavam:
///
/// 1. **nunca engolir a resposta em silêncio** — sem motor de síntese e sem voz
///    externa, o plano explica o motivo em vez de devolver “não falou”;
/// 2. **economia** — em rede móvel, bateria baixa ou modo essencial a voz
///    externa (que custa cota) não é chamada e a resposta falada é mais curta;
/// 3. **não falar por cima do microfone** — com o microfone aberto o plano
///    manda calar, para o JARVIS não se ouvir e se ativar de novo.
library;

import 'politica_voz.dart'
    show EstadoPoliticaVoz, avisoDeNuvem, decidirPoliticaVoz, estadoVozDosAjustes;
import 'voz_externa.dart';

/// Quem fala a resposta.
enum VozDaFala {
  /// Voz neural do serviço externo (Fish Audio), quando está configurada.
  externa,

  /// Voz neural baixada no aparelho: offline, sem chave e sem cota.
  neural,

  /// Síntese do próprio aparelho: grátis, offline e sempre disponível.
  aparelho,

  /// Nada fala; [PlanoDeFala.aviso] diz por quê.
  nenhuma,
}

/// Retrato do aparelho no momento da fala. Os padrões não mudam o
/// comportamento antigo: motor pronto, sem voz externa, sem economia.
class EstadoDaVoz {
  const EstadoDaVoz({
    this.motorPronto = true,
    this.motorErro = '',
    this.externaPronta = false,
    this.redeMovel = false,
    this.bateria = 100,
    this.carregando = true,
    this.modoEssencial = false,
    this.forcarExterna = false,
  });

  /// O motor de síntese do aparelho iniciou e aceitou falar.
  final bool motorPronto;

  /// Por que ele não está pronto, quando não está.
  final String motorErro;

  /// A voz externa tem chave e está ligada.
  final bool externaPronta;

  /// O aparelho está em rede móvel agora.
  final bool redeMovel;

  /// Bateria em porcentagem (0–100).
  final int bateria;

  /// Está carregando: bateria baixa carregando não é motivo para economia.
  final bool carregando;

  /// “Falar só o essencial” ligado à mão.
  final bool modoEssencial;

  /// “Sempre externa”: a economia não troca a voz da nuvem pela do aparelho.
  ///
  /// Vale o que o usuário pediu: com ele ligado, rede móvel e bateria baixa
  /// deixam de ser motivo para falar com a voz do aparelho — só falta de
  /// chave, de rede ou o prazo estourado trocam a voz.
  final bool forcarExterna;

  bool get bateriaBaixa => bateria <= 20 && !carregando;

  /// Modo econômico: voz externa desligada e fala mais curta.
  bool get economico => modoEssencial || redeMovel || bateriaBaixa;

  /// Motivo curto da economia, para a tela poder mostrar.
  String get motivoEconomia {
    if (modoEssencial) return 'modo essencial ligado';
    if (redeMovel) return 'rede móvel';
    if (bateriaBaixa) return 'bateria em $bateria%';
    return '';
  }

  EstadoDaVoz copiarCom({
    bool? motorPronto,
    String? motorErro,
    bool? externaPronta,
    bool? redeMovel,
    int? bateria,
    bool? carregando,
    bool? modoEssencial,
    bool? forcarExterna,
  }) =>
      EstadoDaVoz(
        motorPronto: motorPronto ?? this.motorPronto,
        motorErro: motorErro ?? this.motorErro,
        externaPronta: externaPronta ?? this.externaPronta,
        redeMovel: redeMovel ?? this.redeMovel,
        bateria: bateria ?? this.bateria,
        carregando: carregando ?? this.carregando,
        modoEssencial: modoEssencial ?? this.modoEssencial,
        forcarExterna: forcarExterna ?? this.forcarExterna,
      );
}

/// Limite de caracteres por resposta falada.
///
/// O resto continua na tela: falar 1800 caracteres em rede móvel gasta cota e
/// tempo sem acrescentar nada ao que a pessoa já está lendo.
const limiteFalaNormal = 1800;
const limiteFalaEconomico = 600;
const limiteFalaEssencial = 320;

class PlanoDeFala {
  const PlanoDeFala({
    required this.voz,
    required this.limiteCaracteres,
    this.aviso = '',
    this.avisoNuvem = '',
    this.motivo = '',
    this.rota = '',
  });

  final VozDaFala voz;
  final int limiteCaracteres;

  /// Explicação quando nada fala, ou observação quando a economia entrou.
  final String aviso;

  /// Aviso de que o texto sai do aparelho; só existe quando [voz] é externa.
  final String avisoNuvem;

  /// Motivo curto da política de voz, quando o plano veio dela.
  final String motivo;

  /// Rota da política: `nuvem`, `neural`, `aparelho` ou `nenhuma`.
  final String rota;

  bool get falar => voz != VozDaFala.nenhuma;
  bool get economizou => voz == VozDaFala.aparelho && limiteCaracteres < limiteFalaNormal;

  static const silencioSemTexto = PlanoDeFala(
    voz: VozDaFala.nenhuma,
    limiteCaracteres: 0,
    aviso: 'Não há texto para falar.',
  );

  static const silencioMicrofone = PlanoDeFala(
    voz: VozDaFala.nenhuma,
    limiteCaracteres: 0,
    aviso: 'O microfone está aberto: a fala espera ele fechar para não se '
        'ouvir e se ativar de novo.',
  );
}

/// Decide o que fazer com a resposta, dado o estado do aparelho.
///
/// [caracteres] é o tamanho do texto já limpo para fala. Não decide o conteúdo:
/// quem chama ainda recorta com [recortarParaFala].
PlanoDeFala planejarFala(
  EstadoDaVoz estado, {
  required int caracteres,
  bool microfoneAberto = false,
}) {
  if (caracteres <= 0) return PlanoDeFala.silencioSemTexto;
  if (microfoneAberto) return PlanoDeFala.silencioMicrofone;

  // Com “sempre externa”, a economia não encurta a fala: quem escolheu a voz
  // da nuvem escolheu também o texto inteiro nela.
  final limite = estado.forcarExterna
      ? limiteFalaNormal
      : estado.modoEssencial
          ? limiteFalaEssencial
          : (estado.economico ? limiteFalaEconomico : limiteFalaNormal);

  if (estado.externaPronta && (estado.forcarExterna || !estado.economico)) {
    return PlanoDeFala(
      voz: VozDaFala.externa,
      limiteCaracteres: limite,
      aviso: estado.forcarExterna && estado.economico
          ? 'Voz externa sempre: a economia (${estado.motivoEconomia}) não '
              'troca a voz.'
          : '',
      avisoNuvem: avisoDeNuvem('tts'),
    );
  }
  if (estado.motorPronto) {
    return PlanoDeFala(
      voz: VozDaFala.aparelho,
      limiteCaracteres: limite,
      aviso: estado.economico
          ? 'Voz do aparelho (${estado.motivoEconomia}): a voz externa fica '
              'para quando a economia não estiver valendo.'
          : '',
    );
  }
  final motivo = estado.motorErro.trim().isNotEmpty
      ? estado.motorErro.trim()
      : 'Nenhum motor de síntese respondeu neste aparelho.';
  return PlanoDeFala(
    voz: VozDaFala.nenhuma,
    limiteCaracteres: 0,
    aviso: '$motivo A resposta continua na tela; para ouvir, instale ou '
        'ative a síntese de voz do Android com a voz em português do Brasil.',
  );
}

/// Plano de fala guiado pela política de voz.
///
/// Decisão pura: só usa o estado informado. A voz externa (nuvem) só aparece
/// na rota `nuvem`, com o aviso de que o texto sai do aparelho; a voz neural
/// baixada e a do aparelho nunca levam esse aviso. Em economia a fala fica
/// mais curta, exceto quando a própria política manteve a nuvem (preferência
/// `nuvem` ou “sempre nuvem”).
PlanoDeFala planejarFalaComPolitica(
  EstadoPoliticaVoz estado, {
  required int caracteres,
  bool microfoneAberto = false,
}) {
  if (caracteres <= 0) return PlanoDeFala.silencioSemTexto;
  if (microfoneAberto) return PlanoDeFala.silencioMicrofone;

  final p = decidirPoliticaVoz(estado);
  if (!p.ok) {
    return PlanoDeFala(
      voz: VozDaFala.nenhuma,
      limiteCaracteres: 0,
      aviso: p.aviso.isNotEmpty ? p.aviso : p.erro,
      motivo: '',
      rota: p.rota,
    );
  }
  if (p.rota == 'nenhuma') {
    return PlanoDeFala(
      voz: VozDaFala.nenhuma,
      limiteCaracteres: 0,
      aviso: p.aviso.isNotEmpty
          ? p.aviso
          : 'Nenhuma voz disponível: a resposta continua na tela.',
      motivo: p.motivo,
      rota: p.rota,
    );
  }

  final limite = p.rota == 'nuvem'
      ? limiteFalaNormal
      : estado.modoEssencial
          ? limiteFalaEssencial
          : p.economia
              ? limiteFalaEconomico
              : limiteFalaNormal;
  final voz = p.rota == 'nuvem'
      ? VozDaFala.externa
      : p.rota == 'neural'
          ? VozDaFala.neural
          : VozDaFala.aparelho;
  return PlanoDeFala(
    voz: voz,
    limiteCaracteres: limite,
    aviso: p.aviso,
    avisoNuvem: p.rota == 'nuvem' ? p.avisoNuvem : '',
    motivo: p.motivo,
    rota: p.rota,
  );
}

/// Planeja a fala direto dos ajustes salvos e do estado do aparelho, já
/// aplicando a política de voz. [aparelho] tem prioridade sobre [ajustes].
PlanoDeFala planejarFalaDosAjustes(
  Object? ajustes, {
  required int caracteres,
  bool microfoneAberto = false,
  Object? aparelho,
}) =>
    planejarFalaComPolitica(
      estadoVozDosAjustes(ajustes, aparelho),
      caracteres: caracteres,
      microfoneAberto: microfoneAberto,
    );

class RecorteDeFala {
  const RecorteDeFala(this.texto, {required this.cortou});
  final String texto;
  final bool cortou;
}

/// Corta o texto no limite, procurando uma pausa para não emendar palavras.
///
/// Devolve o texto inteiro quando ele cabe; caso contrário, fecha com “…” para
/// a pessoa saber que o resto ficou só na tela.
RecorteDeFala recortarParaFala(String texto, int limite) {
  final limpo = texto.trim();
  if (limite <= 0 || limpo.isEmpty) return RecorteDeFala(limpo, cortou: false);
  if (limpo.length <= limite) return RecorteDeFala(limpo, cortou: false);

  var corte = -1;
  for (final pausa in const ['. ', '! ', '? ', '; ', ', ']) {
    final achado = limpo.lastIndexOf(pausa, limite);
    if (achado > corte) corte = achado + 1;
  }
  if (corte < limite ~/ 3) corte = limite;
  var texto2 = limpo.substring(0, corte).trimRight();
  texto2 = texto2.replaceAll(RegExp(r'[,;:]+$'), '').trimRight();
  if (!texto2.endsWith('.') && !texto2.endsWith('!') && !texto2.endsWith('?')) {
    texto2 = '$texto2…';
  }
  return RecorteDeFala(texto2, cortou: true);
}

/// Prazos oferecidos para a voz externa, em segundos.
///
/// Curto para rede boa, longo para quem aceita esperar a nuvem em vez de ouvir
/// o aparelho.
const prazosDeVozExterna = <int>[3, 6, 10];

/// Prazo válido: o pedido, ou o padrão quando o valor salvo não está na lista.
Duration prazoDeSegundos(int segundos) => Duration(
      seconds: prazosDeVozExterna.contains(segundos)
          ? segundos
          : prazoVozExternaPadrao.inSeconds,
    );

/// Chave estável do cache de áudio: texto + voz, sem guardar o texto em claro
/// no nome do arquivo.
///
/// **Por perfil**: a voz entra na conta (`voz: id`), então trocar o ID — JARVIS,
/// ULTRON, outra voz do serviço — nunca reaproveita o MP3 gerado com o timbre
/// anterior. Mesma voz + mesmo texto continua caindo no mesmo arquivo.
///
/// FNV-1a de 32 bits em hexadecimal. Não é criptografia — é só um nome curto e
/// determinístico.
String chaveCacheFala(String texto, {String voz = ''}) {
  var hash = 0x811c9dc5;
  for (final unidade in '${voz.trim()}|${texto.trim()}'.runes) {
    hash ^= unidade;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}
