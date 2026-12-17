import 'dart:async';

import '../core/ambiente_da_pilula.dart';
import '../core/aparelho.dart';
import '../core/discreicao.dart';
import '../core/estado_voz.dart';
import '../core/historico_voz.dart';
import '../core/ilha.dart';
import '../core/leitura_da_pilula.dart';
import '../core/persona.dart';
import '../core/pilula_viva.dart';
import '../core/uso_do_dia.dart';
import '../ui_common.dart' show jarvisKwsController;
import 'aparelho_service.dart';
import 'comandos_android_service.dart';
import 'fala_jarvis.dart';
import 'historico_voz_service.dart';
import 'ilha_service.dart';
import 'persona_service.dart';
import 'uso_do_dia_store.dart';
import 'voz_jarvis.dart';

/// Inicia e mantém a pílula do topo a partir do Flutter.
///
/// Antes deste serviço a pílula só existia se alguém chamasse a ponte. Agora o
/// app a inicia ao abrir, atualiza a cada [intervalo] (a hora anda, a persona
/// pode mudar) e manda só o que mudou.
///
/// O modo escolhido **no topo** vale no app inteiro: a cada atualização o
/// serviço lê a preferência que a pílula grava; se ela aponta outra persona,
/// `PersonaAtiva` muda e o resto do app fala, pensa e desenha no modo novo.
///
/// Honestidade: sem ponte Android (desktop, teste, aparelho sem permissão) o
/// serviço devolve `false` e não finge pílula; sem permissão de sobreposição o
/// Android devolve o motivo e o serviço para.
class PilulaService {
  PilulaService({
    IlhaService? ilha,
    PersonaService personas = const PersonaService(),
    DateTime Function()? relogio,
    String Function()? faseEscuta,
    bool Function()? discretao,
    Duration intervalo = const Duration(seconds: 30),
    Future<EstadoAparelho> Function()? lerAparelho,
    Future<ResultadoAparelho> Function()? lerMidia,
    Future<EstadoDosComandos?> Function()? lerComandos,
    Future<AmbienteDaPilula> Function()? lerAmbiente,
    Future<List<RegistroExecucao>?> Function()? lerUltimosComandos,
    Future<UsoDoDia?> Function()? lerUsoDoDia,
    bool Function()? falando,
    bool Function()? ouvindo,
  })  : _ilha = ilha ?? IlhaService.compartilhada,
        _personas = personas,
        _relogio = relogio ?? DateTime.now,
        _faseEscuta = faseEscuta ?? _fasePadrao,
        _discretao = discretao ?? (() => Discreicao.ativa),
        _intervalo = intervalo,
        _lerAparelho = lerAparelho ?? AparelhoService().status,
        _lerMidia = lerMidia ?? AparelhoService().midiaAtual,
        _lerComandos = lerComandos ?? ExecutorComandosAndroid().estado,
        _lerAmbiente = lerAmbiente ??
            (ilha ?? IlhaService.compartilhada).lerAmbiente,
        _lerUsoDoDia = lerUsoDoDia ?? UsoDoDiaStore().ler,
        _falando = falando ?? (() => FalaJarvis.falando),
        _ouvindo = ouvindo ?? (() => EstadoVoz.microfoneAberto),
        _lerUltimosComandos = lerUltimosComandos ??
            HistoricoVozService().recentes;

  final IlhaService _ilha;
  final PersonaService _personas;
  final DateTime Function() _relogio;
  final String Function() _faseEscuta;

  /// Discrição ligada agora? A pílula fica cinza e sem pulso, mas não some.
  final bool Function() _discretao;

  final Duration _intervalo;
  final Future<EstadoAparelho> Function() _lerAparelho;
  final Future<ResultadoAparelho> Function() _lerMidia;
  final Future<EstadoDosComandos?> Function() _lerComandos;
  final Future<AmbienteDaPilula> Function() _lerAmbiente;
  final Future<List<RegistroExecucao>?> Function() _lerUltimosComandos;
  final Future<UsoDoDia?> Function() _lerUsoDoDia;

  /// A fala e a captura estão ativas agora (bloco 205) — alimentam o estado
  /// de áudio da pílula (`falando` / `ouvindo`).
  final bool Function() _falando;
  final bool Function() _ouvindo;

  /// Fase da escuta no aparelho; sem leitura, o detector ainda não disse nada.
  static String _fasePadrao() => jarvisKwsController.phase.name;

  Timer? _timer;
  RetratoDaIlha? _ultimo;
  bool _iniciada = false;

  /// Última leitura do aparelho usada no retrato (vazia antes da primeira).
  LeituraDaPilula _leitura = const LeituraDaPilula();

  /// A pílula foi aceita pelo Android e está sendo atualizada?
  bool get iniciada => _iniciada;

  /// Último retrato que o Android confirmou (ou `null` antes do primeiro).
  RetratoDaIlha? get ultimo => _ultimo;

  /// Retrato agora, com a persona em vigor e a última leitura do aparelho.
  RetratoDaIlha retrato() => PilulaViva.montar(
        agora: _relogio(),
        faseEscuta: _faseEscuta(),
        modoDiscreto: _discretao(),
        audio: _leitura.audio,
        faixa: _leitura.faixa,
        bateria: _leitura.bateria,
        carregando: _leitura.carregando,
        lanternaAcesa: _leitura.lanternaAcesa,
        musicaTocando: _leitura.musicaTocando,
        mudo: _leitura.mudo,
        telaBloqueada: _leitura.telaBloqueada,
        appEmFoco: _leitura.appEmFoco,
        microfoneEmUso: _leitura.microfoneEmUso,
        cameraEmUso: _leitura.cameraEmUso,
        proximoAlarme: _leitura.proximoAlarme,
        ultimosComandos: _leitura.ultimosComandos,
        usoDoDia: _leitura.usoDoDia,
      );

  /// Lê o aparelho e devolve o retrato com bateria, áudio, faixa e botões reais.
  ///
  /// Cada fonte é lida em separado: se uma falhar (sem ponte, sem permissão,
  /// aparelho sem sessão de mídia), só aquele campo volta ao valor honesto de
  /// “não sei”; os outros continuam valendo.
  Future<RetratoDaIlha> lerRetrato() async {
    EstadoAparelho? aparelho;
    Map<Object?, Object?>? midia;
    var lanternaAcesa = false;
    AmbienteDaPilula? ambiente;
    List<RegistroExecucao>? registros;
    UsoDoDia? uso;
    try {
      aparelho = await _lerAparelho();
    } catch (_) {
      aparelho = null;
    }
    try {
      final lida = await _lerMidia();
      midia = lida.detalhes;
    } catch (_) {
      midia = null;
    }
    try {
      final comandos = await _lerComandos();
      lanternaAcesa = comandos?.lanternaAcesa == true;
    } catch (_) {
      lanternaAcesa = false;
    }
    try {
      ambiente = await _lerAmbiente();
    } catch (_) {
      ambiente = null;
    }
    try {
      registros = await _lerUltimosComandos();
    } catch (_) {
      registros = null;
    }
    try {
      uso = await _lerUsoDoDia();
    } catch (_) {
      uso = null;
    }
    _leitura = LeituraDaPilula.deFontes(
      aparelho: aparelho,
      midia: midia,
      lanternaAcesa: lanternaAcesa,
      ambiente: ambiente,
      registros: registros,
      usoDoDia: uso,
      falando: _falando(),
      ouvindo: _ouvindo(),
    );
    return retrato();
  }

  /// Sobe a pílula e começa o relógio de atualização.
  ///
  /// Devolve `false` quando a ponte não existe ou o Android recusa. Nesse caso
  /// nada é prometido: sem permissão a pílula não aparece.
  Future<bool> iniciar() async {
    if (_iniciada) return true;
    // O topo manda: se a pílula trocou o modo com o app fechado, aqui vale.
    await _sincronizarPersona();
    final primeiro = await lerRetrato();
    try {
      final estado = await _ilha.ligar(primeiro);
      if (!estado.ativo && !estado.iniciado) {
        _timer?.cancel();
        _timer = null;
        return false;
      }
    } on IlhaIndisponivel {
      return false;
    } catch (_) {
      // Plataforma ausente ou recusa inesperada: a pílula não subiu.
      return false;
    }
    _ultimo = primeiro;
    _iniciada = true;
    // Fala e captura mudam fora do relógio de 30 s: os dois avisos pedem uma
    // atualização imediata para a pílula mostrar “falando” e “ouvindo” (bloco 205).
    FalaJarvis.aoMudarFala = _aoMudarFala;
    jarvisKwsController.removeListener(_aoMudarEscuta);
    jarvisKwsController.addListener(_aoMudarEscuta);
    _timer?.cancel();
    _timer = Timer.periodic(_intervalo, (_) => unawaited(atualizar()));
    return true;
  }

  void _aoMudarFala() {
    if (_iniciada) unawaited(atualizar());
  }

  void _aoMudarEscuta() {
    if (_iniciada) unawaited(atualizar());
  }

  /// Atualiza a pílula se algo mudou.
  ///
  /// Também é o ponto em que a persona escolhida no topo entra no app inteiro.
  Future<bool> atualizar() async {
    if (!_iniciada) return false;
    await _sincronizarPersona();
    final novo = await lerRetrato();
    if (!PilulaViva.mudou(_ultimo, novo)) return true;
    try {
      final ok = await _ilha.atualizar(novo);
      if (ok) _ultimo = novo;
      return ok;
    } on IlhaIndisponivel {
      _pararRelogio();
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Para o relógio. A janela continua onde está; desligar é outro comando.
  void parar() {
    _pararRelogio();
    _iniciada = false;
    if (FalaJarvis.aoMudarFala == _aoMudarFala) FalaJarvis.aoMudarFala = null;
    jarvisKwsController.removeListener(_aoMudarEscuta);
  }

  void _pararRelogio() {
    _timer?.cancel();
    _timer = null;
  }

  /// Lê a preferência e deixa `PersonaAtiva` igual ao que o topo escolheu.
  Future<void> _sincronizarPersona() async {
    try {
      final escolhida = await _personas.carregar();
      if (escolhida != PersonaAtiva.atual) {
        PersonaAtiva.definir(escolhida);
        // O toque no topo grava a persona direto no Android: reavalia o
        // motor de síntese aqui também (ULTRON evita o Google).
        await const VozJarvis().aplicarPersona();
      }
    } catch (_) {
      // Sem preferência a persona atual continua; a pílula segue mostrando.
    }
  }

  /// Uma única pílula por app: quem precisa atualizar usa esta instância.
  static PilulaService? _atual;

  static PilulaService get atual => _atual ??= PilulaService();

  /// Início no `main`: sobe a pílula e deixa o relógio rodando.
  static Future<bool> iniciarPadrao() => atual.iniciar();

  /// Só para teste: esquece a instância.
  static void reiniciarParaTeste() {
    _atual?.parar();
    _atual = null;
  }
}
