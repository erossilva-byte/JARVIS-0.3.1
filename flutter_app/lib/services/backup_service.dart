import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/backup.dart';
import '../core/identidade_do_assistente.dart';
import '../core/backup_cifra.dart';
import '../core/agenda.dart';
import '../core/documentos.dart';
import '../core/memoria.dart';
import '../core/pessoas.dart';
import '../core/rotinas.dart';
import '../core/tarefas.dart';
import 'agenda_store.dart';
import 'documentos_store.dart';
import 'memoria_store.dart';
import 'pessoas_store.dart';
import 'provider_service.dart';
import 'rotinas_store.dart';
import 'tarefas_store.dart';

/// Um arquivo de backup que já está no aparelho.
class ArquivoDeBackup {
  const ArquivoDeBackup({
    required this.caminho,
    required this.nome,
    required this.tamanho,
    required this.modificado,
  });

  final String caminho;
  final String nome;
  final int tamanho;
  final DateTime modificado;
}

/// Resultado de exportar: o arquivo, o texto (para copiar) e a conferência.
class ResultadoExportacao {
  const ResultadoExportacao.ok({
    required this.arquivo,
    required this.texto,
    required this.conferencia,
  }) : erro = null;

  const ResultadoExportacao.falha(this.erro)
      : arquivo = null,
        texto = '',
        conferencia = null;

  final ArquivoDeBackup? arquivo;
  final String texto;
  final ConferenciaBackup? conferencia;
  final String? erro;

  bool get ok => erro == null;
}

/// O que aconteceu em uma seção durante a restauração.
class PassoRestauracao {
  const PassoRestauracao({
    required this.secao,
    required this.ok,
    required this.itens,
    required this.mensagem,
  });

  final String secao;
  final bool ok;
  final int itens;
  final String mensagem;
}

/// Resultado de restaurar: o passo a passo e a cópia automática do estado anterior.
class ResultadoRestauracao {
  const ResultadoRestauracao.ok({
    required this.passos,
    required this.snapshot,
    required this.conferencia,
  })  : erro = null,
        passosOk = true;

  const ResultadoRestauracao.falha(this.erro)
      : passos = const <PassoRestauracao>[],
        snapshot = null,
        conferencia = null,
        passosOk = false;

  /// Interrompeu no meio: os passos mostram até onde foi.
  const ResultadoRestauracao.parcial({
    required this.erro,
    required this.passos,
    this.snapshot,
    this.conferencia,
  }) : passosOk = false;

  final List<PassoRestauracao> passos;
  final String? snapshot;
  final ConferenciaBackup? conferencia;
  final String? erro;

  /// `true` só quando o erro é nulo e todos os passos terminaram bem.
  final bool passosOk;

  bool get ok => erro == null && passosOk;
}

/// Exporta e restaura o backup completo do app.
///
/// As sete seções e de onde cada uma sai:
///
/// - **preferências**: chaves do `SharedPreferences` que começam com os
///   prefixos de `prefixosDePreferencia` (humor e personalidade, palavra de
///   ativação, voz externa, acessibilidade, Zero-Key, modelo por provedor,
///   consentimento de visão);
/// - **pessoas**: as fichas do armazenamento seguro;
/// - **tarefas**: tarefas, automações e rotinas — a fila em andamento e o
///   histórico de eventos ficam de fora porque são estado passageiro;
/// - **memória**: a memória viva local (`jarvis.memoria.v1`), com tipo,
///   título, texto, tags, importância e datas;
/// - **documentos**: os documentos locais lidos (`jarvis.documentos.v1`), com
///   nome, formato, trechos citáveis e datas;
/// - **agenda**: os compromissos locais e o registro de ações
///   (`jarvis.agenda.v1` e `jarvis.agenda.acoes.v1`);
/// - **cofre**: as chaves de IA, por provedor.
///
/// O arquivo inteiro vai cifrado (AES-256-GCM com senha). Nada é restaurado
/// antes da conferência dos digests, cada seção é relida do aparelho depois da
/// escrita, e uma cópia do estado atual é gravada antes de sobrescrever
/// qualquer coisa.
class BackupService {
  BackupService({
    required SharedPreferences prefs,
    required ArmazenamentoSeguro pessoas,
    required SecretStore cofre,
    required Directory pasta,
    CofreDeBackup? cifra,
    DateTime Function()? agora,
    this.versaoApp = '3.6.0',
    this.versionCode = 306000,
  })  : _prefs = prefs,
        _pessoas = pessoas,
        _cofre = cofre,
        _pasta = pasta,
        _cifra = cifra ?? CofreDeBackup(),
        _agora = agora ?? DateTime.now;

  /// Prefixo do nome dos arquivos gerados pelo app.
  static const prefixoDoArquivo = 'jarvis-backup-';

  final SharedPreferences _prefs;
  final ArmazenamentoSeguro _pessoas;
  final SecretStore _cofre;
  final Directory _pasta;
  final CofreDeBackup _cifra;
  final DateTime Function() _agora;

  final String versaoApp;
  final int versionCode;

  /// Abre o serviço com os armazenamentos reais do aparelho.
  static Future<BackupService> abrir({
    String versaoApp = '3.6.0',
    int versionCode = 306000,
    CofreDeBackup? cifra,
  }) async {
    final documentos = await getApplicationDocumentsDirectory();
    return BackupService(
      prefs: await SharedPreferences.getInstance(),
      pessoas: const ArmazenamentoSeguroDispositivo(),
      cofre: PlatformSecretStore(),
      pasta: Directory('${documentos.path}/backups'),
      cifra: cifra,
      versaoApp: versaoApp,
      versionCode: versionCode,
    );
  }

  // ------------------------------------------------------------- coletores

  /// Preferências do app no formato `{chave: {t: tipo, v: valor}}`.
  Future<Map<String, Object?>> lerPreferencias() async {
    final chaves = _prefs
        .getKeys()
        .where(ehPreferenciaDeBackup)
        .toList()
      ..sort();
    final preferencias = <String, Object?>{};
    for (final chave in chaves) {
      final valor = _prefs.get(chave);
      final tipo = switch (valor) {
        String() => 's',
        bool() => 'b',
        int() => 'i',
        double() => 'd',
        List<String>() => 'l',
        _ => '',
      };
      if (tipo.isEmpty) continue;
      preferencias[chave] = <String, Object?>{'t': tipo, 'v': valor};
    }
    return preferencias;
  }

  /// Fichas de pessoas como lista JSON — mesma forma do arquivo.
  Future<Object?> lerPessoas() async =>
      _fichasEmJson(pessoasDeJson(await _pessoas.ler(PessoasStore.chave)));

  /// Tarefas, automações e rotinas, como estão no aparelho — em JSON puro,
  /// para o digest e o arquivo falarem a mesma língua.
  Object? lerTarefas() => <String, Object?>{
        'tarefas': jsonDecode(jsonDeTarefas(
            tarefasDeJson(_prefs.getString(TarefasStore.chaveTarefas)))),
        'automacoes': jsonDecode(jsonDeAutomacoes(automacoesDeJson(
            _prefs.getString(TarefasStore.chaveAutomacoes)))),
        'rotinas':
            jsonDecode(jsonDeRotinas(rotinasDeJson(_prefs.getString(RotinasStore.chave)))),
      };

  /// Memória viva local como lista JSON — mesma forma do arquivo.
  Object? lerMemoria() => jsonDecode(jsonDeNotas(
      notasDeJson(_prefs.getString(MemoriaStore.chave))));

  /// Documentos locais como lista JSON — mesma forma do arquivo.
  Object? lerDocumentos() => jsonDecode(jsonDeDocumentos(
      documentosDeJson(_prefs.getString(DocumentosStore.chave))));

  /// Agenda local: compromissos e registro de ações, como estão no aparelho.
  Object? lerAgenda() => <String, Object?>{
        'compromissos': jsonDecode(jsonDeCompromissos(
            compromissosDeJson(_prefs.getString(AgendaStore.chave)))),
        'acoes': jsonDecode(jsonDeRegistros(
            registrosDeJson(_prefs.getString(AgendaStore.chaveAcoes)))),
      };

  /// Chaves de IA presentes no cofre, por provedor.
  Future<Object?> lerCofre() async {
    final chaves = <String, Object?>{};
    for (final provedor in aiProviders.where((p) => !p.semChave)) {
      final valor = await _cofre.read(provedor.id);
      if (valor == null || valor.isEmpty) continue;
      chaves[provedor.id] = valor;
    }
    return <String, Object?>{'chaves': chaves};
  }

  /// As seis seções do aparelho agora.
  Future<Map<String, Object?>> coletar() async => <String, Object?>{
        secaoPreferencias: await lerPreferencias(),
        secaoPessoas: await lerPessoas(),
        secaoTarefas: lerTarefas(),
        secaoMemoria: lerMemoria(),
        secaoDocumentos: lerDocumentos(),
        secaoAgenda: lerAgenda(),
        secaoCofre: await lerCofre(),
      };

  Future<Object?> _secaoDe(String secao) async {
    switch (secao) {
      case secaoPreferencias:
        return lerPreferencias();
      case secaoPessoas:
        return lerPessoas();
      case secaoTarefas:
        return lerTarefas();
      case secaoMemoria:
        return lerMemoria();
      case secaoDocumentos:
        return lerDocumentos();
      case secaoAgenda:
        return lerAgenda();
      case secaoCofre:
        return lerCofre();
    }
    return null;
  }

  // -------------------------------------------------------------- arquivos

  /// Arquivos de backup na pasta do app, do mais novo para o mais antigo.
  Future<List<ArquivoDeBackup>> listar() async {
    if (!await _pasta.exists()) return const <ArquivoDeBackup>[];
    final encontrados = <ArquivoDeBackup>[];
    await for (final entrada in _pasta.list()) {
      if (entrada is! File) continue;
      final nome = entrada.uri.pathSegments.last;
      if (!nome.endsWith('.json')) continue;
      if (!nome.startsWith(prefixoDoArquivo)) continue;
      final dados = await entrada.stat();
      encontrados.add(ArquivoDeBackup(
        caminho: entrada.path,
        nome: nome,
        tamanho: dados.size,
        modificado: dados.modified,
      ));
    }
    encontrados.sort((a, b) => b.modificado.compareTo(a.modificado));
    return encontrados;
  }

  /// Monta, cifra e grava um backup novo.
  Future<ResultadoExportacao> exportar({required String senha}) async {
    try {
      CofreDeBackup.exigirSenha(senha);
    } on BackupProtegidoException catch (erro) {
      return ResultadoExportacao.falha(erro.mensagem);
    }

    late final Map<String, Object?> secoes;
    try {
      secoes = await coletar();
    } catch (_) {
      return const ResultadoExportacao.falha(
          'Não foi possível ler os dados deste aparelho para o backup.');
    }

    final gerado = _agora();
    final carga = montarCargaBackup(
      gerado: gerado,
      versaoApp: versaoApp,
      versionCode: versionCode,
      secoes: secoes,
    );
    final conferencia = conferirCargaBackup(carga);
    if (!conferencia.ok) {
      return ResultadoExportacao.falha(
          'O backup saiu com problema de conferência: '
          '${conferencia.problemas.join(' ')}');
    }

    late final EnvelopeCifrado envelope;
    try {
      envelope = await _cifra.cifrar(carga, senha);
    } catch (_) {
      return const ResultadoExportacao.falha(
          'Não foi possível cifrar o backup neste aparelho.');
    }

    final arquivo = <String, Object?>{
      'formato': formatoBackup,
      'versao': versaoBackup,
      'gerado': gerado.toUtc().toIso8601String(),
      'app': <String, Object?>{
        'nome': nomeCompletoDoAssistente(),
        'version': versaoApp,
        'versionCode': versionCode,
      },
      'resumo': resumoDoBackup(conferencia),
      'protecao': envelope.paraMapa(),
    };
    final texto = const JsonEncoder.withIndent('  ').convert(arquivo);

    try {
      await _pasta.create(recursive: true);
      // Dois backups no mesmo segundo (exportar + cópia antes de restaurar)
      // não podem disputar o mesmo nome: a cópia nunca sobrescreve o original.
      var nome = '$prefixoDoArquivo${_carimbo(gerado)}.json';
      var destino = File('${_pasta.path}/$nome');
      var repeticao = 1;
      while (await destino.exists()) {
        repeticao++;
        nome = '$prefixoDoArquivo${_carimbo(gerado)}-$repeticao.json';
        destino = File('${_pasta.path}/$nome');
      }
      await destino.writeAsString(texto, flush: true);
      final dados = await destino.stat();
      return ResultadoExportacao.ok(
        arquivo: ArquivoDeBackup(
          caminho: destino.path,
          nome: nome,
          tamanho: dados.size,
          modificado: dados.modified,
        ),
        texto: texto,
        conferencia: conferencia,
      );
    } catch (_) {
      return const ResultadoExportacao.falha(
          'Não foi possível gravar o arquivo de backup na pasta do app.');
    }
  }

  /// Confere um texto (arquivo lido ou backup colado de outro aparelho).
  Future<ConferenciaBackup> conferirTexto(
    String texto, {
    required String senha,
  }) async {
    final limpo = texto.trim();
    if (limpo.isEmpty) return ConferenciaBackup.ilegivel('O backup está vazio.');

    Object? bruto;
    try {
      bruto = jsonDecode(limpo);
    } on FormatException {
      return ConferenciaBackup.ilegivel(
          'Este texto não é um backup do JARVIS: não é um JSON legível.');
    }
    if (bruto is! Map) {
      return ConferenciaBackup.ilegivel(
          'Este texto não é um backup do JARVIS: o conteúdo não é um objeto.');
    }
    if (bruto['formato'] != formatoBackup) {
      return ConferenciaBackup.ilegivel(
          'Este arquivo não é um backup do JARVIS '
          '(marca "${bruto['formato'] ?? 'ausente'}").');
    }
    final envelope = EnvelopeCifrado.doMapa(bruto['protecao']);
    if (envelope == null) {
      return ConferenciaBackup.ilegivel(
          'O backup não tem a proteção esperada (AES-256-GCM). Ele pode ter '
          'sido editado por fora do app.');
    }

    late final String carga;
    try {
      carga = await _cifra.decifrar(envelope, senha);
    } on BackupProtegidoException catch (erro) {
      return ConferenciaBackup.ilegivel(erro.mensagem);
    } catch (_) {
      return ConferenciaBackup.ilegivel(
          'Não foi possível abrir o conteúdo do backup.');
    }
    return conferirCargaBackup(carga);
  }

  Future<ConferenciaBackup> conferirArquivo(
    String caminho, {
    required String senha,
  }) async {
    String texto;
    try {
      texto = await File(caminho).readAsString();
    } on FileSystemException {
      return ConferenciaBackup.ilegivel(
          'Não foi possível ler este arquivo. Ele pode ter sido movido.');
    }
    return conferirTexto(texto, senha: senha);
  }

  /// Apagar é decisão explícita da pessoa — nada é apagado sozinho.
  Future<bool> apagar(String caminho) async {
    try {
      final arquivo = File(caminho);
      if (!await arquivo.exists()) return false;
      await arquivo.delete();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// Apaga TODOS os dados do usuário neste aparelho (ADENDO D / LGPD).
  ///
  /// Limpa as preferências do app (memória, histórico, ajustes e persona),
  /// as fichas de pessoas no armazenamento seguro, as chaves de IA do cofre e
  /// os arquivos de backup gerados pelo app. Não toca em arquivos que a pessoa
  /// exportou para fora do app nem no pareamento com o PC (que tem a própria
  /// revogação em “Esquecer o PC”).
  Future<int> apagarTudo() async {
    var total = 0;
    for (final chave in _prefs.getKeys().toList()) {
      if (await _prefs.remove(chave)) total++;
    }
    await _pessoas.apagar(PessoasStore.chave);
    total++;
    for (final provedor in aiProviders.where((p) => !p.semChave)) {
      final valor = await _cofre.read(provedor.id);
      if (valor != null && valor.isNotEmpty) {
        await _cofre.delete(provedor.id);
        total++;
      }
    }
    try {
      if (await _pasta.exists()) {
        await for (final entidade in _pasta.list()) {
          final nome = entidade.path.split(Platform.pathSeparator).last;
          if (entidade is File && nome.startsWith(prefixoDoArquivo)) {
            await entidade.delete();
            total++;
          }
        }
      }
    } on FileSystemException {
      // Sem acesso à pasta, os dados já limpos acima continuam apagados.
    }
    return total;
  }

  // ------------------------------------------------------------ restauração

  /// Restaura as seções conferidas e confere cada uma relendo o aparelho.
  Future<ResultadoRestauracao> restaurar(
    ConferenciaBackup conferencia, {
    required String senha,
  }) async {
    if (!conferencia.ok) {
      return const ResultadoRestauracao.falha(
          'Este backup não passou na conferência: nada foi restaurado.');
    }

    final copia = await exportar(senha: senha);
    if (!copia.ok) {
      return ResultadoRestauracao.falha(
          'Não foi possível salvar a cópia do estado atual antes de restaurar. '
          'Nada foi alterado. (${copia.erro})');
    }
    final snapshot = copia.arquivo?.caminho;

    final passos = <PassoRestauracao>[];
    for (final secao in secoesDoBackup) {
      if (!conferencia.secoes.containsKey(secao)) continue;
      final passo = await _restaurarSecao(secao, conferencia);
      passos.add(passo);
      if (!passo.ok) {
        return ResultadoRestauracao.parcial(
          erro: passo.mensagem,
          passos: passos,
          snapshot: snapshot,
          conferencia: conferencia,
        );
      }
    }

    if (passos.isEmpty) {
      return const ResultadoRestauracao.falha(
          'O backup não tem nenhuma seção que este app saiba restaurar.');
    }
    return ResultadoRestauracao.ok(
      passos: passos,
      snapshot: snapshot,
      conferencia: conferencia,
    );
  }

  Future<PassoRestauracao> _restaurarSecao(
    String secao,
    ConferenciaBackup conferencia,
  ) async {
    final esperado = conferencia.digests[secao];
    try {
      final itens = switch (secao) {
        secaoPreferencias =>
          await _restaurarPreferencias(conferencia.secoes[secao]),
        secaoPessoas => await _restaurarPessoas(conferencia.secoes[secao]),
        secaoTarefas => await _restaurarTarefas(conferencia.secoes[secao]),
        secaoMemoria => await _restaurarMemoria(conferencia.secoes[secao]),
        secaoDocumentos =>
          await _restaurarDocumentos(conferencia.secoes[secao]),
        secaoAgenda => await _restaurarAgenda(conferencia.secoes[secao]),
        secaoCofre => await _restaurarCofre(conferencia),
        _ => -1,
      };
      if (itens < 0) {
        return PassoRestauracao(
          secao: secao,
          ok: false,
          itens: 0,
          mensagem: 'Seção desconhecida: ${nomesDasSecoes[secao] ?? secao}.',
        );
      }

      // Confere relendo o aparelho: o que ficou gravado tem de gerar o mesmo
      // digest que o arquivo trouxe.
      final relido = await _secaoDe(secao);
      if (esperado == null || digestSha256(relido) != esperado) {
        return PassoRestauracao(
          secao: secao,
          ok: false,
          itens: itens,
          mensagem: 'A seção "${nomesDasSecoes[secao] ?? secao}" não ficou igual '
              'ao backup depois de gravada. A cópia anterior está na pasta de '
              'backups.',
        );
      }
      return PassoRestauracao(
        secao: secao,
        ok: true,
        itens: itens,
        mensagem: _mensagemDaSecao(secao, itens),
      );
    } catch (_) {
      return PassoRestauracao(
        secao: secao,
        ok: false,
        itens: 0,
        mensagem: 'Falha ao restaurar '
            '"${nomesDasSecoes[secao] ?? secao}". A cópia anterior do estado '
            'deste aparelho está na pasta de backups.',
      );
    }
  }

  Future<int> _restaurarPreferencias(Object? valor) async {
    if (valor is! Map) return 0;
    var gravadas = 0;
    for (final entrada in valor.entries) {
      final corpo = entrada.value;
      if (corpo is! Map) continue;
      final chave = entrada.key.toString();
      final dado = corpo['v'];
      final gravou = switch (corpo['t']) {
        's' when dado is String => await _prefs.setString(chave, dado),
        'b' when dado is bool => await _prefs.setBool(chave, dado),
        'i' when dado is int => await _prefs.setInt(chave, dado),
        'd' when dado is num => await _prefs.setDouble(chave, dado.toDouble()),
        'l' when dado is List => await _prefs.setStringList(
            chave, dado.whereType<String>().toList()),
        _ => false,
      };
      if (gravou) gravadas++;
    }
    return gravadas;
  }

  Future<int> _restaurarPessoas(Object? valor) async {
    final fichas = pessoasDeJson(jsonEncode(valor ?? const <Object?>[]));
    await _pessoas.gravar(PessoasStore.chave, jsonDePessoas(fichas));
    return fichas.length;
  }

  Future<int> _restaurarTarefas(Object? valor) async {
    final mapa = valor is Map ? valor : const <String, Object?>{};
    final tarefas = tarefasDeJson(jsonEncode(mapa['tarefas'] ?? const []));
    final automacoes =
        automacoesDeJson(jsonEncode(mapa['automacoes'] ?? const []));
    final rotinas = rotinasDeJson(jsonEncode(mapa['rotinas'] ?? const []));
    final gravou = await Future.wait(<Future<bool>>[
      _prefs.setString(TarefasStore.chaveTarefas, jsonDeTarefas(tarefas)),
      _prefs.setString(
          TarefasStore.chaveAutomacoes, jsonDeAutomacoes(automacoes)),
      _prefs.setString(RotinasStore.chave, jsonDeRotinas(rotinas)),
    ]);
    if (gravou.contains(false)) {
      throw StateError('o aparelho recusou gravar tarefas e rotinas');
    }
    return tarefas.length + rotinas.length + automacoes.length;
  }

  Future<int> _restaurarMemoria(Object? valor) async {
    final notas = notasDeJson(jsonEncode(valor ?? const <Object?>[]));
    final gravou =
        await _prefs.setString(MemoriaStore.chave, jsonDeNotas(notas));
    if (!gravou) {
      throw StateError('o aparelho recusou gravar a memória viva');
    }
    return notas.length;
  }

  Future<int> _restaurarDocumentos(Object? valor) async {
    final documentos =
        documentosDeJson(jsonEncode(valor ?? const <Object?>[]));
    final gravou = await _prefs.setString(
        DocumentosStore.chave, jsonDeDocumentos(documentos));
    if (!gravou) {
      throw StateError('o aparelho recusou gravar os documentos locais');
    }
    return documentos.length;
  }

  Future<int> _restaurarAgenda(Object? valor) async {
    final mapa = valor is Map ? valor : const <String, Object?>{};
    final compromissos =
        compromissosDeJson(jsonEncode(mapa['compromissos'] ?? const []));
    final acoes = registrosDeJson(jsonEncode(mapa['acoes'] ?? const []));
    final gravou = await Future.wait(<Future<bool>>[
      _prefs.setString(AgendaStore.chave, jsonDeCompromissos(compromissos)),
      _prefs.setString(AgendaStore.chaveAcoes, jsonDeRegistros(acoes)),
    ]);
    if (gravou.contains(false)) {
      throw StateError('o aparelho recusou gravar a agenda local');
    }
    return compromissos.length;
  }

  Future<int> _restaurarCofre(ConferenciaBackup conferencia) async {
    var gravadas = 0;
    for (final entrada in conferencia.cofre.entries) {
      final valor = entrada.value;
      if (valor is! String || valor.isEmpty) continue;
      await _cofre.write(entrada.key, valor);
      if (await _cofre.read(entrada.key) != valor) {
        throw StateError('a chave de ${entrada.key} não ficou gravada');
      }
      gravadas++;
    }
    return gravadas;
  }

  String _mensagemDaSecao(String secao, int itens) {
    switch (secao) {
      case secaoPreferencias:
        return '$itens preferência(s) restaurada(s).';
      case secaoPessoas:
        return '$itens ficha(s) de pessoa restaurada(s).';
      case secaoTarefas:
        return '$itens item(ns) de tarefas e rotinas restaurado(s).';
      case secaoMemoria:
        return '$itens memória(s) restaurada(s).';
      case secaoDocumentos:
        return '$itens documento(s) restaurado(s).';
      case secaoAgenda:
        return '$itens compromisso(s) restaurado(s).';
      case secaoCofre:
        return '$itens chave(s) do cofre restaurada(s). Chaves que já estavam '
            'no aparelho e não estão no backup continuam lá.';
    }
    return '$itens item(ns) restaurado(s).';
  }

  Object _fichasEmJson(List<Pessoa> fichas) => jsonDecode(jsonDePessoas(fichas));

  String _carimbo(DateTime quando) {
    final local = quando.toLocal();
    String dois(int valor) => valor.toString().padLeft(2, '0');
    return '${local.year}${dois(local.month)}${dois(local.day)}-'
        '${dois(local.hour)}${dois(local.minute)}${dois(local.second)}';
  }
}
