import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/persona.dart';
import '../core/plano_fala.dart';
import '../core/rotacao_voz.dart';
import '../core/voz_externa.dart';
import 'provider_service.dart';

/// Preferências da voz externa: o ID e se ela está ligada.
///
/// Nem o ID nem a chave são segredo de cofre: o ID é preferência e a chave vai
/// para o `SecretStore` (armazenamento seguro da plataforma).
abstract interface class VozExternaStore {
  Future<String> id();
  Future<void> gravarId(String id);
  Future<bool> ativa();
  Future<void> definirAtiva(bool ativa);
}

/// ID próprio do ULTRON; vazio significa "usa o ID principal".
abstract interface class VozExternaUltronStore {
  Future<String> idUltron();
  Future<void> gravarIdUltron(String id);
}

const chaveVozExternaId = 'jarvis.voz.externa.id';
const chaveVozExternaUltronId = 'jarvis.voz.externa.ultron.id';
const chaveVozExternaAtiva = 'jarvis.voz.externa.ativa';

/// Chave do serviço dentro do `PlatformSecretStore` (`jarvis.ai.<chave>`).
const chaveSegredoVozExterna = 'vozExterna';

/// Chave secundária, exclusiva do ULTRON (Fase 5).
const chaveSegredoVozUltron = 'vozExternaUltron';

class PreferencesVozExterna
    implements VozExternaStore, VozExternaUltronStore {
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

  @override
  Future<String> idUltron() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final salvo = prefs.getString(chaveVozExternaUltronId) ?? '';
      // Vazio é resposta válida: o ULTRON herda o ID principal.
      return idVozValido(salvo) ? salvo.trim() : '';
    } catch (_) {
      return '';
    }
  }

  @override
  Future<void> gravarIdUltron(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final limpo = id.trim();
    if (limpo.isEmpty) {
      await prefs.remove(chaveVozExternaUltronId);
      return;
    }
    await prefs.setString(
        chaveVozExternaUltronId, idVozValido(limpo) ? limpo : '');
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
  static bool _temChaveUltron = false;

  /// Só tenta a rede quando a voz está ligada e existe chave guardada.
  static bool get pronta => _carregada && _ativa && (_temChave || _temChaveUltron);

  /// A persona tem chave para falar agora?
  ///
  /// O JARVIS só usa a principal; o ULTRON usa a dele e, sem ela, a principal.
  static bool prontaPara(Persona persona) =>
      _carregada && _ativa && ChavesDeVoz(principal: _temChave, secundaria: _temChaveUltron)
          .temChavePara(persona);

  static bool get ativa => _ativa;
  static bool get temChave => _temChave;
  static bool get temChaveUltron => _temChaveUltron;

  static Future<void> carregar({VozExternaService? servico}) async {
    final alvo = servico ?? VozExternaService();
    try {
      _ativa = await alvo.ativa();
      _temChave = await alvo.lerChave() != null;
      _temChaveUltron = await alvo.lerChaveUltron() != null;
    } catch (_) {
      _ativa = false;
      _temChave = false;
      _temChaveUltron = false;
    }
    _carregada = true;
  }

  static void definir({
    required bool ativa,
    required bool temChave,
    bool? temChaveUltron,
  }) {
    _ativa = ativa;
    _temChave = temChave;
    _temChaveUltron = temChaveUltron ?? _temChaveUltron;
    _carregada = true;
  }

  static void reiniciarParaTeste() {
    _carregada = false;
    _ativa = false;
    _temChave = false;
    _temChaveUltron = false;
  }
}

/// Resultado de uma tentativa de falar com a voz externa.
class ResultadoVozExterna {
  const ResultadoVozExterna({
    this.audio,
    this.erro,
    this.qualChave = '',
    this.personaUsada,
  });

  final Uint8List? audio;
  final String? erro;

  /// Chave que falou (`vozExterna` ou `vozExternaUltron`), para a tela relatar.
  final String qualChave;

  /// Persona da voz gerada.
  final Persona? personaUsada;

  bool get ok => audio != null && erro == null;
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
  })  : _cliente = cliente ?? http.Client(),
        _segredos = segredos ?? PlatformSecretStore(),
        _loja = loja ?? PreferencesVozExterna(),
        _canal = canal,
        _chavesAmbiente = chavesAmbiente ?? chavesDoAmbiente;

  final http.Client _cliente;
  final SecretStore _segredos;
  final VozExternaStore _loja;
  final MethodChannel _canal;
  final List<String> Function() _chavesAmbiente;

  Future<String?> lerChave() => _lerSegredo(chaveSegredoVozExterna);

  Future<String?> lerChaveUltron() => _lerSegredo(chaveSegredoVozUltron);

  Future<String?> _lerSegredo(String nome) async {
    try {
      final valor = await _segredos.read(nome);
      return valor == null || valor.trim().isEmpty ? null : valor.trim();
    } catch (_) {
      return null;
    }
  }

  /// Primeira chave disponível; nulo quando não há nenhuma.
  Future<String?> lerChave() async {
    final lista = await chaves();
    return lista.isEmpty ? null : lista.first;
  }

  Future<void> gravarChave(String chave) =>
      _segredos.write(chaveSegredoVozExterna, chave.trim());

  Future<void> gravarChaveUltron(String chave) =>
      _segredos.write(chaveSegredoVozUltron, chave.trim());

  Future<void> apagarChave() => _segredos.delete(chaveSegredoVozExterna);

  Future<void> apagarChaveUltron() => _segredos.delete(chaveSegredoVozUltron);

  Future<String> id() => _loja.id();

  Future<bool> ativa() => _loja.ativa();

  Future<void> definirAtiva(bool ativa) => _loja.definirAtiva(ativa);

  Future<void> gravarId(String id) => _loja.gravarId(id);

  /// ID da voz para a persona: o ULTRON usa o dele; sem um próprio válido,
  /// herda o principal (economiza cadastro e chave).
  Future<String> idDaPersona(Persona persona) async {
    if (persona == Persona.ultron) {
      final propria = await idUltron();
      if (idVozValido(propria)) return propria;
    }
    final principal = await _loja.id();
    if (idVozValido(principal)) return principal;
    return idVozValido(persona.vozId) ? persona.vozId : idVozPadrao;
  }

  Future<String> idUltron() async {
    // As duas interfaces são independentes; o teste de tipo sozinho não
    // promove, então o cast é explícito depois da conferência.
    final loja = _loja is VozExternaUltronStore
        ? _loja as VozExternaUltronStore
        : null;
    return loja == null ? '' : loja.idUltron();
  }

  Future<void> gravarIdUltron(String id) async {
    if (_loja is VozExternaUltronStore) {
      await (_loja as VozExternaUltronStore).gravarIdUltron(id);
    }
  }

  /// Gera o áudio do texto com o ID e a chave da persona.
  ///
  /// Duas chaves, duas cotas: o ULTRON tenta a dele e, em 402/429, a principal
  /// antes de o aparelho falar. O resultado diz qual chave falou.
  Future<ResultadoVozExterna> gerar(String texto, {Persona? persona}) async {
    final limpo = texto.trim();
    final alvo = persona ?? PersonaAtiva.atual;
    if (limpo.isEmpty) {
      return ResultadoVozExterna(
          erro: 'Não há texto para falar.', personaUsada: alvo);
    }
    final chaves = ChavesDeVoz(
      principal: await lerChave() != null,
      secundaria: await lerChaveUltron() != null,
    );
    if (!chaves.temChavePara(alvo)) {
      return ResultadoVozExterna(
          erro: alvo == Persona.ultron
              ? 'Falta a chave do serviço de voz para o ULTRON. A voz do '
                  'aparelho continua valendo até você cadastrar a chave.'
              : 'Falta a chave do serviço de voz. A voz do aparelho continua '
                  'valendo até você cadastrar a chave.',
          personaUsada: alvo);
    }
    final id = await idDaPersona(alvo);
    if (!idVozValido(id)) {
      return ResultadoVozExterna(
          erro: 'O ID de voz não tem formato válido (16 a 40 letras, números, '
              'hífen ou sublinhado).',
          personaUsada: alvo);
    }
    // A mesma frase, na mesma voz e na mesma persona já foi gerada? Então não
    // há por que gastar cota nem tempo de nuvem de novo.
    final chaveCache = chaveCacheFala(
        chaveDeCacheDaFala(persona: alvo, idVoz: id, texto: limpo));
    final emCache = await _lerCache(chaveCache);
    if (emCache != null) {
      acertosCache++;
      return ResultadoVozExterna(
          audio: emCache,
          qualChave: RotacaoDeVoz.cache,
          personaUsada: alvo);
    }

    final rotacao = RotacaoDeVoz(chaves: chaves, persona: alvo);
    ResultadoVozExterna? ultimo;
    while (rotacao.chaveAtual != null) {
      final nome = rotacao.chaveAtual!;
      final chave = nome == ChavesDeVoz.nomeSecundaria
          ? await lerChaveUltron()
          : await lerChave();
      if (chave == null) {
        rotacao.proxima();
        continue;
      }
      try {
        chamadasRede++;
        final resposta = await _cliente
            .post(
              Uri.parse(urlVozExterna()),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'audio/mpeg',
                // A chave vai só neste cabeçalho; ela nunca entra na URL nem
                // no corpo, para não sobrar em log de servidor ou histórico.
                'Authorization': 'Bearer $chave',
              },
              body: jsonEncode(corpoVozExterna(limpo, id: id)),
            )
            // Prazo curto: quem chama já aplica um limite menor para a voz do
            // aparelho assumir; 30 s só deixava a requisição pendurada.
            .timeout(const Duration(seconds: 12));
        if (resposta.statusCode == 200 && resposta.bodyBytes.isNotEmpty) {
          await _gravarCache(chaveCache, resposta.bodyBytes);
          return ResultadoVozExterna(
              audio: resposta.bodyBytes,
              qualChave: nome,
              personaUsada: alvo);
        }
        if (RotacaoDeVoz.erroDeCota(resposta.statusCode)) {
          ultimo = ResultadoVozExterna(
              erro: 'A cota do serviço de voz acabou ou está limitada agora.',
              qualChave: nome,
              personaUsada: alvo);
          rotacao.proxima();
          continue;
        }
        switch (resposta.statusCode) {
          case 401:
          case 403:
            return ResultadoVozExterna(
                erro: 'A chave do $nomeServicoVoz foi recusada pelo serviço de '
                    'voz. Confira a credencial em vez de trocar o ID.',
                qualChave: nome,
                personaUsada: alvo);
          case 422:
            return ResultadoVozExterna(
                erro: 'O $nomeServicoVoz recusou o pedido: confira o ID de voz.',
                qualChave: nome,
                personaUsada: alvo);
          default:
            return ResultadoVozExterna(
                erro: 'O serviço respondeu ${resposta.statusCode} '
                    'e não devolveu áudio.',
                qualChave: nome,
                personaUsada: alvo);
        }
      } catch (e) {
        return ResultadoVozExterna(
            erro: 'Sem resposta do serviço de voz: ${_motivo(e)}',
            qualChave: nome,
            personaUsada: alvo);
      }
    }
    if (ultimo != null) {
      final tentadas = rotacao.tentativas;
      return ResultadoVozExterna(
        erro: tentadas > 1
            ? '${ultimo.erro} Nenhuma das chaves disponíveis respondeu.'
            : ultimo.erro,
        qualChave: ultimo.qualChave,
        personaUsada: alvo,
      );
    }
    return ResultadoVozExterna(
        erro: 'Nenhuma chave de voz disponível para esta persona.',
        personaUsada: alvo);
  }

  /// Falha que a outra chave pode resolver: credencial, cota/limite ou rede.
  bool _falhaDaChave(ResultadoVozExterna resultado) {
    final status = resultado.status;
    if (status == null) return true;
    return status == 401 || status == 402 || status == 403 || status == 429;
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
      final falou = await _canal.invokeMethod<bool>(
          'falarAudioAguardar', {'caminho': arquivo.path});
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
      final arquivos = pasta
          .listSync()
          .whereType<File>()
          .toList()
        ..sort((a, b) => a.statSync().modified.compareTo(b.statSync().modified));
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
