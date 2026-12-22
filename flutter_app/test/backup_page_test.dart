import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/backup.dart';
import 'package:jarvis_nova/core/backup_cifra.dart';
import 'package:jarvis_nova/core/pessoas.dart';
import 'package:jarvis_nova/services/backup_page.dart';
import 'package:jarvis_nova/services/backup_service.dart';
import 'package:jarvis_nova/services/pessoas_store.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ArmazenamentoFalso implements ArmazenamentoSeguro {
  _ArmazenamentoFalso([Map<String, String>? inicial])
      : valores = <String, String>{...?inicial};

  final Map<String, String> valores;

  @override
  Future<String?> ler(String chave) async => valores[chave];

  @override
  Future<void> gravar(String chave, String valor) async =>
      valores[chave] = valor;

  @override
  Future<void> apagar(String chave) async => valores.remove(chave);
}

class _CofreFalso implements SecretStore {
  _CofreFalso([Map<String, String>? inicial])
      : valores = <String, String>{...?inicial};

  final Map<String, String> valores;

  @override
  Future<String?> read(String key) async => valores[key];

  @override
  Future<void> write(String key, String value) async => valores[key] = value;

  @override
  Future<void> delete(String key) async => valores.remove(key);
}

const _senha = 'senha-de-teste';
const _nomeDoArquivo = 'jarvis-backup-20261129-103000.json';

/// Serviço de tela: tudo em memória, nada de disco nem de PBKDF2.
///
/// O serviço de verdade (arquivo, cifra e conferência dos digests) tem testes
/// próprios, de núcleo; aqui o alvo é a tela — e o disco e o PBKDF2 reais
/// travam o relógio falso do teste de widget. A carga e a conferência usadas
/// abaixo são as mesmas funções do núcleo, para a tela ver o formato real.
class _ServicoDeTeste extends BackupService {
  _ServicoDeTeste({
    required super.prefs,
    required _ArmazenamentoFalso pessoas,
    required _CofreFalso cofre,
  })  : corpo = pessoas,
        chaves = cofre,
        super(
          pessoas: pessoas,
          cofre: cofre,
          pasta: Directory('/memoria'),
          cifra: CofreDeBackup(iteracoes: iteracoesMinimas),
          agora: _relogio,
        );

  static DateTime _relogio() => DateTime(2026, 11, 29, 10, 30, 0);

  final _ArmazenamentoFalso corpo;
  final _CofreFalso chaves;
  final arquivos = <ArquivoDeBackup>[];
  String _carga = '';

  @override
  Future<List<ArquivoDeBackup>> listar() async => List.of(arquivos);

  @override
  Future<ResultadoExportacao> exportar({required String senha}) async {
    CofreDeBackup.exigirSenha(senha);
    final secoes = <String, Object?>{
      secaoPreferencias: await lerPreferencias(),
      secaoPessoas: await lerPessoas(),
      secaoTarefas: lerTarefas(),
      secaoMemoria: lerMemoria(),
      secaoDocumentos: lerDocumentos(),
      secaoAgenda: lerAgenda(),
      secaoCofre: await lerCofre(),
    };
    _carga = montarCargaBackup(
      gerado: _relogio(),
      versaoApp: '2.1.0',
      versionCode: 210000,
      secoes: secoes,
    );
    final conferencia = conferirCargaBackup(_carga);
    final arquivo = ArquivoDeBackup(
      caminho: '/memoria/$_nomeDoArquivo',
      nome: _nomeDoArquivo,
      tamanho: _carga.length,
      modificado: _relogio(),
    );
    arquivos.add(arquivo);
    return ResultadoExportacao.ok(
      arquivo: arquivo,
      texto: jsonEncode(<String, Object?>{'formato': formatoBackup}),
      conferencia: conferencia,
    );
  }

  @override
  Future<ConferenciaBackup> conferirArquivo(
    String caminho, {
    required String senha,
  }) =>
      conferirTexto(_carga, senha: senha);

  @override
  Future<ConferenciaBackup> conferirTexto(
    String texto, {
    required String senha,
  }) async {
    if (senha != _senha) {
      return ConferenciaBackup.ilegivel(
          'Senha incorreta ou arquivo alterado: não foi possível abrir o '
          'backup. Confira a senha e tente de novo.');
    }
    if (texto.isEmpty) return ConferenciaBackup.ilegivel('O backup está vazio.');
    return conferirCargaBackup(texto);
  }

  @override
  Future<ResultadoRestauracao> restaurar(
    ConferenciaBackup conferencia, {
    required String senha,
  }) async {
    final passos = <PassoRestauracao>[];
    for (final secao in secoesDoBackup) {
      if (!conferencia.secoes.containsKey(secao)) continue;
      if (secao == secaoPessoas) {
        final fichas = pessoasDeJson(
            jsonEncode(conferencia.secoes[secao] ?? const <Object?>[]));
        await corpo.gravar(PessoasStore.chave, jsonDePessoas(fichas));
      }
      if (secao == secaoCofre) {
        for (final entrada in conferencia.cofre.entries) {
          final valor = entrada.value;
          if (valor is String) await chaves.write(entrada.key, valor);
        }
      }
      passos.add(PassoRestauracao(
        secao: secao,
        ok: true,
        itens: conferencia.contagens[secao] ?? 0,
        mensagem: '${nomesDasSecoes[secao]} restaurada(s) e conferida(s).',
      ));
    }
    return ResultadoRestauracao.ok(
      passos: passos,
      snapshot: '/memoria/jarvis-backup-20261129-103000-2.json',
      conferencia: conferencia,
    );
  }

  @override
  Future<bool> apagar(String caminho) async {
    final antes = arquivos.length;
    arquivos.removeWhere((a) => a.caminho == caminho);
    return arquivos.length != antes;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Sem o cursor piscando, as esperas de tela param de verdade.
  setUpAll(() => EditableText.debugDeterministicCursor = true);

  late BackupService servico;
  late _ArmazenamentoFalso pessoas;
  late _CofreFalso cofre;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'jarvis.hotword.linhas': 'jarvis',
      'jarvis.hotword.ativos': <String>['jarvis'],
    });
    pessoas = _ArmazenamentoFalso(<String, String>{
      PessoasStore.chave: jsonDePessoas(<Pessoa>[
        Pessoa(
          id: 'p1',
          nome: 'Ana',
          consentimento: true,
          criadaEm: DateTime(2026, 11, 1),
          atualizadaEm: DateTime(2026, 11, 1),
        ),
      ]),
    });
    cofre = _CofreFalso(<String, String>{'groq': 'gsk_chave_de_teste'});
    servico = _ServicoDeTeste(
      prefs: await SharedPreferences.getInstance(),
      pessoas: pessoas,
      cofre: cofre,
    );
  });

  Future<void> abrirTela(WidgetTester tester) async {
    await tester.pumpWidget(
        MaterialApp(home: BackupPage(servico: servico)));
    await tester.pumpAndSettle();
  }

  // O indicador de progresso da tela nunca "assenta": a espera é pelo alvo.
  Future<void> esperarPor(WidgetTester tester, Finder alvo) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (alvo.evaluate().isNotEmpty) return;
    }
    expect(alvo, findsOneWidget, reason: 'não apareceu a tempo');
  }

  testWidgets('a tela diz o que entra e o que fica fora do arquivo',
      (tester) async {
    await abrirTela(tester);

    expect(find.byKey(const ValueKey('backup-explicacao')), findsOneWidget);
    expect(find.textContaining('Ficam de fora as conversas'), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-cifra')), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-lista-vazia')), findsOneWidget);
  });

  testWidgets('exporta com senha confirmada e mostra o arquivo criado',
      (tester) async {
    await abrirTela(tester);

    await tester.tap(find.byKey(const ValueKey('backup-exportar')));
    await tester.pumpAndSettle();

    expect(find.text('Senha do backup novo'), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('backup-senha')), _senha);
    await tester.enterText(
        find.byKey(const ValueKey('backup-senha-repetida')), _senha);
    await tester.tap(find.byKey(const ValueKey('backup-senha-confirmar')));
    await esperarPor(tester, find.byKey(const ValueKey('backup-arquivo-nome')));

    expect(find.byKey(const ValueKey('backup-arquivo-nome')), findsOneWidget);
    expect(find.textContaining('Backup de 29/11/2026'), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-lista-vazia')), findsNothing);
    expect((await servico.listar()).length, 1);
  });

  testWidgets('senha repetida diferente não cria backup', (tester) async {
    await abrirTela(tester);

    await tester.tap(find.byKey(const ValueKey('backup-exportar')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('backup-senha')), _senha);
    await tester.enterText(
        find.byKey(const ValueKey('backup-senha-repetida')), 'outra-senha');
    await tester.tap(find.byKey(const ValueKey('backup-senha-confirmar')));
    await esperarPor(tester, find.byKey(const ValueKey('backup-senha-aviso')));

    expect(find.byKey(const ValueKey('backup-senha-aviso')), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-arquivo-nome')), findsNothing);
    expect(await servico.listar(), isEmpty);
  });

  testWidgets('restaura pelo botão do arquivo, com confirmação e conferência',
      (tester) async {
    late Map<String, String> antes;
    await abrirTela(tester);

    await tester.tap(find.byKey(const ValueKey('backup-exportar')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('backup-senha')), _senha);
    await tester.enterText(
        find.byKey(const ValueKey('backup-senha-repetida')), _senha);
    await tester.tap(find.byKey(const ValueKey('backup-senha-confirmar')));
    await esperarPor(tester, find.byKey(const ValueKey('backup-arquivo-nome')));
    await tester.pumpAndSettle();

    // Apaga as fichas do “aparelho” para provar que a restauração as traz de volta.
    antes = <String, String>{...pessoas.valores};
    pessoas.valores.clear();

    final restaurar =
        find.byKey(const ValueKey('backup-restaurar-$_nomeDoArquivo'));
    await tester.scrollUntilVisible(restaurar, 200);
    await tester.tap(restaurar);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('backup-senha')), _senha);
    await tester.tap(find.byKey(const ValueKey('backup-senha-confirmar')));
    await esperarPor(tester, find.byKey(const ValueKey('backup-resumo')));

    expect(find.byKey(const ValueKey('backup-resumo')), findsOneWidget);
    await tester.tap(
        find.byKey(const ValueKey('backup-confirmar-restauracao')));
    await esperarPor(tester, find.text('Backup restaurado'));

    expect(find.text('Backup restaurado'), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-passo-pessoas')), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-passo-cofre')), findsOneWidget);
    expect(pessoas.valores[PessoasStore.chave],
        antes[PessoasStore.chave]);
    expect(cofre.valores['groq'], 'gsk_chave_de_teste');

    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('backup-aviso')), findsOneWidget);
  });

  testWidgets('senha errada mostra a conferência reprovada e não restaura',
      (tester) async {
    await abrirTela(tester);
    await tester.tap(find.byKey(const ValueKey('backup-exportar')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('backup-senha')), _senha);
    await tester.enterText(
        find.byKey(const ValueKey('backup-senha-repetida')), _senha);
    await tester.tap(find.byKey(const ValueKey('backup-senha-confirmar')));
    await esperarPor(tester, find.byKey(const ValueKey('backup-arquivo-nome')));
    await tester.pumpAndSettle();

    pessoas.valores.clear();

    final restaurar =
        find.byKey(const ValueKey('backup-restaurar-$_nomeDoArquivo'));
    await tester.scrollUntilVisible(restaurar, 200);
    await tester.tap(restaurar);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('backup-senha')), 'senha-errada');
    await tester.tap(find.byKey(const ValueKey('backup-senha-confirmar')));
    await esperarPor(tester, find.text('Conferência reprovada'));

    expect(find.text('Conferência reprovada'), findsOneWidget);
    expect(find.byKey(const ValueKey('backup-problema')), findsWidgets);
    expect(pessoas.valores, isEmpty);
  });

  testWidgets('texto colado vazio avisa antes de pedir senha', (tester) async {
    await abrirTela(tester);

    final conferir = find.byKey(const ValueKey('backup-conferir-colar'));
    await tester.scrollUntilVisible(conferir, 200);
    await tester.tap(conferir);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('backup-erro')), findsOneWidget);
  });
}
