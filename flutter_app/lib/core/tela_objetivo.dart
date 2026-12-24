/// Acessibilidade orientada a objetivo: a tela deixa de ser um toque de cada vez
/// e passa a servir a um objetivo, com leitura, proposta, execução, verificação
/// e uma barra de PARAR sempre visível.
///
/// Dart puro, sem Flutter, sem rede e sem tocar em nada. O que acontece de
/// verdade no Android fica em `services/acessibilidade_service.dart` e na
/// barra de parada da tela. Aqui mora a decisão e a lista fechada de apps e
/// campos que a automação não toca.
library;

import 'acessibilidade.dart';
import 'tela_assistida.dart';

/// Apps que a automação não opera: banco, pagamento, senha e loja de apps.
/// A lista é fechada de propósito; crescer ela exige revisão, não uma string.
const appsBloqueadosNaAutomacao = <String>[
  'com.android.vending',
  'com.google.android.apps.walletnfcrel',
  'com.nu.production',
  'com.itau',
  'com.bradesco',
  'com.santander.app',
  'com.bb.android',
  'com.caixa',
  'com.picpay',
  'com.mercadopago.wallet',
];

/// Apelido da mesma lista, para quem procura pelo nome do bloqueio.
const appsProibidosAutomacao = appsBloqueadosNaAutomacao;

bool appBloqueadoNaAutomacao(String pacote) =>
    appsBloqueadosNaAutomacao.contains(pacote.trim().toLowerCase());

bool appProibidoNaAutomacao(String pacote) =>
    appBloqueadoNaAutomacao(pacote);

/// Campo de senha (ou campo sensível) nunca é lido nem tocado. A automação
/// não digita em campo de senha: só lê o rótulo, se houver.
bool campoDeSenha(ElementoDeTela elemento) {
  final texto = elemento.texto.toLowerCase();
  return elemento.campo &&
      (texto.contains('senha') ||
          texto.contains('password') ||
          texto.contains('pin') ||
          texto.contains('cvv') ||
          texto.contains('token'));
}

/// A automação não digita: em campo de texto ela só lê o rótulo e pergunta.
const naoDigitaEmCampoDeTexto = true;
const naoDigitaEmCampoDeSenha = true;
const naoDigita = true;

/// Estados da automação orientada a objetivo.
enum EstadoAutomacaoObjetivo {
  parada,
  lendo,
  propondo,
  executando,
  verificando,
  concluida,
  bloqueada,
  paradaPeloUsuario,
  parado,
}

/// Um passo do objetivo, com o que foi pedido e o que aconteceu.
class PassoDeObjetivo {
  const PassoDeObjetivo({
    required this.indice,
    required this.pedido,
    this.alvo = '',
    this.ok = false,
    this.observacao = '',
  });

  final int indice;
  final String pedido;
  final String alvo;
  final bool ok;
  final String observacao;

  PassoDeObjetivo copiarCom({
    String? alvo,
    bool? ok,
    String? observacao,
  }) =>
      PassoDeObjetivo(
        indice: indice,
        pedido: pedido,
        alvo: alvo ?? this.alvo,
        ok: ok ?? this.ok,
        observacao: observacao ?? this.observacao,
      );
}

/// Apelido do passo, para quem chama de passo de automação.
typedef PassoDeAutomacao = PassoDeObjetivo;

/// O objetivo que o usuário deu, já recortado.
class ObjetivoDeTela {
  const ObjetivoDeTela({
    required this.texto,
    this.pacote = '',
    this.passos = const <PassoDeObjetivo>[],
    this.estado = EstadoAutomacaoObjetivo.parada,
  });

  final String texto;
  final String pacote;
  final List<PassoDeObjetivo> passos;
  final EstadoAutomacaoObjetivo estado;

  bool get temPassos => passos.isNotEmpty;

  ObjetivoDeTela copiarCom({
    String? pacote,
    List<PassoDeObjetivo>? passos,
    EstadoAutomacaoObjetivo? estado,
  }) =>
      ObjetivoDeTela(
        texto: texto,
        pacote: pacote ?? this.pacote,
        passos: passos ?? this.passos,
        estado: estado ?? this.estado,
      );
}

/// Apelido do objetivo, para quem chama de plano de objetivo.
typedef PlanoDeObjetivo = ObjetivoDeTela;

/// A barra de PARAR: sempre disponível enquanto a automação roda.
class BarraDeParada {
  static bool _parada = false;

  static bool get parada => _parada;

  static bool get parado => _parada;

  static void parar() => _parada = true;

  static void limpar() => _parada = false;

  static String get rotulo => 'PARAR';

  static const String chave = 'barra-stop';

  static const String valueKey = 'barra-stop';
}

/// Apelidos da barra de parada.
class BarraStop extends BarraDeParada {
  static bool get parada => BarraDeParada.parada;
  static bool get parado => BarraDeParada.parado;
  static void parar() => BarraDeParada.parar();
  static void limpar() => BarraDeParada.limpar();
  static String get rotulo => BarraDeParada.rotulo;
  static String get chave => BarraDeParada.chave;
  static String get valueKey => BarraDeParada.valueKey;
}

class BarraDeParadaObjetivo extends BarraDeParada {
  static bool get parada => BarraDeParada.parada;
  static bool get parado => BarraDeParada.parado;
  static void parar() => BarraDeParada.parar();
  static void limpar() => BarraDeParada.limpar();
  static String get rotulo => BarraDeParada.rotulo;
  static String get chave => BarraDeParada.chave;
  static String get valueKey => BarraDeParada.valueKey;
}

/// Atalhos soltos, para quem não quer a classe.
void pararTudoNaTela() => BarraDeParada.parar();

void pararAutomacao() => BarraDeParada.parar();

void pararAutomacaoDeTela() => BarraDeParada.parar();

bool paradaPedida() => BarraDeParada.parada;

bool automacaoParada() => BarraDeParada.parada;

/// Decisão do que fazer agora no objetivo.
enum DecisaoDoObjetivo {
  ler,
  propor,
  executar,
  verificar,
  concluir,
  bloquear,
  parar,
}

/// Comandos novos da automação orientada a objetivo.
sealed class ComandoDeAutomacao {
  const ComandoDeAutomacao();
  String get resumo;
}

class EsperarElemento extends ComandoDeAutomacao {
  const EsperarElemento(this.alvo);
  final String alvo;
  @override
  String get resumo => 'esperar por "$alvo"';
}

class VoltarNaTela extends ComandoDeAutomacao {
  const VoltarNaTela();
  @override
  String get resumo => 'voltar';
}

class IrParaHome extends ComandoDeAutomacao {
  const IrParaHome();
  @override
  String get resumo => 'ir para a tela inicial';
}

class CapturarArvore extends ComandoDeAutomacao {
  const CapturarArvore();
  @override
  String get resumo => 'capturar a árvore da tela';
}

class PararAutomacaoObjetivo extends ComandoDeAutomacao {
  const PararAutomacaoObjetivo();
  @override
  String get resumo => 'parar a automação';
}

/// Interpreta o objetivo do usuário. Pergunta não vira objetivo.
ObjetivoDeTela? interpretarObjetivo(String texto) {
  final limpo = texto.trim();
  if (limpo.isEmpty) return null;
  if (RegExp(r'^(como|por que|porque|quando|quem|onde|qual)\b',
          caseSensitive: false)
      .hasMatch(limpo)) {
    return null;
  }
  return ObjetivoDeTela(texto: limpo);
}

/// O pedido parece objetivo de várias etapas? (atalho para o laço de agente.)
bool objetivoDeAutomacao(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  return limpo.contains('objetivo') ||
      limpo.contains('passo a passo') ||
      limpo.contains('tarefa');
}

/// Verifica se o resultado apareceu na tela depois do toque.
bool resultadoApareceuNaTela({
  required TelaVista antes,
  required TelaVista depois,
}) =>
    antes.impressao != depois.impressao;

/// Lista de apps bloqueados para a automação (consulta por pacote).
bool pacoteBloqueadoNaAutomacao(String pacote) =>
    appBloqueadoNaAutomacao(pacote);

/// Frase da barra de parada, dita em voz alta.
const fraseDaBarraDeParada =
    'Barra de PARAR disponível: toque em PARAR para interromper a automação.';

/// Limite de passos do objetivo, para não rodar para sempre.
const limitePassosObjetivo = 12;

/// Tempo máximo do objetivo, em segundos.
const limiteSegundosObjetivo = 120;

/// Tudo o que a automação não faz, dito de uma vez.
const escopoDaAutomacaoObjetivo =
    'A automação lê a tela, propõe toques, espera elementos, volta, vai para a '
    'tela inicial, captura a árvore e verifica o resultado. Ela não digita em '
    'campo de texto nem em campo de senha, não usa coordenadas, não executa '
    'shell e não opera apps de banco, pagamento ou senha. A barra de PARAR '
    'interrompe a qualquer momento.';

class AutomacaoObjetivo {
  const AutomacaoObjetivo._();

  static ObjetivoDeTela? interpretar(String texto) =>
      interpretarObjetivo(texto);

  static bool paradaPedida() => BarraDeParada.parada;

  static void parar() => BarraDeParada.parar();

  static void limparParada() => BarraDeParada.limpar();
}
