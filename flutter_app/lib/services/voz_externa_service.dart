import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/diagnostico_voz.dart';
import '../core/persona.dart';
import '../core/plano_fala.dart';
import '../core/voz_externa.dart';
import 'provider_service.dart';

/// Preferências da voz externa: o ID de cada persona e se ela está ligada.
///
abstract interface class VozExternaStore {
  Future<String> id();
  Future<void> gravarId(String id);

  /// ID do ULTRON: preferência separada, mesmo serviço e mesma chave.
  Future<String?> idUltron();
  Future<void> gravarIdUltron(String id);

  Future<bool> ativa();
  Future<void> definirAtiva(bool ativa);

  /// “Sempre externa”: a economia (rede móvel, bateria baixa) não troca a voz.
  Future<bool> sempre();
  Future<void> definirSempre(bool sempre);

  /// Prazo, em segundos, para a voz externa responder antes do aparelho falar.
  Future<int> prazoSegundos();
  Future<void> definirPrazoSegundos(int segundos);
}

const chaveVozExternaId = chaveVozExternaJarvis;
const chaveVozExternaIdUltron = chaveVozExternaUltron;
const chaveVozExternaAtiva = 'jarvis.voz.externa.ativa';
const chaveVozExternaSempre = 'jarvis.voz.externa.sempre';
const chaveVozExternaPrazo = 'jarvis.voz.externa.prazo';

/// Chave do serviço dentro do `PlatformSecretStore` (`jarvis.ai.<chave>`).
const chaveSegredoVozExterna = 'vozExterna';

class PreferencesVozExterna implements VozExternaStore {
  @override
  Future<String> id() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final salvo = prefs.getString(chaveVozExternaId);
      return normalizarIdVoz(salvo);
    } catch (_) {
      return idVozPadrao;
    }
  }

  @override
  Future<void> gravarId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chaveVozExternaId, normalizarIdVoz(id));
  }

  /// Nulo quando o aparelho nunca escolheu um ID para o ULTRON.
  @override
  Future<String?> idUltron() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final salvo = (prefs.getString(chaveVozExternaIdUltron) ?? '').trim();
      return salvo.isEmpty ? null : salvo;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> gravarIdUltron(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chaveVozExternaIdUltron, id.trim());
  }

  @override
  Future<bool> ativa() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(chaveVozExternaAtiva) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> definirAtiva(bool ativa) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(chaveVozExternaAtiva, ativa);
  }

  @override
  Future<bool> sempre() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(chaveVozExternaSempre) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> definirSempre(bool sempre) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(chaveVozExternaSempre, sempre);
  }

  @override
  Future<int> prazoSegundos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(chaveVozExternaPrazo) ??
          prazoVozExternaPadrao.inSeconds;
    } catch (_) {
      return prazoVozExternaPadrao.inSeconds;
    }
  }

  @override
  Future<void> definirPrazoSegundos(int segundos) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
        chaveVozExternaPrazo, prazoDeSegundos(segundos).inSeconds);
  }
}

/// Configuração da voz externa carregada uma vez na abertura do app.
///
/// Consultar o cofre a cada frase atrasaria a fala e, em teste, prenderia a
/// conversa esperando um canal que ninguém responde. A tela atualiza este
/// retrato ao salvar a chave ou o interruptor; [FalaJarvis] só lê o booleano.
class VozExternaConfig {
  VozExternaConfig._();

  static bool _carregada = false;
  static bool _ativa = false;
  static bool _temChave = false;
  static bool _sempre = false;
  static Duration _prazo = prazoVozExternaPadrao;

  /// Só tenta a rede quando a voz está ligada e existe chave guardada.
  static bool get pronta => _carregada && _ativa && _temChave;

  static bool get ativa => _ativa;
  static bool get temChave => _temChave;

  /// “Sempre externa”: a fala usa a nuvem mesmo em rede móvel ou bateria baixa.
  static bool get sempre => _sempre;

  /// Quanto a voz externa pode segurar a frase antes de o aparelho assumir.
  static Duration get prazo => _prazo;

  static Future<void> carregar({VozExternaService? servico}) async {
    final alvo = servico ?? VozExternaService();
    try {
      _ativa = await alvo.ativa();
      _temChave = await alvo.lerChave() != null;
      _sempre = await alvo.sempre();
      _prazo = prazoDeSegundos(await alvo.prazoSegundos());
    } catch (_) {
      _ativa = false;
      _temChave = false;
      _sempre = false;
      _prazo = prazoVozExternaPadrao;
    }
    _carregada = true;
  }

  static void definir({
    required bool ativa,
    required bool temChave,
    bool? sempre,
    int? prazoSegundos,
  }) {
    _ativa = ativa;
    _temChave = temChave;
    if (sempre != null) _sempre = sempre;
    if (prazoSegundos != null) {
      _prazo = prazoDeSegundos(prazoSegundos);
    }
    _carregada = true;
  }

  static void reiniciarParaTeste() {
    _carregada = false;
    _ativa = false;
    _temChave = false;
    _sempre = false;
    _prazo = prazoVozExternaPadrao;
  }
}

/// Resultado de uma tentativa de falar com a voz externa.
class ResultadoVozExterna {
  const ResultadoVozExterna({this.audio, this.erro, this.status});

  final Uint8List? audio;
  final String? erro;

  /// Status HTTP da tentativa; nulo quando não houve resposta (rede/prazo).
  final int? status;

  bool get ok => audio != null && erro == null;

  /// Recusa que não se resolve no meio da mesma resposta: chave, cota,
  /// pedido inválido. O resto da resposta fala no aparelho.
  bool get recusaDefinitiva {
    final codigo = status;
    return codigo == 401 ||
        codigo == 402 ||
        codigo == 403 ||
        codigo == 422 ||
        codigo == 429;
  }
}

/// Fala pelo serviço de voz usando o ID escolhido.
///
/// A chave vem do armazenamento seguro e nunca é devolvida à tela. Quando falta
/// chave, a chamada nem sai: devolve o motivo em texto, e a voz do aparelho
/// continua sendo usada.
class VozExternaService {
  /// Quantas gerações foram à rede e quantas saíram do cache.
  ///
  /// É a medida que o aceite do M2 pede: com o cache ligado, chamadas de voz
  /// repetidas (saudações, diagnósticos, erros) param de sair.
  static int chamadasRede = 0;
  static int acertosCache = 0;

  static void zerarContadores() {
    chamadasRede = 0;
    acertosCache = 0;
  }

  /// Cache em disco do MP3 por frase + voz: 7 dias, no máximo 40 arquivos.
  static const int maximoCache = 40;
  static const Duration validadeCache = Duration(days: 7);

  VozExternaService({
    http.Client? cliente,
    SecretStore? segredos,
    VozExternaStore? loja,
    MethodChannel canal = const MethodChannel('com.jarvis.nova/voz'),
  }) : _cliente = cliente ?? http.Client(),
        _segredos = segredos ?? PlatformSecretStore(),
        _loja = loja ?? PreferencesVozExterna(),
        _canal = canal;

  final http.Client _cliente;
  final SecretStore _segredos;
  final VozExternaStore _loja;
  final MethodChannel _canal;

  Future<String?> lerChave() async {
    try {
      final valor = await _segredos.read(chaveSegredoVozExterna);
      return valor == null || valor.trim().isEmpty ? null : valor.trim();
    } catch (_) {
      return null;
    }
  }

  Future<void> gravarChave(String chave) =>
      _segredos.write(chaveSegredoVozExterna, chave.trim());

  Future<void> apagarChave() => _segredos.delete(chaveSegredoVozExterna);

  Future<String> id() => _loja.id();

  /// ID da persona pedida; nulo quando o ULTRON ainda não tem um.
  ///
  /// O JARVIS cai no ID padrão do app; o ULTRON nunca herda o ID do JARVIS.
  Future<String?> idDaPersona(Persona persona) async {
    if (persona == Persona.jarvis) return _loja.id();
    final salvo = ((await _loja.idUltron()) ?? '').trim();
    if (idVozValido(salvo)) return salvo;
    // O ULTRON já tem um ID próprio por padrão: não herda o do JARVIS.
    return idVozPadraoUltron;
  }

  /// Grava o ID da persona no campo dela (um campo por persona).
  Future<void> gravarIdDaPersona(Persona persona, String id) =>
      persona == Persona.jarvis ? _loja.gravarId(id) : _loja.gravarIdUltron(id);

  Future<bool> ativa() => _loja.ativa();

  Future<void> definirAtiva(bool ativa) => _loja.definirAtiva(ativa);

  /// “Sempre externa” e prazo: o retrato que a fala lê a cada resposta.
  Future<bool> sempre() => _loja.sempre();

  Future<void> definirSempre(bool sempre) => _loja.definirSempre(sempre);

  Future<int> prazoSegundos() => _loja.prazoSegundos();

  Future<void> definirPrazoSegundos(int segundos) =>
      _loja.definirPrazoSegundos(segundos);

  Future<void> gravarId(String id) => _loja.gravarId(id);

  /// Gera o áudio do texto com o ID da persona pedida.
  ///
  /// [persona] padrão é o JARVIS: o caminho antigo continua igual. Com ULTRON e
  /// sem ID próprio, a chamada nem sai — a voz do aparelho (timbre do ULTRON)
  /// assume, em vez de tocar a voz do JARVIS.
  Future<ResultadoVozExterna> gerar(
    String texto, {
    Persona persona = Persona.jarvis,
  }) async {
    final limpo = texto.trim();
    if (limpo.isEmpty) {
      return const ResultadoVozExterna(erro: 'Não há texto para falar.');
    }
    final chave = await lerChave();
    if (chave == null) {
      return const ResultadoVozExterna(
          erro: 'Falta a chave do serviço de voz. A voz do aparelho continua '
              'valendo até você cadastrar a chave.');
    }
    final id = await idDaPersona(persona);
    if (id == null) {
      return ResultadoVozExterna(
          erro: persona == Persona.ultron
              ? avisoSemIdUltron
              : 'O ID de voz não tem formato válido (16 a 40 letras, números, '
                  'hífen ou sublinhado).');
    }
    // A mesma frase com a mesma voz já foi gerada? Então não há por que gastar
    // cota nem tempo de nuvem de novo.
    // Cache por perfil: o ID da voz faz parte da chave.
    final chaveCache = chaveCacheFala(limpo, voz: id);
    final relogio = Stopwatch()..start();
    final emCache = await _lerCache(chaveCache);
    if (emCache != null) {
      acertosCache++;
      DiarioDaVoz.registrarTentativa(
          cache: true, latenciaMs: relogio.elapsedMilliseconds);
      return ResultadoVozExterna(audio: emCache, status: 200);
    }
    try {
      chamadasRede++;
      final resposta = await _cliente
          .post(
            Uri.parse(urlVozExterna()),
            // A chave vai só no Authorization; ela nunca entra na URL nem no
            // corpo, para não sobrar em log de servidor ou histórico.
            headers: cabecalhosVozExterna(chave),
            body: jsonEncode(corpoVozExterna(limpo, id: id)),
          )
          // A rede pode demorar mais que a fala: quem chama aplica o prazo da
          // frase; este limite só evita requisição pendurada para sempre.
          .timeout(const Duration(seconds: 20));
      final ms = relogio.elapsedMilliseconds;
      if (resposta.statusCode == 200 && resposta.bodyBytes.isNotEmpty) {
        await _gravarCache(chaveCache, resposta.bodyBytes);
        DiarioDaVoz.registrarTentativa(status: 200, latenciaMs: ms);
        return ResultadoVozExterna(audio: resposta.bodyBytes, status: 200);
      }
      // O status sozinho não explica nada (422 pode ser ID, modelo ou plano):
      // a mensagem do serviço vai junto para a tela de diagnóstico.
      final motivo =
          mensagemDoErroVozExterna(resposta.statusCode, resposta.body);
      DiarioDaVoz.registrarTentativa(
        status: resposta.statusCode,
        latenciaMs: ms,
        erro: motivo,
        respostaServico: detalheDoServico(resposta.body),
      );
      return ResultadoVozExterna(erro: motivo, status: resposta.statusCode);
    } catch (e) {
      final motivo = 'Sem resposta do serviço de voz: ${_motivo(e)}';
      DiarioDaVoz.registrarTentativa(
          latenciaMs: relogio.elapsedMilliseconds, erro: motivo);
      return ResultadoVozExterna(erro: motivo);
    }
  }

  /// Interrompe o MP3 da voz externa, se houver um tocando.
  Future<void> parar() async {
    try {
      await _canal.invokeMethod<void>('pararAudio');
    } on MissingPluginException {
      // Plataforma sem o canal de voz: nada tocando.
    } on PlatformException {
      // O MediaPlayer já pode ter terminado sozinho.
    }
  }

  /// Toca o MP3 pelo canal de voz do Android.
  ///
  /// Devolve `false` quando o canal não existe (desktop, teste) ou quando o
  /// MediaPlayer recusou — quem chamou decide se volta para a voz do aparelho.
  Future<bool> tocar(Uint8List audio) async {
    try {
      final pasta = await getTemporaryDirectory();
      final arquivo = File('${pasta.path}/jarvis_voz_externa.mp3');
      await arquivo.writeAsBytes(audio, flush: true);
      final falou = await _canal
          .invokeMethod<bool>('falarAudio', {'caminho': arquivo.path});
      return falou == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Toca o MP3 e só responde quando o áudio termina.
  ///
  /// A fala em fluxo usa este caminho: a frase seguinte espera esta acabar, em
  /// vez de cortá-la. Sem o canal (desktop ou teste), devolve `false` e a voz
  /// do aparelho assume.
  Future<bool> tocarEAguardar(Uint8List audio) async {
    try {
      final pasta = await getTemporaryDirectory();
      final arquivo = File('${pasta.path}/jarvis_voz_externa.mp3');
      await arquivo.writeAsBytes(audio, flush: true);
      final falou = await _canal
          .invokeMethod<bool>('falarAudioAguardar', {'caminho': arquivo.path});
      return falou == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<Directory?> _pastaCache() async {
    try {
      final base = await getTemporaryDirectory();
      final pasta = Directory('${base.path}/fala_cache');
      if (!pasta.existsSync()) pasta.createSync(recursive: true);
      return pasta;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> _lerCache(String chave) async {
    final pasta = await _pastaCache();
    if (pasta == null) return null;
    try {
      final arquivo = File('${pasta.path}/$chave.mp3');
      if (!arquivo.existsSync()) return null;
      final idade = DateTime.now().difference(arquivo.statSync().modified);
      if (idade > validadeCache) {
        arquivo.deleteSync();
        return null;
      }
      final bytes = await arquivo.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  Future<void> _gravarCache(String chave, Uint8List audio) async {
    final pasta = await _pastaCache();
    if (pasta == null) return;
    try {
      File('${pasta.path}/$chave.mp3').writeAsBytesSync(audio, flush: true);
      final arquivos = pasta.listSync().whereType<File>().toList()
        ..sort(
            (a, b) => a.statSync().modified.compareTo(b.statSync().modified));
      while (arquivos.length > maximoCache) {
        arquivos.removeAt(0).deleteSync();
      }
    } catch (_) {
      // Sem espaço ou pasta indisponível: falar sem cache continua valendo.
    }
  }

  static String _motivo(Object erro) {
    final texto = erro.toString();
    if (texto.contains('TimeoutException')) return 'tempo esgotado';
    if (texto.contains('SocketException')) return 'aparelho sem rede';
    return 'falha de rede';
  }
}
