import 'package:flutter/services.dart';

import '../core/ambiente_da_pilula.dart';
import '../core/ilha.dart';
import '../core/texto_vivo.dart';

/// Sem a ponte nativa a pílula não existe: a tela diz o motivo, não finge.
class IlhaIndisponivel implements Exception {
  const IlhaIndisponivel(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// Ponte com a pílula do topo (`JarvisIlha.kt`).
///
/// Fora do Android (testes, Windows) o canal não existe: cada chamada lança
/// [IlhaIndisponivel] com uma frase em português. Nada aqui declara que a
/// pílula apareceu sem a resposta do Android.
///
/// Os botões e gestos chegam pelo mesmo canal, no método `acao`. Quem escuta
/// recebe o id cru (`lanterna`, `musica`, `silencio`, `falarAgora`) e os gestos
/// (`pausarEscuta`, `proximaFaixa`); `BotaoDaIlha.frase` transforma o botão na
/// frase que o executor de voz já entende.
class IlhaService {
  IlhaService({MethodChannel? canal})
      : _canal = canal ?? const MethodChannel('com.jarvis.nova/ilha') {
    _canal.setMethodCallHandler(_receber);
  }

  /// A instância única do canal no app.
  ///
  /// O canal aceita um tratador por vez: dois `IlhaService` no mesmo app fazem
  /// o último sobrescrever o `aoAcao` do outro. Quem precisa receber os toques
  /// (a pílula e a troca de modo) usa esta instância.
  static IlhaService? _compartilhada;
  static IlhaService get compartilhada =>
      _compartilhada ??= IlhaService();

  /// Só para teste: esquece a instância compartilhada.
  static void reiniciarParaTeste() {
    _compartilhada?.aoAcao = null;
    _compartilhada = null;
  }

  final MethodChannel _canal;

  /// Chamado quando alguém toca um botão ou faz um gesto na pílula.
  void Function(String acao)? aoAcao;

  Future<Map<Object?, Object?>?> _chamar(
      String metodo, [Map<String, Object?> argumentos = const {}]) async {
    try {
      return await _canal.invokeMapMethod<Object?, Object?>(metodo, argumentos);
    } on MissingPluginException {
      throw IlhaIndisponivel(
          comPersona('Este aparelho não tem a pílula do JARVIS (ponte Android ausente).'));
    } on PlatformException catch (erro) {
      throw IlhaIndisponivel(
        erro.message?.trim().isNotEmpty == true
            ? erro.message!
            : 'O Android recusou a pílula agora.',
      );
    }
  }

  Future<EstadoDaIlhaNoAparelho> _estado(String metodo,
      [Map<String, Object?> argumentos = const {}]) async {
    return EstadoDaIlhaNoAparelho.deMapa(
        await _chamar(metodo, argumentos));
  }

  Future<EstadoDaIlhaNoAparelho> estado() => _estado('estado');

  /// Sobe a pílula com o primeiro retrato (hora, estado, bateria).
  ///
  /// Devolve o estado do Android: `iniciado` diz se a janela entrou de fato, e
  /// `motivo` explica a recusa (`sem_permissao`, `tela_bloqueada`).
  Future<EstadoDaIlhaNoAparelho> ligar(RetratoDaIlha retrato) =>
      _estado('iniciar', {'retrato': retrato.paraMapa()});

  /// Atualiza o conteúdo da pílula já desenhada.
  Future<bool> atualizar(RetratoDaIlha retrato) async {
    final resposta = await _chamar('atualizar', {'retrato': retrato.paraMapa()});
    return resposta?['atualizado'] == true;
  }

  /// Esconde ou mostra sem desligar (tela de bloqueio, vídeo, discrição).
  Future<EstadoDaIlhaNoAparelho> definirVisivel(bool visivel) =>
      _estado('visivel', {'visivel': visivel});

  /// O único caminho de desligar — o mesmo do núcleo e do app.
  Future<EstadoDaIlhaNoAparelho> desligar() => _estado('parar');

  /// Lê tela bloqueada, app em foco e microfone/câmera em uso no Android.
  ///
  /// O método `ambiente` devolve o mapa de `JarvisAmbiente.ler`; sem o canal a
  /// chamada lança [IlhaIndisponivel] e o serviço cai no ambiente neutro.
  Future<AmbienteDaPilula> lerAmbiente() async =>
      AmbienteDaPilula.deMapa(await _chamar('ambiente'));

  /// Abre a tela do Android para autorizar “Exibir sobre outros apps”.
  Future<bool> abrirAjusteSobreposicao() async {
    final resposta = await _chamar('abrirAjusteSobreposicao');
    return resposta?['aberto'] == true;
  }

  Future<Object?> _receber(MethodCall chamada) async {
    if (chamada.method != 'acao') return null;
    final argumentos = chamada.arguments;
    final id = argumentos is Map ? argumentos['acao'] : argumentos;
    if (id is! String) return null;
    aoAcao?.call(id);
    return null;
  }

  /// Frase de voz para um botão, no estado atual; `null` para "falar agora".
  ///
  /// Mantido aqui para a tela ter um lugar só de tradução entre o toque e o
  /// executor, em vez de repetir a frase em cada botão.
  static String? fraseDoBotao(
    AcaoDaIlha acao, {
    required bool lanternaAcesa,
    required bool musicaTocando,
    required bool mudo,
  }) =>
      BotaoDaIlha.frase(
        acao: acao,
        lanternaAcesa: lanternaAcesa,
        musicaTocando: musicaTocando,
        mudo: mudo,
      );
}
