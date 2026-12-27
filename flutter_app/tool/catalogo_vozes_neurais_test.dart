// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/catalogo_vozes_neurais.dart';

void main() {
  // validarVoz
  var r = validarVozCatalogo(<String, Object?>{
    'id': 'v1', 'nome': 'Voz A', 'provedor': 'openjarvis',
    'regiao': 'pt-BR', 'sexo': 'feminino', 'qualidade': 4,
    'instalada': true, 'verificado': true,
  });
  assert(r.ok == true && r.voz!.id == 'v1' && r.voz!.qualidade == 4);

  r = validarVozCatalogo(<String, Object?>{'id': '', 'nome': 'X', 'provedor': 'p'});
  assert(r.ok == false);

  r = validarVozCatalogo(<String, Object?>{'id': 'x', 'nome': 'X', 'provedor': 'p', 'sexo': 'alien'});
  assert(r.ok == false);

  r = validarVozCatalogo(<String, Object?>{'id': 'x', 'nome': 'X', 'provedor': 'p', 'qualidade': 9});
  assert(r.ok == false);

  r = validarVozCatalogo(<String, Object?>{'id': 'x', 'nome': 'X', 'provedor': 'p', 'url': 'ftp://a.com'});
  assert(r.ok == false);

  r = validarVozCatalogo(<String, Object?>{'id': 'x', 'nome': 'X', 'provedor': 'p', 'hash': 'abc'});
  assert(r.ok == false);

  r = validarVozCatalogo(<String, Object?>{'id': 'x', 'nome': 'X', 'provedor': 'p', 'tamanho': -1});
  assert(r.ok == false);

  // validarCatalogo com duplicado
  var cat = validarCatalogoVozes(<Object?>[
    <String, Object?>{'id': 'a', 'nome': 'A', 'provedor': 'openjarvis', 'qualidade': 5},
    <String, Object?>{'id': 'a', 'nome': 'B', 'provedor': 'openultron', 'qualidade': 3},
    <String, Object?>{'id': 'b', 'nome': 'B', 'provedor': 'fish', 'qualidade': 2},
  ]);
  assert(cat.ok == false && cat.vozes.length == 2);

  cat = validarCatalogoVozes(<Object?>[
    <String, Object?>{'id': 'a', 'nome': 'A', 'provedor': 'openjarvis', 'qualidade': 5},
    <String, Object?>{'id': 'b', 'nome': 'B', 'provedor': 'fish', 'qualidade': 2},
  ]);
  assert(cat.ok == true && cat.vozes.length == 2);

  final vozes = cat.vozes;
  // buscar
  assert(buscarCatalogoVozes(vozes, 'A').length == 1);
  assert(buscarCatalogoVozes(vozes, '').length == 2);

  // filtrar
  assert(filtrarCatalogoVozes(vozes, provedor: 'fish').length == 1);
  assert(filtrarCatalogoVozes(vozes, qualidadeMinima: 3).length == 1);
  final vozesInst = <VozNeuralCatalogo>[
    VozNeuralCatalogo(id: 'x', nome: 'X', provedor: 'p', instalada: true),
    VozNeuralCatalogo(id: 'y', nome: 'Y', provedor: 'p', instalada: false),
  ];
  assert(filtrarCatalogoVozes(vozesInst, instaladas: true).length == 1);

  // ordenar
  final ord = ordenarCatalogoVozes(vozes, 'qualidade');
  assert(ord[0].qualidade >= ord[1].qualidade);

  // mesclar
  final m = mesclarCatalogosVozes(
    <VozNeuralCatalogo>[VozNeuralCatalogo(id: 'a', nome: 'A', provedor: 'openjarvis', qualidade: 3)],
    <VozNeuralCatalogo>[
      VozNeuralCatalogo(id: 'a', nome: 'A2', provedor: 'openjarvis', qualidade: 5),
      VozNeuralCatalogo(id: 'c', nome: 'C', provedor: 'fish', qualidade: 1),
    ],
  );
  assert(m.length == 2);
  assert(m.firstWhere((x) => x.id == 'a').qualidade == 5);

  // revisarVoz
  final vozComHash = VozNeuralCatalogo(id: 'h', nome: 'H', provedor: 'p', hash: 'a' * 64);
  var rev = revisarVozCatalogo(vozComHash, hashCalculado: 'a' * 64);
  assert(rev.ok == true && rev.verificado == true);
  rev = revisarVozCatalogo(vozComHash, hashCalculado: 'b' * 64);
  assert(rev.verificado == false);
  final vozSemHash = VozNeuralCatalogo(id: 's', nome: 'S', provedor: 'p');
  rev = revisarVozCatalogo(vozSemHash);
  assert(rev.verificado == false);

  // serializar / carregar
  final ser = serializarCatalogoVozes(vozes);
  assert(ser is String && ser.contains('"vozes"'));
  final car = carregarCatalogoVozes(ser);
  assert(car.length == vozes.length);

  // provedores
  assert(provedoresCatalogoVozes(vozes).length >= 1);

  // vozesPorProvedor
  assert(vozesPorProvedorCatalogo(vozes, 'fish').length == 1);

  // contar
  final cont = contarCatalogoVozes(vozes);
  assert(cont.total == 2 && cont.porProvedor is Map);

  // constantes
  assert(maxVozesCatalogo == 200 && provedoresConhecidosCatalogoVozes.isNotEmpty);

  print('ok catalogo_vozes_neurais');
}