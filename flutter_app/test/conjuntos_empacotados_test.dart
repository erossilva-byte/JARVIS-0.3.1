import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/conjunto_empacotado.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/conjuntos_empacotados.dart';

void main() {
  test('lê o arquivo do JARVIS pelo caminho empacotado', () async {
    final pedidos = <String>[];
    final conjuntos = ConjuntosEmpacotados(ler: (caminho) async {
      pedidos.add(caminho);
      return '# cabeçalho\n▁JA R VI S\n▁CHA R LES\n';
    });

    final linhas = await conjuntos.linhasDe(Persona.jarvis);

    expect(linhas, ['▁JA R VI S', '▁CHA R LES']);
    expect(pedidos, [ConjuntoEmpacotado.caminhoJarvis]);
  });

  test('lê o arquivo do ULTRON pelo caminho empacotado', () async {
    final pedidos = <String>[];
    final conjuntos = ConjuntosEmpacotados(ler: (caminho) async {
      pedidos.add(caminho);
      return '▁ UL T RO N\n▁ U T RO N\n▁ AL T RO N\n';
    });

    final linhas = await conjuntos.linhasDe(Persona.ultron);

    expect(linhas, ['▁ UL T RO N', '▁ U T RO N', '▁ AL T RO N']);
    expect(pedidos, [ConjuntoEmpacotado.caminhoUltron]);
  });

  test('arquivo ausente devolve lista vazia, sem exceção', () async {
    final conjuntos = ConjuntosEmpacotados(
        ler: (_) async => throw StateError('asset faltando'));

    expect(await conjuntos.linhasDe(Persona.ultron), isEmpty);
    expect(await conjuntos.existe(Persona.ultron), isFalse);
  });

  test('arquivo só com comentário não conta como existente', () async {
    final conjuntos =
        ConjuntosEmpacotados(ler: (_) async => '# nada aqui\n\n');

    expect(await conjuntos.existe(Persona.jarvis), isFalse);
  });

  test('a segunda leitura vem do cache', () async {
    var leituras = 0;
    final conjuntos = ConjuntosEmpacotados(ler: (_) async {
      leituras++;
      return '▁ UL T RO N\n';
    });

    await conjuntos.linhasDe(Persona.ultron);
    await conjuntos.linhasDe(Persona.ultron);

    expect(leituras, 1);
  });

  test('limpar o cache força nova leitura', () async {
    var leituras = 0;
    final conjuntos = ConjuntosEmpacotados(ler: (_) async {
      leituras++;
      return '▁ UL T RO N\n';
    });

    await conjuntos.linhasDe(Persona.ultron);
    conjuntos.limparCache();
    await conjuntos.linhasDe(Persona.ultron);

    expect(leituras, 2);
  });
}
