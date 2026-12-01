/// Paleta do app: JARVIS azul e ULTRON vermelho, num lugar só.
///
/// Dart puro, sem Flutter: as cores são ints ARGB para o núcleo poder ser
/// testado (e comparado com o Kotlin) sem aparelho. Quem transforma em `Color`
/// é `ui_common.dart`, que mantém os nomes que o app inteiro já usa
/// (`cyan`, `bg`, `panel`, `muted`).
///
/// A persona é a única fonte de verdade do tema: trocar para ULTRON troca o
/// tema junto, e voltar ao JARVIS devolve o azul. Não existe tela de tema
/// separada — o roteiro da 2.3.0 decidiu que são a mesma escolha.
library;

import 'dart:math' as math;

import 'persona.dart';

/// Tema visual ativo.
enum TemaDoApp { jarvis, ultron }

/// Uma paleta completa. Os valores do JARVIS são os que o app já usava, para
/// esta versão não mudar o visual de quem não ativou o ULTRON.
class Paleta {
  const Paleta({
    required this.tema,
    required this.primaria,
    required this.fundo,
    required this.painel,
    required this.fraco,
    required this.erro,
    required this.nucleoOuvindo,
    required this.nucleoPensando,
    required this.nucleoFalando,
  });

  final TemaDoApp tema;

  /// Cor de destaque da interface (o `cyan` de hoje).
  final int primaria;

  /// Fundo das telas.
  final int fundo;

  /// Cartões, gaveta e painéis.
  final int painel;

  /// Texto secundário.
  final int fraco;

  /// Erro declarado (não é o vermelho do tema).
  final int erro;

  /// Cores do núcleo por humor (espera usa [primaria]).
  final int nucleoOuvindo;
  final int nucleoPensando;
  final int nucleoFalando;

  /// Todo campo é int ARGB; serve para a tela e para o contrato conferirem.
  List<int> get valores => [
        primaria,
        fundo,
        painel,
        fraco,
        erro,
        nucleoOuvindo,
        nucleoPensando,
        nucleoFalando,
      ];
}

/// Azul do JARVIS — exatamente os valores da versão 2.2.0.
const paletaJarvis = Paleta(
  tema: TemaDoApp.jarvis,
  primaria: 0xFF55DFFF,
  fundo: 0xFF050A12,
  painel: 0xFF0B1725,
  fraco: 0xFF8CA5B9,
  erro: 0xFFFF7166,
  nucleoOuvindo: 0xFF8FF4FF,
  nucleoPensando: 0xFFB5E9FF,
  nucleoFalando: 0xFFD4FAFF,
);

/// Vermelho do ULTRON.
///
/// Escolhido para continuar legível sobre o fundo escuro: o vermelho puro do
/// cinema (#FF0000) fica com contraste baixo em texto pequeno. A primária é um
/// vermelho-alaranjado claro (~4,6:1 sobre o fundo) e o texto secundário é um
/// rosa-acinzentado claro, não um cinza azulado, para o tema não parecer o
/// azul repintado.
const paletaUltron = Paleta(
  tema: TemaDoApp.ultron,
  primaria: 0xFFFF4D3D,
  fundo: 0xFF0C0305,
  painel: 0xFF1A0608,
  fraco: 0xFFC79A96,
  erro: 0xFFFF3B30,
  nucleoOuvindo: 0xFFFF6A4D,
  nucleoPensando: 0xFFFF9E7A,
  nucleoFalando: 0xFFFFD2C4,
);

/// Paleta de um tema.
Paleta paletaDe(TemaDoApp tema) =>
    tema == TemaDoApp.ultron ? paletaUltron : paletaJarvis;

/// Tema que corresponde à persona ativa.
TemaDoApp temaDaPersona(Persona persona) =>
    persona == Persona.ultron ? TemaDoApp.ultron : TemaDoApp.jarvis;

/// Persona que corresponde a um tema (para a volta ao JARVIS).
Persona personaDoTema(TemaDoApp tema) =>
    tema == TemaDoApp.ultron ? Persona.ultron : Persona.jarvis;

/// Paleta em vigor nesta sessão.
///
/// É um ponto só para o app inteiro: `ui_common.dart` lê daqui, a raiz do
/// `MaterialApp` escuta a mudança e o Kotlin lê a mesma preferência de persona.
class PaletaAtual {
  PaletaAtual._();

  static Paleta atual = paletaJarvis;

  static void definir(TemaDoApp tema) => atual = paletaDe(tema);

  static void definirPorPersona(Persona persona) =>
      definir(temaDaPersona(persona));

  static void reiniciarParaTeste() => atual = paletaJarvis;
}

/// Contraste entre duas cores ARGB (razão WCAG, de 1 a 21).
///
/// Serve para o teste provar que a paleta vermelha não deixou texto ilegível —
/// afirmação de tela precisa de número, não de olho.
double razaoDeContraste(int corA, int corB) {
  final a = _luminancia(corA);
  final b = _luminancia(corB);
  final maior = a > b ? a : b;
  final menor = a > b ? b : a;
  return (maior + 0.05) / (menor + 0.05);
}

double _luminancia(int argb) {
  double canal(int valor) {
    final v = valor / 255;
    return v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = canal((argb >> 16) & 0xFF);
  final g = canal((argb >> 8) & 0xFF);
  final b = canal(argb & 0xFF);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}
