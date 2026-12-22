import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/agenda.dart';
import 'package:jarvis_nova/core/backup.dart';
import 'package:jarvis_nova/core/backup_cifra.dart';
import 'package:jarvis_nova/core/documentos.dart';
import 'package:jarvis_nova/core/memoria.dart';
import 'package:jarvis_nova/core/pessoas.dart';
import 'package:jarvis_nova/core/rotinas.dart';
import 'package:jarvis_nova/core/tarefas.dart';
import 'package:jarvis_nova/services/agenda_store.dart';
import 'package:jarvis_nova/services/backup_service.dart';
import 'package:jarvis_nova/services/documentos_store.dart';
import 'package:jarvis_nova/services/memoria_store.dart';
import 'package:jarvis_nova/services/pessoas_store.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/rotinas_store.dart';
import 'package:jarvis_nova/services/tarefas_store.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory pasta;
  late _ArmazenamentoFalso pessoasFalso;
  late _CofreFalso cofreFalso;
  late BackupService servico;

  final cifra = CofreDeBackup(iteracoes: iteracoesMinimas);

  Pessoa fichaDeExemplo() => Pessoa(
        id: 'p1',
        nome: 'Ana',
        relacao: 'irmã',
        consentimento: true,
        criadaEm: DateTime(2026, 11, 1),
        atualizadaEm: DateTime(2026, 11, 1),
      );

  Future<BackupService> novoServico({
    required SharedPreferences prefs,
    _ArmazenamentoFalso? pessoas,
    _CofreFalso? cofre,
  }) async =>
      BackupService(
        prefs: prefs,
        pessoas: pessoas ?? pessoasFalso,
        cofre: cofre ?? cofreFalso,
        pasta: pasta,
        cifra: cifra,
        agora: () => DateTime(2026, 11, 29, 10, 30, 0),
      );

  setUp(() async {
    pasta = await Directory.systemTemp.createTemp('jarvis-backup-teste');
    pessoasFalso = _ArmazenamentoFalso(<String, String>{
      PessoasStore.chave: jsonDePessoas(<Pessoa>[fichaDeExemplo()]),
    });
    cofreFalso = _CofreFalso(<String, String>{'groq': 'gsk_chave_de_teste'});
    SharedPreferences.setMockInitialValues(<String, Object>{
      'jarvis.hotword.linhas': 'jarvis\nnova',
      'jarvis.hotword.ativos': <String>['jarvis'],
      'jarvis.zero_key.ativa': true,
      'jarvis.modelo.groq': 'openai/gpt-oss-20b',
      'jarvis.conversa.historico': 'não deve entrar no backup',
      'jarvis.bloqueio.config': 'também não',
      TarefasStore.chaveTarefas: jsonDeTarefas(<Tarefa>[
        Tarefa(
          id: 't1',
          titulo: 'Comprar café',
          criadaEm: DateTime(2026, 11, 20),
        ),
      ]),
      RotinasStore.chave: jsonDeRotinas(<Rotina>[
        Rotina(id: 1, nome: 'Escola', hora: 7, minuto: 0, passos: const []),
      ]),
      MemoriaStore.chave: jsonDeNotas(<NotaMemoria>[
        NotaMemoria(
          id: 'm1',
          titulo: 'Prefiro café sem açúcar',
          texto: 'Prefiro café sem açúcar.',
          tema: 'preferencias',
          tipo: 'preferencia',
          tags: const ['preferencia'],
          criadaEm: DateTime(2026, 11, 20),
          atualizadaEm: DateTime(2026, 11, 20),
        ),
      ]),
      DocumentosStore.chave: jsonDeDocumentos(<DocumentoLocal>[
        DocumentoLocal(
          id: 'd1',
          nome: 'contrato.txt',
          formato: 'txt',
          tamanhoBytes: 42,
          criadoEm: DateTime(2026, 11, 20),
          trechos: const [
            TrechoDocumento(
                numero: 1, rotulo: 'linhas 1–2', texto: 'Prazo: 10 dias.'),
          ],
        ),
      ]),
      AgendaStore.chave: jsonDeCompromissos(<Compromisso>[
        Compromisso(
          id: 'c1',
          titulo: 'Reunião com Maria',
          inicio: DateTime(2026, 11, 22, 15, 0),
          participantes: const ['Maria'],
          criadoEm: DateTime(2026, 11, 20),
          atualizadoEm: DateTime(2026, 11, 20),
        ),
      ]),
      AgendaStore.chaveAcoes: jsonDeRegistros(<RegistroAcao>[
        RegistroAcao(
          id: 'r1',
          quando: DateTime(2026, 11, 20, 10, 0),
          tipo: 'compromisso',
          descricao: 'Novo compromisso preparado',
          situacao: situacaoPreparada,
        ),
      ]),
    });
    servico = await novoServico(prefs: await SharedPreferences.getInstance());
  });

  tearDown(() async {
    if (await pasta.exists()) await pasta.delete(recursive: true);
  });

  test('exportar grava um arquivo cifrado e a conferência conta os itens',
      () async {
    final resultado = await servico.exportar(senha: _senha);

    expect(resultado.ok, isTrue, reason: resultado.erro);
    final arquivo = resultado.arquivo!;
    expect(File(arquivo.caminho).existsSync(), isTrue);
    expect(arquivo.nome, startsWith(BackupService.prefixoDoArquivo));
    expect(arquivo.nome, endsWith('.json'));

    final conferencia = resultado.conferencia!;
    expect(conferencia.contagens[secaoPreferencias], 4);
    expect(conferencia.contagens['pessoas'], 1);
    expect(conferencia.contagens['tarefas'], 1);
    expect(conferencia.contagens['rotinas'], 1);
    expect(conferencia.contagens[secaoMemoria], 1);
    expect(conferencia.contagens[secaoDocumentos], 1);
    expect(conferencia.contagens[secaoAgenda], 1);
    expect(conferencia.contagens[secaoCofre], 1);

    // O conteúdo não aparece em claro no arquivo: só a cifra e metadados.
    final texto = File(arquivo.caminho).readAsStringSync();
    expect(texto, isNot(contains('gsk_chave_de_teste')));
    // O nome é conferido entre aspas de propósito. A sequência solta "Ana"
    // pode cair por acaso dentro do base64 da cifra (o alfabeto tem A, n e
    // a), e aí o teste falhava sem haver vazamento nenhum. Aspas não fazem
    // parte do base64: se elas aparecerem, o JSON está em claro de verdade.
    expect(texto, isNot(contains('"Ana"')));
    expect(texto, contains(algoritmoDeBackup));

    // A outra metade da prova: o nome está no backup, mas só atrás da senha.
    final mapa = jsonDecode(texto) as Map<String, Object?>;
    final envelope = EnvelopeCifrado.doMapa(mapa['protecao']);
    expect(envelope, isNotNull, reason: 'arquivo sem envelope de proteção');
    final claro = await cifra.decifrar(envelope!, _senha);
    expect(claro, contains('"Ana"'));
  });

  test('conversa e bloqueio ficam fora das preferências do backup', () async {
    final resultado = await servico.exportar(senha: _senha);
    final conferencia = resultado.conferencia!;
    final preferencias =
        conferencia.secoes[secaoPreferencias] as Map<String, Object?>;

    expect(preferencias.containsKey('jarvis.hotword.linhas'), isTrue);
    expect(preferencias.containsKey('jarvis.conversa.historico'), isFalse);
    expect(preferencias.containsKey(MemoriaStore.chave), isFalse);
    expect(preferencias.containsKey(DocumentosStore.chave), isFalse);
    expect(conferencia.secoes.containsKey(secaoDocumentos), isTrue);
    expect(preferencias.containsKey(AgendaStore.chave), isFalse);
    expect(preferencias.containsKey(AgendaStore.chaveAcoes), isFalse);
    expect(conferencia.secoes.containsKey(secaoAgenda), isTrue);
    expect(preferencias.containsKey('jarvis.bloqueio.config'), isFalse);
    expect((preferencias['jarvis.zero_key.ativa'] as Map)['t'], 'b');
  });

  test('restaura num aparelho limpo e relê cada seção depois de gravar',
      () async {
    final exportado = await servico.exportar(senha: _senha);
    final conferencia = await servico.conferirArquivo(
        exportado.arquivo!.caminho,
        senha: _senha);
    expect(conferencia.ok, isTrue, reason: conferencia.problemas.join(' '));

    // Outro aparelho: preferências vazias, sem fichas e sem chaves.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefsLimpo = await SharedPreferences.getInstance();
    final pessoasLimpo = _ArmazenamentoFalso();
    final cofreLimpo = _CofreFalso();
    final outro = await novoServico(
        prefs: prefsLimpo, pessoas: pessoasLimpo, cofre: cofreLimpo);

    final restaurado = await outro.restaurar(conferencia, senha: _senha);

    expect(restaurado.ok, isTrue, reason: restaurado.erro);
    expect(restaurado.passos.map((p) => p.secao).toList(), secoesDoBackup);
    expect(restaurado.passos.every((p) => p.ok), isTrue);

    expect(prefsLimpo.getString('jarvis.hotword.linhas'), 'jarvis\nnova');
    expect(prefsLimpo.getStringList('jarvis.hotword.ativos'), <String>['jarvis']);
    expect(prefsLimpo.getBool('jarvis.zero_key.ativa'), isTrue);
    expect(prefsLimpo.getString('jarvis.modelo.groq'), 'openai/gpt-oss-20b');
    expect(prefsLimpo.containsKey('jarvis.conversa.historico'), isFalse);

    final fichas = pessoasDeJson(pessoasLimpo.valores[PessoasStore.chave]);
    expect(fichas.single.nome, 'Ana');
    expect(cofreLimpo.valores['groq'], 'gsk_chave_de_teste');

    expect(TarefasStore(prefsLimpo).tarefas().single.titulo, 'Comprar café');
    expect(RotinasStore(prefsLimpo).listar().single.nome, 'Escola');
    final memorias = notasDeJson(prefsLimpo.getString(MemoriaStore.chave));
    expect(memorias.single.titulo, 'Prefiro café sem açúcar');
    expect(memorias.single.tipo, 'preferencia');
    expect(memorias.single.tema, 'preferencias');

    final documentos = DocumentosStore(prefsLimpo).listar();
    expect(documentos.single.nome, 'contrato.txt');
    expect(documentos.single.trechos.single.texto, 'Prazo: 10 dias.');

    final agenda = AgendaStore(prefsLimpo).listar();
    expect(agenda.single.titulo, 'Reunião com Maria');
    expect(agenda.single.participantes, ['Maria']);
    expect(AgendaStore(prefsLimpo).acoes().single.situacao, situacaoPreparada);
  });

  test('restaurar guarda uma cópia do estado anterior', () async {
    final exportado = await servico.exportar(senha: _senha);
    final conferencia = await servico.conferirArquivo(
        exportado.arquivo!.caminho,
        senha: _senha);

    final restaurado = await servico.restaurar(conferencia, senha: _senha);

    expect(restaurado.ok, isTrue, reason: restaurado.erro);
    final copia = File(restaurado.snapshot!);
    expect(copia.existsSync(), isTrue);
    expect(copia.readAsStringSync(), contains(algoritmoDeBackup));
    expect((await servico.listar()).length, 2);
  });

  test('senha errada não abre o backup e nada é restaurado', () async {
    final exportado = await servico.exportar(senha: _senha);

    final conferencia = await servico.conferirArquivo(
        exportado.arquivo!.caminho,
        senha: 'senha-errada');
    expect(conferencia.ok, isFalse);
    expect(conferencia.problemas.join(' '), contains('Senha incorreta'));

    final restaurado = await servico.restaurar(conferencia, senha: 'senha-errada');
    expect(restaurado.ok, isFalse);
    expect(restaurado.erro, contains('não passou na conferência'));
  });

  test('arquivo adulterado é recusado antes de escrever qualquer coisa',
      () async {
    final exportado = await servico.exportar(senha: _senha);
    final arquivo = File(exportado.arquivo!.caminho);
    final bruto = jsonDecode(arquivo.readAsStringSync()) as Map<String, Object?>;
    final protecao = Map<String, Object?>.from(bruto['protecao'] as Map);
    protecao['dados'] = 'AAAA${(protecao['dados'] as String).substring(4)}';
    bruto['protecao'] = protecao;
    arquivo.writeAsStringSync(jsonEncode(bruto));

    final conferencia = await servico.conferirArquivo(arquivo.path, senha: _senha);

    expect(conferencia.ok, isFalse);
    final restaurado = await servico.restaurar(conferencia, senha: _senha);
    expect(restaurado.ok, isFalse);
  });

  test('arquivo de outro formato e texto vazio são recusados', () async {
    final vazio = await servico.conferirTexto('   ', senha: _senha);
    expect(vazio.ok, isFalse);
    expect(vazio.problemas.join(' '), contains('vazio'));

    final outro = await servico.conferirTexto(
        jsonEncode(<String, Object?>{'formato': 'x'}), senha: _senha);
    expect(outro.ok, isFalse);
    expect(outro.problemas.join(' '), contains('não é um backup'));
  });

  test('senha curta não gera backup', () async {
    final resultado = await servico.exportar(senha: 'curta');

    expect(resultado.ok, isFalse);
    expect(resultado.erro, contains('pelo menos 8'));
    expect(await servico.listar(), isEmpty);
  });

  test('apagarTudo limpa prefs, pessoas, cofre e backups, sem tocar em fora',
      () async {
    final backup = await servico.exportar(senha: _senha);
    expect(backup.ok, isTrue, reason: backup.erro);
    await File('${pasta.path}/outro.json').writeAsString('{}');

    final total = await servico.apagarTudo();

    expect(total, greaterThan(0));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
    expect(pessoasFalso.valores, isEmpty);
    expect(cofreFalso.valores, isEmpty);
    expect(await servico.listar(), isEmpty);
    expect(await File('${pasta.path}/outro.json').exists(), isTrue);
  });

  test('listar ignora arquivo de fora e apagar remove só o escolhido',
      () async {
    final primeiro = await servico.exportar(senha: _senha);
    await File('${pasta.path}/outro.json').writeAsString('{}');

    final lista = await servico.listar();
    expect(lista.map((a) => a.nome), <String>[primeiro.arquivo!.nome]);

    expect(await servico.apagar(primeiro.arquivo!.caminho), isTrue);
    expect(await servico.listar(), isEmpty);
    expect(await File('${pasta.path}/outro.json').exists(), isTrue);
  });
}
