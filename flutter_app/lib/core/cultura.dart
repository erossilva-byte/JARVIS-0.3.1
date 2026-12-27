/// Cultura local (receitas, bebidas, nutrição, treinos, piadas, curiosidades, lazer) — Dart puro.
library;

class ReceitaCultura {
  final String nome;
  final int tempo;
  final int porcoes;
  final List<String> ingredientes;
  final List<String> modo;
  const ReceitaCultura(this.nome, this.tempo, this.porcoes, this.ingredientes, this.modo);
}

class BebidaCultura {
  final String nome;
  final List<String> ingredientes;
  final String modo;
  const BebidaCultura(this.nome, this.ingredientes, this.modo);
}

class FrutaCultura {
  final String nome;
  final int kcal;
  final String porcao;
  final double fibras;
  final String destaque;
  const FrutaCultura(this.nome, this.kcal, this.porcao, this.fibras, this.destaque);
}

class TreinoCultura {
  final String nome;
  final String nivel;
  final int duracao;
  final List<String> exercicios;
  const TreinoCultura(this.nome, this.nivel, this.duracao, this.exercicios);
}

class SugestaoItemCultura {
  final String titulo;
  final String genero;
  final String dica;
  const SugestaoItemCultura(this.titulo, this.genero, this.dica);
}

const List<ReceitaCultura> _receitasCultura = <ReceitaCultura>[
  ReceitaCultura('Omelete de queijo', 10, 1, ['2 ovos', '2 fatias de queijo', '1 colher de manteiga', 'sal e pimenta'], ['Bata os ovos com sal e pimenta.', 'Derreta a manteiga na frigideira em fogo baixo.', 'Despeje os ovos, espalhe o queijo e dobre ao meio.', 'Deixe 1 minuto tampado e sirva.']),
  ReceitaCultura('Macarrão alho e óleo', 20, 2, ['200 g de espaguete', '3 dentes de alho', '4 colheres de azeite', 'salsinha e sal'], ['Cozinhe o macarrão conforme a embalagem.', 'Doure o alho fatiado no azeite, sem queimar.', 'Misture o macarrão escorrido, a salsinha e ajuste o sal.']),
  ReceitaCultura('Arroz soltinho', 25, 3, ['1 xícara de arroz', '2 xícaras de água quente', '1 dente de alho', '1 colher de óleo', 'sal'], ['Refogue o alho no óleo.', 'Acrescente o arroz e toste por 1 minuto.', 'Adicione a água quente e o sal, tampe e cozinhe em fogo baixo por 15 minutos.', 'Desligue e deixe descansar tampado por 5 minutos.']),
  ReceitaCultura('Frango grelhado com limão', 25, 1, ['1 filé de frango', 'suco de 1/2 limão', '1 dente de alho', 'azeite, sal e pimenta'], ['Tempere o frango com limão, alho, sal e pimenta.', 'Aqueça a frigideira com azeite.', 'Grelhe 5 minutos de cada lado, até dourar e cozinhar por dentro.']),
  ReceitaCultura('Vitamina de banana', 5, 1, ['1 banana', '200 ml de leite', '1 colher de aveia', 'canela'], ['Bata tudo no liquidificador.', 'Sirva gelado com canela por cima.']),
  ReceitaCultura('Salada de grão-de-bico', 15, 2, ['1 lata de grão-de-bico', '1 tomate', '1/2 cebola', 'salsinha', 'azeite e limão'], ['Escorra e lave o grão-de-bico.', 'Pique o tomate, a cebola e a salsinha.', 'Misture tudo com azeite, limão e sal.']),
  ReceitaCultura('Panqueca simples', 15, 2, ['1 xícara de farinha', '1 ovo', '1 xícara de leite', '1 pitada de sal'], ['Bata os ingredientes até ficar homogêneo.', 'Despeje pequenas porções na frigideira quente.', 'Doure dos dois lados e recheie a gosto.']),
  ReceitaCultura('Sopa de legumes', 30, 3, ['2 batatas', '1 cenoura', '1 abobrinha', '1 cebola', '1 litro de água', 'sal e cheiro-verde'], ['Refogue a cebola.', 'Junte os legumes picados e a água.', 'Cozinhe por 20 minutos, ajuste o sal e finalize com cheiro-verde.']),
];

const List<BebidaCultura> _bebidasCultura = <BebidaCultura>[
  BebidaCultura('Limão suíço', ['suco de 1 limão', '200 ml de água', '1 colher de açúcar', 'gelo'], 'Bata tudo no liquidificador e coe. Sirva imediatamente.'),
  BebidaCultura('Chá gelado de hibisco', ['1 colher de hibisco seco', '300 ml de água quente', 'gelo', 'mel'], 'Infusione por 5 minutos, coe, adoce e leve à geladeira.'),
  BebidaCultura('Café gelado', ['1 dose de café coado', '150 ml de leite gelado', 'gelo', 'açúcar'], 'Misture o café frio com o leite e o gelo.'),
  BebidaCultura('Batida de morango sem álcool', ['1 xícara de morangos', '200 ml de leite', '1 colher de leite condensado', 'gelo'], 'Bata tudo e sirva na hora.'),
  BebidaCultura('Mojito sem álcool', ['folhas de hortelã', 'suco de 1 limão', 'água com gás', 'açúcar e gelo'], 'Macere a hortelã com o açúcar, junte limão, gelo e complete com água com gás.'),
];

const List<FrutaCultura> _frutasCultura = <FrutaCultura>[
  FrutaCultura('banana', 89, '100 g', 2.6, 'potássio e energia rápida'),
  FrutaCultura('maçã', 52, '100 g', 2.4, 'fibras e saciedade'),
  FrutaCultura('laranja', 47, '100 g', 2.4, 'vitamina C'),
  FrutaCultura('mamão', 43, '100 g', 1.7, 'vitamina A e digestão'),
  FrutaCultura('abacate', 160, '100 g', 6.7, 'gorduras boas'),
  FrutaCultura('morango', 32, '100 g', 2, 'antioxidantes'),
  FrutaCultura('uva', 69, '100 g', 0.9, 'antocianinas'),
  FrutaCultura('melancia', 30, '100 g', 0.4, 'hidratação'),
];

const List<TreinoCultura> _treinosCultura = <TreinoCultura>[
  TreinoCultura('Treino em casa sem equipamento', 'iniciante', 20, ['20 agachamentos', '30 s de prancha', '15 flexões (joelho se precisar)', '20 avanços alternados', '2 voltas com 1 min de descanso']),
  TreinoCultura('Caminhada ativa', 'iniciante', 30, ['5 min de aquecimento leve', '20 min de caminhada em ritmo constante', '5 min de alongamento']),
  TreinoCultura('Core curto', 'intermediário', 12, ['30 s de prancha', '15 abdominais', '20 s de prancha lateral para cada lado', '2 voltas']),
  TreinoCultura('Mobilidade matinal', 'iniciante', 8, ['rotação de pescoço 30 s', 'círculos de ombro 30 s', 'alongamento de gato-vaca 1 min', 'alongamento de posterior 1 min']),
  TreinoCultura('Circuito metabólico', 'avançado', 25, ['40 s de polichinelo', '40 s de agachamento', '40 s de flexão', '40 s de prancha', '20 s de descanso entre blocos, 4 voltas']),
];

const List<String> _piadasCultura = <String>[
  'Por que o computador foi ao médico? Porque estava com um vírus.',
  'O que o pato disse para a pata? Vem quá.',
  'Qual é o cúmulo do programador? Documentar o próprio código.',
  'Por que o livro de matemática estava triste? Tinha muitos problemas.',
  'O que o zero disse para o oito? Bonito cinto.',
  'Como o elétron se despede? Até a próxima voltagem.',
  'Qual é o animal mais antigo? A zebra, porque está em preto e branco.',
  'Por que a planta não usou o celular? Porque já tinha raízes.',
  'O que o oceano falou para a praia? Nada, ele só acenou.',
  'Meu Wi-Fi é tão ruim que o vizinho perguntou se eu estava usando pombo correio.',
  'Por que o esqueleto não brigou? Porque não tinha estômago para isso.',
  'Qual é o cúmulo da paciência? Esperar o Windows atualizar sem reiniciar.',
];

const List<String> _curiosidadesCultura = <String>[
  'Um raio pode atingir a mesma região várias vezes; o que muda é a probabilidade.',
  'O mel pode durar milhares de anos se ficar bem vedado e sem umidade.',
  'O coração de uma baleia-azul pode ser maior que um carro pequeno.',
  'A luz do Sol leva cerca de 8 minutos e 20 segundos para chegar à Terra.',
  'O polvo tem três corações e sangue azulado.',
  'O som não se propaga no vácuo; no espaço, naves não fariam barulho.',
  'O primeiro mouse de computador era de madeira.',
  'O corpo humano tem cerca de 37 trilhões de células.',
  'As impressões digitais são únicas, mas os koalas também têm padrões parecidos nas patas.',
  'O monte Everest cresce alguns milímetros por ano por causa do movimento das placas.',
  'A Lua se afasta da Terra cerca de 3,8 cm por ano.',
  'O cérebro consome cerca de 20% da energia do corpo, mesmo em repouso.',
];

const List<SugestaoItemCultura> _filmesCultura = <SugestaoItemCultura>[
  SugestaoItemCultura('Interestelar', 'ficção científica', 'para pensar em tempo, espaço e escolhas'),
  SugestaoItemCultura('Matrix', 'ficção científica', 'clássico sobre realidade e liberdade'),
  SugestaoItemCultura('O Auto da Compadecida', 'comédia nacional', 'humor brasileiro com texto afiado'),
  SugestaoItemCultura('Cidade de Deus', 'drama', 'retrato forte e premiado do Brasil'),
  SugestaoItemCultura('Divertida Mente', 'animação', 'leve e inteligente sobre emoções'),
  SugestaoItemCultura('Whiplash', 'drama musical', 'para quem gosta de intensidade e música'),
  SugestaoItemCultura('Parasita', 'suspense', 'crítica social com reviravoltas'),
  SugestaoItemCultura('Duna', 'ficção científica', 'visual grandioso e política'),
];

const List<SugestaoItemCultura> _seriesCultura = <SugestaoItemCultura>[
  SugestaoItemCultura('Breaking Bad', 'drama', 'transformação e consequências'),
  SugestaoItemCultura('Dark', 'ficção científica', 'viagem no tempo em camadas'),
  SugestaoItemCultura('The Office', 'comédia', 'humor de escritório para maratonar'),
  SugestaoItemCultura('Chernobyl', 'drama histórico', 'tensão e responsabilidade'),
  SugestaoItemCultura('Arcane', 'animação', 'visual impecável e conflito de irmãs'),
  SugestaoItemCultura('Severance', 'suspense', 'trabalho, memória e identidade'),
  SugestaoItemCultura('Modern Family', 'comédia', 'episódios curtos e leves'),
  SugestaoItemCultura('Black Mirror', 'antologia', 'tecnologia e seus limites'),
];

const List<Map<String, String>> _musicasCultura = <Map<String, String>>[
  {'genero': 'foco', 'dica': 'instrumental, lo-fi ou trilhas de filmes, sem letra para não competir com a leitura'},
  {'genero': 'treino', 'dica': 'batidas entre 120 e 140 BPM, playlists de hiit e funk/rock animado'},
  {'genero': 'relaxar', 'dica': 'jazz, bossa nova ou piano lento em volume baixo'},
  {'genero': 'faxina', 'dica': 'clássicos dos anos 80/90 e pop dançante'},
  {'genero': 'dormir', 'dica': 'ruído marrom, chuva ou ambient sem picos de volume'},
];

const List<String> _atividadesCultura = <String>[
  'Escreva três coisas que você quer terminar esta semana.',
  'Faça uma caminhada de 15 minutos sem celular.',
  'Organize uma gaveta ou uma pasta de arquivos.',
  'Ligue para alguém que você não fala há tempo.',
  'Prepare uma receita nova com o que já tem em casa.',
  'Leia 10 páginas de um livro parado.',
];

String _normalizarCultura(Object? t) {
  final s = (t ?? '').toString().toLowerCase().trim();
  const acentos = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const sem = 'aaaaaeeeeiiiiooooouuuucn';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = acentos.indexOf(ch);
    buf.write(i >= 0 ? sem[i] : ch);
  }
  return buf.toString();
}

List<String> receitasCultura() => _receitasCultura.map((r) => r.nome).toList();

ReceitaCultura? receitaCultura(Object? nome) {
  final t = _normalizarCultura(nome);
  if (t.isEmpty) return null;
  for (final r in _receitasCultura) {
    if (r.nome.toLowerCase().contains(t)) return r;
  }
  return null;
}

List<ReceitaCultura> todasReceitasCultura() => List<ReceitaCultura>.from(_receitasCultura);

List<BebidaCultura> bebidasCultura() => List<BebidaCultura>.from(_bebidasCultura);

FrutaCultura? frutaCultura(Object? nome) {
  final t = _normalizarCultura(nome);
  for (final f in _frutasCultura) {
    if (f.nome.contains(t) || t.contains(f.nome)) return f;
  }
  return null;
}

List<TreinoCultura> treinoCultura(Object? nivel) {
  final n = _normalizarCultura(nivel);
  if (n.isEmpty) return List<TreinoCultura>.from(_treinosCultura);
  return _treinosCultura.where((t) => t.nivel == n).toList();
}

String piadaCultura(Object? indice) {
  final i = (indice is num) ? indice.toInt() : (int.tryParse(indice?.toString() ?? '') ?? 0);
  return _piadasCultura[i.abs() % _piadasCultura.length];
}

String curiosidadeCultura(Object? indice) {
  final i = (indice is num) ? indice.toInt() : (int.tryParse(indice?.toString() ?? '') ?? 0);
  return _curiosidadesCultura[i.abs() % _curiosidadesCultura.length];
}

Object sugestaoCultura(Object? tipo) {
  final t = _normalizarCultura(tipo);
  if (RegExp(r'filme|cinema').hasMatch(t)) return List<SugestaoItemCultura>.from(_filmesCultura);
  if (RegExp(r'serie|serie').hasMatch(t)) return List<SugestaoItemCultura>.from(_seriesCultura);
  if (RegExp(r'musica|playlist|som').hasMatch(t)) return List<Map<String, String>>.from(_musicasCultura);
  if (RegExp(r'tedio|fazer|atividade').hasMatch(t)) return List<String>.from(_atividadesCultura);
  return <String, Object?>{
    'filmes': List<SugestaoItemCultura>.from(_filmesCultura),
    'series': List<SugestaoItemCultura>.from(_seriesCultura),
    'musicas': List<Map<String, String>>.from(_musicasCultura),
    'atividades': List<String>.from(_atividadesCultura),
  };
}

List<Map<String, Object?>> buscarCultura(Object? termo) {
  final t = _normalizarCultura(termo).replaceAll(RegExp(r'[\u0300-\u036f]'), '');
  if (t.isEmpty) return <Map<String, Object?>>[];
  final itens = <Map<String, Object?>>[];
  void add(String tipo, String nome, String extra) {
    itens.add(<String, Object?>{'tipo': tipo, 'nome': nome, 'extra': extra});
  }

  for (final r in _receitasCultura) {
    final blob = ('${r.nome} ${r.ingredientes.join(' ')}').toLowerCase();
    if (blob.contains(t)) add('receita', r.nome, '${r.tempo} min');
  }
  for (final b in _bebidasCultura) {
    final blob = ('${b.nome} ${b.ingredientes.join(' ')}').toLowerCase();
    if (blob.contains(t)) add('bebida', b.nome, 'sem álcool');
  }
  for (final f in _frutasCultura) {
    if (('${f.nome} ${f.destaque}').contains(t)) add('fruta', f.nome, '${f.kcal} kcal/100 g');
  }
  for (final x in _treinosCultura) {
    if (('${x.nome} ${x.nivel}').toLowerCase().contains(t)) add('treino', x.nome, '${x.duracao} min');
  }
  return itens;
}
