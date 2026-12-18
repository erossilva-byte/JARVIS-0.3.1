/// Os arquivos empacotados da palavra de ativação — Fase 6.
///
/// O app leva no APK dois arquivos de texto:
/// - `assets/hotwords/keywords_jarvis.txt` — o conjunto do JARVIS;
/// - `assets/hotwords/keywords_ultron.txt` — o conjunto do ULTRON.
///
/// Cada linha é uma frase já tokenizada para o sherpa-onnx; linhas com `#` são
/// comentários. O Android lê os mesmos arquivos em `flutter_assets` e o Dart lê
/// pelo `rootBundle`. Esta classe guarda o formato e a leitura do texto, para o
/// arquivo e o código não divergirem.
///
/// Dart puro: testável sem emulador e sem asset carregado.
library;

import 'persona.dart';

class ConjuntoEmpacotado {
  const ConjuntoEmpacotado._();

  static const String caminhoJarvis = 'assets/hotwords/keywords_jarvis.txt';
  static const String caminhoUltron = 'assets/hotwords/keywords_ultron.txt';

  /// O mesmo limite do motor e da tela.
  static const int limite = 16;

  /// Caminho do arquivo de uma persona.
  static String caminhoDe(Persona persona) =>
      persona == Persona.ultron ? caminhoUltron : caminhoJarvis;

  /// Nome curto do arquivo, para relatório e contrato.
  static String nomeDe(Persona persona) =>
      persona == Persona.ultron ? 'keywords_ultron.txt' : 'keywords_jarvis.txt';

  /// Lê as linhas de um arquivo empacotado.
  ///
  /// Regras, na ordem:
  /// - quebra em linhas e tira espaços das pontas;
  /// - descarta vazias e comentários (`#`);
  /// - junta espaços internos repetidos;
  /// - descarta repetidas, mantendo a primeira;
  /// - para no limite de 16 linhas.
  static List<String> linhasDoTexto(String texto) {
    final vistas = <String>{};
    final saida = <String>[];
    for (final crua in texto.split('\n')) {
      final linha = normalizar(crua);
      if (linha.isEmpty || linha.startsWith('#')) continue;
      if (!vistas.add(linha)) continue;
      saida.add(linha);
      if (saida.length >= limite) break;
    }
    return saida;
  }

  /// Tira espaços das pontas e junta os internos.
  static String normalizar(String linha) =>
      linha.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// O arquivo tem pelo menos uma linha válida?
  static bool valido(String texto) => linhasDoTexto(texto).isNotEmpty;

  /// O texto tem mais linhas válidas do que o motor aceita?
  static bool excedeLimite(String texto) {
    var contadas = 0;
    final vistas = <String>{};
    for (final crua in texto.split('\n')) {
      final linha = normalizar(crua);
      if (linha.isEmpty || linha.startsWith('#')) continue;
      if (!vistas.add(linha)) continue;
      contadas++;
    }
    return contadas > limite;
  }

  /// Frase para a tela e o relatório.
  static String descricaoDe(Persona persona) => persona == Persona.ultron
      ? 'Três linhas curtas no arquivo empacotado do ULTRON.'
      : 'As linhas do JARVIS no arquivo empacotado.';
}
