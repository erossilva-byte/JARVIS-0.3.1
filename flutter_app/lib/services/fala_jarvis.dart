import 'dart:async';

import '../core/diagnostico_voz.dart';
import '../core/estado_voz.dart';
import '../core/persona.dart';
import '../core/plano_fala.dart';
import 'persona_store.dart';
import 'voz_externa_service.dart';
import 'voz_jarvis.dart';
import 'voz_neural_service.dart';

/// Fala de resposta: tenta o Fish Audio quando ele está ligado e, se faltar
/// chave, rede, cota, tempo ou o aparelho não tocar o MP3, usa a voz do Android.
///
/// A falha da voz externa nunca deixa o JARVIS mudo: por isso o caminho local é
/// sempre o último recurso, e o motivo fica em [ultimoErro] para a tela poder
/// explicar quando o usuário pediu para ouvir.
///
/// ## Por que a fala começava tarde
///
/// Cada frase era gerada na hora de falar: com a voz externa, o texto já estava
/// na tela e o áudio só começava depois de uma ida à nuvem — e a frase seguinte
/// só era pedida quando a anterior acabava, somando as esperas. Agora a geração
/// é adiantada ([preparar]) enquanto a frase anterior toca, e a primeira frase
/// tem prazo curto: se a nuvem não responder, a voz do aparelho fala na hora e
/// o resto da resposta continua nela, sem trocar de voz no meio.
class FalaJarvis {
  FalaJarvis({
    VozJarvis? local,
    VozExternaService? externa,
    VozNeural? neural,
    bool Function()? externaPronta,
    EstadoDaVoz Function()? estado,
    bool Function()? microfoneAberto,
    Persona Function()? persona,
    this.prazoExterna,
  }) : _local = local ?? const VozJarvis(),
        _externa = externa ?? VozExternaService(),
        _neural = neural ?? VozNeural(),
        _externaPronta = externaPronta ?? (() => VozExternaConfig.pronta),
        _persona = persona ?? (() => PersonaAtual.atual),
        _estado = estado ?? (() => EstadoVoz.atual),
        _microfoneAberto = microfoneAberto ?? (() => EstadoVoz.microfoneAberto);

  final VozJarvis _local;
  final VozExternaService _externa;

  /// Voz neural baixada no aparelho: entra quando a externa falha ou não há
  /// rede, antes do TTS do Android. Sem modelo baixado, devolve `false`.
  final VozNeural _neural;

  /// Configuração já carregada; testes podem trocar por um valor fixo.
  final bool Function() _externaPronta;

  /// Bateria, rede e motor de síntese no momento de falar.
  final EstadoDaVoz Function() _estado;

  /// Anti-eco: com o microfone captando, a fala espera.
  final bool Function() _microfoneAberto;

  /// Persona ativa: escolhe o ID de voz e o timbre local (ULTRON é mais grave).
  final Persona Function() _persona;

  /// Quem falou a última resposta e por que, para a tela poder explicar.
  VozDaFala ultimaVoz = VozDaFala.nenhuma;

  /// Prazo explícito (testes). `null` usa o prazo escolhido em Voz externa
  /// ([VozExternaConfig.prazo]). Contado a partir do começo da geração, não do
  /// pedido de fala.
  final Duration? prazoExterna;

  /// Por que a voz externa não falou nesta última tentativa; nulo quando ela
  /// falou ou quando está desligada.
  String? ultimoErro;

  /// Gerações já pedidas e ainda não tocadas, por persona + texto falável.
  ///
  /// É o que faz a fala acompanhar o texto: enquanto a frase atual toca, a
  /// próxima já está sendo gerada. A persona entra na chave para trocar de
  /// ULTRON não tocar o áudio que o JARVIS gerou da mesma frase.
  final Map<String, Future<ResultadoVozExterna>> _preparadas = {};

  /// Máximo de frases adiantadas; o resto volta a ser gerado na hora.
  static const _maximoAdiantadas = 4;

  /// A voz externa passou do prazo nesta resposta: o resto fala no aparelho,
  /// para não trocar de voz no meio da mesma resposta.
  ///
  /// Vale só para a resposta atual: [comecarResposta] zera, então uma resposta
  /// nova volta a tentar a nuvem sem precisar reiniciar o app.
  bool _externaDesistiu = false;

  /// Resposta nova: a voz externa ganha uma tentativa nova.
  ///
  /// Sem isto, uma única frase que estourasse o prazo — ou um 422 do serviço —
  /// deixava todas as respostas seguintes na voz do aparelho até alguém
  /// interromper a fala.
  void comecarResposta() {
    _externaDesistiu = false;
  }

  /// Começa a gerar o áudio de [texto] antes de ser a vez dele.
  ///
  /// Não espera nada e não fala: só deixa a geração pronta para quando a frase
  /// entrar na fila. Falha da rede só aparece no momento de falar.
  void preparar(String texto, {Persona? persona}) {
    final ativa = persona ?? _persona();
    if (_externaDesistiu || !_externaPronta()) return;
    final limpo = VozJarvis.limparParaFala(texto);
    final chave = '${ativa.name}|$limpo';
    if (limpo.isEmpty || _preparadas.containsKey(chave)) return;
    _preparadas[chave] = _externa.gerar(limpo, persona: ativa);
    while (_preparadas.length > _maximoAdiantadas) {
      _preparadas.remove(_preparadas.keys.first);
    }
  }

  /// O plano usa o retrato do aparelho e a voz externa que já está carregada.
  EstadoDaVoz _estadoAtual() {
    final base = _estado();
    return base.copiarCom(
      externaPronta: base.externaPronta || _externaPronta(),
      // “Sempre externa” é escolha do usuário: entra no plano de toda fala.
      forcarExterna: VozExternaConfig.sempre,
    );
  }

  /// `true` se alguma voz falou (externa ou local).
  ///
  /// A decisão passa pelo [planejarFala]: economia (rede móvel, bateria baixa
  /// ou modo essencial) deixa a voz externa de fora e encurta a fala; com o
  /// microfone aberto a resposta espera, em vez de se ouvir e se reativar.
  Future<bool> falar(String texto, {Persona? persona}) async {
    final ativa = persona ?? _persona();
    ultimoErro = null;
    // Fala a resposta inteira: é uma resposta nova, com direito a tentar a nuvem.
    _externaDesistiu = false;
    final limpoBase = VozJarvis.limparParaFala(texto);
    final plano = planejarFala(_estadoAtual(),
        caracteres: limpoBase.length, microfoneAberto: _microfoneAberto());
    if (!plano.falar) {
      ultimaVoz = VozDaFala.nenhuma;
      if (plano.aviso.isNotEmpty) ultimoErro = plano.aviso;
      DiarioDaVoz.registrarFala(VozDaFala.nenhuma, motivo: plano.aviso);
      return false;
    }
    final limpo = recortarParaFala(limpoBase, plano.limiteCaracteres).texto;

    if (plano.voz == VozDaFala.externa &&
        await _falarExterna(limpo, persona: ativa, fluxo: false)) {
      ultimaVoz = VozDaFala.externa;
      DiarioDaVoz.registrarFala(VozDaFala.externa);
      return true;
    }
    final motivoExterna = ultimoErro;
    if (VozNeuralConfig.disponivel &&
        await _neural.falar(limpo, persona: ativa)) {
      ultimaVoz = VozDaFala.neural;
      ultimoErro = motivoExterna;
      DiarioDaVoz.registrarFala(VozDaFala.neural,
          motivo: motivoExterna ?? '');
      return true;
    }
    ultimaVoz = VozDaFala.aparelho;
    if (plano.aviso.isNotEmpty) ultimoErro = plano.aviso;
    final falou = await _local.falar(limpo, persona: ativa);
    if (!falou) {
      final motivoNeural = _neural.ultimoErro;
      ultimoErro = [
        if ((motivoExterna ?? '').trim().isNotEmpty) motivoExterna,
        if ((motivoNeural ?? '').trim().isNotEmpty) motivoNeural,
        'A voz do aparelho não iniciou. A resposta ficou na tela: '
            'em Voz › Testar voz do JARVIS dá para ver se falta motor de '
            'síntese ou voz em português.',
      ].join(' ');
    }
    DiarioDaVoz.registrarFala(VozDaFala.aparelho, motivo: ultimoErro ?? '');
    return falou;
  }

  /// Fala uma frase do fluxo, sem esperar a resposta inteira.
  ///
  /// A voz externa espera o MP3 terminar (a frase seguinte não corta esta) e a
  /// voz do aparelho entra na fila do sintetizador.
  Future<bool> falarEmFluxo(String texto,
      {Duration? prazo, Persona? persona}) async {
    final ativa = persona ?? _persona();
    ultimoErro = null;
    final limpoBase = VozJarvis.limparParaFala(texto);
    final plano = planejarFala(_estadoAtual(),
        caracteres: limpoBase.length, microfoneAberto: _microfoneAberto());
    if (!plano.falar) {
      ultimaVoz = VozDaFala.nenhuma;
      if (plano.aviso.isNotEmpty) ultimoErro = plano.aviso;
      DiarioDaVoz.registrarFala(VozDaFala.nenhuma, motivo: plano.aviso);
      return false;
    }
    final limpo = recortarParaFala(limpoBase, plano.limiteCaracteres).texto;

    if (plano.voz == VozDaFala.externa &&
        await _falarExterna(limpo, persona: ativa, fluxo: true, prazo: prazo)) {
      ultimaVoz = VozDaFala.externa;
      DiarioDaVoz.registrarFala(VozDaFala.externa);
      return true;
    }
    final motivoExterna = ultimoErro;
    if (VozNeuralConfig.disponivel &&
        await _neural.falar(limpo, persona: ativa)) {
      ultimaVoz = VozDaFala.neural;
      ultimoErro = motivoExterna;
      DiarioDaVoz.registrarFala(VozDaFala.neural,
          motivo: motivoExterna ?? '');
      return true;
    }
    ultimaVoz = VozDaFala.aparelho;
    if (plano.aviso.isNotEmpty) ultimoErro = plano.aviso;
    final falou = await _local.falarEmFila(limpo, persona: ativa);
    if (!falou) {
      final motivoNeural = _neural.ultimoErro;
      ultimoErro = [
        if ((motivoExterna ?? '').trim().isNotEmpty) motivoExterna,
        if ((motivoNeural ?? '').trim().isNotEmpty) motivoNeural,
        'A voz do aparelho não iniciou.',
      ].join(' ');
    }
    DiarioDaVoz.registrarFala(VozDaFala.aparelho, motivo: ultimoErro ?? '');
    return falou;
  }

  /// Tenta a voz externa com prazo; devolve `false` quando o aparelho deve falar.
  Future<bool> _falarExterna(
    String limpo, {
    required Persona persona,
    required bool fluxo,
    Duration? prazo,
  }) async {
    if (_externaDesistiu || !_externaPronta()) return false;
    final futuro = _preparadas.remove('${persona.name}|$limpo') ??
        _externa.gerar(limpo, persona: persona);
    final limite = prazo ?? prazoExterna ?? VozExternaConfig.prazo;
    ResultadoVozExterna resultado;
    try {
      resultado = await futuro.timeout(limite);
    } on TimeoutException {
      // A geração continua em segundo plano e é descartada: nada toca depois.
      // O resto DESTA resposta fala no aparelho; a próxima tenta a nuvem de novo.
      _externaDesistiu = true;
      ultimoErro = 'A voz externa passou do prazo de '
          '${limite.inMilliseconds} ms. Esta frase foi falada com a voz do '
          'aparelho; a próxima resposta tenta a nuvem de novo.';
      return false;
    }
    if (resultado.ok) {
      final tocou = fluxo
          ? await _externa.tocarEAguardar(resultado.audio!)
          : await _externa.tocar(resultado.audio!);
      if (tocou) return true;
      ultimoErro = 'O áudio do Fish Audio foi gerado, mas o aparelho não '
          'conseguiu tocar o MP3.';
      return false;
    }
    ultimoErro = resultado.erro;
    // Recusa do serviço (chave, cota, ID/modelo) não se resolve no meio da
    // resposta: o resto dela fala no aparelho e a próxima tenta de novo.
    if (resultado.recusaDefinitiva) _externaDesistiu = true;
    return false;
  }

  /// Interrompe as duas vozes: a externa também precisa calar no gesto de
  /// virar o celular para baixo.
  ///
  /// Zera o adiantamento e o desistir da voz externa: a próxima resposta tenta
  /// o Fish Audio de novo, com o prazo valendo outra vez.
  Future<void> parar() async {
    _preparadas.clear();
    _externaDesistiu = false;
    try {
      await _externa.parar();
    } catch (_) {
      // Canal ausente ou já parado: a voz local ainda precisa ser interrompida.
    }
    try {
      await _neural.parar();
    } catch (_) {
      // Sem canal neural: o TTS do aparelho ainda precisa ser interrompido.
    }
    await _local.parar();
  }
}
