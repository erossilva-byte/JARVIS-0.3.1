import 'dart:async';

import '../core/canal_fala.dart';
import '../core/discreicao.dart';
import '../core/estado_voz.dart';
import '../core/persona.dart';
import '../core/plano_fala.dart';
import '../core/voz_de_reserva.dart';
import 'voz_externa_service.dart';
import 'voz_jarvis.dart';
import '../core/texto_vivo.dart';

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
    bool Function()? externaPronta,
    EstadoDaVoz Function()? estado,
    bool Function()? microfoneAberto,
    CanalDeFala? canal,
    this.prazoExterna = const Duration(seconds: 3),
  })  : _local = local ?? const VozJarvis(),
        _externa = externa ?? VozExternaService(),
        _externaPronta = externaPronta ??
            (() => VozExternaConfig.prontaPara(PersonaAtiva.atual)),
        _estado = estado ?? (() => EstadoVoz.atual),
        _microfoneAberto = microfoneAberto ??
            (() => EstadoVoz.microfoneAberto),
        _canal = canal;

  final VozJarvis _local;
  final VozExternaService _externa;

  /// Configuração já carregada; testes podem trocar por um valor fixo.
  final bool Function() _externaPronta;

  /// Bateria, rede e motor de síntese no momento de falar.
  final EstadoDaVoz Function() _estado;

  /// Anti-eco: com o microfone captando, a fala espera.
  final bool Function() _microfoneAberto;

  /// Canal entregue pelo chamador (teste ou tela); nulo usa o padrão.
  final CanalDeFala? _canal;

  /// Regra do canal único: uma voz por turno e a externa com prazo.
  ///
  /// Nasce na primeira fala para herdar o [prazoExterna] desta instância.
  late final CanalDeFala canal =
      _canal ?? CanalDeFala(prazoExterna: prazoExterna);

  /// Quem falou a última resposta e por que, para a tela poder explicar.
  VozDaFala ultimaVoz = VozDaFala.nenhuma;

  /// Quantas falas estão em andamento agora (bloco 205).
  static int _falasAtivas = 0;

  /// O JARVIS está falando agora? A pílula usa isto para o estado de áudio.
  static bool get falando => _falasAtivas > 0;

  /// Chamado quando a fala começa ou termina, para a pílula atualizar já.
  static void Function()? aoMudarFala;

  static void _entrarNaFala() {
    final antes = falando;
    _falasAtivas++;
    if (!antes) aoMudarFala?.call();
  }

  static void _sairDaFala() {
    if (_falasAtivas == 0) return;
    _falasAtivas--;
    if (!falando) aoMudarFala?.call();
  }

  /// Só para teste: zera o estado da fala e o ouvinte.
  static void reiniciarFalaParaTeste() {
    _falasAtivas = 0;
    aoMudarFala = null;
  }

  /// Tempo máximo que a voz externa pode segurar a fala antes de o aparelho
  /// assumir. Contado a partir do começo da geração, não do pedido de fala.
  final Duration prazoExterna;

  /// Por que a voz externa não falou nesta última tentativa; nulo quando ela
  /// falou ou quando está desligada.
  String? ultimoErro;

  /// Trecho que realmente foi falado na última chamada.
  ///
  /// O plano de fala pode recortar a resposta no limite; quem chamou compara
  /// este trecho com o texto inteiro para saber o que ficou de fora.
  String ultimoFalado = '';

  /// Gerações já pedidas e ainda não tocadas, por texto falável.
  ///
  /// É o que faz a fala acompanhar o texto: enquanto a frase atual toca, a
  /// próxima já está sendo gerada.
  final Map<String, Future<ResultadoVozExterna>> _preparadas = {};

  /// Máximo de frases adiantadas; o resto volta a ser gerado na hora.
  static const _maximoAdiantadas = 4;

  /// A voz externa passou do prazo nesta resposta: o resto fala no aparelho,
  /// para não trocar de voz no meio da mesma resposta. O estado mora no
  /// [canal], para a regra valer para qualquer tela que fale.
  bool get _externaDesistiu => canal.externaDesistiu;

  /// Começa a gerar o áudio de [texto] antes de ser a vez dele.
  ///
  /// Não espera nada e não fala: só deixa a geração pronta para quando a frase
  /// entrar na fila. Falha da rede só aparece no momento de falar.
  void preparar(String texto) {
    if (_externaDesistiu || !_externaPronta()) return;
    final limpo = VozJarvis.limparParaFala(texto);
    if (limpo.isEmpty || _preparadas.containsKey(limpo)) return;
    _preparadas[limpo] = _externa.gerar(limpo);
    while (_preparadas.length > _maximoAdiantadas) {
      _preparadas.remove(_preparadas.keys.first);
    }
  }

  /// O plano usa o retrato do aparelho e a voz externa que já está carregada.
  EstadoDaVoz _estadoAtual() {
    final base = _estado();
    return base.copiarCom(externaPronta: base.externaPronta || _externaPronta());
  }

  /// `true` se alguma voz falou (externa ou local).
  ///
  /// A decisão passa pelo [planejarFala]: economia (rede móvel, bateria baixa
  /// ou modo essencial) deixa a voz externa de fora e encurta a fala; com o
  /// microfone aberto a resposta espera, em vez de se ouvir e se reativar.
  Future<bool> falar(String texto) async {
    ultimoErro = null;
    ultimoFalado = '';
    // Discrição: nada de voz, nem local nem externa. A resposta fica na tela.
    if (!Discreicao.falaPermitida) {
      ultimaVoz = VozDaFala.nenhuma;
      ultimoErro = Discreicao.motivoSilencio;
      return false;
    }
    final limpoBase = VozJarvis.limparParaFala(texto);
    final plano = planejarFala(_estadoAtual(),
        caracteres: limpoBase.length, microfoneAberto: _microfoneAberto());
    if (!plano.falar) {
      ultimaVoz = VozDaFala.nenhuma;
      if (plano.aviso.isNotEmpty) ultimoErro = plano.aviso;
      return false;
    }
    final limpo = recortarParaFala(limpoBase, plano.limiteCaracteres).texto;
    ultimoFalado = limpo;

    _entrarNaFala();
    try {
      if (plano.voz == VozDaFala.externa &&
          await _falarExterna(limpo, fluxo: false)) {
        ultimaVoz = VozDaFala.externa;
        canal.registrou(DonoDaVoz.externa);
        await _liberarLocalSeReserva();
        return true;
      }
      ultimaVoz = VozDaFala.aparelho;
      canal.registrou(DonoDaVoz.aparelho);
      if (plano.aviso.isNotEmpty) ultimoErro = plano.aviso;
      final falou = await _local.falar(limpo);
      if (!falou) {
        ultimoErro = comPersona('A voz do aparelho não iniciou. A resposta ficou na tela: ' 'em Voz › Testar voz do JARVIS dá para ver se falta motor de síntese ' 'ou voz em português.');
      }
      return falou;
    } finally {
      _sairDaFala();
    }
  }

  /// Fala uma frase do fluxo, sem esperar a resposta inteira.
  ///
  /// A voz externa espera o MP3 terminar (a frase seguinte não corta esta) e a
  /// voz do aparelho entra na fila do sintetizador.
  Future<bool> falarEmFluxo(String texto, {Duration? prazo}) async {
    ultimoErro = null;
    ultimoFalado = '';
    if (!Discreicao.falaPermitida) {
      ultimaVoz = VozDaFala.nenhuma;
      ultimoErro = Discreicao.motivoSilencio;
      return false;
    }
    final limpoBase = VozJarvis.limparParaFala(texto);
    final plano = planejarFala(_estadoAtual(),
        caracteres: limpoBase.length, microfoneAberto: _microfoneAberto());
    if (!plano.falar) {
      ultimaVoz = VozDaFala.nenhuma;
      if (plano.aviso.isNotEmpty) ultimoErro = plano.aviso;
      return false;
    }
    final limpo = recortarParaFala(limpoBase, plano.limiteCaracteres).texto;
    ultimoFalado = limpo;

    _entrarNaFala();
    try {
      if (plano.voz == VozDaFala.externa &&
          await _falarExterna(limpo, fluxo: true, prazo: prazo)) {
        ultimaVoz = VozDaFala.externa;
        canal.registrou(DonoDaVoz.externa);
        await _liberarLocalSeReserva();
        return true;
      }
      ultimaVoz = VozDaFala.aparelho;
      canal.registrou(DonoDaVoz.aparelho);
      if (plano.aviso.isNotEmpty) ultimoErro = plano.aviso;
      return await _local.falarEmFila(limpo);
    } finally {
      _sairDaFala();
    }
  }

  /// Desliga o motor do aparelho quando a voz externa está no comando.
  ///
  /// A decisão é do núcleo ([decidirReservaDaVoz]); aqui só se aplica. Sem
  /// canal Android (teste, desktop) nada acontece.
  Future<void> _liberarLocalSeReserva() async {
    final decisao = decidirReservaDaVoz(
      externaPronta: _externaPronta(),
      externaFalou: true,
      externaDesistiu: _externaDesistiu,
      microfoneAberto: _microfoneAberto(),
    );
    if (!decisao.liberar) return;
    try {
      await _local.liberarMotor();
    } catch (_) {
      // Sem canal Android: não há motor local para desligar.
    }
  }

  /// Tenta a voz externa com prazo; devolve `false` quando o aparelho deve falar.
  Future<bool> _falarExterna(
    String limpo, {
    required bool fluxo,
    Duration? prazo,
  }) async {
    if (_externaDesistiu || !_externaPronta()) return false;
    final futuro = _preparadas.remove(limpo) ?? _externa.gerar(limpo);
    final limite = prazo ?? prazoExterna;
    ResultadoVozExterna resultado;
    try {
      resultado = await futuro.timeout(limite);
    } on TimeoutException {
      // A geração continua em segundo plano e é descartada: nada toca depois.
      canal.externaFalhou();
      ultimoErro = canal.avisoDePrazo(limite);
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
    return false;
  }

  /// Interrompe as duas vozes: a externa também precisa calar no gesto de
  /// virar o celular para baixo.
  ///
  /// Zera o adiantamento e o desistir da voz externa: a próxima resposta tenta
  /// o Fish Audio de novo, com o prazo valendo outra vez.
  Future<void> parar() async {
    // A fala interrompida deixa de estar “falando” na pílula agora.
    if (falando) {
      _falasAtivas = 0;
      aoMudarFala?.call();
    }
    _preparadas.clear();
    canal.reiniciar();
    try {
      await _externa.parar();
    } catch (_) {
      // Canal ausente ou já parado: a voz local ainda precisa ser interrompida.
    }
    await _local.parar();
  }
}
