/// Modo Academia — regras puras, sem Flutter e sem rede.
///
/// Academia dentro de Estudo/Cultura: escolhe o foco do treino, monta a sessão
/// com exercícios por foco, reaproveita os treinos prontos de `cultura.dart`,
/// mostra o exercício atual, avança para o próximo, descreve o movimento para
/// a voz e diz qual termo buscar para a imagem (o palco usa Wikimedia Commons).
/// A tela e o armazenamento no aparelho chamam estas funções; os ids e textos
/// são os mesmos de `academia.js` no PC/web.
library;

import 'cultura.dart';

class FocoAcademia {
  final String id;
  final String nome;
  final String descricao;
  const FocoAcademia(this.id, this.nome, this.descricao);
}

const List<FocoAcademia> focosAcademia = <FocoAcademia>[
  FocoAcademia('corpo todo', 'Corpo todo', 'Treino completo com exercícios de várias regiões do corpo.'),
  FocoAcademia('peito', 'Peito', 'Flexões e apoios para fortalecer o peitoral.'),
  FocoAcademia('costas', 'Costas', 'Remadas e extensões para as costas e a postura.'),
  FocoAcademia('pernas', 'Pernas', 'Agachamentos, avanços e panturrilha para as pernas.'),
  FocoAcademia('ombros e bracos', 'Ombros e braços', 'Apoios e tríceps para ombros e braços.'),
  FocoAcademia('abdomen', 'Abdômen e core', 'Pranchas e abdominais para o centro do corpo.'),
  FocoAcademia('mobilidade', 'Mobilidade', 'Alongamentos e movimentos para soltar as articulações.'),
];

class ExercicioAcademia {
  final String id;
  final String nome;
  final String series;
  final String imagem;
  final String dica;
  final List<String> focos;
  final List<String> comoFazer;
  const ExercicioAcademia({
    required this.id,
    required this.nome,
    required this.series,
    required this.imagem,
    required this.dica,
    required this.focos,
    required this.comoFazer,
  });

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'series': series,
        'comoFazer': List<String>.from(comoFazer),
        'dica': dica,
        'imagem': imagem,
      };
}

const List<ExercicioAcademia> exerciciosAcademia = <ExercicioAcademia>[
  ExercicioAcademia(
    id: 'flexao', nome: 'Flexão de braço', series: '3 séries de 8 a 12 repetições', imagem: 'Push-up exercise',
    dica: 'Se precisar, apoie os joelhos no chão ou as mãos numa mesa firme.',
    focos: <String>['peito', 'corpo todo', 'ombros e bracos'],
    comoFazer: <String>[
      'Apoie as mãos no chão, um pouco mais abertas que os ombros, e estique as pernas para trás.',
      'Mantenha o corpo reto da cabeça aos calcanhares e contraia o abdômen.',
      'Desça o peito até perto do chão e empurre para voltar, sem deixar o quadril cair.',
    ],
  ),
  ExercicioAcademia(
    id: 'flexao-inclinada', nome: 'Flexão inclinada', series: '3 séries de 8 a 12 repetições', imagem: 'Incline push-up exercise',
    dica: 'Quanto mais alto o apoio, mais fácil fica.',
    focos: <String>['peito', 'ombros e bracos'],
    comoFazer: <String>[
      'Apoie as mãos na beirada de uma mesa ou bancada firme, um pouco mais abertas que os ombros.',
      'Estique as pernas para trás e mantenha o corpo reto da cabeça aos calcanhares.',
      'Desça o peito até perto do apoio e empurre para voltar.',
    ],
  ),
  ExercicioAcademia(
    id: 'flexao-declinada', nome: 'Flexão declinada', series: '3 séries de 8 a 10 repetições', imagem: 'Decline push-up exercise',
    dica: 'Mantenha o quadril firme; se a lombar afundar, use um apoio mais baixo.',
    focos: <String>['peito', 'ombros e bracos'],
    comoFazer: <String>[
      'Apoie os pés num banco firme e as mãos no chão, um pouco mais abertas que os ombros.',
      'Mantenha o corpo reto e desça o peito até perto do chão.',
      'Empurre o chão para voltar, sem deixar o quadril cair.',
    ],
  ),
  ExercicioAcademia(
    id: 'flexao-pike', nome: 'Flexão pike', series: '3 séries de 6 a 10 repetições', imagem: 'Pike push-up exercise',
    dica: 'Mantenha o quadril alto durante todo o movimento.',
    focos: <String>['ombros e bracos', 'corpo todo'],
    comoFazer: <String>[
      'Fique de quatro e eleve o quadril, formando um V invertido com o corpo.',
      'Desça a cabeça em direção ao chão entre as mãos, dobrando os cotovelos.',
      'Empurre o chão para voltar.',
    ],
  ),
  ExercicioAcademia(
    id: 'triceps-banco', nome: 'Tríceps no banco', series: '3 séries de 8 a 12 repetições', imagem: 'Tricep dip chair exercise',
    dica: 'Use um banco ou cadeira firme e encostada na parede.',
    focos: <String>['ombros e bracos'],
    comoFazer: <String>[
      'Apoie as mãos na beirada de um banco firme, com os dedos apontando para a frente, e afaste o quadril do banco.',
      'Dobre os cotovelos para trás e desça o quadril até os braços formarem um ângulo reto.',
      'Empurre o banco para subir, sem forçar os ombros.',
    ],
  ),
  ExercicioAcademia(
    id: 'circulo-bracos', nome: 'Círculo de braços', series: '2 séries de 15 repetições para cada lado', imagem: 'Arm circles exercise',
    dica: 'Comece com círculos pequenos e aumente aos poucos.',
    focos: <String>['ombros e bracos', 'mobilidade'],
    comoFazer: <String>[
      'Fique de pé com os braços estendidos na altura dos ombros.',
      'Faça círculos pequenos para a frente, aumentando devagar.',
      'Depois faça para trás, com movimentos controlados.',
    ],
  ),
  ExercicioAcademia(
    id: 'remada-invertida', nome: 'Remada invertida', series: '3 séries de 6 a 10 repetições', imagem: 'Inverted row exercise',
    dica: 'Use uma mesa firme ou uma barra baixa que aguente o seu peso.',
    focos: <String>['costas', 'corpo todo', 'ombros e bracos'],
    comoFazer: <String>[
      'Deite sob uma barra baixa ou mesa firme e segure com as mãos na largura dos ombros.',
      'Mantenha o corpo reto e puxe o peito em direção à barra, levando os cotovelos para trás.',
      'Desça devagar até esticar os braços.',
    ],
  ),
  ExercicioAcademia(
    id: 'super-homem', nome: 'Super-homem', series: '3 séries de 10 a 12 repetições', imagem: 'Superman exercise back',
    dica: 'Não force a lombar: levante só até onde for confortável.',
    focos: <String>['costas', 'abdomen'],
    comoFazer: <String>[
      'Deite de barriga para baixo com braços e pernas estendidos.',
      'Contraia as costas e levante braços e pernas alguns centímetros do chão.',
      'Segure por um ou dois segundos e desça devagar.',
    ],
  ),
  ExercicioAcademia(
    id: 'bird-dog', nome: 'Bird-dog', series: '3 séries de 8 a 10 repetições por lado', imagem: 'Bird dog exercise',
    dica: 'Imagine um copo de água nas costas: mantenha o quadril firme, sem balançar.',
    focos: <String>['costas', 'abdomen', 'mobilidade'],
    comoFazer: <String>[
      'Fique de quatro com mãos sob os ombros e joelhos sob o quadril.',
      'Estenda o braço direito à frente e a perna esquerda para trás ao mesmo tempo.',
      'Segure por um ou dois segundos e troque de lado devagar.',
    ],
  ),
  ExercicioAcademia(
    id: 'gato-vaca', nome: 'Gato-vaca', series: '2 séries de 10 repetições lentas', imagem: 'Cat cow stretch exercise',
    dica: 'Mova a coluna devagar, uma vértebra de cada vez.',
    focos: <String>['mobilidade', 'costas'],
    comoFazer: <String>[
      'Fique de quatro, com mãos sob os ombros e joelhos sob o quadril.',
      'Inspire, leve o peito à frente e o olhar para cima.',
      'Expire, arredonde as costas e olhe para o umbigo.',
    ],
  ),
  ExercicioAcademia(
    id: 'agachamento', nome: 'Agachamento', series: '3 séries de 10 a 15 repetições', imagem: 'Bodyweight squat exercise',
    dica: 'Mantenha os joelhos alinhados com os pés, sem deixar cair para dentro.',
    focos: <String>['pernas', 'corpo todo'],
    comoFazer: <String>[
      'Fique de pé com os pés na largura dos ombros e as pontas ligeiramente para fora.',
      'Leve o quadril para trás e para baixo como se fosse sentar, mantendo o peito aberto.',
      'Desça até onde conseguir sem dor e volte empurrando o chão com os pés.',
    ],
  ),
  ExercicioAcademia(
    id: 'avanco', nome: 'Avanço', series: '3 séries de 8 a 10 repetições por perna', imagem: 'Lunge exercise',
    dica: 'Se o equilíbrio ficar difícil, apoie uma mão na parede.',
    focos: <String>['pernas', 'corpo todo'],
    comoFazer: <String>[
      'Dê um passo à frente e desça o quadril até o joelho de trás quase tocar o chão.',
      'Mantenha o tronco reto e o joelho da frente sobre o pé.',
      'Empurre o pé da frente e volte à posição inicial; alterne as pernas.',
    ],
  ),
  ExercicioAcademia(
    id: 'ponte-gluteo', nome: 'Ponte de glúteo', series: '3 séries de 12 a 15 repetições', imagem: 'Glute bridge exercise',
    dica: 'Aperte os glúteos no alto por um segundo antes de descer.',
    focos: <String>['pernas', 'abdomen'],
    comoFazer: <String>[
      'Deite de barriga para cima com os joelhos dobrados e os pés no chão.',
      'Empurre os pés e eleve o quadril até o corpo formar uma linha dos ombros aos joelhos.',
      'Desça devagar, sem soltar o abdômen.',
    ],
  ),
  ExercicioAcademia(
    id: 'panturrilha', nome: 'Elevação de panturrilha', series: '3 séries de 15 a 20 repetições', imagem: 'Calf raise exercise',
    dica: 'Faça perto de uma parede para se apoiar se precisar.',
    focos: <String>['pernas'],
    comoFazer: <String>[
      'Fique de pé com os pés na largura do quadril.',
      'Suba na ponta dos pés o mais alto que conseguir.',
      'Desça devagar até os calcanhares voltarem ao chão.',
    ],
  ),
  ExercicioAcademia(
    id: 'prancha', nome: 'Prancha', series: '3 séries de 20 a 40 segundos', imagem: 'Plank exercise',
    dica: 'Não prenda a respiração: respire normalmente durante a prancha.',
    focos: <String>['abdomen', 'corpo todo'],
    comoFazer: <String>[
      'Apoie os antebraços no chão, com os cotovelos sob os ombros.',
      'Estique as pernas e mantenha o corpo reto, da cabeça aos calcanhares.',
      'Contraia o abdômen e os glúteos e segure o tempo indicado.',
    ],
  ),
  ExercicioAcademia(
    id: 'prancha-lateral', nome: 'Prancha lateral', series: '3 séries de 15 a 30 segundos por lado', imagem: 'Side plank exercise',
    dica: 'Se ficar difícil, apoie o joelho de baixo no chão.',
    focos: <String>['abdomen', 'ombros e bracos'],
    comoFazer: <String>[
      'Deite de lado e apoie o antebraço no chão, com o cotovelo sob o ombro.',
      'Eleve o quadril até o corpo formar uma linha reta.',
      'Segure o tempo indicado e troque de lado.',
    ],
  ),
  ExercicioAcademia(
    id: 'abdominal', nome: 'Abdominal', series: '3 séries de 10 a 15 repetições', imagem: 'Crunch exercise',
    dica: 'Não puxe o pescoço com as mãos: leve só os ombros do chão.',
    focos: <String>['abdomen'],
    comoFazer: <String>[
      'Deite de barriga para cima com os joelhos dobrados e as mãos na cabeça ou cruzadas no peito.',
      'Contraia o abdômen e leve os ombros do chão, olhando para cima.',
      'Desça devagar, controlando a volta.',
    ],
  ),
  ExercicioAcademia(
    id: 'elevacao-pernas', nome: 'Elevação de pernas', series: '3 séries de 8 a 12 repetições', imagem: 'Leg raise exercise',
    dica: 'Se a lombar reclamar, dobre os joelhos e faça a versão mais curta.',
    focos: <String>['abdomen'],
    comoFazer: <String>[
      'Deite de barriga para cima com as pernas estendidas e as mãos ao lado do corpo.',
      'Contraia o abdômen e levante as pernas até ficarem perpendiculares ao chão.',
      'Desça devagar, sem deixar os pés tocarem o chão de uma vez.',
    ],
  ),
  ExercicioAcademia(
    id: 'polichinelo', nome: 'Polichinelo', series: '3 séries de 30 a 60 segundos', imagem: 'Jumping jack exercise',
    dica: 'Pule num ritmo que dê para conversar; pare se sentir falta de ar forte.',
    focos: <String>['corpo todo', 'pernas', 'ombros e bracos'],
    comoFazer: <String>[
      'Fique de pé com os pés juntos e os braços ao lado do corpo.',
      'Pule abrindo as pernas enquanto os braços sobem acima da cabeça.',
      'Pule de volta à posição inicial, num ritmo constante.',
    ],
  ),
  ExercicioAcademia(
    id: 'rotacao-pescoco', nome: 'Rotação de pescoço', series: '2 séries de 5 repetições para cada lado', imagem: 'Neck rotation stretch exercise',
    dica: 'Faça o movimento devagar e pare se sentir tontura ou dor.',
    focos: <String>['mobilidade'],
    comoFazer: <String>[
      'Sente-se ou fique de pé com a coluna ereta.',
      'Gire a cabeça devagar para um lado, olhando por cima do ombro.',
      'Volte ao centro e gire para o outro lado, sem forçar.',
    ],
  ),
  ExercicioAcademia(
    id: 'alongamento-posterior', nome: 'Alongamento posterior', series: '2 séries de 20 a 30 segundos por perna', imagem: 'Hamstring stretch exercise',
    dica: 'Mantenha o joelho levemente solto, sem travar.',
    focos: <String>['mobilidade', 'pernas'],
    comoFazer: <String>[
      'Sente-se ou fique de pé e estenda uma perna à frente, com o calcanhar apoiado.',
      'Incline o tronco à frente mantendo as costas retas até sentir o alongamento atrás da coxa.',
      'Segure o tempo indicado e troque de perna.',
    ],
  ),
];

const Map<String, String> _semAcentoAcademia = <String, String>{
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n',
};

String normalizarAcademia(String texto) {
  final sb = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final ch = String.fromCharCode(rune);
    sb.write(_semAcentoAcademia[ch] ?? ch);
  }
  return sb
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

const Map<String, String> _aliasesFocoAcademia = <String, String>{
  'corpo todo': 'corpo todo', 'corpo inteiro': 'corpo todo', 'completo': 'corpo todo', 'full body': 'corpo todo',
  'peito': 'peito', 'peitoral': 'peito',
  'costas': 'costas', 'dorsal': 'costas', 'dorsais': 'costas',
  'perna': 'pernas', 'pernas': 'pernas', 'gluteo': 'pernas', 'gluteos': 'pernas', 'inferiores': 'pernas',
  'ombro': 'ombros e bracos', 'ombros': 'ombros e bracos', 'braco': 'ombros e bracos', 'bracos': 'ombros e bracos',
  'ombros e bracos': 'ombros e bracos', 'superiores': 'ombros e bracos',
  'abdomen': 'abdomen', 'abdominal': 'abdomen', 'abdominais': 'abdomen', 'core': 'abdomen', 'abdomen e core': 'abdomen',
  'mobilidade': 'mobilidade', 'alongamento': 'mobilidade', 'alongamentos': 'mobilidade',
};

String descricaoFocoAcademia(String id) {
  for (final f in focosAcademia) {
    if (f.id == id) return f.descricao;
  }
  return '';
}

String nomeFocoAcademia(String id) {
  for (final f in focosAcademia) {
    if (f.id == id) return f.nome;
  }
  return '';
}

String focoAcademiaDoTexto(String texto) {
  final n = normalizarAcademia(texto);
  if (n.isEmpty) return '';
  final direto = _aliasesFocoAcademia[n];
  if (direto != null) return direto;
  final chaves = _aliasesFocoAcademia.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final chave in chaves) {
    if (RegExp('(^| )${RegExp.escape(chave)}( |\$)').hasMatch(n)) {
      return _aliasesFocoAcademia[chave]!;
    }
  }
  return '';
}

List<ExercicioAcademia> exerciciosDoFocoAcademia(String foco) {
  final id = focoAcademiaDoTexto(foco).isEmpty ? foco : focoAcademiaDoTexto(foco);
  return exerciciosAcademia.where((e) => e.focos.contains(id)).toList(growable: false);
}

ExercicioAcademia? exercicioAcademiaPorId(String id) {
  final alvo = normalizarAcademia(id);
  for (final e in exerciciosAcademia) {
    if (normalizarAcademia(e.id) == alvo || normalizarAcademia(e.nome) == alvo) return e;
  }
  return null;
}

List<Map<String, Object?>> treinosDeCulturaAcademia({String? nivel}) {
  final lista = treinoCultura(nivel ?? '');
  return lista
      .map((t) => <String, Object?>{
            'nome': t.nome,
            'nivel': t.nivel,
            'duracao': t.duracao,
            'exercicios': List<String>.from(t.exercicios),
            'origem': 'cultura',
          })
      .toList(growable: false);
}

class SessaoAcademia {
  final String foco;
  final String origem;
  final String treino;
  final int indice;
  final List<ExercicioAcademia> exercicios;
  const SessaoAcademia({
    required this.foco,
    required this.origem,
    this.treino = '',
    required this.indice,
    required this.exercicios,
  });

  SessaoAcademia copiarCom({int? indice}) => SessaoAcademia(
        foco: foco,
        origem: origem,
        treino: treino,
        indice: indice ?? this.indice,
        exercicios: exercicios,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'foco': foco,
        'origem': origem,
        'treino': treino,
        'indice': indice,
        'exercicios': exercicios.map((e) => e.paraMapa()).toList(growable: false),
      };

  static SessaoAcademia? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final lista = bruto['exercicios'];
    if (lista is! List || lista.isEmpty) return null;
    final ex = <ExercicioAcademia>[];
    for (var i = 0; i < lista.length; i++) {
      final e = lista[i];
      if (e is! Map) return null;
      final nome = (e['nome'] ?? '').toString().trim();
      if (nome.isEmpty) return null;
      final passos = e['comoFazer'];
      ex.add(ExercicioAcademia(
        id: (e['id'] ?? 'importado-$i').toString(),
        nome: nome,
        series: (e['series'] ?? '').toString(),
        imagem: (e['imagem'] ?? '').toString(),
        dica: (e['dica'] ?? '').toString(),
        focos: const <String>[],
        comoFazer: passos is List ? passos.map((p) => p.toString()).toList(growable: false) : const <String>[],
      ));
    }
    var indice = bruto['indice'] is num ? (bruto['indice'] as num).toInt() : 0;
    if (indice < 0) indice = 0;
    if (indice >= ex.length) indice = ex.length - 1;
    return SessaoAcademia(
      foco: (bruto['foco'] ?? 'corpo todo').toString(),
      origem: (bruto['origem'] ?? 'foco').toString(),
      treino: (bruto['treino'] ?? '').toString(),
      indice: indice,
      exercicios: ex,
    );
  }
}

SessaoAcademia? criarSessaoAcademia({String? foco, String? treino}) {
  if (treino != null && treino.trim().isNotEmpty) {
    final alvo = normalizarAcademia(treino);
    final treinos = treinoCultura('');
    TreinoCultura? achado;
    for (final t in treinos) {
      final nome = normalizarAcademia(t.nome);
      if (nome == alvo || nome.contains(alvo)) {
        achado = t;
        break;
      }
    }
    if (achado == null) return null;
    final itens = <ExercicioAcademia>[];
    for (var i = 0; i < achado.exercicios.length; i++) {
      final texto = achado.exercicios[i];
      itens.add(ExercicioAcademia(
        id: 'cultura-$i',
        nome: texto,
        series: 'Treino ${achado.nome} (${achado.duracao} min, nível ${achado.nivel})',
        imagem: '',
        dica: 'Siga o tempo ou as repetições indicados e descanse se precisar.',
        focos: const <String>[],
        comoFazer: <String>[texto],
      ));
    }
    if (itens.isEmpty) return null;
    return SessaoAcademia(
      foco: 'acervo local',
      origem: 'cultura',
      treino: achado.nome,
      indice: 0,
      exercicios: itens,
    );
  }
  final focoTexto = focoAcademiaDoTexto(foco ?? '');
  final id = focoTexto.isEmpty ? 'corpo todo' : focoTexto;
  final lista = exerciciosDoFocoAcademia(id);
  if (lista.isEmpty) return null;
  return SessaoAcademia(foco: id, origem: 'foco', treino: '', indice: 0, exercicios: lista);
}

ExercicioAcademia? exercicioAtualAcademia(SessaoAcademia? sessao) {
  if (sessao == null || sessao.exercicios.isEmpty) return null;
  var i = sessao.indice;
  if (i < 0) i = 0;
  if (i >= sessao.exercicios.length) i = sessao.exercicios.length - 1;
  return sessao.exercicios[i];
}

class ResultadoProximoAcademia {
  final bool ok;
  final SessaoAcademia? sessao;
  final ExercicioAcademia? exercicio;
  final bool acabou;
  final String mensagem;
  const ResultadoProximoAcademia({
    required this.ok,
    required this.sessao,
    required this.exercicio,
    required this.acabou,
    required this.mensagem,
  });
}

ResultadoProximoAcademia proximoExercicioAcademia(SessaoAcademia? sessao) {
  if (sessao == null || sessao.exercicios.isEmpty) {
    return const ResultadoProximoAcademia(
      ok: false,
      sessao: null,
      exercicio: null,
      acabou: false,
      mensagem: 'Nenhum treino ativo. Diga “treino de peito” para começar.',
    );
  }
  final total = sessao.exercicios.length;
  if (sessao.indice >= total - 1) {
    return ResultadoProximoAcademia(
      ok: true,
      sessao: sessao,
      exercicio: sessao.exercicios[total - 1],
      acabou: true,
      mensagem: 'Treino concluído: $total exercício(s) feitos.',
    );
  }
  final nova = sessao.copiarCom(indice: sessao.indice + 1);
  final ex = nova.exercicios[nova.indice];
  return ResultadoProximoAcademia(
    ok: true,
    sessao: nova,
    exercicio: ex,
    acabou: false,
    mensagem: 'Exercício ${nova.indice + 1} de $total: ${ex.nome}.',
  );
}

String descreverExercicioAcademia(ExercicioAcademia? ex) {
  if (ex == null) return '';
  final partes = <String>['${ex.nome}.'];
  if (ex.series.isNotEmpty) partes.add('${ex.series}.');
  for (var i = 0; i < ex.comoFazer.length; i++) {
    partes.add('${i + 1}. ${ex.comoFazer[i]}');
  }
  if (ex.dica.isNotEmpty) partes.add('Dica: ${ex.dica}');
  return partes.join(' ');
}

String fraseSessaoAcademia(SessaoAcademia? sessao) {
  if (sessao == null || sessao.exercicios.isEmpty) return 'Nenhum treino ativo.';
  final atual = exercicioAtualAcademia(sessao);
  final titulo = sessao.origem == 'cultura'
      ? 'Treino do acervo local: ${sessao.treino}.'
      : (sessao.origem == 'semanal' && sessao.treino.isNotEmpty
          ? 'Treino da semana: ${sessao.treino}.'
          : 'Treino de ${nomeFocoAcademia(sessao.foco).isEmpty ? sessao.foco : nomeFocoAcademia(sessao.foco)}.');
  return '$titulo Exercício ${sessao.indice + 1} de ${sessao.exercicios.length}: ${atual?.nome ?? ''}.';
}

String consultaImagemAcademia(ExercicioAcademia? ex) {
  if (ex == null) return '';
  if (ex.imagem.isNotEmpty) return ex.imagem;
  final limpo = ex.nome
      .replaceFirst(RegExp(r'^\d+\s*(s|seg|min|minutos)\s+de\s+', caseSensitive: false), '')
      .replaceFirst(RegExp(r'^\d+\s+'), '')
      .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
      .trim();
  return limpo.isEmpty ? ex.nome : limpo;
}

class IntencaoAcademia {
  final String acao;
  final String foco;
  const IntencaoAcademia(this.acao, this.foco);
}

IntencaoAcademia? intencaoAcademia(String texto) {
  var n = normalizarAcademia(texto)
      .replaceFirst(RegExp(r'^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi) '), '');
  if (n.isEmpty) return null;
  if (RegExp(r'^(?:parar|encerrar|sair do|finalizar|cancelar) (?:o )?treino$').hasMatch(n) ||
      RegExp(r'^(?:parar|encerrar) (?:o )?modo academia$').hasMatch(n)) {
    return const IntencaoAcademia('parar', '');
  }
  if (RegExp(r'^(?:proximo|proxima) (?:exercicio|movimento)$').hasMatch(n) ||
      RegExp(r'^(?:avancar|pular|passar) (?:o )?(?:exercicio|movimento)$').hasMatch(n) ||
      RegExp(r'^(?:proximo|avancar)$').hasMatch(n)) {
    return const IntencaoAcademia('proximo', '');
  }
  if (RegExp(r'^(?:qual (?:e )?o )?exercicio atual$').hasMatch(n) ||
      RegExp(r'^(?:repetir|repete|qual o) (?:o )?exercicio(?: atual)?$').hasMatch(n) ||
      RegExp(r'^(?:o que faco agora|qual o exercicio)$').hasMatch(n)) {
    return const IntencaoAcademia('atual', '');
  }
  if (RegExp(r'^(?:abrir|abre|abra|entrar|entra|ir para|vai para|mostrar|mostra|exibir|exibe) (?:o |a )?(?:modo )?academia$').hasMatch(n) ||
      RegExp(r'^(?:modo academia|academia)$').hasMatch(n)) {
    return const IntencaoAcademia('abrir', '');
  }
  final mt = RegExp(r'^(?:(?:quero|vamos|bora) )?(?:fazer |iniciar |comecar |comeca |montar |monta )?(?:um |o )?treino(?: de| para| do| da| no| na)?(?: (.*))?$')
      .firstMatch(n);
  if (mt != null) {
    final resto = mt.group(1) ?? '';
    final focoT = focoAcademiaDoTexto(resto);
    if (focoT.isNotEmpty) return IntencaoAcademia('treino', focoT);
    if (resto.isEmpty || RegExp(r'^(?:hoje|agora|rapido|em casa|completo|para mim)$').hasMatch(resto)) {
      return const IntencaoAcademia('treino', 'corpo todo');
    }
    return null;
  }
  if (RegExp(r'^(?:treinar|malhar|treino)$').hasMatch(n)) {
    return const IntencaoAcademia('treino', 'corpo todo');
  }
  final mf = RegExp(r'^(?:(?:quero|vamos|bora) )?(?:treinar|malhar)(?: (?:o |a |os |as )?(.*))?$').firstMatch(n);
  if (mf != null) {
    final resto = mf.group(1) ?? '';
    final foco2 = focoAcademiaDoTexto(resto);
    if (foco2.isNotEmpty) return IntencaoAcademia('treino', foco2);
    if (resto.isEmpty) return const IntencaoAcademia('treino', 'corpo todo');
  }
  return null;
}
