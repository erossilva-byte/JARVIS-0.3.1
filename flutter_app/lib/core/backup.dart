/// Backup completo do JARVIS — formato, conferência e resumo.
///
/// Regra deste arquivo: o backup diz o que tem dentro e prova que não foi
/// alterado. Cada seção leva um SHA-256 do próprio conteúdo, e o conjunto leva
/// outro — assim uma restauração consegue recusar arquivo corrompido **antes**
/// de escrever qualquer coisa no aparelho.
///
/// Dart puro: sem Flutter, sem plugin, sem rede. A leitura dos armazenamentos
/// (preferências, pessoas, tarefas, memória, cofre) fica no serviço; aqui ficam
/// só o formato e a conta da conferência.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'identidade_do_assistente.dart';

/// Marca do formato — arquivo de outra coisa não é aceito por engano.
const formatoBackup = 'jarvis-backup';

/// Versão do formato. Restauração aceita esta e as anteriores; arquivo de uma
/// versão futura é recusado com motivo, em vez de lido pela metade.
const versaoBackup = 1;

const secaoPreferencias = 'preferencias';
const secaoPessoas = 'pessoas';
const secaoTarefas = 'tarefas';
const secaoMemoria = 'memoria';
const secaoDocumentos = 'documentos';
const secaoAgenda = 'agenda';
const secaoCofre = 'cofre';

/// Seções que o restaurador conhece. Seção fora desta lista não é aplicada.
const secoesDoBackup = <String>[
  secaoPreferencias,
  secaoPessoas,
  secaoTarefas,
  secaoMemoria,
  secaoDocumentos,
  secaoAgenda,
  secaoCofre,
];

/// Nome legível de cada seção, para a tela e para o resumo.
const nomesDasSecoes = <String, String>{
  secaoPreferencias: 'preferências',
  secaoPessoas: 'pessoas',
  secaoTarefas: 'tarefas e rotinas',
  secaoMemoria: 'memória viva',
  secaoDocumentos: 'documentos locais',
  secaoAgenda: 'agenda local',
  secaoCofre: 'cofre de chaves',
};

/// Prefixos de preferência que entram no backup.
///
/// É uma lista fechada de propósito: entra o que é ajuste do app (humor e
/// personalidade, palavra de ativação, voz externa, acessibilidade, Zero-Key,
/// modelo escolhido por provedor e consentimento de visão). Conversa, memória,
/// histórico e config de bloqueio ficam de fora desta lista — a memória viva
/// tem seção própria no backup; os outros têm ciclo próprio e não são
/// “preferência”.
const prefixosDePreferencia = <String>[
  'jarvis.humor',
  'jarvis.personalidade',
  'jarvis.hotword',
  'jarvis.voz_externa',
  'jarvis.acessibilidade',
  'jarvis.zero_key',
  'jarvis.modelo.',
  'jarvis.consentimento',
];

/// Uma chave do `SharedPreferences` é preferência de backup?
bool ehPreferenciaDeBackup(String chave) {
  for (final prefixo in prefixosDePreferencia) {
    if (chave.startsWith(prefixo)) return true;
  }
  return false;
}

/// JSON com as chaves em ordem: o mesmo conteúdo gera sempre o mesmo digest,
/// mesmo que os mapas tenham sido montados em outra ordem.
String jsonCanonico(Object? valor) => jsonEncode(_ordenado(valor));

Object? _ordenado(Object? valor) {
  if (valor is Map) {
    final chaves = valor.keys.map((chave) => chave.toString()).toList()..sort();
    return <String, Object?>{
      for (final chave in chaves) chave: _ordenado(valor[chave]),
    };
  }
  if (valor is List) return <Object?>[for (final item in valor) _ordenado(item)];
  return valor;
}

/// SHA-256 em hexadecimal do conteúdo canônico.
String digestSha256(Object? valor) =>
    sha256.convert(utf8.encode(jsonCanonico(valor))).toString();

/// Monta a carga (texto JSON) que vai cifrada dentro do arquivo.
///
/// A carga é a única parte que o serviço precisa saber montar; o envelope que
/// fica em claro — data, versão do app e parâmetros da cifra — é montado por
/// quem cifra.
String montarCargaBackup({
  required DateTime gerado,
  required String versaoApp,
  required int versionCode,
  required Map<String, Object?> secoes,
}) {
  final conferencia = <String, String>{
    for (final entrada in secoes.entries) entrada.key: digestSha256(entrada.value),
    'carga': digestSha256(secoes),
  };
  return jsonCanonico(<String, Object?>{
    'formato': formatoBackup,
    'versao': versaoBackup,
    'gerado': gerado.toUtc().toIso8601String(),
    'app': <String, Object?>{
      'nome': nomeCompletoDoAssistente(),
      'version': versaoApp,
      'versionCode': versionCode,
    },
    'secoes': secoes,
    'conferencia': conferencia,
  });
}

/// O que a conferência apurou sobre um backup.
///
/// [ok] só é verdadeiro quando não há nenhum [problemas]. Um arquivo reprovado
/// continua com as seções lidas, mas o serviço não restaura nada com ele.
class ConferenciaBackup {
  const ConferenciaBackup({
    required this.ok,
    required this.problemas,
    required this.gerado,
    required this.versaoApp,
    required this.versionCode,
    required this.secoes,
    required this.digests,
    required this.contagens,
  });

  /// Conferência de um texto que nem chegou a ser lido como JSON.
  factory ConferenciaBackup.ilegivel(String problema) => ConferenciaBackup(
        ok: false,
        problemas: <String>[problema],
        gerado: '',
        versaoApp: '',
        versionCode: 0,
        secoes: const <String, Object?>{},
        digests: const <String, String>{},
        contagens: const <String, int>{},
      );

  final bool ok;
  final List<String> problemas;

  /// Data em ISO-8601 (UTC), como está no arquivo.
  final String gerado;
  final String versaoApp;
  final int versionCode;

  /// Seções conhecidas que o arquivo traz, já convertidas de JSON.
  final Map<String, Object?> secoes;

  /// Digest conferido de cada seção.
  final Map<String, String> digests;

  /// Quantos itens cada seção traz: preferências, pessoas, tarefas, rotinas,
  /// automações, memórias e chaves do cofre.
  final Map<String, int> contagens;

  /// Seções conhecidas presentes no arquivo.
  List<String> get secoesPresentes =>
      secoesDoBackup.where(secoes.containsKey).toList();

  bool get vazio => secoesPresentes.isEmpty;

  /// Seção do cofre (mapa de chaves por provedor), quando presente.
  Map<String, Object?> get cofre {
    final bruto = secoes[secaoCofre];
    if (bruto is! Map) return const <String, Object?>{};
    final chaves = bruto['chaves'];
    return chaves is Map ? chaves.cast<String, Object?>() : const <String, Object?>{};
  }
}

/// Confere a carga decifrada: formato, versão e o digest de cada seção.
///
/// Nunca lança: qualquer defeito vira item em [ConferenciaBackup.problemas],
/// porque a tela precisa mostrar o motivo em vez de derrubar o app.
ConferenciaBackup conferirCargaBackup(String texto) {
  final limpo = texto.trim();
  if (limpo.isEmpty) {
    return ConferenciaBackup.ilegivel('O backup está vazio.');
  }
  Object? bruto;
  try {
    bruto = jsonDecode(limpo);
  } on FormatException {
    return ConferenciaBackup.ilegivel(
        'Este arquivo não é um JSON legível; pode ter sido cortado na cópia.');
  }
  if (bruto is! Map) {
    return ConferenciaBackup.ilegivel(
        'Este arquivo não parece um backup do JARVIS: o conteúdo não é um objeto.');
  }

  final problemas = <String>[];
  if (bruto['formato'] != formatoBackup) {
    problemas.add('Este arquivo não é um backup do JARVIS '
        '(marca "${bruto['formato'] ?? 'ausente'}").');
  }
  final versao = bruto['versao'];
  if (versao is! int) {
    problemas.add('O backup não diz a versão do formato.');
  } else if (versao > versaoBackup) {
    problemas.add('Este backup foi feito por uma versão mais nova do app '
        '(formato $versao; este app entende até $versaoBackup).');
  } else if (versao < 1) {
    problemas.add('Versão de formato inválida: $versao.');
  }

  final app = bruto['app'];
  final mapaApp = app is Map ? app : const <String, Object?>{};
  final versaoApp = mapaApp['version'] is String ? mapaApp['version'] as String : '';
  final versionCode =
      mapaApp['versionCode'] is int ? mapaApp['versionCode'] as int : 0;

  final secoesBrutas = bruto['secoes'];
  if (secoesBrutas is! Map) {
    problemas.add('O backup não tem seções reconhecíveis.');
    return ConferenciaBackup(
      ok: false,
      problemas: problemas,
      gerado: bruto['gerado'] is String ? bruto['gerado'] as String : '',
      versaoApp: versaoApp,
      versionCode: versionCode,
      secoes: const <String, Object?>{},
      digests: const <String, String>{},
      contagens: const <String, int>{},
    );
  }

  final secoes = <String, Object?>{};
  for (final nome in secoesDoBackup) {
    if (secoesBrutas.containsKey(nome)) secoes[nome] = secoesBrutas[nome];
  }
  if (secoes.isEmpty) {
    problemas.add('O backup não tem nenhuma seção conhecida '
        '(${secoesDoBackup.join(', ')}).');
  }

  final conferenciaBruta = bruto['conferencia'];
  final conferencia = conferenciaBruta is Map
      ? conferenciaBruta
      : const <String, Object?>{};
  if (conferencia.isEmpty) {
    problemas.add('O backup não tem a conferência (SHA-256 das seções): '
        'não dá para garantir que ele não foi alterado.');
  }

  final digests = <String, String>{};
  for (final entrada in secoes.entries) {
    final esperado = conferencia[entrada.key];
    final atual = digestSha256(entrada.value);
    if (esperado is! String) {
      problemas.add('A seção "${nomesDasSecoes[entrada.key] ?? entrada.key}" '
          'está sem conferência e não será restaurada.');
      continue;
    }
    if (esperado != atual) {
      problemas.add('A seção "${nomesDasSecoes[entrada.key] ?? entrada.key}" '
          'foi alterada depois do backup.');
      continue;
    }
    digests[entrada.key] = atual;
  }

  final digestDoConjunto = conferencia['carga'];
  if (digestDoConjunto is String && digestDoConjunto != digestSha256(secoes)) {
    problemas.add('O conjunto das seções não bate com a conferência do arquivo.');
  }

  return ConferenciaBackup(
    ok: problemas.isEmpty,
    problemas: problemas,
    gerado: bruto['gerado'] is String ? bruto['gerado'] as String : '',
    versaoApp: versaoApp,
    versionCode: versionCode,
    secoes: secoes,
    digests: digests,
    contagens: contagensDaCarga(secoes),
  );
}

/// Quantos itens cada seção traz, sem interpretar o conteúdo deles.
Map<String, int> contagensDaCarga(Map<String, Object?> secoes) {
  int tamanho(Object? valor) {
    if (valor is List) return valor.length;
    if (valor is Map) return valor.length;
    return 0;
  }

  final tarefas = secoes[secaoTarefas];
  final mapaTarefas = tarefas is Map ? tarefas : const <String, Object?>{};
  final agendaBruta = secoes[secaoAgenda];
  final mapaAgenda = agendaBruta is Map
      ? agendaBruta
      : const <String, Object?>{};
  final cofreBruto = secoes[secaoCofre];
  final chavesCofre = cofreBruto is Map && cofreBruto['chaves'] is Map
      ? cofreBruto['chaves'] as Map
      : const <String, Object?>{};

  return <String, int>{
    secaoPreferencias: tamanho(secoes[secaoPreferencias]),
    'pessoas': tamanho(secoes[secaoPessoas]),
    'tarefas': tamanho(mapaTarefas['tarefas']),
    'rotinas': tamanho(mapaTarefas['rotinas']),
    'automacoes': tamanho(mapaTarefas['automacoes']),
    secaoMemoria: tamanho(secoes[secaoMemoria]),
    secaoDocumentos: tamanho(secoes[secaoDocumentos]),
    secaoAgenda: tamanho(mapaAgenda['compromissos']),
    secaoCofre: chavesCofre.length,
  };
}

/// Frase única com data, versão do app e o que o backup carrega.
String resumoDoBackup(ConferenciaBackup conferencia) {
  final partes = <String>[];
  void somar(int quantos, String singular, String plural) {
    if (quantos <= 0) return;
    partes.add('$quantos ${quantos == 1 ? singular : plural}');
  }

  somar(conferencia.contagens[secaoPreferencias] ?? 0, 'preferência',
      'preferências');
  somar(conferencia.contagens['pessoas'] ?? 0, 'ficha de pessoa',
      'fichas de pessoas');
  somar(conferencia.contagens['tarefas'] ?? 0, 'tarefa', 'tarefas');
  somar(conferencia.contagens['rotinas'] ?? 0, 'rotina', 'rotinas');
  somar(conferencia.contagens['automacoes'] ?? 0, 'automação', 'automações');
  somar(conferencia.contagens[secaoMemoria] ?? 0, 'memória', 'memórias');
  somar(conferencia.contagens[secaoDocumentos] ?? 0, 'documento', 'documentos');
  somar(conferencia.contagens[secaoAgenda] ?? 0, 'compromisso', 'compromissos');
  somar(conferencia.contagens[secaoCofre] ?? 0, 'chave no cofre',
      'chaves no cofre');

  final quando = dataLegivel(conferencia.gerado);
  final corpo = partes.isEmpty ? 'nenhum item' : partes.join(', ');
  final app = conferencia.versaoApp.isEmpty
      ? ''
      : ' (app ${conferencia.versaoApp})';
  return 'Backup de $quando$app: $corpo.';
}

/// Data ISO do arquivo em `dd/MM/aaaa HH:mm`, no fuso do aparelho.
String dataLegivel(String iso) {
  final data = DateTime.tryParse(iso);
  if (data == null) return iso.isEmpty ? 'data desconhecida' : iso;
  final local = data.toLocal();
  String dois(int valor) => valor.toString().padLeft(2, '0');
  return '${dois(local.day)}/${dois(local.month)}/${local.year} '
      '${dois(local.hour)}:${dois(local.minute)}';
}
