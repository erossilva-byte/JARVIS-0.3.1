/// Treino semanal do modo Personal — regras puras, sem Flutter.
///
/// Plano com os 7 dias da semana, exercícios do acervo do modo Academia,
/// horário, intervalo, edição, sugestão, análise local e novo treino inspirado.
/// Os ids e textos são os mesmos de `treino_semanal.js` no PC/web.
library;

import 'academia.dart';

class DiaSemana {
  final String id;
  final String rotulo;
  const DiaSemana(this.id, this.rotulo);
}

const List<DiaSemana> diasDaSemanaTreino = <DiaSemana>[
  DiaSemana('segunda', 'Segunda'),
  DiaSemana('terca', 'Terça'),
  DiaSemana('quarta', 'Quarta'),
  DiaSemana('quinta', 'Quinta'),
  DiaSemana('sexta', 'Sexta'),
  DiaSemana('sabado', 'Sábado'),
  DiaSemana('domingo', 'Domingo'),
];

const List<String> focosRotacaoTreino = <String>[
  'corpo todo', 'peito', 'costas', 'pernas', 'ombros e bracos', 'abdomen', 'mobilidade',
];

const List<String> objetivosTreino = <String>[
  'perder peso', 'calistenia', 'ganhar massa', 'saúde e resistência',
];

String normalizarTreino(String? texto) {
  final t = (texto ?? '').toLowerCase();
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final rune in t.runes) {
    final c = String.fromCharCode(rune);
    final i = de.indexOf(c);
    if (i >= 0) {
      b.write(para[i]);
    } else if (RegExp(r'[a-z0-9]').hasMatch(c)) {
      b.write(c);
    } else {
      b.write(' ');
    }
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

DiaSemana? diaInfoTreino(String? id) {
  final alvo = normalizarTreino(id);
  for (final d in diasDaSemanaTreino) {
    if (d.id == alvo || normalizarTreino(d.rotulo) == alvo) return d;
  }
  return null;
}

String objetivoDoTextoTreino(String? texto) {
  final n = normalizarTreino(texto);
  if (RegExp(r'perder peso|emagrec|queimar gordura|secar|definir').hasMatch(n)) {
    return 'perder peso';
  }
  if (RegExp(r'calistenia|barra|paralela').hasMatch(n)) return 'calistenia';
  if (RegExp(r'ganhar massa|hipertrofia|musculacao|ficar forte|crescer').hasMatch(n)) {
    return 'ganhar massa';
  }
  return 'saúde e resistência';
}

class ExercicioSemanal {
  String id;
  String nome;
  String series;
  int intervalo;
  String observacao;

  ExercicioSemanal(this.id, this.nome, this.series, this.intervalo, this.observacao);

  factory ExercicioSemanal.deMapa(Map<String, dynamic> m) => ExercicioSemanal(
        (m['id'] ?? '').toString(),
        (m['nome'] ?? '').toString(),
        (m['series'] ?? '3 séries').toString(),
        (m['intervalo'] is num) ? (m['intervalo'] as num).toInt() : 60,
        (m['observacao'] ?? '').toString(),
      );

  Map<String, dynamic> paraMapa() => <String, dynamic>{
        'id': id,
        'nome': nome,
        'series': series,
        'intervalo': intervalo,
        'observacao': observacao,
      };

  ExercicioSemanal copiar() => ExercicioSemanal(id, nome, series, intervalo, observacao);
}

class DiaTreinoSemanal {
  String dia;
  String rotulo;
  bool descanso;
  String nome;
  String foco;
  String horario;
  int intervalo;
  List<ExercicioSemanal> exercicios;

  DiaTreinoSemanal({
    required this.dia,
    required this.rotulo,
    required this.descanso,
    required this.nome,
    required this.foco,
    required this.horario,
    required this.intervalo,
    required this.exercicios,
  });

  factory DiaTreinoSemanal.deMapa(Map<String, dynamic> m) => DiaTreinoSemanal(
        dia: (m['dia'] ?? '').toString(),
        rotulo: (m['rotulo'] ?? '').toString(),
        descanso: m['descanso'] == true,
        nome: (m['nome'] ?? 'Descanso').toString(),
        foco: (m['foco'] ?? '').toString(),
        horario: (m['horario'] ?? '07:00').toString(),
        intervalo: (m['intervalo'] is num) ? (m['intervalo'] as num).toInt() : 60,
        exercicios: ((m['exercicios'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => ExercicioSemanal.deMapa(Map<String, dynamic>.from(e)))
            .toList(),
      );

  Map<String, dynamic> paraMapa() => <String, dynamic>{
        'dia': dia,
        'rotulo': rotulo,
        'descanso': descanso,
        'nome': nome,
        'foco': foco,
        'horario': horario,
        'intervalo': intervalo,
        'exercicios': exercicios.map((e) => e.paraMapa()).toList(),
      };

  DiaTreinoSemanal copiar() => DiaTreinoSemanal(
        dia: dia,
        rotulo: rotulo,
        descanso: descanso,
        nome: nome,
        foco: foco,
        horario: horario,
        intervalo: intervalo,
        exercicios: exercicios.map((e) => e.copiar()).toList(),
      );
}

class PlanoTreinoSemanal {
  String objetivo;
  String origem;
  String atualizadoEm;
  PlanoTreinoSemanal? anterior;

  /// P12: dia escolhido para o treino de hoje (vazio = dia da semana atual)
  /// e a data em que a escolha vale (o ajuste expira no dia seguinte).
  String hojeDia;
  String hojeData;
  List<DiaTreinoSemanal> dias;

  PlanoTreinoSemanal({
    required this.objetivo,
    required this.origem,
    required this.atualizadoEm,
    this.anterior,
    this.hojeDia = '',
    this.hojeData = '',
    required this.dias,
  });

  factory PlanoTreinoSemanal.deMapa(Map<String, dynamic> m) => PlanoTreinoSemanal(
        objetivo: (m['objetivo'] ?? 'saúde e resistência').toString(),
        origem: (m['origem'] ?? 'usuario').toString(),
        atualizadoEm: (m['atualizadoEm'] ?? '').toString(),
        anterior: m['anterior'] is Map
            ? PlanoTreinoSemanal.deMapa(Map<String, dynamic>.from(m['anterior'] as Map))
            : null,
        hojeDia: (m['hojeDia'] ?? '').toString(),
        hojeData: (m['hojeData'] ?? '').toString(),
        dias: ((m['dias'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => DiaTreinoSemanal.deMapa(Map<String, dynamic>.from(e)))
            .toList(),
      );

  Map<String, dynamic> paraMapa() => <String, dynamic>{
        'objetivo': objetivo,
        'origem': origem,
        'atualizadoEm': atualizadoEm,
        'anterior': anterior?.paraMapa(),
        'hojeDia': hojeDia,
        'hojeData': hojeData,
        'dias': dias.map((d) => d.paraMapa()).toList(),
      };

  PlanoTreinoSemanal copiar() => PlanoTreinoSemanal(
        objetivo: objetivo,
        origem: origem,
        atualizadoEm: atualizadoEm,
        anterior: anterior?.copiar(),
        hojeDia: hojeDia,
        hojeData: hojeData,
        dias: dias.map((d) => d.copiar()).toList(),
      );

  int indiceDia(String? dia) {
    final info = diaInfoTreino(dia);
    if (info == null) return -1;
    for (var i = 0; i < dias.length; i++) {
      if (dias[i].dia == info.id) return i;
    }
    return -1;
  }
}

String _agoraIso() => DateTime.now().toUtc().toIso8601String();

DiaTreinoSemanal _diaDescanso(DiaSemana dia) => DiaTreinoSemanal(
      dia: dia.id,
      rotulo: dia.rotulo,
      descanso: true,
      nome: 'Descanso',
      foco: '',
      horario: '07:00',
      intervalo: 60,
      exercicios: <ExercicioSemanal>[],
    );

ExercicioSemanal _criarExercicio(ExercicioAcademia e, int intervalo) => ExercicioSemanal(
      e.id,
      e.nome,
      e.series,
      intervalo > 0 ? intervalo : 60,
      '',
    );

DiaTreinoSemanal _diaTreino(DiaSemana dia, String foco, String nome, int intervalo) {
  var lista = exerciciosDoFocoAcademia(foco);
  if (lista.isEmpty) lista = exerciciosAcademia;
  final escolhidos = lista.take(3).toList();
  return DiaTreinoSemanal(
    dia: dia.id,
    rotulo: dia.rotulo,
    descanso: false,
    nome: nome.isEmpty ? 'Treino ${dia.rotulo}' : nome,
    foco: foco,
    horario: '07:00',
    intervalo: intervalo > 0 ? intervalo : 60,
    exercicios: escolhidos.map((e) => _criarExercicio(e, intervalo)).toList(),
  );
}

PlanoTreinoSemanal planoTreinoVazio([String objetivo = 'saúde e resistência']) =>
    PlanoTreinoSemanal(
      objetivo: objetivo,
      origem: 'usuario',
      atualizadoEm: _agoraIso(),
      anterior: null,
      hojeDia: '',
      hojeData: '',
      dias: diasDaSemanaTreino.map(_diaDescanso).toList(),
    );

List<Map<String, String>> _modelosDeTreino(String objetivo) {
  if (objetivo == 'perder peso') {
    return const <Map<String, String>>[
      {'dia': 'segunda', 'foco': 'corpo todo', 'nome': 'Circuito corpo todo'},
      {'dia': 'quarta', 'foco': 'corpo todo', 'nome': 'Circuito corpo todo'},
      {'dia': 'sexta', 'foco': 'corpo todo', 'nome': 'Circuito corpo todo'},
    ];
  }
  if (objetivo == 'calistenia') {
    return const <Map<String, String>>[
      {'dia': 'segunda', 'foco': 'peito', 'nome': 'Calistenia A — empurrar'},
      {'dia': 'quarta', 'foco': 'costas', 'nome': 'Calistenia B — puxar'},
      {'dia': 'sexta', 'foco': 'pernas', 'nome': 'Calistenia C — pernas'},
      {'dia': 'sabado', 'foco': 'abdomen', 'nome': 'Core e abdômen'},
    ];
  }
  if (objetivo == 'ganhar massa') {
    return const <Map<String, String>>[
      {'dia': 'segunda', 'foco': 'peito', 'nome': 'Peito e tríceps'},
      {'dia': 'terca', 'foco': 'costas', 'nome': 'Costas e bíceps'},
      {'dia': 'quinta', 'foco': 'pernas', 'nome': 'Pernas e glúteos'},
      {'dia': 'sexta', 'foco': 'ombros e bracos', 'nome': 'Ombros e braços'},
    ];
  }
  return const <Map<String, String>>[
    {'dia': 'segunda', 'foco': 'corpo todo', 'nome': 'Corpo todo'},
    {'dia': 'quarta', 'foco': 'abdomen', 'nome': 'Core e abdômen'},
    {'dia': 'sexta', 'foco': 'pernas', 'nome': 'Pernas e mobilidade'},
  ];
}

PlanoTreinoSemanal montarTreinoSemanal(String objetivoTexto) {
  final objetivo = objetivosTreino.contains(objetivoTexto)
      ? objetivoTexto
      : objetivoDoTextoTreino(objetivoTexto);
  final plano = planoTreinoVazio(objetivo)..origem = 'jarvis';
  for (final m in _modelosDeTreino(objetivo)) {
    final info = diaInfoTreino(m['dia']);
    if (info == null) continue;
    final idx = plano.indiceDia(info.id);
    if (idx >= 0) {
      plano.dias[idx] = _diaTreino(info, m['foco'] ?? 'corpo todo', m['nome'] ?? '', 60);
    }
  }
  return plano;
}

String _formatarHora(String? horario) {
  final limpo = (horario ?? '').trim();
  if (!RegExp(r'^\d{1,2}:\d{2}$').hasMatch(limpo)) return '';
  final p = limpo.split(':');
  return '${p[0].padLeft(2, '0')}:${p[1]}';
}

PlanoTreinoSemanal editarDiaTreino(PlanoTreinoSemanal plano, String dia,
    {String? nome, String? horario, int? intervalo}) {
  final novo = plano.copiar();
  final i = novo.indiceDia(dia);
  if (i < 0) return novo;
  final d = novo.dias[i];
  if (nome != null && nome.trim().isNotEmpty) d.nome = nome.trim();
  final h = _formatarHora(horario);
  if (h.isNotEmpty) d.horario = h;
  if (intervalo != null) {
    final seg = intervalo.clamp(10, 600).toInt();
    d.intervalo = seg;
    for (final e in d.exercicios) {
      e.intervalo = seg;
    }
  }
  novo.atualizadoEm = _agoraIso();
  return novo;
}

PlanoTreinoSemanal removerDiaTreino(PlanoTreinoSemanal plano, String dia) {
  final novo = plano.copiar();
  final i = novo.indiceDia(dia);
  final info = diaInfoTreino(dia);
  if (i < 0 || info == null) return novo;
  final horario = novo.dias[i].horario;
  novo.dias[i] = _diaDescanso(info)..horario = horario;
  novo.atualizadoEm = _agoraIso();
  return novo;
}

PlanoTreinoSemanal removerExercicioTreino(PlanoTreinoSemanal plano, String dia, int indice) {
  final novo = plano.copiar();
  final i = novo.indiceDia(dia);
  if (i < 0) return novo;
  final d = novo.dias[i];
  if (indice < 0 || indice >= d.exercicios.length) return novo;
  d.exercicios.removeAt(indice);
  if (d.exercicios.isEmpty) {
    final info = diaInfoTreino(dia)!;
    final horario = d.horario;
    novo.dias[i] = _diaDescanso(info)..horario = horario;
  }
  novo.atualizadoEm = _agoraIso();
  return novo;
}

ExercicioAcademia? _acharExercicioAcademia(String idOuNome) {
  final porId = exercicioAcademiaPorId(idOuNome);
  if (porId != null) return porId;
  final alvo = normalizarTreino(idOuNome);
  for (final e in exerciciosAcademia) {
    if (normalizarTreino(e.id) == alvo || normalizarTreino(e.nome) == alvo) return e;
  }
  return null;
}

PlanoTreinoSemanal sugerirOutroExercicioTreino(PlanoTreinoSemanal plano, String dia, int indice) {
  final novo = plano.copiar();
  final i = novo.indiceDia(dia);
  if (i < 0) return novo;
  final d = novo.dias[i];
  if (indice < 0 || indice >= d.exercicios.length) return novo;
  final usados = d.exercicios.map((e) => e.id).toSet();
  ExercicioAcademia? escolhido;
  var candidatos = exerciciosDoFocoAcademia(d.foco);
  if (candidatos.isEmpty) candidatos = exerciciosAcademia;
  for (final e in candidatos) {
    if (!usados.contains(e.id)) {
      escolhido = e;
      break;
    }
  }
  if (escolhido == null) {
    for (final e in exerciciosAcademia) {
      if (!usados.contains(e.id)) {
        escolhido = e;
        break;
      }
    }
  }
  if (escolhido == null) return novo;
  d.exercicios[indice] = _criarExercicio(escolhido, d.intervalo);
  novo.atualizadoEm = _agoraIso();
  return novo;
}

PlanoTreinoSemanal sugerirOutroTreino(PlanoTreinoSemanal plano, String dia) {
  final novo = plano.copiar();
  final i = novo.indiceDia(dia);
  final info = diaInfoTreino(dia);
  if (i < 0 || info == null) return novo;
  final d = novo.dias[i];
  final atual = focosRotacaoTreino.indexOf(d.foco);
  final proximo = focosRotacaoTreino[(atual + 1) % focosRotacaoTreino.length];
  final nomeFoco = nomeFocoAcademia(proximo);
  novo.dias[i] = _diaTreino(info, proximo, 'Treino de $nomeFoco', d.intervalo)
    ..horario = d.horario;
  novo.atualizadoEm = _agoraIso();
  return novo;
}

PlanoTreinoSemanal adicionarExercicioTreino(PlanoTreinoSemanal plano, String dia, String exercicioId) {
  final novo = plano.copiar();
  final i = novo.indiceDia(dia);
  if (i < 0) return novo;
  final e = _acharExercicioAcademia(exercicioId);
  if (e == null) return novo;
  var d = novo.dias[i];
  if (d.descanso) {
    final info = diaInfoTreino(dia)!;
    d = DiaTreinoSemanal(
      dia: info.id,
      rotulo: info.rotulo,
      descanso: false,
      nome: 'Treino personalizado',
      foco: e.focos.isNotEmpty ? e.focos.first : 'corpo todo',
      horario: d.horario,
      intervalo: d.intervalo,
      exercicios: <ExercicioSemanal>[],
    );
    novo.dias[i] = d;
  }
  d.exercicios.add(_criarExercicio(e, d.intervalo));
  novo.atualizadoEm = _agoraIso();
  return novo;
}

class AnaliseTreino {
  final String resumo;
  final List<String> pontos;
  final List<String> sugestoes;
  const AnaliseTreino(this.resumo, this.pontos, this.sugestoes);
}

AnaliseTreino analisarTreinoSemanal(PlanoTreinoSemanal plano) {
  final pontos = <String>[];
  final sugestoes = <String>[];
  final dias = plano.dias;
  final treinos = dias.where((d) => !d.descanso).toList();
  if (treinos.isEmpty) {
    return const AnaliseTreino(
      'Ainda não há dias de treino neste plano.',
      <String>['Nenhum dia de treino definido.'],
      <String>['Monte um treino semanal pelo objetivo ou adicione exercícios em um dia.'],
    );
  }
  if (treinos.length < 3) {
    pontos.add('Poucos dias de treino na semana (${treinos.length}).');
    sugestoes.add('Se o objetivo permite, acrescente mais um dia ou aumente o volume com orientação.');
  } else if (treinos.length > 5) {
    pontos.add('Muitos dias seguidos de treino (${treinos.length}).');
    sugestoes.add('Inclua pelo menos um dia de descanso para recuperação.');
  } else {
    pontos.add('Frequência semanal de ${treinos.length} dias de treino, dentro de uma faixa equilibrada.');
  }
  final grupos = <String, int>{};
  final repetidos = <String>{};
  for (var i = 0; i < treinos.length; i++) {
    final d = treinos[i];
    if (d.exercicios.isEmpty) {
      pontos.add('${d.rotulo} está marcado como treino, mas sem exercícios.');
      sugestoes.add('Adicione exercícios em ${d.rotulo} ou marque como descanso.');
      continue;
    }
    if (d.foco.isNotEmpty) grupos[d.foco] = (grupos[d.foco] ?? 0) + 1;
    if (i > 0 && treinos[i - 1].foco.isNotEmpty && treinos[i - 1].foco == d.foco) {
      repetidos.add(d.foco);
    }
    if (!RegExp(r'^\d{1,2}:\d{2}$').hasMatch(d.horario)) {
      pontos.add('${d.rotulo} está sem horário definido.');
      sugestoes.add('Defina um horário para ${d.rotulo}.');
    }
    if (d.intervalo < 30) {
      pontos.add('Intervalo curto em ${d.rotulo} (${d.intervalo} s).');
      sugestoes.add('Aumente o intervalo para pelo menos 30 a 60 segundos.');
    }
  }
  if (grupos.length == 1 && treinos.length > 2) {
    pontos.add('Todos os dias usam o mesmo foco (${grupos.keys.first}).');
    sugestoes.add('Varie os grupos musculares ao longo da semana.');
  }
  for (final foco in repetidos) {
    pontos.add('Dias seguidos com o mesmo foco ($foco).');
    sugestoes.add('Troque o foco de um dos dias seguidos ou inclua descanso entre eles.');
  }
  if (!dias.any((d) => d.descanso)) {
    pontos.add('Nenhum dia de descanso na semana.');
    sugestoes.add('Deixe pelo menos um dia de descanso.');
  }
  if (pontos.isEmpty) {
    pontos.add('Plano equilibrado para começar: frequência, intervalos e descanso estão adequados.');
  }
  return AnaliseTreino(
    'Análise local do treino: ${treinos.length} dia(s) de treino. '
        'Sugestão educativa; não substitui médico ou profissional de educação física.',
    pontos,
    sugestoes,
  );
}

PlanoTreinoSemanal montarTreinoInspirado(PlanoTreinoSemanal plano) {
  final novo = plano.copiar();
  final anterior = plano.copiar()..anterior = null;
  novo.anterior = anterior;
  novo.origem = 'inspirado';
  novo.atualizadoEm = _agoraIso();
  for (var i = 0; i < novo.dias.length; i++) {
    final d = novo.dias[i];
    if (d.descanso) continue;
    final info = diaInfoTreino(d.dia);
    if (info == null) continue;
    final atual = focosRotacaoTreino.indexOf(d.foco);
    final foco = atual >= 0 ? focosRotacaoTreino[(atual + 2) % focosRotacaoTreino.length] : 'corpo todo';
    final antigos = d.exercicios.map((e) => e.id).toSet();
    var lista = exerciciosDoFocoAcademia(foco);
    if (lista.isEmpty) lista = exerciciosAcademia;
    final escolhidos = <ExercicioAcademia>[];
    final alvo = d.exercicios.length > 3 ? d.exercicios.length : 3;
    for (final e in lista) {
      if (escolhidos.length >= alvo) break;
      if (!antigos.contains(e.id)) escolhidos.add(e);
    }
    for (final e in lista) {
      if (escolhidos.length >= 3) break;
      if (!escolhidos.contains(e)) escolhidos.add(e);
    }
    final novoTreino = _diaTreino(info, foco, 'Treino inspirado de ${nomeFocoAcademia(foco)}', d.intervalo)
      ..horario = d.horario
      ..exercicios = escolhidos.map((e) => _criarExercicio(e, d.intervalo)).toList();
    novo.dias[i] = novoTreino;
  }
  return novo;
}

PlanoTreinoSemanal? voltarTreinoAnterior(PlanoTreinoSemanal plano) => plano.anterior?.copiar();

/* ---------- P12: treino/sessão de hoje ligado ao dia da semana ---------- */
const List<String> ordemSemanaTreino = <String>[
  'domingo', 'segunda', 'terca', 'quarta', 'quinta', 'sexta', 'sabado',
];

String dataIsoDiaTreino(DateTime data) {
  final m = data.month.toString().padLeft(2, '0');
  final d = data.day.toString().padLeft(2, '0');
  return '${data.year}-$m-$d';
}

String diaDaSemanaTreino(DateTime data) => ordemSemanaTreino[data.weekday % 7];

String diaDeHojeTreino(PlanoTreinoSemanal? plano, DateTime data) {
  final hoje = diaDaSemanaTreino(data);
  if (plano != null && plano.hojeDia.isNotEmpty && plano.hojeData == dataIsoDiaTreino(data)) {
    final info = diaInfoTreino(plano.hojeDia);
    if (info != null) return info.id;
  }
  return hoje;
}

PlanoTreinoSemanal definirDiaDeHojeTreino(PlanoTreinoSemanal plano, String dia, DateTime data) {
  final novo = plano.copiar();
  final info = diaInfoTreino(dia);
  if (info == null) return novo;
  novo.hojeDia = info.id;
  novo.hojeData = dataIsoDiaTreino(data);
  novo.atualizadoEm = _agoraIso();
  return novo;
}

DiaTreinoSemanal? proximoDiaTreino(PlanoTreinoSemanal? plano, String diaAtual) {
  if (plano == null) return null;
  final info = diaInfoTreino(diaAtual);
  final alvoAtual = info != null ? info.id : diaAtual;
  var pos = 0;
  for (var k = 0; k < diasDaSemanaTreino.length; k++) {
    if (diasDaSemanaTreino[k].id == alvoAtual) pos = k;
  }
  for (var n = 1; n <= diasDaSemanaTreino.length; n++) {
    final alvo = diasDaSemanaTreino[(pos + n) % diasDaSemanaTreino.length].id;
    final i = plano.indiceDia(alvo);
    if (i >= 0 && !plano.dias[i].descanso && plano.dias[i].exercicios.isNotEmpty) {
      return plano.dias[i].copiar();
    }
  }
  return null;
}

class TreinoDeHoje {
  final String dia;
  final String rotulo;
  final bool descanso;
  final String nome;
  final String foco;
  final String horario;
  final int intervalo;
  final List<ExercicioSemanal> exercicios;
  final bool trocado;
  final DiaTreinoSemanal? proximo;
  final String mensagem;
  const TreinoDeHoje({
    required this.dia,
    required this.rotulo,
    required this.descanso,
    required this.nome,
    required this.foco,
    required this.horario,
    required this.intervalo,
    required this.exercicios,
    required this.trocado,
    required this.proximo,
    required this.mensagem,
  });
}

TreinoDeHoje? treinoDeHojeSemanal(PlanoTreinoSemanal? plano, DateTime data) {
  if (plano == null || !plano.dias.any((d) => !d.descanso && d.exercicios.isNotEmpty)) {
    return null;
  }
  final id = diaDeHojeTreino(plano, data);
  final info = diaInfoTreino(id);
  final i = plano.indiceDia(id);
  final DiaTreinoSemanal d = i >= 0 ? plano.dias[i] : _diaDescanso(info ?? diasDaSemanaTreino.first);
  final descanso = d.descanso || d.exercicios.isEmpty;
  final rotulo = info != null ? info.rotulo : id;
  DiaTreinoSemanal? prox;
  var mensagem = '';
  if (descanso) {
    mensagem = 'Hoje ($rotulo) é dia de descanso no seu treino semanal.';
    prox = proximoDiaTreino(plano, id);
    if (prox != null) {
      mensagem += ' Próximo treino: ${prox.rotulo} (${prox.nome}) às ${prox.horario}.';
    }
  } else {
    mensagem = 'Treino de hoje ($rotulo): ${d.nome}, às ${d.horario}. ${d.exercicios.length} exercício(s).';
  }
  return TreinoDeHoje(
    dia: id,
    rotulo: rotulo,
    descanso: descanso,
    nome: d.nome,
    foco: d.foco,
    horario: d.horario,
    intervalo: d.intervalo,
    exercicios: d.exercicios.map((e) => e.copiar()).toList(),
    trocado: id != diaDaSemanaTreino(data),
    proximo: prox,
    mensagem: mensagem,
  );
}

SessaoAcademia? criarSessaoDoDiaTreino(PlanoTreinoSemanal? plano, String dia) {
  if (plano == null) return null;
  final i = plano.indiceDia(dia);
  if (i < 0) return null;
  final d = plano.dias[i];
  if (d.descanso || d.exercicios.isEmpty) return null;
  final itens = <ExercicioAcademia>[];
  for (var k = 0; k < d.exercicios.length; k++) {
    final item = d.exercicios[k];
    final base = exercicioAcademiaPorId(item.id);
    final obs = item.observacao.trim();
    final passos = (base != null && base.comoFazer.isNotEmpty)
        ? base.comoFazer
        : (obs.isNotEmpty ? <String>[obs] : <String>['Siga as orientações do seu treino semanal.']);
    final series = (item.series.isNotEmpty && item.series != '3 séries')
        ? item.series
        : ((base != null && base.series.isNotEmpty) ? base.series : item.series);
    itens.add(ExercicioAcademia(
      id: item.id.isEmpty ? 'semanal-$k' : item.id,
      nome: item.nome,
      series: series,
      imagem: base?.imagem ?? '',
      dica: base?.dica ?? '',
      focos: base?.focos ?? const <String>[],
      comoFazer: passos,
    ));
  }
  return SessaoAcademia(
    foco: d.foco.isEmpty ? 'corpo todo' : d.foco,
    origem: 'semanal',
    treino: d.nome,
    indice: 0,
    exercicios: itens,
  );
}

class ResultadoTrocaHoje {
  final bool ok;
  final PlanoTreinoSemanal plano;
  final String mensagem;
  const ResultadoTrocaHoje(this.ok, this.plano, this.mensagem);
}

ResultadoTrocaHoje trocarTreinoDeHojeSemanal(
    PlanoTreinoSemanal? plano, String dia, DateTime data) {
  if (plano == null || !plano.dias.any((d) => !d.descanso && d.exercicios.isNotEmpty)) {
    return ResultadoTrocaHoje(
        false, plano ?? planoTreinoVazio(), 'Monte um treino semanal primeiro para escolher o treino de hoje.');
  }
  final info = diaInfoTreino(dia);
  if (info == null) {
    return ResultadoTrocaHoje(false, plano.copiar(), 'Não encontrei esse dia no treino.');
  }
  final i = plano.indiceDia(info.id);
  final d = i >= 0 ? plano.dias[i] : null;
  if (d == null || d.descanso || d.exercicios.isEmpty) {
    return ResultadoTrocaHoje(
        false, plano.copiar(), '${info.rotulo} é dia de descanso no seu treino semanal.');
  }
  final novo = definirDiaDeHojeTreino(plano, info.id, data);
  return ResultadoTrocaHoje(true, novo,
      'Treino de hoje trocado para ${info.rotulo}: ${d.nome}, às ${d.horario}.');
}

String trechosTreinoSemanal(PlanoTreinoSemanal plano) {
  final dias = plano.dias.where((d) => !d.descanso).toList();
  final nomes = dias.map((d) => '${d.rotulo} (${d.nome})').join(', ');
  return 'Treino de ${plano.objetivo} com ${dias.length} dia(s): '
      '${nomes.isEmpty ? 'nenhum dia definido' : nomes}.';
}

class IntencaoTreinoSemanal {
  final String acao;
  final String objetivo;
  final String dia;
  final String hora;
  final String exercicio;
  final int? intervalo;
  const IntencaoTreinoSemanal(
    this.acao, {
    this.objetivo = '',
    this.dia = '',
    this.hora = '',
    this.exercicio = '',
    this.intervalo,
  });
}

/// Intenção de treino semanal por texto ou voz.
/// Não captura “treino de peito” nem “próximo exercício” (P3 Academia).
IntencaoTreinoSemanal? intencaoTreinoSemanal(String? texto) {
  final n = normalizarTreino(texto).replaceFirst(
      RegExp(r'^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi) '), '');
  if (n.isEmpty) return null;
  if (RegExp(r'^(?:(?:abrir|abre|abra|ver|mostra|mostre|qual(?: e)?|que) )?(?:o |meu )?treino de hoje$')
          .hasMatch(n) ||
      RegExp(r'^(?:o )?que (?:eu )?(?:treino|faco|vou treinar) hoje(?: no treino)?$').hasMatch(n)) {
    return const IntencaoTreinoSemanal('hoje');
  }
  var m = RegExp(
          r'^(?:troca|trocar|troque|muda|mudar|coloca|colocar|passa|passar) (?:o |a )?(?:treino|sessao) de hoje (?:para|pra|na|no) (segunda|terca|quarta|quinta|sexta|sabado|domingo)$')
      .firstMatch(n);
  if (m != null) return IntencaoTreinoSemanal('trocarHoje', dia: m.group(1)!);
  if (RegExp(r'^(?:abrir|abre|abra|entrar|entra|ver|mostra|mostre) (?:a |o |meus |minha )?(?:aba(?: de)? |meu )?treinos?(?: semanal| da semana)?$')
          .hasMatch(n) ||
      RegExp(r'^(?:meus treinos|minha aba de treinos|aba de treinos)$').hasMatch(n)) {
    return const IntencaoTreinoSemanal('abrir');
  }
  if (RegExp(r'^(?:analisar|analisa|avaliar|avalia) (?:o |meu |este )?treino(?: semanal)?$').hasMatch(n) ||
      RegExp(r'^(?:analisa|avalia) meu treino$').hasMatch(n)) {
    return const IntencaoTreinoSemanal('analisar');
  }
  if (RegExp(r'^(?:(?:montar|monta|criar|cria|gera|gerar) )?(?:um )?treino inspirado(?: no| neste)?(?: meu)? treino$')
          .hasMatch(n) ||
      RegExp(r'^(?:treino inspirado|monta inspirado|montar inspirado)$').hasMatch(n)) {
    return const IntencaoTreinoSemanal('inspirado');
  }
  if (RegExp(r'^(?:montar|monta|criar|cria|gerar|gera|fazer|faz) (?:um |o |meu )?treino(?: semanal)?(?: (?:para|de|com foco em|focado em|visando))?(.*)$')
          .hasMatch(n) ||
      RegExp(r'^(?:quero|queria) (?:um |meu )?treino(?: semanal)?(?: (?:para|de|com foco em|focado em|visando))?(.*)$')
          .hasMatch(n) ||
      RegExp(r'^quero treinos dedicados(?: para| a| em)?(.*)$').hasMatch(n) ||
      RegExp(r'^(?:treino|treinos) (?:para|de) (?:perder peso|calistenia|ganhar massa|hipertrofia|emagrecimento)(.*)$')
          .hasMatch(n)) {
    return IntencaoTreinoSemanal('montar', objetivo: objetivoDoTextoTreino(n));
  }
  m = RegExp(
          r'^(?:muda|mudar|troca|trocar|coloca|colocar|ajusta|ajustar) (?:o )?treino de (segunda|terca|quarta|quinta|sexta|sabado|domingo) para (?:as )?(\d{1,2})(?:\s*(?:h|hs|hora|horas)?\s*(\d{2})?)?$')
      .firstMatch(n);
  if (m != null) {
    final hh = m.group(2)!.padLeft(2, '0');
    final mm = m.group(3) ?? '00';
    return IntencaoTreinoSemanal('horario', dia: m.group(1)!, hora: '$hh:$mm');
  }
  m = RegExp(
          r'^(?:aumenta|aumentar|muda|mudar|define|definir|coloca|colocar) o intervalo(?: entre exercicios)?(?: para| em)? (\d{1,3}) ?(?:segundos|s|seg)?$')
      .firstMatch(n);
  if (m != null) {
    return IntencaoTreinoSemanal('intervalo', intervalo: int.tryParse(m.group(1)!) ?? 60);
  }
  m = RegExp(
          r'^(?:sugere|sugerir|sugira|troca|trocar|troque|muda|mudar) (?:outro|outra|o) (?:exercicio|treino) (?:de|para|na|no) (segunda|terca|quarta|quinta|sexta|sabado|domingo)$')
      .firstMatch(n);
  if (m != null) return IntencaoTreinoSemanal('sugerir', dia: m.group(1)!);
  m = RegExp(
          r'^(?:tira|tirar|remove|remover|apaga|apagar) (?:o |a |os |as )?(?:exercicio )?(.+?) (?:de|da|do) (segunda|terca|quarta|quinta|sexta|sabado|domingo)$')
      .firstMatch(n);
  if (m != null) return IntencaoTreinoSemanal('remover', exercicio: m.group(1)!, dia: m.group(2)!);
  return null;
}

class ResultadoComandoTreino {
  final bool ok;
  final PlanoTreinoSemanal plano;
  final String mensagem;
  final bool abrir;
  final SessaoAcademia? sessao;
  final bool descanso;
  const ResultadoComandoTreino(this.ok, this.plano, this.mensagem, this.abrir,
      {this.sessao, this.descanso = false});
}

ResultadoComandoTreino executarComandoTreinoSemanal(
    PlanoTreinoSemanal? plano, IntencaoTreinoSemanal? intencao, {DateTime? data}) {
  final atual = plano ?? planoTreinoVazio();
  if (intencao == null) {
    return ResultadoComandoTreino(false, atual, 'Não entendi o pedido de treino.', false);
  }
  if (intencao.acao == 'hoje') {
    final hoje = treinoDeHojeSemanal(atual, data ?? DateTime.now());
    if (hoje == null) {
      return ResultadoComandoTreino(
          false, atual, 'Monte um treino semanal primeiro para eu ver o treino de hoje.', false);
    }
    if (hoje.descanso) {
      return ResultadoComandoTreino(true, atual, hoje.mensagem, true, descanso: true);
    }
    final sessao = criarSessaoDoDiaTreino(atual, hoje.dia);
    return ResultadoComandoTreino(true, atual, hoje.mensagem, true, sessao: sessao);
  }
  if (intencao.acao == 'trocarHoje') {
    final troca = trocarTreinoDeHojeSemanal(atual, intencao.dia, data ?? DateTime.now());
    return ResultadoComandoTreino(
        troca.ok, troca.ok ? troca.plano : atual, troca.mensagem, troca.ok);
  }
  if (intencao.acao == 'abrir') {
    return ResultadoComandoTreino(true, atual, 'Abrindo a aba de treinos do modo Personal.', true);
  }
  if (intencao.acao == 'montar') {
    final novo = montarTreinoSemanal(intencao.objetivo.isEmpty ? 'saúde e resistência' : intencao.objetivo);
    return ResultadoComandoTreino(
        true, novo, 'Treino semanal montado. ${trechosTreinoSemanal(novo)}', true);
  }
  if (intencao.acao == 'analisar') {
    final a = analisarTreinoSemanal(atual);
    final texto = '${a.resumo} ${a.pontos.join(' ')}'
        '${a.sugestoes.isNotEmpty ? ' Sugestões: ${a.sugestoes.join(' ')}' : ''}';
    return ResultadoComandoTreino(true, atual, texto, true);
  }
  if (intencao.acao == 'inspirado') {
    if (!atual.dias.any((d) => !d.descanso)) {
      return ResultadoComandoTreino(
          false, atual, 'Monte um treino semanal primeiro para eu criar um treino inspirado nele.', false);
    }
    final insp = montarTreinoInspirado(atual);
    return ResultadoComandoTreino(
        true, insp, 'Montei um novo treino inspirado no seu. ${trechosTreinoSemanal(insp)}', true);
  }
  if (intencao.acao == 'horario') {
    final p1 = editarDiaTreino(atual, intencao.dia, horario: intencao.hora);
    final info = diaInfoTreino(intencao.dia);
    return ResultadoComandoTreino(
        true, p1, 'Horário de ${info?.rotulo ?? intencao.dia} mudado para ${intencao.hora}.', true);
  }
  if (intencao.acao == 'intervalo') {
    final seg = (intencao.intervalo ?? 60).clamp(10, 600).toInt();
    final p2 = atual.copiar();
    for (final d in p2.dias) {
      if (d.descanso) continue;
      d.intervalo = seg;
      for (final e in d.exercicios) {
        e.intervalo = seg;
      }
    }
    p2.atualizadoEm = _agoraIso();
    return ResultadoComandoTreino(
        true, p2, 'Intervalo entre exercícios mudado para $seg segundos.', true);
  }
  if (intencao.acao == 'sugerir') {
    final idx = atual.indiceDia(intencao.dia);
    if (idx < 0 || atual.dias[idx].descanso || atual.dias[idx].exercicios.isEmpty) {
      return ResultadoComandoTreino(
          false, atual, 'Não há exercício nesse dia para eu sugerir outro.', false);
    }
    final p3 = sugerirOutroExercicioTreino(atual, intencao.dia, 0);
    return ResultadoComandoTreino(
        true, p3, 'Sugeri trocar o exercício por ${p3.dias[idx].exercicios.first.nome}.', true);
  }
  if (intencao.acao == 'remover') {
    final idx = atual.indiceDia(intencao.dia);
    if (idx < 0) {
      return ResultadoComandoTreino(false, atual, 'Não encontrei esse dia no treino.', false);
    }
    final d = atual.dias[idx];
    final alvo = normalizarTreino(intencao.exercicio);
    var achou = -1;
    for (var e = 0; e < d.exercicios.length; e++) {
      final nome = normalizarTreino(d.exercicios[e].nome);
      if (alvo.isNotEmpty && (nome.contains(alvo) || alvo.contains(nome))) {
        achou = e;
        break;
      }
    }
    if (achou < 0) {
      return ResultadoComandoTreino(
          false, atual, 'Não encontrei esse exercício em ${d.rotulo}.', false);
    }
    final removido = d.exercicios[achou].nome;
    final p4 = removerExercicioTreino(atual, intencao.dia, achou);
    return ResultadoComandoTreino(
        true, p4, 'Removi $removido de ${d.rotulo}.', true);
  }
  return ResultadoComandoTreino(false, atual, 'Pedido de treino não reconhecido.', false);
}
