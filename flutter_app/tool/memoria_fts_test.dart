// Teste puro do bloco 7F: formato v2 com migração, índice FTS no estilo
// FTS5 (BM25, prefixo, frase), busca híbrida opcional e esquema SQLite+FTS5.
// Rodar: dart --enable-asserts tool/memoria_fts_test.dart
import '../lib/core/memoria.dart';
import '../lib/core/memoria_fts.dart';

NotaMemoria nota(String id, String titulo, String texto,
        {List<String> tags = const [],
        String tema = 'contextos',
        int importancia = 1,
        DateTime? atualizada,
        int usos = 0}) =>
    NotaMemoria(
      id: id,
      titulo: titulo,
      texto: texto,
      tema: tema,
      tags: tags,
      importancia: importancia,
      criadaEm: DateTime(2026, 11, 10),
      atualizadaEm: atualizada ?? DateTime(2026, 11, 10),
      usos: usos,
    );

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Tokenização e consulta.
  check(
      tokensFts('Motor Trifásico, 220 V!').join(' ') ==
          'motor trifasico 220 v',
      'tokens sem acento e sem pontuação');
  final consulta =
      interpretarConsultaFts('motor "estrela triângulo" eletr*');
  check(consulta.termos.contains('motor'), 'termo normal na consulta');
  check(consulta.prefixos.contains('eletr'), 'prefixo na consulta');
  check(consulta.frases.length == 1 &&
          consulta.frases.first.join(' ') == 'estrela triangulo',
      'frase entre aspas');
  check(interpretarConsultaFts('   ').vazia, 'consulta vazia é vazia');
  check(interpretarConsultaFts('*').vazia, 'curinga solto é ignorado');

  // Migração do formato atual (v1, lista JSON) para o v2 versionado.
  final original = NotaMemoria(
    id: 'motor',
    titulo: 'Motor da bancada',
    texto: 'Ligação em estrela-triângulo.',
    tags: const ['eletrica'],
    importancia: 2,
    criadaEm: DateTime(2026, 11, 1),
    atualizadaEm: DateTime(2026, 11, 2),
    extras: const {'autor': 'legado'},
  );
  final jsonV1 = jsonDeNotas([original]);
  final lidaV1 = lerMemoriaArmazenada(v1: jsonV1);
  check(lidaV1.migrouDaV1, 'v1 marcado para migração');
  check(lidaV1.versao == 1, 'versão de origem 1');
  check(lidaV1.notas.length == 1, 'v1 lido sem perder nota');
  check(lidaV1.notas.first.extras['autor'] == 'legado',
      'extras preservados na migração');
  check(lidaV1.notas.first.tags.contains('eletrica'),
      'tags preservadas na migração');

  final jsonV2 = memoriaParaJsonV2([original]);
  final lidaV2 = lerMemoriaArmazenada(v2: jsonV2, v1: jsonV1);
  check(lidaV2.versao == 2, 'v2 tem versão 2');
  check(!lidaV2.migrouDaV1, 'v2 não é marcado como migração');
  check(lidaV2.notas.length == 1 && lidaV2.notas.first.id == 'motor',
      'v2 é a fonte da verdade');
  check(memoriaParaJsonV2([original]).contains('"versao":2'),
      'JSON v2 leva a versão');
  check(memoriaParaJsonV2([original]).contains('jarvis-memoria-fts'),
      'JSON v2 leva a marca do formato');

  final quebrado = lerMemoriaArmazenada(v2: '{quebrado');
  check(quebrado.corrompido && quebrado.notas.isEmpty,
      'v2 quebrado vira vazio e marca corrompido');
  final futuro = lerMemoriaArmazenada(v2: '{"versao":99,"formato":"jarvis-memoria-fts","notas":[]}');
  check(futuro.corrompido, 'versão futura é recusada');
  final marcaErrada = lerMemoriaArmazenada(v2: '{"versao":2,"formato":"outra","notas":[]}');
  check(marcaErrada.corrompido, 'marca errada é recusada');
  final vazio = lerMemoriaArmazenada();
  check(vazio.notas.isEmpty && vazio.versao == 0 && !vazio.corrompido,
      'armazenamento vazio não é corrompido');
  final v1Quebrado = lerMemoriaArmazenada(v1: '{"nao":"lista"}');
  check(v1Quebrado.corrompido, 'v1 com objeto em vez de lista é recusado');

  // Índice FTS: título, tags, texto, tema, BM25.
  final notas = [
    nota('motor', 'Motor da bancada', 'ligação do motor trifásico em estrela-triângulo',
        tags: ['eletrica'], importancia: 2),
    nota('receita', 'Receita de bolo', 'bolo de cenoura com cobertura'),
    nota('app', 'Cozinha', 'O código da receita roda na bancada',
        tema: 'preferencias'),
  ];
  final indice = IndiceFts.deNotas(notas);
  check(indice.total == 3, 'índice conta as notas');

  final motor = indice.buscar('motor');
  check(motor.isNotEmpty && motor.first.nota.id == 'motor',
      'busca acha a nota do motor');
  check(motor.first.motivo.contains('título contém o termo'),
      'motivo diz que o título contém o termo');
  check(!motor.any((r) => r.nota.id == 'receita'),
      'nota sem relação fica fora');
  check(motor.first.pontuacao > 0, 'BM25 dá pontuação positiva');

  final doisTermos = indice.buscar('motor trifasico');
  check(doisTermos.isNotEmpty && doisTermos.first.nota.id == 'motor',
      'termos em E funcionam com acento e sem acento');

  final parcial = indice.buscar('motor bolo');
  check(parcial.length == 2 &&
          parcial.map((r) => r.nota.id).toSet().containsAll(['motor', 'receita']),
      'sem E completo cai para OU e acha os dois');
  check(parcial.every((r) => r.motivo.contains('busca parcial')),
      'fallback para OU diz que é parcial');

  final frase = indice.buscar('"estrela triangulo"');
  check(frase.length == 1 && frase.first.nota.id == 'motor',
      'frase exige palavras em sequência');

  final prefixo = indice.buscar('eletr*');
  check(prefixo.isNotEmpty && prefixo.first.nota.id == 'motor',
      'prefixo acha a tag eletrica');
  check(prefixo.first.motivo.contains('prefixo'), 'motivo cita o prefixo');

  final tag = indice.buscar('eletrica');
  check(tag.isNotEmpty && tag.first.motivo.contains('tag correspondente'),
      'termo na tag é explicado como tag');

  final vazioResultado = indice.buscar('astronomia quantica');
  check(vazioResultado.isEmpty, 'consulta sem relação não devolve nota');
  check(indice.buscar('').isEmpty, 'consulta vazia não busca');
  check(indice.buscar('motor', limite: 0).isEmpty, 'limite zero não busca');

  // Peso do título: mesma palavra no título vence no corpo.
  final titulo = nota('a', 'Motor', 'texto qualquer');
  final corpo = nota('b', 'Outro título', 'aqui fala de motor');
  final rank = IndiceFts.deNotas([corpo, titulo]).buscar('motor');
  check(rank.length == 2 && rank.first.nota.id == 'a',
      'título pesa mais do que o corpo no BM25');

  // Busca híbrida opcional: desligada é só FTS; ligada soma similaridade.
  final hibridaDesligada = buscarNotasHibridas(notas, 'aplicativo');
  check(hibridaDesligada.isEmpty,
      'desligada usa só FTS e não acha sinônimo');
  final hibridaLigada =
      buscarNotasHibridas(notas, 'aplicativo', hibrida: true);
  check(hibridaLigada.isNotEmpty && hibridaLigada.first.nota.id == 'app',
      'ligada mistura similaridade e acha o sinônimo');
  check(hibridaLigada.first.modo == ModoBusca.hibrida,
      'resultado híbrido diz o modo');
  check(hibridaLigada.first.motivo.contains('busca híbrida'),
      'motivo diz que é busca híbrida');
  check(hibridaLigada.first.semantica >= 0.35,
      'similaridade alta entra mesmo sem palavra em comum');

  final hibridaMotor =
      buscarNotasHibridas(notas, 'motor', hibrida: true);
  check(hibridaMotor.first.nota.id == 'motor', 'híbrida também acha pelo termo');
  check(hibridaMotor.first.lexical > 0,
      'híbrida separa o escore lexical do semântico');
  final desligadaMotor = buscarNotasHibridas(notas, 'motor');
  check(desligadaMotor.first.modo == ModoBusca.fts,
      'desligada diz que é FTS');
  check(desligadaMotor.first.semantica == 0,
      'desligada não calcula similaridade');
  check(buscarNotasHibridas(notas, '   ', hibrida: true).isEmpty,
      'consulta vazia não busca nem híbrida');

  // Contexto híbrido respeita o orçamento e cita a nota certa.
  final contexto = contextoHibrido(notas, 'motor', hibrida: true);
  check(contexto.usados.length == 1 && contexto.usados.first.id == 'motor',
      'contexto híbrido usa a nota do motor');
  check(contexto.texto.contains('Motor da bancada'),
      'contexto cita o título da nota');
  check(contextoHibrido(notas, 'motor', orcamento: 40).caracteres <= 40,
      'contexto híbrido respeita o orçamento');
  check(contextoHibrido(notas, 'astronomia quantica').vazio,
      'contexto híbrido vazio sem relação');

  // Esquema SQLite + FTS5 fica pronto, mesmo sem driver no APK.
  check(esquemaSqliteFts5.contains('PRAGMA user_version = 2'),
      'esquema tem a versão 2');
  check(esquemaSqliteFts5.contains('USING fts5('),
      'esquema cria a tabela virtual FTS5');
  check(esquemaSqliteFts5.contains('unicode61 remove_diacritics 2'),
      'tokenizer do FTS5 sem acento');
  check(esquemaSqliteFts5.contains('CREATE TRIGGER'),
      'esquema mantém o índice por gatilho');
  check(chaveMemoriaV2 == 'jarvis.memoria.v2', 'chave do formato v2');
  check(chaveMemoriaLegada == 'jarvis.memoria.v1', 'chave antiga preservada');
  check(chaveBuscaHibrida == 'jarvis.memoria.hibrida',
      'chave da busca híbrida opcional');

  if (erros == 0) {
    print('OK: memória FTS — formato v2 com migração, índice BM25, frase, '
        'prefixo, busca híbrida opcional e esquema SQLite+FTS5 (7F).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
