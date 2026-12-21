import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/persona.dart';

/// Um modelo de voz neural offline do aparelho.
class VozNeuralModelo {
  const VozNeuralModelo({
    required this.id,
    required this.nome,
    required this.idioma,
    required this.descricao,
    required this.bytes,
    required this.instalado,
    required this.disco,
    required this.emUso,
    required this.baixando,
    required this.recebido,
    required this.total,
    required this.porcentagem,
  });

  final String id;
  final String nome;
  final String idioma;
  final String descricao;
  final int bytes;
  final bool instalado;
  final int disco;
  final bool emUso;
  final bool baixando;
  final int recebido;
  final int total;
  final int porcentagem;

  int get downloadMB => (bytes / 1048576).round();
  bool get temProgresso => baixando && total > 0;
}

/// Resposta do canal nativo sobre o motor neural e os modelos baixados.
class VozNeuralStatus {
  const VozNeuralStatus({
    required this.suportado,
    required this.aviso,
    required this.modelos,
  });

  final bool suportado;
  final String aviso;
  final List<VozNeuralModelo> modelos;

  bool get temInstalada => modelos.any((m) => m.instalado);
  VozNeuralModelo? porId(String id) {
    for (final m in modelos) {
      if (m.id == id) return m;
    }
    return null;
  }

  factory VozNeuralStatus.deMapa(Map<Object?, Object?> dados) {
    final modelos = <VozNeuralModelo>[];
    final bruto = dados['modelos'];
    if (bruto is List) {
      for (final item in bruto) {
        if (item is Map) {
          modelos.add(VozNeuralModelo(
            id: '${item['id'] ?? ''}',
            nome: '${item['nome'] ?? ''}',
            idioma: '${item['idioma'] ?? 'pt-BR'}',
            descricao: '${item['descricao'] ?? ''}',
            bytes: (item['bytes'] as num?)?.toInt() ?? 0,
            instalado: item['instalado'] == true,
            disco: (item['disco'] as num?)?.toInt() ?? 0,
            emUso: item['emUso'] == true,
            baixando: item['baixando'] == true,
            recebido: (item['recebido'] as num?)?.toInt() ?? 0,
            total: (item['total'] as num?)?.toInt() ?? 0,
            porcentagem: (item['porcentagem'] as num?)?.toInt() ?? 0,
          ));
        }
      }
    }
    return VozNeuralStatus(
      suportado: dados['suportado'] == true,
      aviso: '${dados['aviso'] ?? ''}',
      modelos: modelos,
    );
  }
}

/// Preferências e retrato do que já está baixado, lidos uma vez na abertura.
///
/// A conversa consulta este retrato em vez do canal a cada frase. A tela de
/// voz externa atualiza os dois quando baixa, escolhe ou apaga uma voz.
class VozNeuralConfig {
  VozNeuralConfig._();

  static const chaveJarvis = 'jarvis.voz.neural.jarvis';
  static const chaveUltron = 'jarvis.voz.neural.ultron';

  static bool _carregada = false;
  static bool _disponivel = false;
  static String _modeloJarvis = '';
  static String _modeloUltron = '';

  /// O motor existe e há pelo menos uma voz instalada?
  static bool get disponivel => _carregada && _disponivel;
  static bool get carregada => _carregada;
  static String get modeloJarvis => _modeloJarvis;
  static String get modeloUltron => _modeloUltron;

  static String modeloPara(Persona persona) =>
      persona == Persona.ultron ? _modeloUltron : _modeloJarvis;

  static Future<void> carregar({VozNeural? servico}) async {
    final alvo = servico ?? VozNeural();
    try {
      final prefs = await SharedPreferences.getInstance();
      _modeloJarvis = (prefs.getString(chaveJarvis) ?? '').trim();
      _modeloUltron = (prefs.getString(chaveUltron) ?? '').trim();
      final status = await alvo.status();
      _disponivel = status.suportado && status.temInstalada;
    } catch (_) {
      _disponivel = false;
    }
    _carregada = true;
  }

  static Future<void> definirModelo(Persona persona, String id) async {
    final limpo = id.trim();
    if (persona == Persona.ultron) {
      _modeloUltron = limpo;
    } else {
      _modeloJarvis = limpo;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          persona == Persona.ultron ? chaveUltron : chaveJarvis, limpo);
    } catch (_) {
      // Sem armazenamento a escolha vale nesta sessão.
    }
  }

  static void definir({
    bool? disponivel,
    String? modeloJarvis,
    String? modeloUltron,
  }) {
    if (disponivel != null) _disponivel = disponivel;
    if (modeloJarvis != null) _modeloJarvis = modeloJarvis;
    if (modeloUltron != null) _modeloUltron = modeloUltron;
    _carregada = true;
  }

  static void reiniciarParaTeste() {
    _carregada = false;
    _disponivel = false;
    _modeloJarvis = '';
    _modeloUltron = '';
  }
}

/// Voz neural offline: baixar uma vez e falar sem internet e sem chave.
///
/// Fica no mesmo canal de voz do app. Falha de canal, motor ausente ou voz não
/// baixada devolvem `false` — quem chamou volta para o TTS do Android.
class VozNeural {
  VozNeural({this.channel = const MethodChannel('com.jarvis.nova/voz')});

  final MethodChannel channel;

  /// Última falha da voz neural, para o diagnóstico.
  String? ultimoErro;

  /// Tom mais grave para o ULTRON; o JARVIS fica no tom levemente grave.
  static const tomJarvis = 0.9;
  static const tomUltron = 0.78;
  static const velocidadeJarvis = 1.0;
  static const velocidadeUltron = 0.92;

  Future<VozNeuralStatus> status() async {
    try {
      final dados =
          await channel.invokeMapMethod<Object?, Object?>('vozNeuralStatus');
      if (dados == null) {
        return const VozNeuralStatus(
            suportado: false, aviso: 'O motor neural não respondeu.', modelos: []);
      }
      return VozNeuralStatus.deMapa(dados);
    } on MissingPluginException {
      return const VozNeuralStatus(
          suportado: false,
          aviso: 'A voz neural só existe no app Android instalado.',
          modelos: []);
    } on PlatformException catch (e) {
      return VozNeuralStatus(
          suportado: false,
          aviso: e.message ?? 'Não foi possível consultar o motor neural.',
          modelos: const []);
    } catch (_) {
      return const VozNeuralStatus(
          suportado: false,
          aviso: 'Não foi possível consultar o motor neural.',
          modelos: []);
    }
  }

  /// Baixa e extrai um modelo. Bloqueia até terminar; a tela acompanha o
  /// progresso chamando [status] enquanto isso.
  Future<Map<Object?, Object?>?> baixar(String id) =>
      channel.invokeMapMethod<Object?, Object?>('vozNeuralBaixar', {'id': id});

  Future<bool> cancelar(String id) async {
    try {
      await channel.invokeMethod<void>('vozNeuralCancelar', {'id': id});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> remover(String id) async {
    try {
      final dados =
          await channel.invokeMapMethod<Object?, Object?>('vozNeuralRemover', {'id': id});
      return dados?['removido'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> aquecer(String id) async {
    try {
      return await channel.invokeMethod<bool>('vozNeuralAquecer', {'id': id}) ==
          true;
    } catch (_) {
      return false;
    }
  }

  /// Lê o modelo escolhido para a persona; vazio deixa o nativo escolher a
  /// primeira voz instalada.
  Future<String> modeloDaPersona(Persona persona) async {
    if (VozNeuralConfig.carregada) return VozNeuralConfig.modeloPara(persona);
    try {
      final prefs = await SharedPreferences.getInstance();
      final chave = persona == Persona.ultron
          ? VozNeuralConfig.chaveUltron
          : VozNeuralConfig.chaveJarvis;
      return (prefs.getString(chave) ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  /// Fala [texto] no aparelho. Devolve `true` quando o áudio tocou; `false`
  /// quando não há voz instalada ou o motor falhou (o TTS do Android assume).
  Future<bool> falar(
    String texto, {
    Persona persona = personaPadrao,
  }) async {
    ultimoErro = null;
    final limpo = texto.trim();
    if (limpo.isEmpty) return false;
    // A configuração é carregada na abertura e atualizada pela tela de voz.
    // Sem ela, não há voz instalada conhecida: evita um canal a cada frase.
    if (!VozNeuralConfig.disponivel) return false;
    try {
      final id = await modeloDaPersona(persona);
      final ehUltron = persona == Persona.ultron;
      final falou = await channel.invokeMethod<bool>('vozNeuralFalar', {
        'texto': limpo,
        'id': id,
        'persona': persona.name,
        'falante': 0,
        'tom': ehUltron ? tomUltron : tomJarvis,
        'velocidade': ehUltron ? velocidadeUltron : velocidadeJarvis,
      });
      if (falou == true) return true;
      ultimoErro = 'A voz neural offline não conseguiu sintetizar esta frase.';
      return false;
    } on MissingPluginException {
      ultimoErro = 'A voz neural não existe nesta plataforma.';
      return false;
    } on PlatformException catch (e) {
      ultimoErro = e.message ?? 'A voz neural offline falhou.';
      return false;
    } catch (_) {
      ultimoErro = 'A voz neural offline falhou.';
      return false;
    }
  }

  Future<void> parar() async {
    try {
      await channel.invokeMethod<void>('vozNeuralParar');
    } catch (_) {
      // Canal ausente ou já parado.
    }
  }
}
