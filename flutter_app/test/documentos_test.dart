import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/conversa.dart';
import 'package:jarvis_nova/core/documentos.dart';
import 'package:jarvis_nova/services/documentos_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ArquivosFalso implements ArquivoDocumentoStore {
  final Map<String, List<int>> arquivos = {};

  @override
  Future<bool> guardar(String id, List<int> bytes) async {
    arquivos[id] = List<int>.of(bytes);
    return true;
  }

  @override
  Future<List<int>?> ler(String id) async => arquivos[id];

  @override
  Future<void> apagar(String id) async {
    arquivos.remove(id);
  }

  @override
  Future<void> apagarTudo() async {
    arquivos.clear();
  }
}

class _ArquivosQueFalham implements ArquivoDocumentoStore {
  @override
  Future<bool> guardar(String id, List<int> bytes) async =>
      throw StateError('sem espaço');

  @override
  Future<List<int>?> ler(String id) async => throw StateError('sem espaço');

  @override
  Future<void> apagar(String id) async {}

  @override
  Future<void> apagarTudo() async {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('guarda o arquivo original para anexar e apaga junto com o texto',
      () async {
    final arquivos = _ArquivosFalso();
    final store = DocumentosStore(
      await SharedPreferences.getInstance(),
      arquivos: arquivos,
    );
    final bytes = utf8.encode('Proposta comercial: valor 100 reais.');
    final lido = await store.importar(nome: 'proposta.txt', bytes: bytes);
    expect(lido.ok, isTrue, reason: lido.erro);
    final id = lido.documento!.id;
    expect(await store.lerBytesAnexo(id), bytes);

    await store.apagar(id);
    expect(await store.lerBytesAnexo(id), isNull);
    expect(arquivos.arquivos, isEmpty);

    final outro = await store.importar(nome: 'outro.txt', bytes: bytes);
    expect(outro.ok, isTrue);
    await store.apagarTudo();
    expect(arquivos.arquivos, isEmpty);
  });

  test('documento sem arquivo original continua legível e não tem anexo',
      () async {
    final arquivos = _ArquivosFalso();
    final store = DocumentosStore(
      await SharedPreferences.getInstance(),
      arquivos: arquivos,
    );
    await store.salvar(DocumentoLocal(
      id: 'antigo',
      nome: 'antigo.txt',
      formato: 'txt',
      tamanhoBytes: 20,
      criadoEm: DateTime(2026, 11, 1),
      trechos: const [
        TrechoDocumento(numero: 1, rotulo: 'trecho 1', texto: 'Texto antigo.'),
      ],
    ));
    expect(store.porId('antigo')!.nome, 'antigo.txt');
    expect(await store.lerBytesAnexo('antigo'), isNull);
    expect(await store.lerBytesAnexo(''), isNull);
  });

  test('falha ao guardar o original não impede ler o documento', () async {
    final store = DocumentosStore(
      await SharedPreferences.getInstance(),
      arquivos: _ArquivosQueFalham(),
    );
    final lido = await store.importar(
        nome: 'nota.txt', bytes: utf8.encode('Nota local com texto.'));
    expect(lido.ok, isTrue, reason: lido.erro);
    expect(store.listar(), hasLength(1));
    expect(await store.lerBytesAnexo(lido.documento!.id), isNull);
  });

  test('importa TXT e CSV para o cache local e lista mais recentes primeiro',
      () async {
    final store = await DocumentosStore.abrir();
    final primeiro = await store.importar(
      nome: 'notas.txt',
      bytes: utf8.encode('Prazo: 10 dias.\nValor: 250 reais.'),
      agora: DateTime(2026, 12, 1),
    );
    expect(primeiro.ok, isTrue, reason: primeiro.erro);
    final segundo = await store.importar(
      nome: 'gastos.csv',
      bytes: utf8.encode('Item;Valor\nCafé;10\nPão;5\n'),
      agora: DateTime(2026, 12, 2),
    );
    expect(segundo.ok, isTrue, reason: segundo.erro);

    final docs = store.listar();
    expect(docs, hasLength(2));
    expect(docs.first.nome, 'gastos.csv');
    expect(docs.last.nome, 'notas.txt');
    expect(store.porId(primeiro.documento!.id)!.nome, 'notas.txt');
    expect(store.totalCaracteres, greaterThan(0));
  });

  test('formato não suportado, vazio e arquivo acima de 5 MB são recusados',
      () async {
    final store = await DocumentosStore.abrir();
    final formato =
        await store.importar(nome: 'foto.jpg', bytes: [1, 2, 3]);
    expect(formato.ok, isFalse);
    expect(formato.erro, contains('Formato não suportado'));

    final vazio = await store.importar(nome: 'vazio.txt', bytes: const []);
    expect(vazio.ok, isFalse);
    expect(vazio.erro, contains('vazio'));

    final grande = await store.importar(
        nome: 'enorme.txt', bytes: List<int>.filled(limiteBytesDocumento + 1, 65));
    expect(grande.ok, isFalse);
    expect(grande.erro, contains('5 MB'));
    expect(store.listar(), isEmpty);
  });

  test('apaga um documento e o cache inteiro', () async {
    final store = await DocumentosStore.abrir();
    final a = await store.importar(
        nome: 'a.txt', bytes: utf8.encode('Documento A com texto.'));
    final b = await store.importar(
        nome: 'b.txt', bytes: utf8.encode('Documento B com texto.'));
    expect(store.listar(), hasLength(2));

    await store.apagar(a.documento!.id);
    expect(store.listar().map((d) => d.nome), ['b.txt']);

    await store.apagarTudo();
    expect(store.listar(), isEmpty);
    expect(b.ok, isTrue);
  });

  test('limite de documentos guardados recusa o excesso sem apagar os antigos',
      () async {
    final store = await DocumentosStore.abrir();
    for (var i = 0; i < limiteDocumentos; i++) {
      final r = await store.importar(
        nome: 'doc$i.txt',
        bytes: utf8.encode('Texto do documento $i.'),
        agora: DateTime(2026, 12, 1, 10, i),
      );
      expect(r.ok, isTrue, reason: r.erro);
    }
    final excedente = await store.importar(
        nome: 'doc$limiteDocumentos.txt', bytes: utf8.encode('Mais um.'));
    expect(excedente.ok, isFalse);
    expect(excedente.erro, contains('Limite de $limiteDocumentos'));
    expect(store.listar(), hasLength(limiteDocumentos));
  });

  test('documento e citação vão e voltam pelo JSON', () {
    final doc = DocumentoLocal(
      id: 'd1',
      nome: 'contrato.pdf',
      formato: 'pdf',
      tamanhoBytes: 1234,
      criadoEm: DateTime(2026, 12, 1),
      trechos: const [
        TrechoDocumento(numero: 1, rotulo: 'p. 1', texto: 'Prazo: 10 dias.'),
      ],
    );
    final voltou = documentosDeJson(jsonDeDocumentos([doc])).single;
    expect(voltou.nome, 'contrato.pdf');
    expect(voltou.trechos.single.rotulo, 'p. 1');
    expect(voltou.ehPlanilha, isFalse);

    final citacao = CitacaoDocumento(
      documentoId: doc.id,
      documentoNome: doc.nome,
      indiceDocumento: 1,
      trechoNumero: 1,
      rotulo: 'p. 1',
      trecho: 'Prazo: 10 dias.',
    );
    final mensagem = MensagemConversa(
      autor: 'assistant',
      texto: 'O prazo é de 10 dias [Doc 1 · p. 1].',
      citacoesDocumentos: [citacao],
    );
    final salva = MensagemConversa.deJson(
        jsonDecode(jsonEncode(mensagem.paraJson())))!;
    expect(salva.citacoesDocumentos.single.documentoNome, 'contrato.pdf');
    expect(salva.citacoesDocumentos.single.rotulo, 'p. 1');
  });
}
