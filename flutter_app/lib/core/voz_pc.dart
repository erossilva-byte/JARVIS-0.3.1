/// Voz PC — Dart puro (IO injetado).
library;

const Map<String, String> ondeVozPc = <String, String>{
  'PC': 'pc',
  'PC_TELA': 'pc-tela',
  'CELULAR': 'celular',
  'SEM_VOZ': 'sem-voz',
};

// ONDE constants as top-level strings
const String ondePcVozPc = 'pc';
const String ondePcTelaVozPc = 'pc-tela';
const String ondeCelularVozPc = 'celular';
const String ondeSemVozVozPc = 'sem-voz';

const Map<String, String> rotulosVozPc = <String, String>{
  'pc': 'No PC, com a janela aberta ou não',
  'pc-tela': 'No PC, só com a interface aberta',
  'celular': 'Só no celular pareado',
  'sem-voz': 'Só pelo painel, sem voz',
};

class TabelaVozPc {
  final String acao;
  final String onde;
  final String? marcador;
  final String? chave;
  TabelaVozPc({required this.acao, required this.onde, this.marcador, this.chave});
}

final List<TabelaVozPc> tabelaVozPc = <TabelaVozPc>[
  TabelaVozPc(acao: 'hora e data', onde: 'pc', marcador: 'hora: { risco: 0'),
  TabelaVozPc(acao: 'clima', onde: 'pc', marcador: 'clima: { risco: 0'),
  TabelaVozPc(acao: 'abrir aplicativo', onde: 'pc', marcador: "abrir_app: { risco: 1, disp: T"),
  TabelaVozPc(acao: 'volume do sistema', onde: 'pc', marcador: 'volume_pc: async'),
  TabelaVozPc(acao: 'mídia (alternar, próxima, anterior)', onde: 'pc', marcador: 'controle_midia_pc: async'),
  TabelaVozPc(acao: 'e-mail com texto pronto', onde: 'pc', marcador: 'email_pc: async'),
  TabelaVozPc(acao: 'copiar texto', onde: 'pc', marcador: 'copiar_texto: async'),
  TabelaVozPc(acao: 'ligar', onde: 'pc', marcador: 'ligar: async ({ numero })'),
  TabelaVozPc(acao: 'WhatsApp com mensagem pronta', onde: 'pc', marcador: 'whatsapp: async ({ numero, texto })'),
  TabelaVozPc(acao: 'travar a tela do PC', onde: 'pc', marcador: 'bloquear_tela: async'),
  TabelaVozPc(acao: 'desligar o PC', onde: 'pc', marcador: 'desligar_pc: async'),
  TabelaVozPc(acao: 'status do computador', onde: 'pc', marcador: 'status_dispositivo: { risco: 0'),
  TabelaVozPc(acao: 'listar arquivos da pasta', onde: 'pc', marcador: 'arquivos_listar: { risco: 0'),
  TabelaVozPc(acao: 'ficha de pessoa', onde: 'pc-tela', marcador: 'FICHAS.blocoParaConsulta'),
  TabelaVozPc(acao: 'consultar memória', onde: 'pc-tela', marcador: 'MEM_REGRAS.buscarNotas'),
  TabelaVozPc(acao: 'projetos e CAD', onde: 'pc-tela', marcador: 'PROJETISTA'),
  TabelaVozPc(acao: 'SMS', onde: 'celular', chave: 'sms'),
  TabelaVozPc(acao: 'lanterna', onde: 'celular', chave: 'lanterna'),
  TabelaVozPc(acao: 'brilho da tela', onde: 'celular', chave: 'brilho'),
  TabelaVozPc(acao: 'notificações', onde: 'celular', chave: 'notificacoes'),
  TabelaVozPc(acao: 'acessibilidade da tela', onde: 'celular', chave: 'acessibilidade_status'),
  TabelaVozPc(acao: 'agenda', onde: 'celular', chave: 'agenda'),
  TabelaVozPc(acao: 'alarme', onde: 'celular', chave: 'alarme'),
  TabelaVozPc(acao: 'compartilhar arquivo', onde: 'sem-voz', marcador: 'compartilhar'),
];

const Map<String, Map<String, double>> perfisVozPc = <String, Map<String, double>>{
  'padrao': {'pitch': 0.8, 'rate': 1.0},
  'filme': {'pitch': 0.6, 'rate': 0.9},
  'jarvis': {'pitch': 0.55, 'rate': 0.88},
  'ultra': {'pitch': 0.5, 'rate': 0.85},
};

const Map<String, String> nomesPerfisVozPc = <String, String>{
  'padrao': 'Padrão',
  'filme': 'JARVIS do filme',
  'jarvis': 'Jarvis completo (grave, cadenciado e formal)',
  'ultra': 'Ultra grave',
};

final RegExp nomesMasculinosVozPc = RegExp(r'antonio|antônio|daniel|felipe|ricardo|marcos|joao|joão|thiago|heitor|fabio|fábio|jorge|humberto|david|guy|conrad|male|masculin', caseSensitive: false);
final RegExp nomesFemininosVozPc = RegExp(r'francisca|luciana|maria|helena|vitoria|vitória|ines|inês|joana|catarina|beatriz|fernanda|female|feminin', caseSensitive: false);

String nomeDaVozVozPc(Object? v) {
  if (v is Map) {
    return (v['name'] ?? v['nome'] ?? v['id'] ?? '').toString().trim();
  }
  return '';
}

String idiomaDaVozVozPc(Object? v) {
  if (v is Map) return (v['lang'] ?? v['idioma'] ?? '').toString();
  return '';
}

bool pareceMasculinaVozPc(Object? v) {
  final nome = nomeDaVozVozPc(v);
  if (nomesFemininosVozPc.hasMatch(nome)) return false;
  return nomesMasculinosVozPc.hasMatch(nome);
}

Map<String, Object?> resumoVozPc() {
  final contagem = <String, int>{'pc': 0, 'pc-tela': 0, 'celular': 0, 'sem-voz': 0};
  for (final l in tabelaVozPc) {
    contagem[l.onde] = (contagem[l.onde] ?? 0) + 1;
  }
  return contagem.map((k, v) => MapEntry(k, v));
}

List<String> acoesEmVozPc(String onde) {
  return tabelaVozPc.where((l) => l.onde == onde).map((l) => l.acao).toList();
}

String mensagemAcaoVozPc(String onde) {
  if (onde == 'celular') {
    return 'Isso é função do celular. O pareamento daqui é só de leitura — eu vejo o status, mas não mando o aparelho ligar, mandar SMS ou mexer na tela. Faça pelo celular, e eu ajudo no que for do computador.';
  }
  if (onde == 'pc-tela') {
    return 'Isso fica no painel do computador, não no caminho de voz: abra o painel correspondente para eu fazer com você.';
  }
  if (onde == 'sem-voz') {
    return 'Isso é um gesto do painel, sem comando de voz.';
  }
  return '';
}

Map<String, Object?> podeOuvirVozPc(Map<String, Object?>? opcoes) {
  final o = opcoes ?? <String, Object?>{};
  bool b(String k) => o[k] == true;
  if (o['desejada'] == false) return <String, Object?>{'ouvindo': false, 'motivo': 'desligada', 'texto': 'A escuta de ativação está desligada.'};
  if (b('emModoVisita')) return <String, Object?>{'ouvindo': false, 'motivo': 'visita', 'texto': 'No modo de visita o microfone fica fechado.'};
  if (b('bloqueado')) return <String, Object?>{'ouvindo': false, 'motivo': 'travado', 'texto': 'A tela de bloqueio está aberta; a escuta volta depois do desbloqueio.'};
  if (b('paradaAtiva')) return <String, Object?>{'ouvindo': false, 'motivo': 'parada', 'texto': 'Ele está esperando o comando de parada terminar.'};
  if (b('ocupado')) return <String, Object?>{'ouvindo': false, 'motivo': 'ocupado', 'texto': 'Ele está gravando ou pensando; a escuta volta depois da resposta.'};
  if (b('falando')) return <String, Object?>{'ouvindo': false, 'motivo': 'falando', 'texto': 'Ele não grava enquanto fala, para não ouvir a própria voz.'};
  final janelaVisivel = b('janelaVisivel');
  final aceitaFora = b('aceitaForaDeFoco');
  if (!janelaVisivel && !aceitaFora) {
    return <String, Object?>{'ouvindo': false, 'motivo': 'sem-foco', 'texto': 'A escuta com a janela atrás está desligada nos ajustes.'};
  }
  return <String, Object?>{
    'ouvindo': true,
    'motivo': janelaVisivel ? 'visivel' : 'fora-de-foco',
    'texto': janelaVisivel ? 'Ouvindo com a janela aberta.' : 'Ouvindo com a janela atrás: a palavra é conferida aqui, no computador.',
  };
}

Map<String, Object?> motorDeEscutaVozPc(Map<String, Object?>? opcoes) {
  final o = opcoes ?? <String, Object?>{};
  bool b(String k) => o[k] == true;
  if (b('offline')) {
    return <String, Object?>{'motor': 'nada', 'motivo': 'offline', 'texto': 'Modo offline ligado: este computador não tem detector de palavra local, então a escuta fica parada e o comando é digitado.'};
  }
  if (b('kwsLocal')) {
    return <String, Object?>{'motor': 'local', 'motivo': 'detector-no-aparelho', 'texto': 'Palavra conferida no aparelho, sem enviar áudio.', 'enviaAudio': false};
  }
  if (o['chaveNuvem'] != null && o['chaveNuvem'].toString().isNotEmpty) {
    return <String, Object?>{'motor': 'nuvem', 'motivo': 'sem-detector-local', 'texto': 'Neste computador não há detector local: o trecho de áudio vai para a transcrição e a palavra “Jarvis” é conferida aqui, antes de qualquer resposta.', 'enviaAudio': true};
  }
  return <String, Object?>{'motor': 'nada', 'motivo': 'sem-chave', 'texto': 'Sem detector local e sem chave de transcrição, a escuta não começa. Cadastre a chave em Ajustes ▸ IA ou use o app do celular.', 'enviaAudio': false};
}

Map<String, Object?> parametrosDeFalaVozPc(String? perfil) {
  final p = perfisVozPc[perfil ?? ''] ?? perfisVozPc['padrao']!;
  final nome = nomesPerfisVozPc[perfisVozPc.containsKey(perfil) ? perfil! : 'padrao']!;
  return <String, Object?>{'perfil': perfisVozPc.containsKey(perfil) ? perfil : 'padrao', 'nome': nome, 'pitch': p['pitch'], 'rate': p['rate']};
}

Map<String, Object?> vozParaPCVozPc(List<Object?>? vozes, Map<String, Object?>? opcoes) {
  final o = opcoes ?? <String, Object?>{};
  final lista = (vozes ?? <Object?>[]).whereType<Map>().map((v) => Map<String, Object?>.from(v)).where((v) => nomeDaVozVozPc(v).isNotEmpty).toList();
  final salva = (o['salva'] ?? '').toString().trim();
  final fala = parametrosDeFalaVozPc(o['perfil']?.toString());
  Map<String, Object?>? achada;
  if (salva.isNotEmpty) {
    for (final v in lista) {
      if (nomeDaVozVozPc(v) == salva) { achada = v; break; }
    }
  }
  if (achada != null) {
    return <String, Object?>{'voz': achada, 'nome': nomeDaVozVozPc(achada), 'motivo': 'voz-salva', 'aviso': '', 'pitch': fala['pitch'], 'rate': fala['rate']};
  }
  Map<String, Object?>? escolhida;
  String motivo = '';
  final candidatas = <Map<String, Object?>>[
    {'teste': (Object? v) => v is Map && RegExp(r'^pt', caseSensitive: false).hasMatch(idiomaDaVozVozPc(v)) && pareceMasculinaVozPc(v), 'motivo': 'masculina-pt'},
    {'teste': (Object? v) => v is Map && RegExp(r'^pt', caseSensitive: false).hasMatch(idiomaDaVozVozPc(v)), 'motivo': 'portuguesa'},
    {'teste': (Object? v) => v is Map && pareceMasculinaVozPc(v), 'motivo': 'masculina-outro-idioma'},
    {'teste': (Object? v) => true, 'motivo': 'primeira-disponivel'},
  ];
  for (final c in candidatas) {
    if (escolhida != null) break;
    final teste = c['teste'] as bool Function(Object?);
    for (final v in lista) {
      if (teste(v)) { escolhida = v; motivo = c['motivo'] as String; break; }
    }
  }
  if (escolhida == null) {
    return <String, Object?>{'voz': null, 'nome': '', 'motivo': 'sem-voz', 'pitch': fala['pitch'], 'rate': fala['rate'], 'aviso': 'Este computador não oferece nenhuma voz ao aplicativo. A resposta continua no texto.'};
  }
  var aviso = '';
  if (salva.isNotEmpty && nomeDaVozVozPc(escolhida) != salva) {
    aviso = 'A voz “$salva” escolhida no celular não existe neste computador; estou usando “${nomeDaVozVozPc(escolhida)}”.';
  }
  return <String, Object?>{'voz': escolhida, 'nome': nomeDaVozVozPc(escolhida), 'motivo': motivo, 'aviso': aviso, 'pitch': fala['pitch'], 'rate': fala['rate']};
}

Map<String, Object?> medirCpuVozPc(Object? laco, Map<String, Object?>? opcoes) {
  final o = opcoes ?? <String, Object?>{};
  final quadros = (o['quadros'] is num) ? (o['quadros'] as num).floor().clamp(1, 1 << 31) : 600;
  // Determine cpuUsage function returning {user,system} in microseconds
  Map<String, int> Function()? cpuFn;
  if (o['cpuUsage'] is Function) {
    cpuFn = o['cpuUsage'] as Map<String, int> Function();
  } else {
    cpuFn = null;
  }
  double Function() agora;
  if (o['agora'] is Function) {
    agora = o['agora'] as double Function();
  } else {
    agora = () => DateTime.now().millisecondsSinceEpoch.toDouble();
  }

  final antesCpu = cpuFn?.call();
  final antes = agora();
  for (var i = 0; i < quadros; i++) {
    if (laco is Function) (laco as void Function(int, int))(i, quadros);
  }
  final depois = agora();
  final depoisCpu = cpuFn?.call();

  final paredeMs = (depois - antes).clamp(0.0, double.infinity);
  double cpuMs = 0;
  if (antesCpu != null && depoisCpu != null) {
    cpuMs = (((depoisCpu['user'] ?? 0) - (antesCpu['user'] ?? 0)) + ((depoisCpu['system'] ?? 0) - (antesCpu['system'] ?? 0))) / 1000.0;
    if (cpuMs < 0) cpuMs = 0;
  }
  return <String, Object?>{
    'quadros': quadros,
    'paredeMs': (paredeMs * 100).round() / 100,
    'cpuMs': (cpuMs * 100).round() / 100,
    'porQuadroMs': (cpuMs / quadros * 1000).round() / 1000,
    'porMinutoMs': ((cpuMs / quadros) * 60000).round(),
    'percentual': paredeMs > 0 ? ((cpuMs / paredeMs) * 1000).round() / 10 : 0,
    'medido': antesCpu != null && depoisCpu != null,
    'metodologia': 'process.cpuUsage() do processo, sem captura de áudio',
  };
}

// aliases
final resumo = resumoVozPc;
final acoesEm = acoesEmVozPc;
final mensagemAcao = mensagemAcaoVozPc;
final podeOuvir = podeOuvirVozPc;
final motorDeEscuta = motorDeEscutaVozPc;
final parametrosDeFala = parametrosDeFalaVozPc;
final vozParaPC = vozParaPCVozPc;
final medirCpu = medirCpuVozPc;
final ONDE = ondeVozPc;
final ROTULOS = rotulosVozPc;
final TABELA = tabelaVozPc;
final PERFIS = perfisVozPc;
