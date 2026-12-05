/// Interpretador único de comandos do aparelho.
///
/// Antes desta versão, cada assunto tinha o seu interpretador (`ligacao` em
/// `aparelho.dart`, `mensagem` no mesmo arquivo, `midia_voz.dart`,
/// `rota_voz.dart`, `acessibilidade.dart`) e quem decidia a ordem era
/// `TarefasDaVoz`. A ordem morava num serviço, longe dos testes puros.
///
/// Aqui a ordem é **dado**, não efeito colateral: uma tabela documentada, uma
/// decisão por frase e um resultado tipado. Os interpretadores de cada área
/// continuam sendo a única fonte das regras delas — este arquivo não copia
/// regex nenhuma, só decide quem responde primeiro e devolve o pedido já
/// reconhecido.
///
/// A ordem é a mesma que o app já usava, porque mudar a ordem muda
/// comportamento:
///
/// 1. **aparelho** (lanterna, volume, alarme…): tratado antes de tudo, senão
///    "ligar a lanterna" viraria ligação;
/// 2. **tela** (ler, tocar, rolar): antes da música, senão "tocar em Enviar"
///    viraria "tocar música";
/// 3. **mídia** (o que está tocando, playlist, fila);
/// 4. **rota** (Waze e Maps);
/// 5. **música** (pausar, continuar, próxima, tocar);
/// 6. **mensagem**;
/// 7. **ligação** — por último e nunca quando a frase fala de música
///    ("toca a música da Ana").
///
/// Pergunta ("como ligo o bluetooth", "por que a música parou") não executa
/// nada: quem responde é a conversa.
library;

import 'acessibilidade.dart';
import 'aparelho.dart';
import 'midia_voz.dart';
import 'rota_voz.dart';

/// O que a frase pede, sem executar nada.
enum TipoIntencao { tela, ligacao, mensagem, musica, midia, rota, aparelho }

/// Pedido já reconhecido por uma das áreas.
sealed class Intencao {
  const Intencao();

  /// Texto curto do pedido; vai para o histórico do aparelho.
  String get resumo;
}

/// Nada reconhecido: a conversa (ou o provedor) responde.
class SemIntencao extends Intencao {
  const SemIntencao();

  @override
  String get resumo => '';
}

class IntencaoDeTela extends Intencao {
  const IntencaoDeTela(this.comando);
  final ComandoDeTela comando;

  @override
  String get resumo => comando.resumo;
}

class IntencaoDeLigacao extends Intencao {
  const IntencaoDeLigacao(this.pedido);
  final PedidoLigacao pedido;

  @override
  String get resumo => pedido.resumo;
}

class IntencaoDeMensagem extends Intencao {
  const IntencaoDeMensagem(this.pedido);
  final PedidoMensagem pedido;

  @override
  String get resumo => pedido.resumo;
}

class IntencaoDeMusica extends Intencao {
  const IntencaoDeMusica(this.pedido);
  final PedidoSpotify pedido;

  @override
  String get resumo => pedido.resumo;
}

class IntencaoDeMidia extends Intencao {
  const IntencaoDeMidia(this.pedido);
  final PedidoDeMidia pedido;

  @override
  String get resumo => pedido.resumo;
}

class IntencaoDeRota extends Intencao {
  const IntencaoDeRota(this.rota);
  final RotaPedida rota;

  @override
  String get resumo => rota.resumo;
}

/// Comando do próprio aparelho (lanterna, volume, alarme, núcleo).
///
/// Não é tarefa deste interpretador: `ExecutorComandosAndroid` roda antes e é
/// quem executa. A intenção existe para a frase **não** cair em ligação ou
/// música por engano.
class IntencaoDoAparelho extends Intencao {
  const IntencaoDoAparelho(this.termo);
  final String termo;

  @override
  String get resumo => 'comando do aparelho: $termo';
}

/// Termos que pertencem ao controle do aparelho, não à conversa.
const termosDoAparelho = <String>[
  'lanterna',
  'volume',
  'alarme',
  'despertador',
  'nucleo',
];

String _semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Pergunta não vira ação; "como", "por que" e "quando" seguem para a conversa.
final _pergunta = RegExp(r'^(como|por que|porque|quando|quem|onde|qual)\b');

class InterpretadorUnico {
  const InterpretadorUnico._();

  /// Ordem documentada do bloco. Serve para a tela e para o teste mostrarem o
  /// mesmo que o código faz.
  static const ordem = <TipoIntencao>[
    TipoIntencao.aparelho,
    TipoIntencao.tela,
    TipoIntencao.midia,
    TipoIntencao.rota,
    TipoIntencao.musica,
    TipoIntencao.mensagem,
    TipoIntencao.ligacao,
  ];

  /// Devolve [SemIntencao] quando nenhuma área reconhece a frase.
  static Intencao interpretar(String texto) {
    final original = texto.trim();
    final limpo = _semAcento(original);
    if (limpo.isEmpty) return const SemIntencao();

    // 1. Aparelho: lanterna, volume, alarme e núcleo são de outro executor.
    for (final termo in termosDoAparelho) {
      if (limpo.contains(termo)) return IntencaoDoAparelho(termo);
    }

    // 2. Tela: ler, tocar e rolar. Vem antes da música de propósito.
    final tela = InterpretadorTela.interpretar(original);
    if (tela != null) return IntencaoDeTela(tela);

    // Pergunta sobre ação ("como ligo…") não executa nada — vale para todas as
    // áreas abaixo, então a checagem fica uma vez só.
    final ehPergunta = _pergunta.hasMatch(limpo);

    // 3. Mídia: o que está tocando, playlist e fila.
    final midia = interpretarMidia(original);
    if (midia != null) return IntencaoDeMidia(midia);

    // 4. Rota: Waze e Maps.
    final rota = interpretarRota(original);
    if (rota != null) return IntencaoDeRota(rota);

    // 5. Música: pausar, continuar, próxima, anterior, reiniciar e tocar.
    final musica = interpretarSpotify(original);
    if (musica != null) return IntencaoDeMusica(musica);

    if (ehPergunta) return const SemIntencao();

    // 6. Mensagem: precisa de app citado, destinatário e texto.
    final mensagem = interpretarMensagem(original);
    if (mensagem != null && mensagem.pronto) {
      return IntencaoDeMensagem(mensagem);
    }

    // 7. Ligação: por último, e nunca quando a frase fala de música.
    final ligacao = interpretarLigacao(original);
    if (ligacao != null && !limpo.contains('musica')) {
      return IntencaoDeLigacao(ligacao);
    }
    return const SemIntencao();
  }
}
