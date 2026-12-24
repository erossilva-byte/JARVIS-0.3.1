import 'package:jarvis_nova/core/motor_escuta.dart';

int _ok = 0;

void _exigir(bool condicao, String descricao) {
  if (!condicao) {
    print('FALHA: $descricao');
    throw StateError(descricao);
  }
  _ok++;
}

class _Memoria implements ArmazenamentoDeMotor {
  final Map<String, String> valores = <String, String>{};
  int gravacoes = 0;
  bool falhar = false;

  @override
  Future<String?> ler(String chave) async {
    if (falhar) throw StateError('sem preferência');
    return valores[chave];
  }

  @override
  Future<void> gravar(String chave, String valor) async {
    if (falhar) throw StateError('sem preferência');
    gravacoes++;
    valores[chave] = valor;
  }
}

Future<void> main() async {
  // 1. Enum, ids e validação.
  _exigir(MotorEscuta.values.length == 3, 'três motores');
  _exigir(MotoresDeEscuta.ids.length == 3, 'três ids');
  _exigir(MotoresDeEscuta.ids.toSet().length == 3, 'ids únicos');
  _exigir(MotoresDeEscuta.ids.contains(MotoresDeEscuta.androidOffline),
      'id android_offline');
  _exigir(MotoresDeEscuta.ids.contains(MotoresDeEscuta.local), 'id local');
  _exigir(MotoresDeEscuta.ids.contains(MotoresDeEscuta.nuvem), 'id nuvem');
  _exigir(MotoresDeEscuta.padrao == MotoresDeEscuta.androidOffline,
      'padrão é Android offline');
  _exigir(MotoresDeEscuta.valido(MotoresDeEscuta.local), 'local é válido');
  _exigir(MotoresDeEscuta.valido(MotoresDeEscuta.nuvem), 'nuvem é válido');
  _exigir(!MotoresDeEscuta.valido(null), 'nulo é inválido');
  _exigir(!MotoresDeEscuta.valido(''), 'vazio é inválido');
  _exigir(!MotoresDeEscuta.valido('nuvem-groq'), 'id desconhecido é inválido');
  _exigir(!MotoresDeEscuta.valido('LOCAL'), 'id é sensível a caixa');
  _exigir(!MotoresDeEscuta.valido('local '), 'id com espaço é inválido');
  _exigir(!MotoresDeEscuta.valido('android'), 'id parcial é inválido');

  // 2. Conversão ida e volta e id inválido não vira nuvem.
  for (final motor in MotorEscuta.values) {
    final id = MotoresDeEscuta.idDe(motor);
    _exigir(MotoresDeEscuta.deId(id) == motor, 'ida e volta de ${motor.name}');
    _exigir(MotoresDeEscuta.seguro(id) == id, 'seguro mantém $id');
  }
  _exigir(MotoresDeEscuta.deId(null) == null, 'null não vira motor');
  _exigir(MotoresDeEscuta.deId('groq') == null, 'id inválido devolve null');
  _exigir(MotoresDeEscuta.seguro(null) == MotoresDeEscuta.padrao,
      'null cai no padrão');
  _exigir(MotoresDeEscuta.seguro('gpst') == MotoresDeEscuta.padrao,
      'id inválido cai no padrão, não na nuvem');
  _exigir(MotoresDeEscuta.seguro(MotoresDeEscuta.nuvem) ==
      MotoresDeEscuta.nuvem, 'nuvem continua sendo nuvem');

  // 3. Aviso por motor: local/offline não saem do aparelho; nuvem avisa.
  _exigir(MotoresDeEscuta.aviso(MotoresDeEscuta.androidOffline)
      .contains('Nada sai do aparelho'), 'aviso do Android offline');
  _exigir(MotoresDeEscuta.aviso(MotoresDeEscuta.local)
      .contains('Nada sai do aparelho'), 'aviso do modelo local');
  _exigir(MotoresDeEscuta.aviso(MotoresDeEscuta.local)
      .contains('modo avião'), 'local informa que funciona em modo avião');
  _exigir(MotoresDeEscuta.aviso(MotoresDeEscuta.nuvem)
      .contains('o áudio sai do aparelho'), 'aviso da nuvem');
  _exigir(MotoresDeEscuta.aviso(MotoresDeEscuta.nuvem)
      .contains('Groq'), 'aviso da nuvem cita o provedor');
  _exigir(MotoresDeEscuta.aviso('invalido') ==
      MotoresDeEscuta.aviso(MotoresDeEscuta.androidOffline),
      'aviso de id inválido é o do padrão, nunca o da nuvem');
  _exigir(MotoresDeEscuta.aviso(MotoresDeEscuta.nuvem)
      .contains('consentimento') ||
      MotoresDeEscuta.aviso(MotoresDeEscuta.nuvem)
          .contains('aviso aceito'), 'nuvem exige aviso aceito');
  for (final id in MotoresDeEscuta.ids) {
    _exigir(MotoresDeEscuta.rotulo(id).isNotEmpty, 'rótulo de $id');
    _exigir(MotoresDeEscuta.descricao(id).isNotEmpty, 'descrição de $id');
    _exigir(MotoresDeEscuta.aviso(id).isNotEmpty, 'aviso de $id');
  }
  _exigir(MotoresDeEscuta.exigeAvisoDeNuvem(MotoresDeEscuta.nuvem),
      'nuvem exige aviso');
  _exigir(!MotoresDeEscuta.exigeAvisoDeNuvem(MotoresDeEscuta.local),
      'local não exige aviso de nuvem');

  // 4. Nuvem só com aviso aceito e chave configurada.
  _exigir(!MotoresDeEscuta.podeNuvem(avisoAceito: false, chaveGroq: false),
      'nuvem sem aviso e sem chave');
  _exigir(!MotoresDeEscuta.podeNuvem(avisoAceito: true, chaveGroq: false),
      'nuvem com aviso e sem chave');
  _exigir(!MotoresDeEscuta.podeNuvem(avisoAceito: false, chaveGroq: true),
      'nuvem com chave e sem aviso');
  _exigir(MotoresDeEscuta.podeNuvem(avisoAceito: true, chaveGroq: true),
      'nuvem com aviso e chave');

  // 5. Persistência da escolha: grava, recarrega e id inválido vira padrão.
  final memoria = _Memoria();
  final guardado = MotorEscutaGuardado(memoria);
  _exigir(await guardado.carregar() == MotoresDeEscuta.padrao,
      'sem nada gravado, carrega o padrão');
  _exigir(await guardado.definir(MotoresDeEscuta.local) ==
      MotoresDeEscuta.local, 'grava local');
  _exigir(memoria.valores[MotoresDeEscuta.chave] == MotoresDeEscuta.local,
      'local foi para a chave certa');
  _exigir(await MotorEscutaGuardado(memoria).carregar() ==
      MotoresDeEscuta.local, 'outra instância lê local');
  _exigir(await guardado.definir('motor-estranho') ==
      MotoresDeEscuta.androidOffline, 'id inválido grava o padrão');
  _exigir(memoria.valores[MotoresDeEscuta.chave] ==
      MotoresDeEscuta.androidOffline, 'padrão persistido');
  memoria.valores[MotoresDeEscuta.chave] = 'valor-quebrado';
  _exigir(await guardado.carregar() == MotoresDeEscuta.androidOffline,
      'valor quebrado na preferência cai no padrão');

  // 6. Nuvem não é gravada sem aviso aceito; com aceite, é.
  final memoriaNuvem = _Memoria();
  final guardaNuvem = MotorEscutaGuardado(memoriaNuvem);
  await guardaNuvem.definir(MotoresDeEscuta.local);
  final semAceite = await guardaNuvem.definir(MotoresDeEscuta.nuvem);
  _exigir(semAceite == MotoresDeEscuta.local,
      'nuvem sem aviso mantém a escolha atual');
  _exigir(memoriaNuvem.valores[MotoresDeEscuta.chave] ==
      MotoresDeEscuta.local, 'nuvem sem aviso não foi gravada');
  _exigir(!await guardaNuvem.nuvemAceita(), 'aceite começa falso');
  await guardaNuvem.aceitarNuvem(true);
  _exigir(await guardaNuvem.nuvemAceita(), 'aceite gravado');
  _exigir(memoriaNuvem.valores[MotoresDeEscuta.chaveNuvemAceita] ==
      MotoresDeEscuta.aceito, 'chave de aceite correta');
  _exigir(await guardaNuvem.definir(MotoresDeEscuta.nuvem) ==
      MotoresDeEscuta.nuvem, 'nuvem gravada depois do aceite');
  _exigir(await guardaNuvem.definir(MotoresDeEscuta.local) ==
      MotoresDeEscuta.local, 'voltar para local funciona');
  _exigir(await guardaNuvem.definir(MotoresDeEscuta.nuvem) ==
      MotoresDeEscuta.nuvem, 'aceite continua valendo');
  final outra = MotorEscutaGuardado(memoriaNuvem);
  _exigir(await outra.nuvemAceita(), 'aceite persiste em outra instância');
  await outra.aceitarNuvem(false);
  _exigir(!await outra.nuvemAceita(), 'aceite pode ser retirado');

  // 7. Nuvem com aviso aceito na própria chamada também grava.
  final memoriaAviso = _Memoria();
  final guardaAviso = MotorEscutaGuardado(memoriaAviso);
  await guardaAviso.aceitarNuvem(false);
  final comAviso =
      await guardaAviso.definir(MotoresDeEscuta.nuvem, avisoNuvemAceito: true);
  _exigir(comAviso == MotoresDeEscuta.nuvem,
      'nuvem com aviso aceito na chamada');
  _exigir(memoriaAviso.valores[MotoresDeEscuta.chave] ==
      MotoresDeEscuta.nuvem, 'nuvem gravada com aviso aceito');

  // 8. Falha de preferência não lança e não troca de motor.
  final falha = _Memoria()..falhar = true;
  final guardaFalha = MotorEscutaGuardado(falha);
  _exigir(await guardaFalha.carregar() == MotoresDeEscuta.padrao,
      'falha na leitura devolve padrão');
  _exigir(await guardaFalha.definir(MotoresDeEscuta.local) ==
      MotoresDeEscuta.local, 'falha na gravação devolve o valor pedido');
  _exigir(!await guardaFalha.nuvemAceita(), 'falha no aceite devolve falso');
  _exigir(falha.gravacoes == 0, 'nada gravado quando a preferência falha');

  // 9. Chaves e textos fixos.
  _exigir(MotoresDeEscuta.chave == 'jarvis.escuta.motor', 'chave da escolha');
  _exigir(MotoresDeEscuta.chaveNativa == 'flutter.jarvis.escuta.motor',
      'chave nativa');
  _exigir(MotoresDeEscuta.chaveNuvemAceita == 'jarvis.escuta.nuvem.aceita',
      'chave do aceite');
  _exigir(MotoresDeEscuta.pacoteOfflineAusente == 'pacote offline pt-BR ausente',
      'texto do pacote offline ausente');
  _exigir(MotoresDeEscuta.modeloLocalAusente == 'modelo local não baixado',
      'texto do modelo local ausente');
  _exigir(MotoresDeEscuta.semCaminhoNuvem.contains('Nuvem indisponível'),
      'texto de nuvem indisponível');
  _exigir(MotoresDeEscuta.semCaminhoNuvem.contains('Nenhum áudio sai do aparelho'),
      'nuvem indisponível não envia áudio');

  print('OK: motor_escuta — ids, validação, avisos por motor, aceite da nuvem e '
      'persistência da escolha ($_ok verificações).');
}
